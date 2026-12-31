-- @module CyclePlanterStrategy: Cycle-based planter validation, harvesting, and planting logic
local values = Modules.ConfigManager().Values

local planterManager = Modules.PlanterManager()
local planterState = planterManager.State

local planterHarvest = Modules.PlanterHarvester()
local planterPlant = Modules.PlanterDeployer()

local MAX_CYCLES = 5
local nextCycle

local function getCyclePlanter(cycleIndex, slotIndex)
	local planterName = values[`planters_cycles_cycle{cycleIndex}_planter{slotIndex}`]
	return if type(planterName) == "string" and planterName ~= "None" then planterName else nil
end

local function hasCyclePlanters(cycleIndex)
	for slotIndex = 1, 3 do
		if getCyclePlanter(cycleIndex, slotIndex) then
			return true
		end
	end

	return false
end

local function findNextCycle(startCycle)
	local cycleIndex = startCycle

	for _ = 1, MAX_CYCLES do
		cycleIndex = cycleIndex % MAX_CYCLES + 1

		if hasCyclePlanters(cycleIndex) then
			return cycleIndex
		end
	end

	return nil
end

local function isCycleReady(cycleIndex, activePlanters)
	local harvestConfig = planterHarvest.GetConfig(`planters_cycles_cycle{cycleIndex}_`)

	if harvestConfig.AfterTime and os.time() - (planterState.CycleStarted or 0) > harvestConfig.Hours * 3600 then
		return true
	elseif not harvestConfig.AtPercentage then
		return false
	end

	for _, planter in activePlanters do
		if planter.GrowthPercent * 100 < harvestConfig.Percentage then
			return false
		end
	end

	return true
end

local function check()
	if not findNextCycle(0) then
		return "You must select at least one planter"
	end

	for cycleIndex = 1, MAX_CYCLES do
		local harvestConfig = planterHarvest.GetConfig(`planters_cycles_cycle{cycleIndex}_`)

		if hasCyclePlanters(cycleIndex) and not harvestConfig.AtPercentage and not harvestConfig.AfterTime then
			return `You must select a harvest condition for cycle {cycleIndex}`
		end
	end

	return nil
end

local function harvest(activePlanters)
	local currentCycle = planterState.Cycle
	local activeCycle = if currentCycle and hasCyclePlanters(currentCycle) then currentCycle else nil

	local cycleFinished = not activeCycle or isCycleReady(activeCycle, activePlanters)
	nextCycle = if cycleFinished then findNextCycle(currentCycle or 0) else activeCycle

	local configCycle = activeCycle or nextCycle
	if not cycleFinished or not configCycle then
		return false
	end

	local harvestConfig = planterHarvest.GetConfig(`planters_cycles_cycle{configCycle}_`)
	for _, planter in activePlanters do
		if
			planterHarvest.CanHarvest(planter, harvestConfig)
			and (activeCycle or planterHarvest.IsGrown(planter, harvestConfig))
			and planterHarvest.Harvest(planter)
		then
			return true
		end
	end

	return false
end

local function plant()
	local targetCycle = nextCycle
	if not targetCycle then
		return true
	end

	for slotIndex = 1, 3 do
		if not planterPlant.CanPlant() then
			break
		end

		local planterName = getCyclePlanter(targetCycle, slotIndex)
		local fieldName = values[`planters_cycles_cycle{targetCycle}_field{slotIndex}`]

		if not planterName or type(fieldName) ~= "string" then
			continue
		end

		local selectedPlanter, selectedField = planterManager.FindSpecific(planterName, fieldName)
		if not selectedPlanter or not selectedField then
			continue
		end

		if not planterPlant.Plant(selectedPlanter, selectedField, `Cycle {targetCycle}`) then
			return false
		end

		planterState.Cycle = targetCycle
		planterState.CycleStarted = os.time()
		planterManager.SaveState()
	end

	return true
end

return {
	Check = check,
	Harvest = harvest,
	Plant = plant,
}
