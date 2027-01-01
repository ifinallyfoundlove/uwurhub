-- @module ToyRunner: Evaluates toy cooldowns and automates interacting with dispensers, machines, and shrines
local activeSprouts = Modules.TrackedItemsStore().Items.Sprout

local runtime = Modules.SessionState()
local context = runtime.Context
local state = Modules.ConfigManager().State

local gameApi = Modules.GameBridge()
local windShrine = Modules.WindShrine()

local worldItems = Modules.TrackedItemsStore().Items
local farmStep = Modules.FarmRunner().Farm

local movement = Modules.MovementController()
local fieldState = Modules.Fields()

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local lighting = services.Lighting
local heartbeat = services.RunService.Heartbeat
local waitWhile = services.WaitWhile

local toyCooldowns = {}
local toyPlaytimeCooldowns = {}

local TOY_BEE_REQUIREMENTS = {
	Samovar = 10,
	["Snow Machine"] = 10,
	["Treat Dispenser"] = 10,
	["Memory Match"] = 10,
	["Instant Converter B"] = 10,

	["Sprout Summoner"] = 15,
	["Mythic Meteor Shower"] = 15,
	["Mega Memory Match"] = 15,
	["Beesmas Feast"] = 15,
	["Strawberry Dispenser"] = 15,
	["Honeyday Candles"] = 15,

	["Glue Dispenser"] = 20,
	["Free Ant Pass Dispenser"] = 20,

	["Sticker Printer"] = 25,
	["Instant Converter C"] = 25,
	["Onett's Lid Art"] = 30,
	["Night Memory Match"] = 30,
	["Free Robo Pass Dispenser"] = 30,

	["Wind Shrine"] = 35,
	["Extreme Memory Match"] = 35,
	["Coconut Dispenser"] = 35,
}

local CUTSCENE_LOOT_TOYS = {
	["Honey Wreath"] = true,
	["Beesmas Feast"] = true,
	["Honeyday Candles"] = true,
	Samovar = true,
	Stockings = true,
	["Onett's Lid Art"] = true,
}

local function canUseToy(toyName, cache)
	local requiredBees = TOY_BEE_REQUIREMENTS[toyName]
	if requiredBees and runtime.Bees < requiredBees then
		return false
	elseif toyName == "Coconut Dispenser" and gameApi.IsMobReady("CoconutCrab") then
		return false
	elseif
		toyName == "Night Memory Match"
		and (
			lighting.ClockTime < 19 and lighting.ClockTime > 5
			or runtime.Humanoid.WalkSpeed < 29
			or runtime.Humanoid.WalkSpeed > 50
		)
	then
		return false
	elseif
		(toyName == "Mythic Meteor Shower" or toyName == "Free Royal Jelly Dispenser" or toyName == "Gummy Beacon")
		and not state.cannon
	then
		return false
	end

	local requiredGate
	if toyName == "Strawberry Dispenser" or toyName == "Honeyday Candles" then
		requiredGate = "Red HQ"
	elseif toyName == "Blueberry Dispenser" then
		requiredGate = "Blue HQ"
	end
	if requiredGate and not gameApi.IsGateOpen(requiredGate, cache) then
		return false
	end

	return true
end

local function findPrinterEgg(cache)
	for eggDisplayName in state.printer_eggs do
		local eggKey = eggDisplayName:gsub(" Egg", ""):gsub(" ", "")
		local eggCount = cache.Eggs[eggKey] or 0

		if eggCount > 0 then
			return eggDisplayName
		end
	end
	return nil
end

local function getCooldown(toyName, toyInstance, cache)
	if not canUseToy(toyName, cache) or toyName == "Glue Dispenser" and (cache.Eggs.Gumdrops or 0) <= 0 then
		return 30
	end

	if toyName == "Wind Shrine" then
		return windShrine.GetCooldown(cache)
	end

	local serverTime = workspace:GetServerTimeNow()
	if toyName == "Sticker Printer" then
		local lastPrinterTime = cache.SystemTimes.StickerPrinter
		if lastPrinterTime and serverTime - lastPrinterTime < 3600 then
			return 3600 - (serverTime - lastPrinterTime)
		end

		if not findPrinterEgg(cache) then
			return 30
		end
	else
		local cooldown = toyCooldowns[toyName]
		local playtimeCooldown = if not cooldown then toyPlaytimeCooldowns[toyName] else nil

		if not cooldown and not playtimeCooldown then
			local cooldownValue = toyInstance:FindFirstChild("Cooldown")
			local playtimeValue = if not cooldown then toyInstance:FindFirstChild("PlaytimeCooldown") else nil

			if cooldownValue and cooldownValue:IsA("NumberValue") then
				local value = cooldownValue.Value
				cooldown = value
				toyCooldowns[toyName] = value
			elseif playtimeValue and playtimeValue:IsA("NumberValue") then
				local value = playtimeValue.Value
				playtimeCooldown = value
				toyPlaytimeCooldowns[toyName] = value
			else
				return 300
			end
		end

		if not cooldown and not playtimeCooldown then
			return 300
		end

		local lastToyTime = cache.ToyTimes[toyName]
		if cooldown and lastToyTime and math.floor(serverTime) - lastToyTime < cooldown then
			return cooldown - (math.floor(serverTime) - lastToyTime)
		end

		if playtimeCooldown then
			local totalPlaytime = gameApi.StatTools.GetTotalPlaytime(cache, true)
			if not totalPlaytime then
				return 30
			end

			local toyPlaytimes = cache.ToyPlaytimes
			local elapsedPlaytime = totalPlaytime - (toyPlaytimes and toyPlaytimes[toyName] or 0)

			if elapsedPlaytime < playtimeCooldown then
				return playtimeCooldown - elapsedPlaytime
			end
		end
	end

	local isReady, buttonColor = gameApi.Button("Toys", true, localPlayer, toyInstance)
	return if isReady and buttonColor ~= "Red" then 0 else 30
end

local function collectToyLoot(toyName, origin)
	local targetField = if toyName == "Snow Machine"
		then "Blue Flower Field"
		elseif toyName == "Honeystorm" then "Clover Field"
		else nil

	if targetField then
		fieldState.Set(targetField)
	end

	local farmOpts = {
		NoFarm = true,
		LootOnly = toyName ~= "Wind Shrine",
		LootTreats = toyName ~= "Snow Machine" and toyName ~= "Honeystorm",

		SkipMask = true,
		SkipMats = true,
		SkipConvert = true,
		SkipSprinklers = true,
		SkipStatus = true,
	}

	if not targetField then
		farmOpts.SkipFlower = true
		farmOpts.Origin = origin
		farmOpts.Range = if toyName == "Wind Shrine" then 50 else 25

		farmOpts.NoField = true
		farmOpts.IgnorePrio = true
		farmOpts.IgnoreTokenLink = true

		if toyName == "Onett's Lid Art" then
			farmOpts.IgnoreHeight = true
		end
	end

	local prioToken = if toyName == "Snow Machine" then "Snowflake" else nil
	if prioToken then
		worldItems.TaskPrioTokens[prioToken] = true
	end

	local savedContext = table.clone(context)
	local deadline = os.clock() + (if targetField then 35 else 8)

	local fieldItems = worldItems.Field[targetField or "None"]
	local lastTokenSeenAt

	while not context.Cancelled and os.clock() < deadline do
		if next(fieldItems.Sticker) or next(fieldItems.ItemToken) then
			lastTokenSeenAt = os.clock()
		elseif lastTokenSeenAt and os.clock() - lastTokenSeenAt > 2 then
			break
		end

		local startFrame = runtime.Frame
		farmStep(farmOpts)
		if runtime.Frame == startFrame then
			services.RunService.PreRender:Wait()
		end
	end

	if prioToken then
		worldItems.TaskPrioTokens[prioToken] = nil
	end

	if context.Cancelled then
		return false
	end

	table.clear(context)

	for key, value in savedContext do
		context[key] = value
	end

	return true
end

local function waitForCutscene(toyName)
	if toyName == "Stockings" then
		return
	end

	local startTick = tick()
	local activeCutscene

	waitWhile(function()
		local cutscenes = debug.getupvalue(gameApi.CameraCutScenes, 3)
		local cutscene = if type(cutscenes) == "table" then cutscenes[1] else nil

		if cutscene and not cutscene.Completed and cutscene.StartTick >= startTick - 1 then
			if toyName ~= "Beesmas Feast" or cutscene.ShowDur == 0.41 then
				activeCutscene = cutscene
				return false
			end
		end

		return not context.Cancelled
	end, if toyName == "Beesmas Feast" then 10 else 5)

	if activeCutscene then
		waitWhile(function()
			return not context.Cancelled and not activeCutscene.Completed
		end, 5)
	end
end

local function doToy(toyName, toyData, moveOpts)
	local console = runtime.Console
	console.Status(true, "Doing", toyName)

	if not movement.Move(toyData.Position, toyName, moveOpts, true) then
		return false
	end

	local cache = gameApi.Cache()
	local toyInstance = toyData.Instance

	if getCooldown(toyName, toyInstance, cache) > 0 then
		return true
	end

	if toyName == "Wind Shrine" then
		return windShrine.Donate() and collectToyLoot(toyName, toyData.Position)
	elseif toyName == "Sticker Printer" then
		local eggDisplayName = findPrinterEgg(cache)
		local animator = gameApi.StickerPrinterAnimator

		if eggDisplayName and not animator.IsAnimating then
			console.Status(nil, "Doing", toyName, `({eggDisplayName})`)
			gameApi.Event.StickerPrinterActivate(eggDisplayName)

			waitWhile(function()
				return not context.Cancelled and not animator.IsAnimating
			end, 5)
		end

		return not context.Cancelled
	end

	local waitForSprout = toyName == "Sprout Summoner" and state.sprouts_enabled
	local knownSprouts = {}

	if waitForSprout then
		for sprout in activeSprouts do
			knownSprouts[sprout] = true
		end
	end

	console.Status(nil, "Doing", toyName)
	gameApi.Button("Toys", false, localPlayer, toyInstance)

	local activated = waitWhile(function()
		if context.Cancelled then
			return false
		end
		local _, buttonColor = gameApi.Button("Toys", true, localPlayer, toyInstance)
		return buttonColor ~= "Red"
	end, 5)

	if context.Cancelled then
		return false
	end

	if not activated then
		return true
	end

	if CUTSCENE_LOOT_TOYS[toyName] then
		waitForCutscene(toyName)
		return not context.Cancelled and collectToyLoot(toyName, toyData.Position)
	elseif toyName == "Snow Machine" or toyName == "Honeystorm" then
		return collectToyLoot(toyName, toyData.Position)
	elseif toyName:find("Memory Match", 1, true) then
		waitWhile(function()
			return not context.Cancelled
		end, 4)

		return false
	elseif waitForSprout then
		local spawned = waitWhile(function()
			if context.Cancelled then
				return false
			end

			for sprout in activeSprouts do
				if not knownSprouts[sprout] then
					return false
				end
			end

			return true
		end, 4)

		return spawned and not context.Cancelled
	end

	return true
end

return {
	DoToy = doToy,
	GetCooldown = getCooldown,
}
