-- @module PuffshroomTask: Automated puffshroom hunting, farming, and looting task
local taskManager = Modules.TaskQueue()

local runtime = Modules.SessionState()
local context = runtime.Context

local state = Modules.ConfigManager().State
local runService = Modules.Services().RunService

local questManager = Modules.QuestTracker()
local puffshroomFilter = Modules.PuffshroomFilter()

local setField = Modules.Fields().Set
local farm = Modules.FarmRunner().Farm

local items = Modules.TrackedItemsStore().Items
local puffshrooms = items.Puffshroom
local puffshroomSpores = items.PuffshroomSpore

local function getDistanceSq(pos)
	local rootPos = runtime.Root.Position
	local dx = pos.X - rootPos.X
	local dz = pos.Z - rootPos.Z
	return dx * dx + dz * dz
end

local function isBetterPuffshroom(candidate, current)
	if candidate.Rarity ~= current.Rarity then
		return candidate.Rarity > current.Rarity
	end

	local candidatePriority = puffshroomFilter.IsPriorityField(candidate.Field)
	local currentPriority = puffshroomFilter.IsPriorityField(current.Field)

	if candidatePriority ~= currentPriority then
		return candidatePriority
	end

	if state.puffs_high_lvl_priority and candidate.Level ~= current.Level then
		return candidate.Level > current.Level
	end

	return getDistanceSq(candidate.Pos) < getDistanceSq(current.Pos)
end

local function findBestPuffshroom()
	local bestModel
	local bestInfo

	for puffModel, puffInfo in puffshrooms do
		if puffshroomFilter.IsAllowed(puffInfo) and (not bestInfo or isBetterPuffshroom(puffInfo, bestInfo)) then
			bestModel = puffModel
			bestInfo = puffInfo
		end
	end

	return bestModel, bestInfo
end

local function findNearestSporeField()
	local nearestField
	local nearestDistSq

	for sporePos, sporeInfo in puffshroomSpores do
		local distSq = getDistanceSq(sporePos)

		if (not nearestDistSq or distSq < nearestDistSq) and puffshroomFilter.IsFieldAllowed(sporeInfo.Field) then
			nearestField = sporeInfo.Field
			nearestDistSq = distSq
		end
	end

	return nearestField
end

local function lootPuffshroom(puffInfo)
	local lootOptions = {
		Origin = puffInfo.Pos,
		SkipFlower = true,

		NoFarm = true,
		LootOnly = true,
		IgnorePrioBuff = true,
		IgnoreTokenLink = true,
	}

	local fieldItems = items.Field[puffInfo.Field]
	local endTime = os.clock() + 4

	while not context.Cancelled and os.clock() < endTime do
		local startFrame = runtime.Frame
		local hasSticker = next(fieldItems.Sticker) ~= nil
		lootOptions.Range = if hasSticker then nil else 25

		if hasSticker or next(fieldItems.ItemToken) then
			endTime = os.clock() + 2
		end

		farm(lootOptions)
		if runtime.Frame == startFrame then
			runService.PreRender:Wait()
		end
	end
end

local function farmPuffshroom(puffModel, puffInfo)
	local console = runtime.Console
	console.Status(nil, `Farming lvl {puffInfo.Level} {string.lower(puffInfo.RarityName)} puffshroom in {puffInfo.Field}`)
	setField(puffInfo.Field, true)

	local farmOptions = {
		OneSprinkler = puffInfo.Pos,
		Origin = puffInfo.Pos,
		Range = 25,
	}

	while puffModel.Parent and not context.Cancelled do
		local startFrame = runtime.Frame
		farm(farmOptions)
		if runtime.Frame == startFrame then
			runService.PreRender:Wait()
		end
	end

	if context.Cancelled then
		return
	end

	items.PuffshroomLooting = true
	lootPuffshroom(puffInfo)
	items.PuffshroomLooting = nil
end

taskManager.Add("puffshrooms", function()
	if not next(puffshrooms) and not next(puffshroomSpores) then
		taskManager.EnabledTasks.puffshrooms = nil
		return true
	end

	if state.quest_enabled and state.quest_puffs then
		questManager.Refresh()
	end

	local currentModel = items.PuffshroomCurrent
	local currentInfo = if currentModel then puffshrooms[currentModel] else nil

	if not currentInfo then
		currentModel, currentInfo = findBestPuffshroom()
		items.PuffshroomCurrent = currentModel
	end

	if currentModel and currentInfo then
		farmPuffshroom(currentModel, currentInfo)
		return false
	end

	local sporeField = findNearestSporeField()

	if sporeField then
		setField(sporeField, true)
		return "farm"
	end

	return true
end)

return nil
