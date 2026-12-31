-- @module WebhookSender: Sends Discord webhook notifications, test embeds, and periodic status reports
local services = Modules.Services()
local httpService = services.HttpService
local localPlayer = services.LocalPlayer

local config = Modules.ConfigManager()
local state = config.State
local onChange = config.OnChange

local sessionState = Modules.SessionState()
local threadManager = Modules.ThreadManager()
local httpClient = Modules.HttpClient()
local gameBridge = Modules.GameBridge()
local fields = Modules.Fields()
local planterManager = Modules.PlanterManager()
local nectarTypes = Modules.NectarTypes()
local formatUtils = Modules.FormatUtils()

local formatNum = formatUtils.FormatNum
local formatTime = formatUtils.FormatTime

local sessionStart = os.clock()
local startHoney = localPlayer.CoreStats.Honey.Value
local lastSentAt = 0

local function trim(str)
	if type(str) ~= "string" then
		return ""
	end
	return str:match("^%s*(.-)%s*$") or ""
end

local function isValidUrl(url)
	return url ~= "" and (url:sub(1, 8) == "https://" or url:sub(1, 7) == "http://")
end

local function notifyUser(title, msg, kind)
	local notify = sessionState.Notify
	if notify then
		notify(title, msg, if kind then { Type = kind } else nil)
	end
end

local function buildStatsFields()
	local coreStats = localPlayer:FindFirstChild("CoreStats")
	local honey = if coreStats and coreStats:FindFirstChild("Honey") then coreStats.Honey.Value else 0
	local pollen = if coreStats and coreStats:FindFirstChild("Pollen") then coreStats.Pollen.Value else 0
	local capacity = if coreStats and coreStats:FindFirstChild("Capacity") then coreStats.Capacity.Value else 0

	local elapsed = math.max(os.clock() - sessionStart, 1)
	local gainedHoney = math.max(0, honey - startHoney)
	local honeyPerHour = gainedHoney / elapsed * 3600

	local embedFields = {
		{
			name = "Stats",
			value = table.concat({
				`**Total Honey:** {formatNum(honey)}`,
				`**Session Honey:** {formatNum(gainedHoney)} ({formatNum(honeyPerHour)}/hr)`,
				`**Pollen:** {formatNum(pollen)} / {formatNum(capacity)}`,
				`**Field:** {sessionState.FieldName or "None"}`,
				`**Uptime:** {formatTime(elapsed)}`,
			}, "\n"),
			inline = false,
		},
	}

	if state.webhook_balloon then
		local ok, cache = pcall(gameBridge.Cache)
		local balloon = if ok and type(cache) == "table" then cache.HiveBalloon else nil
		local balloonText = "None"
		if type(balloon) == "table" and type(balloon.Pollen) == "number" then
			balloonText = formatNum(balloon.Pollen)
		elseif type(balloon) == "number" then
			balloonText = formatNum(balloon)
		elseif balloon then
			balloonText = "Active"
		end

		table.insert(embedFields, {
			name = "Hive Balloon",
			value = balloonText,
			inline = true,
		})
	end

	if state.webhook_nectars then
		local nectarLines = {}
		for _, nectarName in nectarTypes do
			local ok, hours = pcall(planterManager.GetNectarHours, nectarName)
			if ok and type(hours) == "number" and hours > 0 then
				table.insert(nectarLines, `{nectarName}: {string.format("%.1fh", hours)}`)
			end
		end
		table.insert(embedFields, {
			name = "Nectars",
			value = if #nectarLines > 0 then table.concat(nectarLines, "\n") else "None",
			inline = true,
		})
	end

	if state.webhook_planters then
		local planterLines = {}
		local ok, planters = pcall(gameBridge.GetPlanters)
		if ok and type(planters) == "table" then
			for _, planter in planters do
				local pInfo = gameBridge.PlanterTypes[planter.Type]
				local pName = if pInfo then pInfo.DisplayName else tostring(planter.Type)
				local pField = if planter.Pos then (fields.Find(planter.Pos) or "Unknown") else "Unknown"
				local pct = math.floor((planter.GrowthPercent or 0) * 100)
				table.insert(planterLines, `{pName} ({pField}) — {pct}%`)
			end
		end
		table.insert(embedFields, {
			name = "Planters",
			value = if #planterLines > 0 then table.concat(planterLines, "\n") else "None",
			inline = false,
		})
	end

	return embedFields
end

local function sendWebhook(targetUrl, title, description, embedFields)
	local url = trim(targetUrl)
	if not isValidUrl(url) then
		return false, "Invalid or empty webhook URL"
	end

	local executorName = if identifyexecutor then identifyexecutor() else "Executor"
	local payload = {
		username = "uwurhub",
		avatar_url = httpClient.GetUrl("icon.png"),
		embeds = {
			{
				title = title,
				description = description,
				color = 0x5865F2,
				fields = embedFields,
				footer = {
					text = `uwurhub • {executorName} • {localPlayer.Name}`,
				},
			},
		},
	}

	local _, statusCode = httpClient.Req({
		Method = "POST",
		Url = url,
		Headers = { ["Content-Type"] = "application/json" },
		Body = httpService:JSONEncode(payload),
	}, "Failed to send webhook")

	if statusCode == 200 or statusCode == 204 then
		return true, nil
	end
	return false, "HTTP request failed (check console or URL)"
end

local function sendStatusReport(isTest)
	local title = if isTest then "uwurhub — Webhook Test" else "uwurhub — Status Update"
	local desc = if isTest then "Webhook connection verified." else nil
	local ok, err = sendWebhook(state.webhook_url, title, desc, buildStatsFields())
	return ok, err
end

onChange("webhook_test", function()
	task.spawn(function()
		local ok, err = sendStatusReport(true)
		if ok then
			notifyUser("Webhook", "Test webhook sent successfully!")
		else
			notifyUser("Webhook", err or "Failed to send test webhook", "error")
		end
	end)
end)

onChange("webhook_graph_test", function()
	task.spawn(function()
		local ok, err = sendWebhook(
			state.webhook_graph_url,
			"uwurhub — Graph Webhook Test",
			"External graph renderer is disabled in isolated mode; summary metrics are working.",
			buildStatsFields()
		)
		if ok then
			notifyUser("Webhook", "Graph test webhook sent successfully!")
		else
			notifyUser("Webhook", err or "Failed to send graph test webhook", "error")
		end
	end)
end)

local function stopLoop()
	threadManager.Cancel("webhook")
end

local function startLoop()
	threadManager.Add("webhook", function()
		lastSentAt = os.clock()
		while state.webhook and sessionState.Active do
			local intervalSec = math.max(1, tonumber(state.webhook_interval) or 5) * 60
			if os.clock() - lastSentAt >= intervalSec then
				lastSentAt = os.clock()
				if isValidUrl(trim(state.webhook_url)) then
					sendStatusReport(false)
				end
			end
			task.wait(1)
		end
	end)
end

onChange("webhook", function(enabled)
	if enabled then
		startLoop()
	else
		stopLoop()
	end
end)

return {
	Send = sendWebhook,
	SendStatus = sendStatusReport,
}
