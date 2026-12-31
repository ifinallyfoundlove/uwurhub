-- @module NectarPlanterStrategy: Nectar-priority planter validation, harvesting, and planting logic
local fieldUtils = Modules.Fields()
local getPlanters = Modules.GameBridge().GetPlanters

local config = Modules.ConfigManager()
local state = config.State
local values = config.Values

local planterManager = Modules.PlanterManager()
local planterState = planterManager.State

local planterHarvest = Modules.PlanterHarvester()
local planterPlant = Modules.PlanterDeployer()

local nectarFields = Modules.NectarFields()
local nectarTypes = Modules.NectarTypes()

local function check()
	if not next(state.planters_nectar_allowed_planters) then
		return "You must select at least one planter"
	end

	if not state.planters_nectar_harvest_at_percentage and not state.planters_nectar_harvest_after_time then
		return "You must select a harvest condition"
	end

	for _, nectarName in nectarTypes do
		if values[`planters_nectar_{string.lower(nectarName)}`] then
			return nil
		end
	end

	return "You must select at least one nectar type"
end

local function harvest(activePlanters)
	local harvestConfig = {
		AtPercentage = state.planters_nectar_harvest_at_percentage,
		Percentage = state.planters_nectar_harvest_at,
		AfterTime = state.planters_nectar_harvest_after_time,
		Hours = state.planters_nectar_time_to_harvest,
		IgnoreSmoking = state.planters_nectar_ignore_smoking,
	}

	for _, planter in activePlanters do
		if
			planterHarvest.CanHarvest(planter, harvestConfig)
			and planterHarvest.IsGrown(planter, harvestConfig)
			and planterHarvest.Harvest(planter)
		then
			return true
		end
	end

	return false
end

local function findNextPlanter()
	local neededNectars = {}

	for _, nectarName in nectarTypes do
		local nectarKey = `planters_nectar_{string.lower(nectarName)}`
		if not values[nectarKey] then continue end

		local activeCount = 0
		for _, activePlanter in getPlanters() do
			local fieldName = fieldUtils.Find(activePlanter.Pos)

			if fieldName and planterManager.GetNectar(fieldName) == nectarName then
				activeCount += 1
			end
		end

		local hours = planterManager.GetNectarHours(nectarName)
		local isLow = hours < values[nectarKey .. "_min"]

		if activeCount == 0 or activeCount == 1 and isLow then
			table.insert(neededNectars, {
				Name = nectarName,
				Hours = hours,
				Low = isLow,
				Priority = values[nectarKey .. "_p"],
			})
		end
	end

	table.sort(neededNectars, function(lhs, rhs)
		if lhs.Low ~= rhs.Low then
			return lhs.Low
		elseif lhs.Low and lhs.Priority ~= rhs.Priority then
			return lhs.Priority < rhs.Priority
		end

		return lhs.Hours < rhs.Hours
	end)

	local availablePlanters = planterManager.GetAvailable(state.planters_nectar_allowed_planters)

	for _, nectarEntry in neededNectars do
		local nectarName = nectarEntry.Name
		local allowedFields = {}

		for _, fieldName in nectarFields[nectarName] or {} do
			if
				not state.planters_nectar_fields_bl[fieldName]
				and (state.planters_nectar_ignore_field_degradation or planterState.LastFields[nectarName] ~= fieldName)
			then
				table.insert(allowedFields, fieldName)
			end
		end

		local bestPlanter, bestField = planterManager.FindBest(availablePlanters, allowedFields, nectarName)
		if bestPlanter and bestField then
			return bestPlanter, bestField, nectarName
		end
	end

	return nil, nil, nil
end

local function plant()
	while planterPlant.CanPlant() do
		local planterName, fieldName, nectarName = findNextPlanter()
		if not planterName or not fieldName then
			break
		end

		if not planterPlant.Plant(planterName, fieldName, nectarName) then
			return false
		end
	end

	return true
end

return {
	Check = check,
	Harvest = harvest,
	Plant = plant,
}
