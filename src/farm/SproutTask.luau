-- @module SproutTask: Automated sprout farming, looting, and Magic Bean planting task
local taskManager = Modules.TaskQueue()

local state = Modules.ConfigManager().State

local runtime = Modules.SessionState()
local context = runtime.Context

local items = Modules.TrackedItemsStore().Items
local sprouts = items.Sprout

local services = Modules.Services()
local lighting = services.Lighting
local runService = services.RunService
local localPlayer = services.LocalPlayer
local waitWhile = services.WaitWhile

local gameData = Modules.GameBridge()
local getCache = gameData.Cache

local fieldUtils = Modules.Fields()
local findField = fieldUtils.Find
local setField = fieldUtils.Set

local gummyHelper = Modules.MovementController()
local pathfind = Modules.Pathfinder_bO().Pathfind

local farm = Modules.FarmRunner().Farm
local isFieldAccessible = Modules.FieldSafetyCheck()
local config = Modules.ConfigManager()

local sproutsLeft = 0
local lastPlantedSprout

local function updateSproutsLeftLabel()
	local updateEvent = config.GetUpdateEvent("sprouts_left")
	if updateEvent then
		updateEvent(`Amount Left: {sproutsLeft}`)
	end
end

config.OnChange("sprouts_amount", function(amount)
	if type(amount) == "number" and amount >= 0 and amount % 1 == 0 then
		sproutsLeft = amount
		updateSproutsLeftLabel()

		if amount > 0 and state.sprouts_plant then
			taskManager.EnabledTasks.sprouts = true
		end
	end
end)

local function findSproutInField(fieldName)
	for sproutModel, sproutInfo in sprouts do
		if sproutInfo.Field == fieldName then
			return sproutModel, sproutInfo
		end
	end
	return nil, nil
end

local function canPlantSprout()
	if not state.sprouts_plant or sproutsLeft <= 0 or not isFieldAccessible(state.field) then
		return false
	end

	if (getCache().Eggs.MagicBean or 0) <= 0 then
		return false
	end

	local plantDay = state.sprouts_plant_day
	local plantNight = state.sprouts_plant_night
	local isDaytime = lighting.ClockTime < 19 and lighting.ClockTime > 5

	return not plantDay and not plantNight
		or plantNight and not isDaytime
		or plantDay and isDaytime
end

local function farmSprout(sproutModel, sproutInfo)
	setField(sproutInfo.Field, true)

	while sproutModel.Parent and not context.Cancelled do
		local startFrame = runtime.Frame
		farm()
		if runtime.Frame == startFrame then
			runService.PreRender:Wait()
		end
	end

	if context.Cancelled then
		return false
	end

	items.SproutLooting = true
	context.Priority = 0

	local fieldItems = items.Field[sproutInfo.Field]
	local shouldLoot = sproutModel ~= lastPlantedSprout or state.sprouts_collect

	local lootStartTime = os.clock()
	local lastLootTime, plantedNext

	local lootOptions = {
		NoFarm = true,
	}

	while os.clock() - lootStartTime < 20 do
		local startFrame = runtime.Frame
		if runtime.Humanoid.Health == 0 then
			task.wait(1)
			context.Cancelled = nil
			lootStartTime = os.clock()
			continue
		end

		if context.Cancelled then
			break
		end

		if shouldLoot then
			local hasLoot = next(fieldItems.Sticker) ~= nil or next(fieldItems.ItemToken) ~= nil
			lootOptions.SkipFlower = hasLoot

			lootOptions.LootOnly = hasLoot
			lootOptions.IgnorePrioBuff = hasLoot
			lootOptions.IgnoreTokenLink = hasLoot

			if hasLoot then
				lastLootTime = os.clock()
			elseif lastLootTime and os.clock() - lastLootTime > 2 then
				break
			end

			farm(lootOptions)

			if context.Cancelled then
				continue
			end
		end

		if runtime.Frame == startFrame then
			runService.PreRender:Wait()
		end

		if plantedNext then
			local nextModel, nextInfo = findSproutInField(sproutInfo.Field)
			if nextModel and nextInfo then
				items.SproutLooting = nil
				items.SproutCurrent = nextModel
				lastPlantedSprout = nextModel

				local console = runtime.Console
				console.Status(nil, "Farming", nextInfo.RarityName, "Sprout in", nextInfo.Field)
				return farmSprout(nextModel, nextInfo)
			end
		elseif state.field ~= sproutInfo.Field or findSproutInField(sproutInfo.Field) or not canPlantSprout() then
			if not shouldLoot then
				break
			end
		else
			local lastBeanTime = getCache().PlayerActiveTimes["Magic Bean"]

			if not lastBeanTime or workspace:GetServerTimeNow() - lastBeanTime > 5 then
				sproutsLeft -= 1
				updateSproutsLeftLabel()

				gameData.Event.PlayerActivesCommand{
					Name = "Magic Bean",
				}

				local console = runtime.Console
				console.Log("Planting sprout in", sproutInfo.Field)

				lootStartTime = os.clock()
				lastLootTime = nil
				plantedNext = true
			end
		end
	end

	items.SproutLooting = nil
	return true
end

local function plantSprout()
	local cache = getCache()
	local magicBeanCount = cache.Eggs.MagicBean

	if magicBeanCount and magicBeanCount > 0 then
		local console = runtime.Console
		console.Status(nil, "Planting sprout in", state.field)
		setField(state.field)

		if findField(runtime.Root.Position) ~= state.field then
			if not gummyHelper.GummyLeave() then
				return false
			end

			if not pathfind(runtime.FieldPosition, state.field) then
				return false
			end
		end

		local lastBeanTime = cache.PlayerActiveTimes["Magic Bean"]
		if lastBeanTime and workspace:GetServerTimeNow() - lastBeanTime < 5 then
			waitWhile(function()
				return not context.Cancelled and not findSproutInField(state.field)
			end, 5)

			lastPlantedSprout = findSproutInField(state.field)
			if lastPlantedSprout or context.Cancelled then
				return not context.Cancelled
			end
		end

		sproutsLeft -= 1
		updateSproutsLeftLabel()

		gameData.Event.PlayerActivesCommand{
			Name = "Magic Bean",
		}

		waitWhile(function()
			return not context.Cancelled and not findSproutInField(state.field)
		end, 5)

		lastPlantedSprout = findSproutInField(state.field)
	end

	return not context.Cancelled
end

local function selectBestSprout()
	local bestModel
	local bestInfo, bestDistSq
	local rootPos = runtime.Root.Position

	for sproutModel, sproutInfo in sprouts do
		local fieldName = sproutInfo.Field
		local rarity = sproutInfo.Rarity

		if
			(
				fieldName == state.field
				or state.sprouts_enabled and not state.sprouts_rarity_bl[sproutInfo.RarityName]
			)
			and not (fieldName ~= state.field and state.sprouts_fields_bl[fieldName] or not isFieldAccessible(fieldName))
		then
			local pos = sproutInfo.Pos
			local dx = pos.X - rootPos.X
			local dz = pos.Z - rootPos.Z
			local distSq = dx * dx + dz * dz

			if
				not bestInfo
				or not bestDistSq
				or rarity > bestInfo.Rarity
				or rarity == bestInfo.Rarity and distSq < bestDistSq
			then
				bestModel = sproutModel
				bestInfo = sproutInfo
				bestDistSq = distSq
			end
		end
	end

	return bestModel, bestInfo
end

taskManager.Add("sprouts", function(_)
	if not next(sprouts) and not (state.sprouts_plant and sproutsLeft > 0) then
		taskManager.EnabledTasks.sprouts = nil
		return true
	end

	local currentModel = items.SproutCurrent
	local currentInfo = if currentModel then sprouts[currentModel] else nil
	local isNewTarget = currentInfo == nil

	if not currentInfo then
		currentModel, currentInfo = selectBestSprout()
		items.SproutCurrent = currentModel
	end

	if currentModel and currentInfo then
		if isNewTarget then
			local console = runtime.Console
			console.Status(nil, "Farming", currentInfo.RarityName, "Sprout in", currentInfo.Field)
		end

		return farmSprout(currentModel, currentInfo)
	end

	return if canPlantSprout() then plantSprout() else true
end)

return nil
