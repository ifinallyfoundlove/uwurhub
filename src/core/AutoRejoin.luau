-- @module AutoRejoin: Handles disconnect notifications, private server joins, and automatic rejoin retries
local connections = Modules.ConnectionManager()
local tasks = Modules.ThreadManager()

local config = Modules.ConfigManager()
local state = config.State
local onChange = config.OnChange

local runtime = Modules.SessionState()
local context = runtime.Context

local network = Modules.HttpClient()
local getUrl = network.GetUrl
local request = network.Req

local services = Modules.Services()
local guiService = services.GuiService
local teleportService = services.TeleportService
local experienceService = services.ExperienceService

local httpService = services.HttpService
local localPlayer = services.LocalPlayer
local waitWhile = services.WaitWhile

local MAX_INSTANCE_RETRIES = 3
local MAX_PUBLIC_RETRIES = 5
local MAX_BACKOFF = 60

local REJOIN_WAIT_TIMEOUT = 15
local PRIVATE_JOIN_TIMEOUT = 30

local teleportFailed = false
local gaveUpRejoin = false

local function findEnvFunction(names)
	for _, name in ipairs(names) do
		local fn = getgenv()[name]

		if type(fn) == "function" then
			return fn
		end
	end

	return nil
end

local clearTeleportQueue = findEnvFunction({
	"clear_teleport_queue",
	"clearteleportqueue",
	"clearqueueonteleport",
})

local queueOnTeleport = findEnvFunction({
	"queue_on_teleport",
	"queueonteleport",
	"queueteleport",
})

local privateFallbackSource = "local ExperienceService = game:GetService(\"ExperienceService\") :: any\
	local GuiService = game:GetService(\"GuiService\") :: any\
	local source, loader, atlas, retries, place_id, link = ...\
	\
	local env = getgenv()\
	local queue = env.queue_on_teleport or env.queueonteleport or env.queueteleport\
	\
	while not game:IsLoaded() do\
		task.wait(1)\
		local ok, code = pcall(function()\
				return GuiService:GetErrorCode().Value\
			end)\
		\
		if ok and code >= 512 and code < 768 then\
			task.wait(5)\
			queue(atlas)\
			\
			local params = {\
				placeId = place_id,\
			}\
			\
			--524 =	PlacelaunchUnauthorized\
			if retries > 1 and code ~= 524 then\
				params.linkCode = link\
				queue(loader:format(source, loader, atlas, retries - 1, place_id, link))\
			end\
			\
			ExperienceService:LaunchExperience(params)\
			return\
		end\
	end\
	"
local privateFallbackFormat = "local source = %q loadstring(source)(source, %q, %q, %d, %d, %q)"

local function joinPrivateServer()
	local link = state.private_server_link
	local linkCode = link:match("[?&]privateServerLinkCode=([%w_%-]+)")
		or link:match("[?&]linkCode=([%w_%-]+)")
		or link:match("^%s*(%d+)%s*$")

	if not linkCode then
		return false
	end

	if state.auto_rejoin_public_fallback then
		if clearTeleportQueue then
			clearTeleportQueue()
		end

		if queueOnTeleport then
			local scriptBody = getUrl("script.lua")
			queueOnTeleport(scriptBody)
			queueOnTeleport(privateFallbackFormat:format(privateFallbackSource, privateFallbackFormat, scriptBody, MAX_PUBLIC_RETRIES, game.PlaceId, linkCode))
		end
	end

	local ok, err = pcall(experienceService.LaunchExperience, experienceService, {
		placeId = game.PlaceId,
		linkCode = linkCode,
	})

	if ok and typeof(err) == "string" then
		pcall(function()
			teleportService:TeleportToPlaceInstance(game.PlaceId, err, localPlayer)
		end)
	end

	if not ok then
		local notify = runtime.Notify
		notify("Private Server", `Failed to join private server: {err}`, { Type = "error" })
	end

	return ok
end

local function retryTeleport(maxAttempts, teleportFn)
	local backoff = 5

	for _ = 1, maxAttempts do
		task.wait(backoff)
		backoff = math.min(backoff * 2, MAX_BACKOFF)

		if not state.auto_rejoin then
			return
		end

		teleportService:TeleportCancel()
		teleportFailed = false

		local ok, err = pcall(teleportFn)
		if ok then
			waitWhile(function()
				return not teleportFailed
			end, REJOIN_WAIT_TIMEOUT)
		else
			warn("Rejoin failed:", err)
		end
	end
end

local function rejoinLoop()
	teleportFailed = false
	local placeId = game.PlaceId
	local jobId = game.JobId

	if state.auto_rejoin and joinPrivateServer() then
		waitWhile(function()
			return not teleportFailed
		end, PRIVATE_JOIN_TIMEOUT)
	end

	retryTeleport(MAX_INSTANCE_RETRIES, function()
		teleportService:TeleportToPlaceInstance(placeId, jobId, localPlayer)
	end)

	if state.auto_rejoin and state.auto_rejoin_public_fallback then
		retryTeleport(MAX_PUBLIC_RETRIES, function()
			teleportService:Teleport(placeId, localPlayer)
		end)
	end

	if state.auto_rejoin then
		gaveUpRejoin = true
		teleportService:TeleportCancel()
		services.StarterGui:SetCore("DevConsoleVisible", true)
	end
end

local function onDisconnectMessage(errorMessage)
	if not errorMessage or errorMessage == "" then
		return
	end

	if gaveUpRejoin or tasks.Get("rejoin") then
		return
	end

	if
		errorMessage ~= "DisconnectClientRequest"
		and runtime.Active
		and (
			state.webhook and state.webhook_disconnect and state.webhook_url ~= ""
			or state.dashboard and state.dashboard_key ~= ""
		)
	then
		task.spawn(function()
			if state.webhook and state.webhook_disconnect and state.webhook_url ~= "" then
				local mentionId = state.webhook_disconnect_id

				request({
					Method = "POST",
					Url = state.webhook_url,
					Headers = { ["Content-Type"] = "application/json" },
					Body = httpService:JSONEncode({
						username = "uwurhub",
						avatar_url = getUrl("icon.png"),
						content = if type(mentionId) == "string" and mentionId ~= "" then `<@{mentionId}> {errorMessage}` else errorMessage,
					}),
				}, "Failed to send disconnect webhook")
			end
		end)
	end

	runtime.Active = false
	context.Cancelled = true

	if state.auto_rejoin then
		if clearTeleportQueue then
			clearTeleportQueue()
		end

		if queueOnTeleport then
			queueOnTeleport(getUrl("script.lua"))
		end

		tasks.Add("rejoin", rejoinLoop)
	end
end

onChange("private_server_link", function(link)
	if type(link) ~= "string" or link == "" then
		return
	end

	local linkCode = link:match("[?&]privateServerLinkCode=([%w_%-]+)")
		or link:match("[?&]linkCode=([%w_%-]+)")
		or link:match("^%s*(%d+)%s*$")

	if linkCode then
		return
	end

	local message = if link:find("share") and link:find("code=")
		then "Open this link in a browser first and copy the address that has privateServerLinkCode in it"
		else "The link needs to have privateServerLinkCode in it"

	local notify = runtime.Notify
	notify("Private Server", message, { Type = "error" })
end)

onChange("private_server_join", function()
	if state.private_server_link == "" then
		local notify = runtime.Notify
		notify("Private Server", "Add a private server link first", { Type = "error" })
		return
	end

	local link = state.private_server_link
	local linkCode = link:match("[?&]privateServerLinkCode=([%w_%-]+)")
		or link:match("[?&]linkCode=([%w_%-]+)")
		or link:match("^%s*(%d+)%s*$")
	if not linkCode then
		local notify = runtime.Notify
		notify("Private Server", "The link needs to have privateServerLinkCode in it", { Type = "error" })
		return
	end

	joinPrivateServer()
end)

connections.Add("teleport_failed", teleportService.TeleportInitFailed:Connect(function(player)
	if player == localPlayer then
		teleportFailed = true
	end
end))

connections.Add("disconnect", guiService.ErrorMessageChanged:Connect(onDisconnectMessage))

return nil
