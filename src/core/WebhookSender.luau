-- @module WebhookSender: Sends Discord webhook notifications, emoji status embeds, categorized items, tracked sticker counts, and instant alerts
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
local planterHarvester = Modules.PlanterHarvester()
local planterTimerFormatter = Modules.PlanterTimerFormatter()
local nectarTypes = Modules.NectarTypes()
local formatUtils = Modules.FormatUtils()
local emojis = Modules.WebhookEmojis()

local formatNum = formatUtils.FormatNum
local formatTime = formatUtils.FormatTime

local MAX_ITEMS_FIELD = 1000
local MAX_ITEMS_EMBED = 3800

local ITEM_CATEGORIES = {
	["Treat"] = "Treats",
	["Sunflower Seed"] = "Treats",
	["Strawberry"] = "Treats",
	["Pineapple"] = "Treats",
	["Blueberry"] = "Treats",
	["Bitterberry"] = "Treats",
	["Neonberry"] = "Treats",
	["Moon Charm"] = "Treats",

	["Gingerbread Bear"] = "Rares",
	["Tropical Drink"] = "Rares",
	["Marshmallow Bee"] = "Rares",
	["Super Smoothie"] = "Rares",
	["Purple Potion"] = "Rares",
	["Loaded Dice"] = "Rares",
	["Blue Extract"] = "Rares",
	["Red Extract"] = "Rares",
	["Atomic Treat"] = "Rares",
	["Star Treat"] = "Rares",
	["Magic Bean"] = "Rares",
	["Enzymes"] = "Rares",
	["Glitter"] = "Rares",
	["Glue"] = "Rares",
	["Oil"] = "Rares",

	["Soft Wax"] = "Waxes",
	["Hard Wax"] = "Waxes",
	["Caustic Wax"] = "Waxes",
	["Debug Wax"] = "Waxes",
	["Swirled Wax"] = "Waxes",
	["Turpentine"] = "Waxes",
}

local ITEM_CATEGORY_ORDER = {
	"Eggs",
	"Treats",
	"Waxes",
	"Rares",
	"Others",
}

local DRIVE_FALLBACK_NAMES = {
	"Red Drive",
	"White Drive",
	"Blue Drive",
	"Glitched Drive",
}

local stickerFileOk, stickerFileModule = pcall(function()
	return require(replicatedStorage.Stickers.StickerFile)
end)

local sessionStart = os.clock()
local initCoreStats = localPlayer:FindFirstChild("CoreStats")
local initHoneyVal = initCoreStats and initCoreStats:FindFirstChild("Honey")
local startHoney = if initHoneyVal then initHoneyVal.Value else 0
local lastSentAt = 0
local lastHourlyAt = os.clock()
local hourlyStartHoney = startHoney
local lastHoneyTargetNotified
local initialItemsSnapshot
local consoleHistory = {}
local consoleHooked = false

local function pushConsoleLine(prefix, ...)
	local parts = {}
	for idx = 1, select("#", ...) do
		table.insert(parts, tostring((select(idx, ...))))
	end
	local line = `[{prefix}] {table.concat(parts, " ")}`
	table.insert(consoleHistory, line)
	if #consoleHistory > 10 then
		table.remove(consoleHistory, 1)
	end
end

local function ensureConsoleHook()
	if consoleHooked then
		return
	end
	local console = sessionState.Console
	if type(console) ~= "table" then
		return
	end
	consoleHooked = true
	for _, level in { "Log", "Warn", "Error" } do
		local orig = console[level]
		if type(orig) == "function" then
			console[level] = function(...)
				pushConsoleLine(level:upper(), ...)
				return orig(...)
			end
		end
	end
end

local function snapshotItems()
	local snap = {}
	local ok, cache = pcall(gameBridge.Cache)
	if ok and type(cache) == "table" and type(cache.Eggs) == "table" then
		for itemName, count in cache.Eggs do
			if type(count) == "number" then
				snap[tostring(itemName)] = count
			end
		end
	end
	return snap
end

local function snapshotCompletedQuests()
	local done = {}
	local ok, cache = pcall(gameBridge.Cache)
	if ok and type(cache) == "table" and type(cache.Quests) == "table" and type(cache.Quests.Completed) == "table" then
		for key, val in cache.Quests.Completed do
			if type(val) == "string" then
				done[val] = true
			elseif val == true then
				done[tostring(key)] = true
			end
		end
	end
	return done
end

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

local function getItemCategory(name)
	local cat = ITEM_CATEGORIES[name]
	if cat then
		return cat
	end
	if string.find(name, "Egg", 1, true) or (string.find(name, "Jelly", 1, true) and not string.find(name, "Bean", 1, true)) then
		return "Eggs"
	end
	return "Others"
end

local function buildItemsText()
	local currentItems = snapshotItems()
	if not initialItemsSnapshot then
		initialItemsSnapshot = currentItems
	end

	local grouped = {}
	local function addDelta(itemName, diff)
		if diff == 0 then
			return
		end
		local category = getItemCategory(itemName)
		local list = grouped[category] or {}
		grouped[category] = list
		table.insert(list, `{itemName}: {if diff > 0 then `+{diff}` else tostring(diff)}`)
	end

	for itemName, count in currentItems do
		addDelta(itemName, count - (initialItemsSnapshot[itemName] or 0))
	end
	for itemName, count in initialItemsSnapshot do
		if currentItems[itemName] == nil then
			addDelta(itemName, -count)
		end
	end

	local sections = {}
	for _, category in ITEM_CATEGORY_ORDER do
		local list = grouped[category]
		if list then
			table.sort(list)
			table.insert(sections, `{category}:\n{table.concat(list, "\n")}`)
		end
	end

	return if #sections > 0 then table.concat(sections, "\n\n") else nil
end

local function splitText(text, limit)
	local chunks = {}
	local current
	for _, line in string.split(text, "\n") do
		if not current then
			current = line
		elseif #current + #line + 1 > limit then
			table.insert(chunks, current)
			current = line
		else
			current = `{current}\n{line}`
		end
	end
	if current then
		table.insert(chunks, current)
	end
	return chunks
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

local function getNectarsText()
	local lines = {}
	for _, nectarName in nectarTypes do
		local ok, hours = pcall(planterManager.GetNectarHours, nectarName)
		if ok and type(hours) == "number" and hours > 0 then
			local emoji = emojis.Nectars[nectarName] or nectarName
			table.insert(lines, `{emoji} {formatTime(hours * 3600)}`)
		end
	end
	return if #lines > 0 then table.concat(lines, "\n") else nil
end

local function getPlantersText()
	local lines = {}
	local ok, planters = pcall(gameBridge.GetPlanters)
	if not ok or type(planters) ~= "table" then
		return nil
	end

	for _, planter in planters do
		local fieldName = if planter.Pos then fields.Find(planter.Pos) else nil
		if not fieldName then
			continue
		end

		local nectarName = if state.planters_method == "Nectar" then planterManager.GetNectar(fieldName) else nil
		local nectarText = if nectarName then (emojis.Nectars[nectarName] or "") else ""

		local okName, pName = pcall(planterHarvester.GetName, planter)
		local displayName = if okName and type(pName) == "string" then pName else tostring(planter.Type)
		local planterText = emojis.Planters[displayName] or ` {displayName}`
		local fieldText = emojis.Fields[fieldName] or `{fieldName} `

		local pct = math.floor((planter.GrowthPercent or 0) * 1000) / 10
		local pctText = if pct % 1 == 0 then `%{math.floor(pct)}` else `%{string.format("%.1f", pct)}`

		local okFmt, formatted = pcall(planterTimerFormatter, planter)
		local timeLeft = if okFmt and type(formatted) == "string" then formatted:match(": (.+ left) %(") else nil
		local timerText = if timeLeft then `{pctText} ({timeLeft})` else pctText

		table.insert(lines, `{fieldText}{nectarText}{planterText} {timerText}`)
	end

	return if #lines > 0 then table.concat(lines, "\n") else nil
end

local function getBalloonBarLabel(body, name)
	local bar = body:FindFirstChild(name, true)
	local label = if bar then bar:FindFirstChild("TextLabel") else nil
	return if label and label:IsA("TextLabel") then label.Text else nil
end

local function getHiveBalloonStats()
	local balloonsFolder = workspace:FindFirstChild("Balloons")
	local hiveBalloons = balloonsFolder and balloonsFolder:FindFirstChild("HiveBalloons")
	local spawnPosVal = localPlayer:FindFirstChild("SpawnPos")
	if not hiveBalloons or not spawnPosVal then
		return 0, nil
	end

	local spawnX = spawnPosVal.Value.Position.X
	for _, instance in hiveBalloons:GetChildren() do
		local root = instance:FindFirstChild("BalloonRoot")
		local body = instance:FindFirstChild("BalloonBody")
		if root and body and root:IsA("BasePart") and math.abs(root.Position.X - spawnX) < 1 then
			local pollenText = string.gsub(getBalloonBarLabel(body, "Bar") or "", ",", "")
			local blessingText = string.match(getBalloonBarLabel(body, "BlessingBar") or "", "%d+")
			return tonumber(pollenText) or 0, if blessingText then tonumber(blessingText) else nil
		end
	end
	return 0, nil
end

local function getBalloonText()
	local lines = {}
	local pollen, hiveBlessing = getHiveBalloonStats()
	if pollen > 0 then
		local suffix = if hiveBlessing then ` (x{hiveBlessing})` else ""
		table.insert(lines, `Balloon Pollen: {formatNum(pollen)}{suffix}`)
	end

	local startTick, blessing = gameBridge.GetBuffInfo("Balloon Blessing")
	if blessing then
		local timeLeft = if startTick then math.max(3600 - (workspace:GetServerTimeNow() - startTick), 0) else nil
		local suffix = if timeLeft then ` ({formatTime(timeLeft)})` else ""
		table.insert(lines, `Balloon Blessing: x{blessing + 1}{suffix}`)
	end

	return if #lines > 0 then table.concat(lines, "\n") else nil
end

local function getDrivesText()
	local ok, cache = pcall(gameBridge.Cache)
	if not ok or type(cache) ~= "table" then
		return nil
	end

	local misc = cache.MiscInfo
	local drives = if type(misc) == "table" then misc.DBDrives else nil
	local counts = if type(drives) == "table" and type(drives.Counts) == "table" then drives.Counts else nil
	local lines = {}

	if counts then
		for index, emoji in emojis.Drives do
			table.insert(lines, `{emoji} x{math.min(tonumber(counts[index]) or 0, 500)}`)
		end
		return table.concat(lines, "\n")
	end

	if type(cache.Eggs) == "table" then
		for index, driveName in DRIVE_FALLBACK_NAMES do
			local emoji = emojis.Drives[index] or driveName
			table.insert(lines, `{emoji} x{tonumber(cache.Eggs[driveName]) or 0}`)
		end
		return table.concat(lines, "\n")
	end

	return nil
end

local function getStumpSnailText()
	local ok, cache = pcall(gameBridge.Cache)
	if not ok or type(cache) ~= "table" or type(cache.MonsterHPs) ~= "table" then
		return nil
	end
	local hp = cache.MonsterHPs["Stump Snail"]
	return if type(hp) == "number" then formatNum(hp) else nil
end

local function getCommandoLevel(cache)
	local totals = cache.Totals
	local killsTable = if type(totals) == "table" then totals.Kills else nil
	local kills = if type(killsTable) == "table" then (tonumber(killsTable["Commando Chick"]) or 0) else 0
	if kills < 2 then
		return 3
	end
	local level = 3
	local needed = 1
	while kills >= needed do
		kills -= needed
		level += 1
		needed += 0.75
	end
	return math.min(level, 25)
end

local function getCommandoText()
	local ok, cache = pcall(gameBridge.Cache)
	if not ok or type(cache) ~= "table" then
		return nil
	end
	local hpTable = if type(cache.MonsterHPs) == "table" then cache.MonsterHPs else nil
	local hp = if hpTable then hpTable["Commando Chick"] else nil
	local healthLine = if type(hp) == "number" then `\nHealth: {formatNum(hp)}` else ""
	return `Level: {getCommandoLevel(cache)}{healthLine}`
end

local function getDapperShopText()
	local shop = gameBridge.CyclingShop
	if type(shop) ~= "table" then
		return nil
	end
	local lines = {}
	for i = 1, 6 do
		local offer = shop[`Dapper Bundle {i}`]
		if type(offer) ~= "table" then
			continue
		end
		if i == 1 and type(offer.NextUpdate) == "number" then
			table.insert(lines, `Resets <t:{math.floor(offer.NextUpdate)}:R>`)
		end
		local displayName = tostring(offer.DisplayName or `Bundle {i}`)
		local emoji = emojis.Beequips[displayName]
		local quality = if type(offer.Packs) == "table" and type(offer.Packs[1]) == "table" then (tonumber(offer.Packs[1].Quality) or 0) else 0
		local potential = math.round(quality * 50) / 10
		table.insert(lines, `{if emoji then `{emoji} ` else ""}{displayName} - {potential} potential`)
	end
	return if #lines > 0 then table.concat(lines, "\n") else nil
end

local function buildStatsFields()
	local coreStats = localPlayer:FindFirstChild("CoreStats")
	local honey = if coreStats and coreStats:FindFirstChild("Honey") then coreStats.Honey.Value else 0
	local elapsed = math.max(os.clock() - sessionStart, 1)
	local gainedHoney = math.max(0, honey - startHoney)
	local honeyPerHour = gainedHoney / elapsed * 3600

	local embedFields = {}
	local function addField(name, value, inline)
		if value and value ~= "" then
			table.insert(embedFields, {
				name = name,
				value = value,
				inline = if inline == nil then true else inline,
			})
		end
	end

	addField("Honey Per Hour:", formatNum(honeyPerHour), true)
	addField("Session Honey:", formatNum(gainedHoney), true)
	addField("Uptime:", formatTime(elapsed), true)

	if state.webhook_nectars then
		addField("Nectars:", getNectarsText(), true)
	end
	if state.webhook_planters then
		addField("Planters:", getPlantersText(), true)
	end
	if state.webhook_balloon then
		addField("Balloon:", getBalloonText(), true)
	end
	if state.webhook_drives then
		addField("Drives:", getDrivesText(), true)
	end
	if state.webhook_snail then
		addField("Stump Snail:", getStumpSnailText(), true)
	end
	if state.webhook_commando then
		addField("Commando Chick:", getCommandoText(), true)
	end
	if state.webhook_dappershop then
		addField("Dapper Shop:", getDapperShopText(), true)
	end

	if #embedFields == 5 or #embedFields == 8 then
		addField(utf8.char(8203), utf8.char(8203), true)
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

		local stickerBody = table.concat(stickerLines, "\n")
		if #stickerBody <= MAX_ITEMS_FIELD then
			addField("Stickers:", stickerBody, false)
		else
			local chunk = {}
			local chunkLen = 0
			local chunkIdx = 1
			for _, line in stickerLines do
				if chunkLen > 0 and chunkLen + #line + 1 > MAX_ITEMS_FIELD then
					addField(if chunkIdx == 1 then "Stickers:" else `Stickers ({chunkIdx}):`, table.concat(chunk, "\n"), false)
					chunk = {}
					chunkLen = 0
					chunkIdx += 1
				end
				table.insert(chunk, line)
				chunkLen += #line + 1
			end
			if #chunk > 0 then
				addField(if chunkIdx == 1 then "Stickers:" else `Stickers ({chunkIdx}):`, table.concat(chunk, "\n"), false)
			end
		end
	end

	if state.webhook_beequips then
		local ok, cache = pcall(gameBridge.Cache)
		if ok and type(cache) == "table" and type(cache.Beequips) == "table" then
			local eqCount = if type(cache.Beequips.Equipped) == "table" then #cache.Beequips.Equipped else 0
			local caseCount = if type(cache.Beequips.Case) == "table" then #cache.Beequips.Case else 0
			addField("Beequips:", `Equipped: {eqCount} | Case: {caseCount}`, true)
		end
	end

	local overflowItems
	if state.webhook_items then
		local itemsText = buildItemsText()
		if itemsText then
			if #itemsText <= MAX_ITEMS_FIELD then
				addField("Items:", `\`\`\`{itemsText}\`\`\``, false)
			else
				overflowItems = itemsText
			end
		end
	end

	if state.webhook_console and #consoleHistory > 0 then
		local text = table.concat(consoleHistory, "\n")
		if #text > 950 then
			text = text:sub(#text - 949)
		end
		addField("Console:", "```\n" .. text .. "\n```", false)
	end

	return embedFields, overflowItems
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
	local title = if isTest then "Webhook Test" else "Honey Update"
	local embedFields, overflowItems = buildStatsFields()
	local ok, err = sendWebhook(state.webhook_url, title, nil, embedFields)
	if ok and overflowItems then
		for _, chunk in splitText(overflowItems, MAX_ITEMS_EMBED) do
			sendWebhook(state.webhook_url, "Items", `\`\`\`{chunk}\`\`\``, nil)
		end
	end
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

onChange("dashboard_copy", function()
	notifyUser("Dashboard", "External dashboard is disabled in isolated uwurhub mode.")
end)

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
		local embedFields = buildStatsFields()
		local ok, err = sendWebhook(
			state.webhook_graph_url,
			"uwurhub — Graph Webhook Test",
			"External graph renderer is disabled in isolated mode; summary metrics are working.",
			embedFields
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
		local prevQuests = snapshotCompletedQuests()
		local wasStickerActive = false
		local wasQuestActive = false
		initialItemsSnapshot = initialItemsSnapshot or snapshotItems()
		while (state.webhook_sticker_instant or state.webhook_quest_done or state.webhook_hourly or (tonumber(state.webhook_honey_target) or 0) > 0) and sessionState.Active do
			ensureConsoleHook()
			task.wait(2)
			local validUrl = isValidUrl(trim(state.webhook_url))

			local stickerActive = state.webhook_sticker_instant == true and validUrl
			if stickerActive then
				local currentCounts = getStickerInventory()
				if wasStickerActive then
					local tracked = state.webhook_tracked_stickers
					if type(tracked) == "table" then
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
				end
				prevCounts = currentCounts
			end
			wasStickerActive = stickerActive

			local questActive = state.webhook_quest_done == true and validUrl
			if questActive then
				local currentQuests = snapshotCompletedQuests()
				if wasQuestActive then
					for questName in currentQuests do
						if not prevQuests[questName] then
							sendWebhook(
								state.webhook_url,
								`Quest Completed: {questName}`,
								`**{questName}** görevi tamamlandı!`,
								nil,
								nil,
								0xFEE75C
							)
						end
					end
				end
				prevQuests = currentQuests
			end
			wasQuestActive = questActive

			if validUrl then
				local targetHoney = tonumber(state.webhook_honey_target) or 0
				if targetHoney > 0 and lastHoneyTargetNotified ~= targetHoney then
					local coreStats = localPlayer:FindFirstChild("CoreStats")
					local currentHoney = if coreStats and coreStats:FindFirstChild("Honey") then coreStats.Honey.Value else 0
					local gained = math.max(0, currentHoney - startHoney)
					if gained >= targetHoney then
						lastHoneyTargetNotified = targetHoney
						local pingId = trim(state.webhook_sticker_ping_id)
						if pingId == "" then
							pingId = trim(state.webhook_disconnect_id)
						end
						local embedFields = buildStatsFields()
						sendWebhook(
							state.webhook_url,
							"Session Honey Target Reached",
							`**{formatNum(gained)}** bal hedefine ulaşıldı! (Hedef: {formatNum(targetHoney)})`,
							embedFields,
							if pingId ~= "" then `<@{pingId}>` else nil,
							0xF1C40F
						)
					end
				end

				if state.webhook_hourly and os.clock() - lastHourlyAt >= 3600 then
					lastHourlyAt = os.clock()
					local coreStats = localPlayer:FindFirstChild("CoreStats")
					local currentHoney = if coreStats and coreStats:FindFirstChild("Honey") then coreStats.Honey.Value else 0
					local hourlyGain = math.max(0, currentHoney - hourlyStartHoney)
					hourlyStartHoney = currentHoney
					local embedFields = buildStatsFields()
					sendWebhook(
						state.webhook_url,
						"uwurhub — Hourly Summary",
						`Son 1 saatte kazanılan bal: **{formatNum(hourlyGain)}**`,
						embedFields,
						nil,
						0x3498DB
					)
				end
			end
		end
	end)
end

local function ensureWatcherRunning()
	local needed = state.webhook_sticker_instant
		or state.webhook_quest_done
		or state.webhook_hourly
		or (tonumber(state.webhook_honey_target) or 0) > 0
	if needed and not threadManager.Get("webhook_stickers_watch") then
		startStickerWatcher()
	elseif not needed then
		stopStickerWatcher()
	end
end

onChange("webhook_sticker_instant", ensureWatcherRunning)
onChange("webhook_quest_done", ensureWatcherRunning)
onChange("webhook_hourly", ensureWatcherRunning)
onChange("webhook_honey_target", ensureWatcherRunning)

task.delay(2, function()
	initialItemsSnapshot = initialItemsSnapshot or snapshotItems()
	ensureConsoleHook()
	ensureWatcherRunning()
end)

return {
	Send = sendWebhook,
	SendStatus = sendStatusReport,
	GetStickerInventory = getStickerInventory,
}
