-- @module RbcTask: Automates Robo Bear Challenge using verified RoboBearGui events, drives, rerolls, equipment, Gold Cogmowers, goo, and Homepage logic
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local configValues = config.Values
local sessionState = Modules.SessionState()
local context = sessionState.Context
local gameBridge = Modules.GameBridge()
local fields = Modules.Fields()
local movement = Modules.MovementController()
local toyRunner = Modules.ToyRunner()
local equipItem = Modules.GearEquipper().Equip
local shopLocations = Modules.ShopLocations()
local autoMaterials = Modules.AutoMaterials()
local runBoosters = Modules.BoostersTask()
local runStacker = Modules.StickerStackerTask()
local items = Modules.TrackedItemsStore().Items
local replicatedStorage = Modules.Services().ReplicatedStorage

local eventsOk, eventsModule = pcall(function()
	return require(replicatedStorage.Events)
end)
local constOk, rbcConstants = pcall(function()
	return require(replicatedStorage.RoboBearChallengeConstants)
end)
local upgradesOk, rbcUpgradesModule = pcall(function()
	return require(replicatedStorage.RBCUpgrades)
end)
local questsOk, questsModule = pcall(function()
	return require(replicatedStorage.Quests)
end)

local DRIVE_ITEM_NAMES = {
	Blue = "BlueDrive",
	Red = "RedDrive",
	White = "WhiteDrive",
	Glitched = "GlitchedDrive",
}

local HOMEPAGE_FIELDS = {
	Blue = "Blue Flower Field",
	Red = "Mushroom Field",
	White = "Sunflower Field",
}

local currentRound = 0
local inChallenge = false
local roundActive = false
local lastMatUse = {}
local lastDriveUseRound = {}
local lastDriveBuyAt = {}
local lastPassBuyAt = 0
local lastChallengeStartAt = 0
local lastQuitAt = 0
local lastGumdropAt = 0
local lastEquipCheckAt = 0
local beeRerollsUsed = 0
local upgradeRerollsUsed = 0
local maxQuestRerolls = 0
local pendingBees
local pendingUpgrades
local pendingQuests

local function logRbc(...)
	local console = sessionState.Console
	if console then
		console.Log("[RBC]", ...)
	end
end

local function syncRbcSession()
	sessionState.RbcActive = inChallenge and roundActive
	sessionState.RbcRound = currentRound
	if not (inChallenge and roundActive) then
		sessionState.RbcMaskOverride = nil
		if items.TaskPrioTokens then
			items.TaskPrioTokens["Target Practice"] = nil
		end
	end
end

local function getActiveChallenge(cache)
	if type(cache) ~= "table" then
		local okCache, fetched = pcall(gameBridge.Cache)
		cache = if okCache and type(fetched) == "table" then fetched else nil
	end
	if type(cache) == "table" and type(cache.RoboChallenges) == "table" then
		return cache.RoboChallenges.ActiveChallenge, cache
	end
	return nil, cache
end

local function getOwnedEggs(cache, itemName)
	if type(cache) == "table" and type(cache.Eggs) == "table" then
		return tonumber(cache.Eggs[itemName]) or 0
	end
	return 0
end

local function getActiveUpgradeLevel(activeChallenge, upgradeName)
	if not activeChallenge or type(activeChallenge.ActiveUpgrades) ~= "table" then
		return 0
	end
	for _, entry in activeChallenge.ActiveUpgrades do
		if type(entry) == "table" and entry[1] == upgradeName then
			return tonumber(entry[2]) or 0
		end
	end
	return 0
end

local function getTaskText(cache, taskEntry)
	if questsOk and type(questsModule) == "table" and type(questsModule.GetTaskDescription) == "function" then
		local ok, desc = pcall(questsModule.GetTaskDescription, cache, taskEntry)
		if ok and type(desc) == "string" then
			return desc
		end
	end
	if type(taskEntry) == "table" then
		return tostring(taskEntry.Name or taskEntry.Desc or taskEntry.Type or "")
	end
	return tostring(taskEntry)
end

local function classifyQuest(cache, questEntry)
	local info = {
		HasBlue = false,
		HasRed = false,
		HasWhite = false,
		HasConvert = false,
		HasGoo = false,
		Reward = 0,
		Text = "",
	}
	if type(questEntry) ~= "table" then
		return info
	end
	info.Reward = tonumber(questEntry.Reward) or 0
	local parts = {}
	local taskList = questEntry.Tasks
	if type(taskList) == "table" then
		for _, taskEntry in taskList do
			local desc = getTaskText(cache, taskEntry)
			table.insert(parts, desc)
			local lower = string.lower(desc)
			if string.find(lower, "blue", 1, true) then
				info.HasBlue = true
			end
			if string.find(lower, "red", 1, true) then
				info.HasRed = true
			end
			if string.find(lower, "white", 1, true) then
				info.HasWhite = true
			end
			if string.find(lower, "convert", 1, true) then
				info.HasConvert = true
			end
			if string.find(lower, "goo", 1, true) then
				info.HasGoo = true
			end
		end
	end
	info.Text = table.concat(parts, " | ")
	return info
end

local function matchesPresetColor(questInfo, preset)
	if preset == "Blue" then
		return questInfo.HasBlue
	elseif preset == "White" then
		return questInfo.HasWhite
	end
	return questInfo.HasRed
end

local function getQuestTargetColor(cache, activeChallenge)
	local preset = configState.rbc_preset or "Red"
	if activeChallenge and activeChallenge.ActiveQuest then
		local info = classifyQuest(cache, activeChallenge.ActiveQuest)
		if info.HasBlue and not info.HasRed and not info.HasWhite then
			return "Blue"
		elseif info.HasRed and not info.HasBlue and not info.HasWhite then
			return "Red"
		elseif info.HasWhite and not info.HasBlue and not info.HasRed then
			return "White"
		end
	end
	return preset
end

local function buyConfiguredDrives()
	local buyDrives = configState.rbc_buy_drives
	if type(buyDrives) ~= "table" or next(buyDrives) == nil then
		return
	end
	local now = os.clock()
	local toBuy = {}
	for driveColor, enabled in buyDrives do
		local itemName = DRIVE_ITEM_NAMES[driveColor]
		if enabled and itemName and (now - (lastDriveBuyAt[driveColor] or 0)) >= 60 then
			table.insert(toBuy, { Color = driveColor, Item = itemName })
		end
	end
	if #toBuy == 0 then
		return
	end
	local shopPos = shopLocations.DigitalBeeShop
	if shopPos and movement.Move(shopPos, "Digital Bee Shop", nil, true) then
		for _, entry in toBuy do
			lastDriveBuyAt[entry.Color] = now
			logRbc("Purchasing drive:", entry.Item)
			pcall(gameBridge.Event.ItemPackageEvent, "Purchase", {
				Category = "Eggs",
				Type = entry.Item,
				Amount = 1,
			})
			task.wait(0.25)
		end
	else
		for _, entry in toBuy do
			lastDriveBuyAt[entry.Color] = now
		end
	end
end

local function ensureRoboPass()
	local _, cache = getActiveChallenge()
	local passes = getOwnedEggs(cache, "RoboPass")
	if passes > 0 then
		return true
	end

	-- Always try Free Robo Pass Dispenser first when off cooldown
	local freeToy = workspace.Toys:FindFirstChild("Free Robo Pass Dispenser")
	local freePlatform = freeToy and freeToy:FindFirstChild("Platform")
	if freeToy and freePlatform and freePlatform:IsA("BasePart") then
		local okCd, cd = pcall(toyRunner.GetCooldown, "Free Robo Pass Dispenser", freeToy, cache)
		if okCd and type(cd) == "number" and cd <= 0 then
			logRbc("Claiming Free Robo Pass Dispenser")
			toyRunner.DoToy("Free Robo Pass Dispenser", {
				Instance = freeToy,
				Position = freePlatform.Position,
			})
			task.wait(0.4)
			local _, refreshed = getActiveChallenge()
			if getOwnedEggs(refreshed, "RoboPass") > 0 then
				return true
			end
		end
	end

	if not configState.rbc_buy_pass then
		return false
	end

	local cooldownSec = (tonumber(configState.rbc_pass_cooldown) or 0) * 60
	if (os.clock() - lastPassBuyAt) < cooldownSec then
		return false
	end

	local paidToy = workspace.Toys:FindFirstChild("Robo Pass Dispenser")
	local paidPlatform = paidToy and paidToy:FindFirstChild("Platform")
	if paidToy and paidPlatform and paidPlatform:IsA("BasePart") then
		lastPassBuyAt = os.clock()
		logRbc("Buying Robo Pass")
		if movement.Move(paidPlatform.Position, "Robo Pass Dispenser", nil, true) then
			pcall(gameBridge.Button, "Toys", false, Modules.Services().LocalPlayer, paidToy)
			task.wait(0.4)
		end
		local _, refreshed = getActiveChallenge()
		return getOwnedEggs(refreshed, "RoboPass") > 0
	end
	return false
end

local function tryStartChallenge()
	if os.clock() - lastChallengeStartAt < 20 then
		return
	end
	local npcs = workspace:FindFirstChild("NPCs")
	local roboBear = npcs and npcs:FindFirstChild("Robo Bear")
	local platform = roboBear and (roboBear:FindFirstChild("Platform") or roboBear:FindFirstChildWhichIsA("BasePart"))
	if roboBear and platform and platform:IsA("BasePart") then
		lastChallengeStartAt = os.clock()
		logRbc("Talking to Robo Bear to start challenge")
		if movement.Move(platform.Position, "Robo Bear", nil, true) then
			pcall(gameBridge.Button, "NPCs", false, Modules.Services().LocalPlayer, roboBear)
			task.wait(0.5)
		end
	end
end

local function useConfiguredDrives(roundNum, cache)
	local drives = configState.rbc_use_drives
	if type(drives) ~= "table" or next(drives) == nil then
		return
	end
	local minRound = tonumber(configState.rbc_use_drives_min) or 10
	if roundNum < minRound then
		return
	end
	for driveColor, enabled in drives do
		local driveItem = DRIVE_ITEM_NAMES[driveColor]
		if enabled and driveItem and lastDriveUseRound[driveColor] ~= roundNum then
			if getOwnedEggs(cache, driveItem) > 0 then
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

local function applyRbcEquipment(roundNum, targetColor, cache)
	local now = os.clock()
	if now - lastEquipCheckAt < 5 then
		return
	end
	lastEquipCheckAt = now

	if configState.rbc_mask and roundNum >= (tonumber(configState.rbc_mask_min_round) or 5) then
		local maskName = if targetColor == "Blue"
			then configState.rbc_blue_mask
			elseif targetColor == "White" then configState.rbc_white_mask
			else configState.rbc_red_mask
		if type(maskName) == "string" and maskName ~= "" then
			sessionState.RbcMaskOverride = maskName
			local char = sessionState.Character
			if char and not char:FindFirstChild(maskName) then
				logRbc("Equipping mask:", maskName, "for round", roundNum)
				equipItem(maskName, true)
			end
		end
	else
		sessionState.RbcMaskOverride = nil
	end

	if configState.rbc_tool and roundNum >= (tonumber(configState.rbc_tool_min_round) or 4) then
		local toolName = if targetColor == "Blue"
			then configState.rbc_blue_tool
			elseif targetColor == "White" then configState.rbc_white_tool
			else configState.rbc_red_tool
		local equippedTool = if type(cache) == "table" then cache.EquippedCollector else nil
		if type(toolName) == "string" and toolName ~= "" and equippedTool ~= toolName then
			logRbc("Equipping tool:", toolName, "for round", roundNum)
			equipItem(toolName, true)
		end
	end
end

local function updateRbcPrecision(roundNum)
	if not items.TaskPrioTokens then
		return
	end
	local minRound = tonumber(configState.rbc_precise_min) or 5
	if not configState.rbc_precise or roundNum < minRound then
		items.TaskPrioTokens["Target Practice"] = nil
		return
	end
	local startTick, stacks = gameBridge.GetBuffInfo("Precision")
	local needsRefresh = not startTick
		or not stacks
		or stacks < 10
		or (workspace:GetServerTimeNow() - startTick) > 35
	items.TaskPrioTokens["Target Practice"] = if needsRefresh then true else nil
end

local function maybeUseGooGumdrops(questInfo, cache)
	if not questInfo.HasGoo then
		return
	end
	if (configState.rbc_goo_method or "Gumdrops") ~= "Gumdrops" then
		return
	end
	if os.clock() - lastGumdropAt < 3.5 then
		return
	end
	if getOwnedEggs(cache, "Gumdrops") > 0 then
		lastGumdropAt = os.clock()
		pcall(gameBridge.Event.PlayerActivesCommand, { Name = "Gumdrops" })
	end
end

local function huntGoldCogmower(roundNum)
	if not configState.rbc_gold_cog then
		return false
	end
	local maxRound = tonumber(configState.rbc_gold_cog_max) or 6
	if roundNum > maxRound then
		return false
	end
	local goldBucket = items.GoldCog
	if type(goldBucket) ~= "table" or next(goldBucket) == nil then
		return false
	end
	for _, entry in goldBucket do
		local mobModel = if typeof(entry) == "Instance"
			then entry
			elseif type(entry) == "table" then entry.Model
			else nil
		local targetPos
		if typeof(mobModel) == "Instance" and mobModel.Parent then
			local hum = mobModel:FindFirstChildOfClass("Humanoid")
			local rootPart = mobModel.PrimaryPart or mobModel:FindFirstChild("HumanoidRootPart") or mobModel:FindFirstChildWhichIsA("BasePart")
			if rootPart and (not hum or hum.Health > 0) then
				targetPos = rootPart.Position
			end
		elseif type(entry) == "table" then
			if typeof(entry.Position) == "Vector3" then
				targetPos = entry.Position
			elseif type(entry.Entity) == "table" and typeof(entry.Entity.Position) == "Vector3" then
				targetPos = entry.Entity.Position
			end
		end
		if targetPos then
			local console = sessionState.Console
			if console then
				console.Status(true, "[RBC] Hunting Golden Cogmower")
			end
			movement.FarmParticle(targetPos, 10)
			return true
		end
	end
	return false
end

local function slugifyName(name)
	local s = string.gsub(name, "[^%w]+", "_")
	s = string.gsub(s, "^_+", "")
	s = string.gsub(s, "_+$", "")
	return string.lower(s)
end

local function getUpgradeMaxStacks(upgradeName)
	if not upgradesOk or type(rbcUpgradesModule) ~= "table" or type(rbcUpgradesModule.GetUpgrades) ~= "function" then
		return nil
	end
	local ok, allUpgrades = pcall(rbcUpgradesModule.GetUpgrades)
	if not ok or type(allUpgrades) ~= "table" then
		return nil
	end
	local def = allUpgrades[upgradeName]
	if type(def) == "table" and tonumber(def.MaxStacks) then
		return tonumber(def.MaxStacks)
	end
	return nil
end

local function pickBestBeeIndex(options)
	if type(options) ~= "table" or #options == 0 then
		return 1, false
	end
	local preferGifted = configValues.rbc_bee_prefer_gifted ~= false
	local hasDigital = false
	local bestIdx
	local bestPrio = math.huge
	local bestGifted = false
	local fallbackIdx = 1
	local fallbackGifted = false

	for idx, entry in options do
		local beeName = if type(entry) == "table" then (entry.Type or entry.Name) else tostring(entry)
		local isGifted = type(entry) == "table" and entry.Gifted == true
		if isGifted and not fallbackGifted then
			fallbackGifted = true
			fallbackIdx = idx
		end

		if type(beeName) == "string" then
			if string.find(beeName, "Digital", 1, true) then
				hasDigital = true
			end
			local norm = string.lower((beeName:gsub("%s+", "_")))
			local key = if string.find(norm, "_bee$", 1) then ("rbc_bee_" .. norm) else ("rbc_bee_" .. norm .. "_bee")
			if configValues[key] ~= false then
				local prio = tonumber(configValues[key .. "_prio"]) or 99
				if not bestIdx
					or prio < bestPrio
					or (prio == bestPrio and preferGifted and isGifted and not bestGifted)
				then
					bestPrio = prio
					bestGifted = isGifted
					bestIdx = idx
				end
			end
		end
	end

	return (bestIdx or fallbackIdx), hasDigital
end

local function pickBestUpgradeIndex(options, cogs, activeChallenge)
	if type(options) ~= "table" then
		return nil
	end
	local useCustom = configState.rbc_upgrades == true
	local maxCost = tonumber(configValues.rbc_upg_max_cost) or 500
	local bestIdx
	local bestPrio = math.huge
	local bestCost = math.huge

	for idx, entry in options do
		if entry == "None" or type(entry) ~= "table" then
			continue
		end
		-- Real BSS shape: { upgradeName, cost }
		local upgName = entry[1]
		local cost = tonumber(entry[2]) or tonumber(entry.Cost) or 0
		if type(upgName) ~= "string" or cost > cogs or cost > maxCost then
			continue
		end

		local currentLevel = getActiveUpgradeLevel(activeChallenge, upgName)
		local hardMax = getUpgradeMaxStacks(upgName)
		if hardMax and currentLevel >= hardMax then
			continue
		end

		if useCustom then
			local id = "rbc_upg_" .. slugifyName(upgName)
			if configValues[id] == false then
				continue
			end
			local targetMax = tonumber(configValues[id .. "_max_lvl"]) or hardMax
			if targetMax and currentLevel >= targetMax then
				continue
			end
			local prio = tonumber(configValues[id .. "_prio"]) or 10
			if prio < bestPrio or (prio == bestPrio and cost < bestCost) then
				bestPrio = prio
				bestCost = cost
				bestIdx = idx
			end
		elseif 10 < bestPrio or (10 == bestPrio and cost < bestCost) then
			bestPrio = 10
			bestCost = cost
			bestIdx = idx
		end
	end
	return bestIdx
end

local function pickBestQuestIndex(options, cache)
	if type(options) ~= "table" or #options == 0 then
		return 1, false
	end
	local preset = configState.rbc_preset or "Red"
	local allowConvert = configState.rbc_cog_convert == true
	local preferHighestCog = configState.rbc_highest_cog == true and currentRound <= (tonumber(configState.rbc_cog_max_round) or 9)

	local anyColorMatch = false
	local bestIdx = 1
	local bestScore = -math.huge

	for idx, entry in options do
		local info = classifyQuest(cache, entry)
		local colorMatch = matchesPresetColor(info, preset)
		if colorMatch then
			anyColorMatch = true
		end

		local score = info.Reward
		if info.HasConvert and not allowConvert then
			score -= 1000
		end
		if preferHighestCog then
			if colorMatch then
				score += 1
			end
		elseif colorMatch then
			score += 500
		end

		if score > bestScore then
			bestScore = score
			bestIdx = idx
		end
	end

	return bestIdx, anyColorMatch
end

if eventsOk and type(eventsModule) == "table" and type(eventsModule.ClientListen) == "function" then
	pcall(eventsModule.ClientListen, "RoboBearBeeSelect", function(options)
		inChallenge = true
		roundActive = false
		pendingBees = options
		syncRbcSession()
	end)

	pcall(eventsModule.ClientListen, "RoboBearUpgradeSelect", function(options)
		inChallenge = true
		roundActive = false
		pendingUpgrades = options
		syncRbcSession()
	end)

	pcall(eventsModule.ClientListen, "RoboBearQuestSelect", function(options, rerollMax)
		inChallenge = true
		roundActive = false
		pendingQuests = options
		maxQuestRerolls = tonumber(rerollMax) or 0
		syncRbcSession()
	end)

	pcall(eventsModule.ClientListen, "RoboBearRoundStart", function(roundData)
		inChallenge = true
		roundActive = true
		beeRerollsUsed = 0
		upgradeRerollsUsed = 0
		if type(roundData) == "table" and type(roundData.ActiveChallenge) == "table" and tonumber(roundData.ActiveChallenge.Round) then
			currentRound = tonumber(roundData.ActiveChallenge.Round)
		elseif type(roundData) == "table" and tonumber(roundData.Round) then
			currentRound = tonumber(roundData.Round)
		else
			currentRound += 1
		end
		syncRbcSession()
		logRbc("Round started:", currentRound)
	end)

	pcall(eventsModule.ClientListen, "RoboBearRoundEnd", function()
		roundActive = false
		syncRbcSession()
	end)

	pcall(eventsModule.ClientListen, "RoboBearChallengeEnd", function()
		inChallenge = false
		roundActive = false
		currentRound = 0
		beeRerollsUsed = 0
		upgradeRerollsUsed = 0
		maxQuestRerolls = 0
		table.clear(lastDriveUseRound)
		syncRbcSession()
		if configState.rbc_enabled then
			task.delay(1, function()
				pcall(gameBridge.Event.RoboBearClaimRewards)
			end)
		end
	end)
end

tasks.Add("rbc_start", function()
	if not configState.rbc_enabled then
		return true
	end

	if not inChallenge then
		local existing = getActiveChallenge()
		if type(existing) == "table" then
			inChallenge = true
			currentRound = tonumber(existing.Round) or currentRound
			roundActive = existing.ActiveQuest ~= nil
			syncRbcSession()
		else
			if ensureRoboPass() then
				tryStartChallenge()
			end
			return true
		end
	end

	local activeChallenge, cache = getActiveChallenge()
	local cogs = getOwnedEggs(cache, "Cog")

	if pendingBees then
		local idx, hasDigital = pickBestBeeIndex(pendingBees)
		local maxBeeRerolls = tonumber(configState.rbc_reroll_bees_max) or 2
		if configState.rbc_reroll_bees and not hasDigital and beeRerollsUsed < maxBeeRerolls then
			local roundRerolls = if activeChallenge then (tonumber(activeChallenge.RoundBeeRerolls) or beeRerollsUsed) else beeRerollsUsed
			local rerollCost = if constOk and rbcConstants.GetBeeRerollCost
				then rbcConstants.GetBeeRerollCost(roundRerolls, math.max(1, currentRound))
				else 6
			if cogs >= rerollCost then
				pendingBees = nil
				beeRerollsUsed += 1
				logRbc("Rerolling bees for Digital Bee (cost:", rerollCost, "cogs)")
				pcall(gameBridge.Event.RoboBearReroll)
				task.wait(0.4)
				return true
			end
		end
		pendingBees = nil
		logRbc("Selecting bee slot:", idx)
		pcall(gameBridge.Event.RoboBearBeeSelect, idx)
		task.wait(0.35)
	end

	if pendingUpgrades then
		local minUpgRound = tonumber(configValues.rbc_upg_min_round) or 1
		local buyAllowed = (configState.rbc_cog_upgrades or configState.rbc_upgrades) and currentRound >= minUpgRound
		local pickedIdx = if buyAllowed then pickBestUpgradeIndex(pendingUpgrades, cogs, activeChallenge) else nil
		pendingUpgrades = nil

		if pickedIdx then
			logRbc("Selecting upgrade slot:", pickedIdx)
			pcall(gameBridge.Event.RoboBearUpgradeSelect, pickedIdx)
			task.wait(0.35)
			if pendingUpgrades ~= nil then
				return true
			end
		end

		local maxUpgRerolls = tonumber(configState.rbc_reroll_upgrades_max) or 2
		if buyAllowed and configState.rbc_reroll_upgrades and upgradeRerollsUsed < maxUpgRerolls then
			local updatedChallenge, updatedCache = getActiveChallenge()
			local remainingCogs = getOwnedEggs(updatedCache, "Cog")
			local roundRerolls = if updatedChallenge then (tonumber(updatedChallenge.RoundUpgradeRerolls) or upgradeRerollsUsed) else upgradeRerollsUsed
			local rerollCost = if constOk and rbcConstants.GetUpgradeRerollCost
				then rbcConstants.GetUpgradeRerollCost(roundRerolls, math.max(1, currentRound))
				else 6
			if remainingCogs >= rerollCost then
				upgradeRerollsUsed += 1
				logRbc("Rerolling upgrades (cost:", rerollCost, "cogs)")
				pcall(gameBridge.Event.RoboBearReroll)
				task.wait(0.4)
				return true
			end
		end

		pcall(gameBridge.Event.RoboBearRoundStart)
		task.wait(0.35)
	end

	if pendingQuests then
		local idx, colorMatched = pickBestQuestIndex(pendingQuests, cache)
		local questRerollsUsed = if activeChallenge then (tonumber(activeChallenge.QuestRerolls) or 0) else 0
		local minQuestRerollRound = tonumber(configState.rbc_reroll_quests_min) or 10
		if configState.rbc_reroll_quests and not colorMatched and currentRound >= minQuestRerollRound and questRerollsUsed < maxQuestRerolls then
			pendingQuests = nil
			logRbc("Rerolling quests (no hive color match)")
			pcall(gameBridge.Event.RoboBearReroll)
			task.wait(0.4)
			return true
		end
		pendingQuests = nil
		logRbc("Selecting quest slot:", idx)
		pcall(gameBridge.Event.RoboBearQuestSelect, idx)
		task.wait(0.35)
		pcall(gameBridge.Event.RoboBearRoundStart)
	end

	if inChallenge and not roundActive then
		buyConfiguredDrives()
	end

	return true
end)

tasks.Add("rbc", function()
	if not configState.rbc_enabled or not inChallenge or not roundActive then
		syncRbcSession()
		return true
	end

	local roundCap = tonumber(configState.rbc_disable_at_round_min) or 15
	if configState.rbc_quit_at_round and currentRound >= roundCap then
		if os.clock() - lastQuitAt >= 3 then
			lastQuitAt = os.clock()
			roundActive = false
			syncRbcSession()
			pcall(gameBridge.Event.RoboBearRoundEnd, true)
		end
		if configState.rbc_disable_at_round then
			config.Set("rbc_enabled", false)
		end
		return true
	end

	if configState.rbc_disable_at_round and currentRound >= roundCap then
		config.Set("rbc_enabled", false)
		return true
	end

	local activeChallenge, cache = getActiveChallenge()
	syncRbcSession()

	useConfiguredDrives(currentRound, cache)
	useConfiguredRbcMaterials(currentRound)
	updateRbcPrecision(currentRound)
	if type(runBoosters) == "function" then
		runBoosters()
	end
	if type(runStacker) == "function" then
		runStacker()
	end

	local questInfo = if activeChallenge and activeChallenge.ActiveQuest
		then classifyQuest(cache, activeChallenge.ActiveQuest)
		else classifyQuest(cache, nil)
	maybeUseGooGumdrops(questInfo, cache)

	local targetColor = getQuestTargetColor(cache, activeChallenge)
	applyRbcEquipment(currentRound, targetColor, cache)

	if huntGoldCogmower(currentRound) then
		return false
	end

	local targetField
	local homepageLvl = getActiveUpgradeLevel(activeChallenge, "Homepage")
	if configState.rbc_homepage and homepageLvl >= (tonumber(configState.rbc_homepage_min) or 1) then
		targetField = HOMEPAGE_FIELDS[targetColor]
	end
	if not targetField then
		targetField = if targetColor == "Blue"
			then configState.rbc_best_blue_field
			elseif targetColor == "White" then configState.rbc_best_white_field
			else configState.rbc_best_red_field
	end

	if type(targetField) == "string" and targetField ~= "" and targetField ~= "None" and sessionState.FieldName ~= targetField then
		fields.Set(targetField, true)
	end

	if context.Cancelled then
		return false
	end
	return "farm"
end)

local function syncRbc()
	local enabled = configState.rbc_enabled == true
	if not enabled then
		sessionState.RbcMaskOverride = nil
		if items.TaskPrioTokens then
			items.TaskPrioTokens["Target Practice"] = nil
		end
	end
	tasks.Cancel("rbc_start", enabled, sessionState.Task1, "Cancelled", true)
	tasks.Cancel("rbc", enabled, sessionState.Task1, "Cancelled", true)
end
syncRbc()
config.OnChange("rbc_enabled", syncRbc)

return nil
