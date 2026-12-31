-- @module WebhookSender: Sends Discord webhook notifications, test embeds, tracked sticker counts, and instant sticker alerts
local services = Modules.Services()
local httpService = services.HttpService
local localPlayer = services.LocalPlayer
local replicatedStorage = services.ReplicatedStorage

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

local stickerFileOk, stickerFileModule = pcall(function()
	return require(replicatedStorage.Stickers.StickerFile)
end)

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

local function decodeStickerTypeName(entry)
	if type(entry) ~= "table" or not stickerFileOk or type(stickerFileModule) ~= "table" then
		return nil
	end
	if type(entry[1]) ~= "number" then
		return nil
	end
	local copy = { entry[1], entry[2], entry[3], entry[4] }
	local ok, decoded = pcall(stickerFileModule.FromData, copy)
	if not ok or not decoded then
		return nil
	end
	local okName, typeName = pcall(decoded.GetTypeName, decoded)
	if okName and type(typeName) == "string" and typeName ~= "" then
		return typeName
	end
	return nil
end

local function getStickerInventory()
	local counts = {}
	local bookTotal = 0
	local inboxTotal = 0
	local bookSize = 0

	local ok, cache = pcall(gameBridge.Cache)
	if not ok or type(cache) ~= "table" or type(cache.Stickers) ~= "table" then
		return counts, bookTotal, inboxTotal, bookSize
	end

	local stickersData = cache.Stickers
	bookSize = tonumber(stickersData.BookSize) or 0

	if type(stickersData.Book) == "table" then
		for _, entry in stickersData.Book do
			bookTotal += 1
			local typeName = decodeStickerTypeName(entry)
			if typeName then
				counts[typeName] = (counts[typeName] or 0) + 1
			end
		end
	end

	if type(stickersData.Inbox) == "table" then
		for _, entry in stickersData.Inbox do
			inboxTotal += 1
			local typeName = decodeStickerTypeName(entry)
			if typeName then
				counts[typeName] = (counts[typeName] or 0) + 1
			end
		end
	end

	return counts, bookTotal, inboxTotal, bookSize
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

	if state.webhook_stickers then
		local counts, bookTotal, inboxTotal, bookSize = getStickerInventory()
		local tracked = state.webhook_tracked_stickers
		local stickerLines = {}

		if type(tracked) == "table" and next(tracked) ~= nil then
			local selectedNames = {}
			for stickerName, isSelected in tracked do
				if isSelected then
					table.insert(selectedNames, stickerName)
				end
			end
			table.sort(selectedNames)

			for _, stickerName in selectedNames do
				table.insert(stickerLines, `• **{stickerName}:** {counts[stickerName] or 0} adet`)
			end
		end

		if #stickerLines == 0 then
			table.insert(stickerLines, `Book: {bookTotal}/{bookSize} | Inbox: {inboxTotal}`)
		end

		table.insert(embedFields, {
			name = "Stickers",
			value = table.concat(stickerLines, "\n"),
			inline = false,
		})
	end

	return embedFields
end

local function sendWebhook(targetUrl, title, description, embedFields, contentText, embedColor)
	local url = trim(targetUrl)
	if not isValidUrl(url) then
		return false, "Invalid or empty webhook URL"
	end

	local executorName = if identifyexecutor then identifyexecutor() else "Executor"
	local payload = {
		username = "uwurhub",
		avatar_url = httpClient.GetUrl("icon.png"),
		content = if type(contentText) == "string" and contentText ~= "" then contentText else nil,
		embeds = {
			{
				title = title,
				description = description,
				color = embedColor or 0x5865F2,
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

local function sendStickerFoundAlert(stickerName, gainedAmount, totalCount)
	local pingId = trim(state.webhook_sticker_ping_id)
	local contentText = if pingId ~= "" then `<@{pingId}>` else nil

	return sendWebhook(
		state.webhook_url,
		`Sticker Bulundu: {stickerName}`,
		`**{stickerName}** stickerı hesabına eklendi! (+{gainedAmount})`,
		{
			{
				name = "Hesaptaki Toplam",
				value = `{totalCount} adet`,
				inline = true,
			},
			{
				name = "Alan",
				value = sessionState.FieldName or "None",
				inline = true,
			},
		},
		contentText,
		0x57F287
	)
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

local function stopStickerWatcher()
	threadManager.Cancel("webhook_stickers_watch")
end

local function startStickerWatcher()
	threadManager.Add("webhook_stickers_watch", function()
		local prevCounts = getStickerInventory()
		while state.webhook_sticker_instant and sessionState.Active do
			task.wait(2)
			local currentCounts = getStickerInventory()
			local tracked = state.webhook_tracked_stickers

			if type(tracked) == "table" and isValidUrl(trim(state.webhook_url)) then
				for stickerName, isSelected in tracked do
					if isSelected then
						local oldCount = prevCounts[stickerName] or 0
						local newCount = currentCounts[stickerName] or 0
						if newCount > oldCount then
							sendStickerFoundAlert(stickerName, newCount - oldCount, newCount)
						end
					end
				end
			end

			prevCounts = currentCounts
		end
	end)
end

onChange("webhook_sticker_instant", function(enabled)
	if enabled then
		startStickerWatcher()
	else
		stopStickerWatcher()
	end
end)

if state.webhook_sticker_instant then
	startStickerWatcher()
else
	task.delay(2, function()
		if state.webhook_sticker_instant and not threadManager.Get("webhook_stickers_watch") then
			startStickerWatcher()
		end
	end)
end

return {
	Send = sendWebhook,
	SendStatus = sendStatusReport,
	GetStickerInventory = getStickerInventory,
}
