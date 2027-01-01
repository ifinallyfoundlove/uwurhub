-- @module RbcTask: Listens to real RoboBearGui events and drives RBC selection, Drive Use, and RBC materials
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local configValues = config.Values
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local fields = Modules.Fields()
local autoMaterials = Modules.AutoMaterials()
local replicatedStorage = Modules.Services().ReplicatedStorage

local eventsOk, eventsModule = pcall(function()
	return require(replicatedStorage.Events)
end)

local currentRound = 0
local inChallenge = false
local lastMatUse = {}
local lastDriveUseRound = {}
local pendingBees
local pendingUpgrades
local pendingQuests
local roundActive = false

local function logRbc(...)
	local console = sessionState.Console
	if console then
		console.Log("[RBC]", ...)
	end
end

local function useConfiguredDrives(roundNum)
	local drives = configState.rbc_use_drives
	if type(drives) ~= "table" or next(drives) == nil then
		return
	end
	local minRound = tonumber(configState.rbc_use_drives_min) or 10
	if roundNum < minRound then
		return
	end
	for driveColor, enabled in drives do
		if enabled and lastDriveUseRound[driveColor] ~= roundNum then
			local driveItem = `{driveColor} Drive`
			local okCache, cache = pcall(gameBridge.Cache)
			local owned = if okCache and type(cache) == "table" and type(cache.Eggs) == "table"
				then (tonumber(cache.Eggs[driveItem]) or 0)
				else 0
			if owned > 0 then
				lastDriveUseRound[driveColor] = roundNum
				logRbc("Using drive:", driveItem, "on round", roundNum)
				pcall(gameBridge.Event.PlayerActivesCommand, { Name = driveItem })
				task.wait(0.25)
			end
		end
	end
end

local function useConfiguredRbcMaterials(roundNum)
	if not configState.rbc_materials then
		return
	end
	local now = os.clock()
	for _, material in autoMaterials.List do
		local name = material.Name
		local prefix = "rbc_mat_" .. autoMaterials.ConfigPrefix(name)
		if configValues[prefix] then
			local minRound = tonumber(configValues[prefix .. "_min_round"]) or 15
			local interval = tonumber(configValues[prefix .. "_interval"]) or material.DefaultInterval
			local intervalSec = if material.Seconds then interval else interval * 60
			if roundNum >= minRound and (now - (lastMatUse[name] or 0)) >= intervalSec then
				lastMatUse[name] = now
				logRbc("Using RBC material:", name, "on round", roundNum)
				pcall(gameBridge.Event.PlayerActivesCommand, { Name = name })
				task.wait(0.2)
			end
		end
	end
end

local function pickBestBeeIndex(options)
	if type(options) ~= "table" then
		return 1
	end
	local bestIdx = 1
	local bestPrio = math.huge
	for idx, entry in options do
		local beeName = if type(entry) == "table" then (entry.Type or entry.Name) else tostring(entry)
		if type(beeName) == "string" then
			local key = "rbc_bee_" .. string.lower((beeName:gsub("%s+", "_")))
			if configValues[key] ~= false then
				local prio = tonumber(configValues[key .. "_prio"]) or 99
				if prio < bestPrio then
					bestPrio = prio
					bestIdx = idx
				end
			end
		end
	end
	return bestIdx
end

local function pickBestUpgradeIndex(options)
	if type(options) ~= "table" then
		return 1
	end
	local bestIdx = 1
	local bestCost = math.huge
	local maxCost = tonumber(configValues.rbc_upg_max_cost) or 500
	for idx, entry in options do
		local cost = if type(entry) == "table" then (tonumber(entry.Cost) or 0) else 0
		if cost <= maxCost and cost < bestCost then
			bestCost = cost
			bestIdx = idx
		end
	end
	return bestIdx
end

local function pickBestQuestIndex(options)
	if type(options) ~= "table" then
		return 1
	end
	local preset = configState.rbc_preset or "Red"
	for idx, entry in options do
		local desc = if type(entry) == "table" then tostring(entry.Name or entry.Desc or "") else tostring(entry)
		if string.find(string.lower(desc), string.lower(preset), 1, true) then
			return idx
		end
	end
	return 1
end

if eventsOk and type(eventsModule) == "table" and type(eventsModule.ClientListen) == "function" then
	pcall(eventsModule.ClientListen, "RoboBearBeeSelect", function(options)
		inChallenge = true
		pendingBees = options
	end)

	pcall(eventsModule.ClientListen, "RoboBearUpgradeSelect", function(options)
		inChallenge = true
		pendingUpgrades = options
	end)

	pcall(eventsModule.ClientListen, "RoboBearQuestSelect", function(options)
		inChallenge = true
		pendingQuests = options
	end)

	pcall(eventsModule.ClientListen, "RoboBearRoundStart", function(roundData)
		inChallenge = true
		roundActive = true
		if type(roundData) == "table" and tonumber(roundData.Round) then
			currentRound = tonumber(roundData.Round)
		else
			currentRound += 1
		end
		logRbc("Round started:", currentRound)
	end)

	pcall(eventsModule.ClientListen, "RoboBearRoundEnd", function()
		roundActive = false
	end)

	pcall(eventsModule.ClientListen, "RoboBearChallengeEnd", function()
		inChallenge = false
		roundActive = false
		currentRound = 0
		table.clear(lastDriveUseRound)
		if configState.rbc_enabled then
			task.delay(1, function()
				pcall(gameBridge.Event.RoboBearClaimRewards)
			end)
		end
	end)
end

tasks.Add("rbc_start", function()
	if not configState.rbc_enabled or not inChallenge then
		return true
	end

	if pendingBees then
		local idx = pickBestBeeIndex(pendingBees)
		pendingBees = nil
		logRbc("Selecting bee slot:", idx)
		pcall(gameBridge.Event.RoboBearBeeSelect, idx)
		task.wait(0.35)
	end

	if pendingUpgrades then
		local minUpgRound = tonumber(configValues.rbc_upg_min_round) or 1
		if (configState.rbc_cog_upgrades or configState.rbc_upgrades) and currentRound >= minUpgRound then
			local idx = pickBestUpgradeIndex(pendingUpgrades)
			pendingUpgrades = nil
			logRbc("Selecting upgrade slot:", idx)
			pcall(gameBridge.Event.RoboBearUpgradeSelect, idx)
			task.wait(0.35)
		else
			pendingUpgrades = nil
		end
	end

	if pendingQuests then
		local idx = pickBestQuestIndex(pendingQuests)
		pendingQuests = nil
		logRbc("Selecting quest slot:", idx)
		pcall(gameBridge.Event.RoboBearQuestSelect, idx)
		task.wait(0.35)
		pcall(gameBridge.Event.RoboBearRoundStart)
	end

	return true
end)

tasks.Add("rbc", function()
	if not configState.rbc_enabled or not inChallenge or not roundActive then
		return true
	end

	if configState.rbc_disable_at_round and currentRound >= (tonumber(configState.rbc_disable_at_round_min) or 15) then
		config.Set("rbc_enabled", false)
		return true
	end

	if configState.rbc_quit_at_round and currentRound >= (tonumber(configState.rbc_disable_at_round_min) or 15) then
		pcall(gameBridge.Event.RoboBearRoundEnd, true)
		return true
	end

	useConfiguredDrives(currentRound)
	useConfiguredRbcMaterials(currentRound)

	-- Move to preset best field during active RBC round
	local preset = configState.rbc_preset or "Red"
	local targetField = if preset == "Blue"
		then configState.rbc_best_blue_field
		elseif preset == "White" then configState.rbc_best_white_field
		else configState.rbc_best_red_field

	if type(targetField) == "string" and targetField ~= "" and targetField ~= "None" and sessionState.FieldName ~= targetField then
		fields.Set(targetField, true)
	end

	return "farm"
end)

local function syncRbc()
	local enabled = configState.rbc_enabled == true
	tasks.Cancel("rbc_start", enabled, sessionState.Task1, "Cancelled", true)
	tasks.Cancel("rbc", enabled, sessionState.Task1, "Cancelled", true)
end
syncRbc()
config.OnChange("rbc_enabled", syncRbc)

return nil
