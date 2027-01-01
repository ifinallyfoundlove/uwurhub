-- @module ConvertTask: Manages pollen and hive balloon conversion at the hive or via instant items
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local state = config.State

local gameData = Modules.GameBridge()
local getCache = gameData.Cache

local locations = Modules.ShopLocations()
local findField = Modules.Fields().Find
local moveTo = Modules.MovementController().Move

local instantConverter = Modules.InstantConverter()
local runMaterials = Modules.AutoMaterials().Run
local equipItem = Modules.GearEquipper().Equip

local botState = Modules.SessionState()
local context = botState.Context

local utils = Modules.Services()
local waitWhile = utils.WaitWhile
local runService = utils.RunService
local localPlayer = utils.LocalPlayer

local waitStartTime
local function clearWaitStartTime()
	waitStartTime = nil
end

config.Subscribe("convert_wait", clearWaitStartTime)
config.Subscribe("convert_honey_at", clearWaitStartTime)

local function getTrackedBagPercentage()
	local bagPercentage = instantConverter.GetBagPercentage()

	if state.convert_wait then
		local threshold = math.min(state.convert_honey_at, 95)

		if not waitStartTime and bagPercentage >= threshold then
			waitStartTime = os.clock()
		elseif bagPercentage < threshold then
			waitStartTime = nil
		end
	end

	return bagPercentage
end

local function resetCharacter()
	botState.Humanoid.Health = 0
	localPlayer.CharacterAdded:Wait()
	context.Cancelled = nil
	task.wait(1)
end

local function useWhirligig(activeTimes)
	local spawnPosition = localPlayer.SpawnPos.Value.Position
	local rootPart = botState.Root

	local serverTime = workspace:GetServerTimeNow()
	local lastWhirligig = activeTimes.Whirligig

	if (not lastWhirligig or serverTime - lastWhirligig > 180) and (spawnPosition - rootPart.Position).Magnitude > 9 then
		gameData.Event.PlayerActivesCommand({
			Name = "Whirligig",
		})

		local function isFarFromSpawn()
			if context.Cancelled or context.Cancelled2 then
				return false
			end

			local dx = spawnPosition.X - rootPart.Position.X
			local dz = spawnPosition.Z - rootPart.Position.Z
			local distSq = dx * dx + dz * dz
			return distSq >= 81
		end

		if not waitWhile(isFarFromSpawn, 4) or context.Cancelled or context.Cancelled2 then
			return false
		end
	end

	return true
end

local function isBalloonBloatReady()
	if not state.convert_balloon_bag then
		return false
	elseif not state.convert_balloon_bloat then
		return true
	end

	local buffTile = gameData.GetBuffTile("Bubble Bloat")
	local bg = if buffTile then buffTile.Obj:FindFirstChild("BG") else nil
	local bar = if bg then bg:FindFirstChild("Bar") else nil
	return bar ~= nil and bar:IsA("Frame") and bar.Size.Y.Scale > 0.8
end

local function tryUseFieldInstantItem(cache, activeTimes, bagPercentage, serverTime, rootPart)
	local fieldName = botState.FieldName
	if not fieldName or gameData.GetBuffInfo("Festive Blessing") then
		return false
	end

	local inventory = cache.Eggs

	local shouldUseSnowflake = state.convert_snowflake
		and bagPercentage >= state.convert_snowflake_at
		and (inventory.Snowflake or 0) > 0
		and (not activeTimes.Snowflake or serverTime - activeTimes.Snowflake > 3)
		and not gameData.GetBuffInfo("Cool Breeze")

	local shouldUseCoconut = state.convert_coconut_stand
		and state.convert_coconut_use
		and bagPercentage >= state.convert_coconut_use_at
		and (inventory.Coconut or 0) > 0
		and (not activeTimes.Coconut or serverTime - activeTimes.Coconut > 10)

	if not (shouldUseSnowflake or shouldUseCoconut) or findField(rootPart.Position) ~= fieldName then
		return false
	end

	if shouldUseSnowflake then
		gameData.Event.PlayerActivesCommand({ Name = "Snowflake" })
		activeTimes.Snowflake = serverTime
		return true
	end

	if shouldUseCoconut then
		gameData.Event.PlayerActivesCommand({ Name = "Coconut" })
		activeTimes.Coconut = serverTime
		return true
	end

	return false
end

local function prepareBalloonConvert(isInitial, character, activeTimes)
	if
		isInitial
		and state.convert_honey_mask
		and not character:FindFirstChild("Honey Mask")
		and not equipItem("Honey Mask")
	then
		return "restart"
	end

	if isInitial and state.convert_reset then
		resetCharacter()
	elseif isInitial and state.convert_instant and state.convert_allowed_instants.Whirligig then
		useWhirligig(activeTimes or getCache().PlayerActiveTimes)
	end

	return "balloon"
end

local function getConvertMode(isInitial, isConverting, isRbc)
	if context.Cancelled or context.Cancelled2 then
		return nil
	end

	local bagPercentage = getTrackedBagPercentage()
	local cache = if isInitial then getCache() else nil
	local activeTimes = if cache then cache.PlayerActiveTimes else nil
	local serverTime = workspace:GetServerTimeNow()

	if activeTimes then
		local lastMicro = activeTimes["Micro-Converter"]
		local lastCoconut = activeTimes.Coconut

		if lastMicro and serverTime - lastMicro < 5 or lastCoconut and serverTime - lastCoconut < 10 then
			return nil
		end
	end

	local character = botState.Character
	local rootPart = botState.Root

	if cache and activeTimes and tryUseFieldInstantItem(cache, activeTimes, bagPercentage, serverTime, rootPart) then
		return nil
	end

	if
		isInitial
		and (
			state.pop_star and (gameData.GetBuffInfo("Pop Star Aura") or gameData.GetBuffInfo("Tidal Surge"))
			or state.scorching and gameData.GetBuffInfo("Scorching Star Aura")
			or state.gummy_star and gameData.GetBuffInfo("Gummy Star Aura")
			or gameData.GetBuffInfo("Festive Blessing")
		)
	then
		return nil
	end

	if
		cache
		and not isRbc
		and not isConverting
		and state.convert_honey
		and state.convert_instant
		and bagPercentage >= state.convert_honey_at
	then
		local instantResult = instantConverter.Run(cache, serverTime)
		if instantResult then
			return if instantResult == "restart" then "restart" else nil
		end
	end

	if isConverting and bagPercentage > 0 then
		return "honey"
	end

	local hiveBalloon = if state.convert_balloon then getCache().HiveBalloon else nil

	if isConverting and hiveBalloon and isBalloonBloatReady() then
		return "balloon"
	end

	if hiveBalloon then
		local balloonBlessing = gameData.GetBuffInfo("Balloon Blessing")
		if not balloonBlessing or 3600 - (serverTime - balloonBlessing) <= state.convert_balloon_at * 60 then
			return prepareBalloonConvert(isInitial, character, activeTimes)
		end
	end

	if state.convert_wait and (not waitStartTime or os.clock() - waitStartTime < state.convert_wait_time) then
		return nil
	end

	if
		(hiveBalloon or state.convert_honey)
		and bagPercentage >= state.convert_honey_at
		and (
			not state.convert_field
			or waitStartTime == 0
			or botState.FieldName and findField(rootPart.Position) == botState.FieldName
			or (rootPart.Position - locations.MasterRoomShop).Magnitude < 20
		)
	then
		if hiveBalloon and isBalloonBloatReady() then
			return prepareBalloonConvert(isInitial, character, activeTimes)
		end

		if state.convert_honey and not gameData.GetBuffInfo("Festive Blessing") then
			if state.convert_reset then
				resetCharacter()
			end

			return "honey"
		end
	end

	return nil
end

local playerHive

tasks.Add("convert", function(taskContext, isRbc)
	if not playerHive and localPlayer:FindFirstChild("Honeycomb") then
		playerHive = localPlayer.Honeycomb.Value
	end

	if not playerHive or (not isRbc and not state.convert_honey and not state.convert_balloon) then
		return true
	end

	local hivePhase = playerHive.Phase
	local hivePlatform = playerHive.Platform.Value
	local convertMode = getConvertMode(true, hivePhase.Value ~= "Idle", isRbc)

	if not convertMode and not isRbc then
		return true
	elseif convertMode == "restart" then
		return false
	end

	local console = botState.Console
	console.Status(true, "Converting", if isRbc then "honey for rbc" else convertMode)

	while getConvertMode(nil, true) and runService.Heartbeat:Wait() do
		if not moveTo(localPlayer.SpawnPos.Value.Position, "Hive") then
			return false
		end

		if state.convert_balloon and state.convert_enzymes and getCache().HiveBalloon then
			runMaterials(taskContext, { Skip = true, Enzymes = true })
		end

		if state.convert_cool_breeze and not gameData.GetBuffInfo("Cool Breeze") then
			local cache = getCache()
			local activeTimes = cache.PlayerActiveTimes
			local serverTime = workspace:GetServerTimeNow()

			if (cache.Eggs.Snowflake or 0) > 0 and (not activeTimes.Snowflake or serverTime - activeTimes.Snowflake > 3) then
				gameData.Event.PlayerActivesCommand({ Name = "Snowflake" })
				activeTimes.Snowflake = serverTime
			end
		end

		if hivePlatform and hivePhase.Value == "Idle" then
			gameData.Button("Hives", nil, localPlayer, hivePlatform)

			waitWhile(function()
				return hivePhase.Value == "Idle"
			end, 2)

			if hivePhase.Value == "Idle" then
				console.Error("Failed to press convert button")
			end
		end

		if state.convert_festive_gift then

		end

		waitWhile(function()
			return not context.Cancelled
		end, 1)
	end

	waitWhile(function()
		return not context.Cancelled
	end, 5)

	return not context.Cancelled
end, { "ComboField", "NoField", "SkipConvert" })

tasks.EnabledTasks.convert = true
return nil
