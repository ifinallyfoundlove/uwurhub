-- @module PlanterHarvester: Evaluates planter growth thresholds, harvests planters, and collects dropped tokens
local configValues = Modules.ConfigManager().Values
local fieldItems = Modules.TrackedItemsStore().Items

local farmEngine = Modules.SessionState()
local context = farmEngine.Context

local planterState = Modules.PlanterManager()
local savedState = planterState.State
local retryAt = planterState.RetryAt

local services = Modules.Services()
local heartbeat = services.RunService.Heartbeat
local waitWhile = services.WaitWhile

local gameApi = Modules.GameBridge()
local planterTypes = gameApi.PlanterTypes

local fieldUtils = Modules.Fields()
local moveTo = Modules.MovementController().Move
local runFarm = Modules.FarmRunner().Farm

local fullyGrownOnly = {
	Ticket = true,
	Sticker = true,
	Festive = true,
}

local function getName(planter)
	local planterInfo = planterTypes[planter.Type]
	return if planterInfo then planterInfo.DisplayName else planter.Type
end

local function getConfig(prefix)
	return {
		AtPercentage = configValues[prefix .. "harvest_at_percentage"] == true,
		Percentage = configValues[prefix .. "harvest_at"],
		AfterTime = configValues[prefix .. "harvest_after_time"] == true,
		Hours = configValues[prefix .. "time_to_harvest"],
		IgnoreSmoking = configValues[prefix .. "ignore_smoking"] == true,
	}
end

local function isSmoking(planter)
	return planter.Puffshroom or planter.BulbPart.PuffshroomSpores.Enabled
end

local function isGrown(planter, config)
	local growthPercent = planter.GrowthPercent
	if growthPercent >= 1 then
		return true
	end

	if config.AtPercentage and growthPercent * 100 >= config.Percentage then
		return true
	end

	if config.AfterTime then
		local planterInfo = planterTypes[planter.Type]

		if planterInfo then
			local hoursGrown = growthPercent * planterInfo.MaxGrowth / 3600
			return hoursGrown >= config.Hours
		end
	end

	return false
end

local function canHarvest(planter, config)
	if config.IgnoreSmoking and isSmoking(planter) then
		return false
	end

	if fullyGrownOnly[planter.Type] then
		return planter.GrowthPercent >= 1
	end

	return true
end

local function harvest(planter)
	if context.Cancelled or os.clock() < (retryAt[planter.ActorID] or 0) then
		return false
	end

	local displayName = getName(planter)
	local fieldName = fieldUtils.Find(planter.Pos)

	if not fieldName then
		local console = farmEngine.Console
		console.Warn("Failed to find field for", displayName)

		retryAt[planter.ActorID] = os.clock() + 60
		return false
	end

	local console = farmEngine.Console
	console.Status(nil, "Harvesting", displayName, "in", fieldName)

	if not moveTo(planter.Pos, displayName) then
		if not context.Cancelled then
			retryAt[planter.ActorID] = os.clock() + 60
			console.Warn("Failed to reach", displayName, "in", fieldName)
		end

		return false
	end

	if planter.Active then
		planter.Collected = true
		gameApi.Event.PlanterModelCollect(planter.ActorID)

		waitWhile(function()
			return not context.Cancelled and planter.Active == true
		end, 10)
	end

	if planter.Active then
		if not context.Cancelled then
			retryAt[planter.ActorID] = os.clock() + 60
			console.Warn("Failed to harvest", displayName, "in", fieldName)
		end

		planter.Collected = nil
		return false
	end

	savedState.LastFields[displayName] = fieldName
	savedState.QuestFields[planter.Type] = nil
	local nectarType = planterState.GetNectar(fieldName)

	if nectarType then
		savedState.LastFields[nectarType] = fieldName
	end

	planterState.SaveState()
	fieldUtils.Set(fieldName)

	local lootOptions = {
		NoFarm = true,
		LootOnly = true,
		LootTreats = true,
		IgnorePrioBuff = true,

		SkipFlower = true,
		SkipMask = true,
		SkipMats = true,
		SkipConvert = true,
		SkipStatus = true,
	}

	local itemsInField = fieldItems.Field[fieldName]
	local lootDeadline = os.clock() + 8
	local lastTokenSeenAt

	while not context.Cancelled and os.clock() < lootDeadline do
		if next(itemsInField.Sticker) or next(itemsInField.ItemToken) then
			lastTokenSeenAt = os.clock()
		elseif lastTokenSeenAt and os.clock() - lastTokenSeenAt > 0.5 then
			break
		end

		runFarm(lootOptions)
		heartbeat:Wait()
	end

	return true
end

return {
	GetName = getName,
	GetConfig = getConfig,

	IsSmoking = isSmoking,
	IsGrown = isGrown,
	FullyGrownOnly = fullyGrownOnly,

	CanHarvest = canHarvest,
	Harvest = harvest,
}
