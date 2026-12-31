-- @module PlanterTimerFormatter: Formats remaining harvest time or growth percentage strings for active planters
local formatTime = Modules.FormatUtils().FormatTime

local config = Modules.ConfigManager()
local configState = config.State
local configValues = config.Values

local planterTypes = Modules.GameBridge().PlanterTypes
local fieldUtils = Modules.Fields()
local planterState = Modules.PlanterManager().State
local planterHarvester = Modules.PlanterHarvester()

local questTracker = Modules.QuestTracker()
local questPlanters = Modules.QuestPlanters()

local function getActivePlanterConfig(planter)
	local method = configState.planters_method

	if method == "Nectar" then
		return planterHarvester.GetConfig("planters_nectar_")
	elseif method == "Manual" then
		local displayName = planterHarvester.GetName(planter)

		for slot = 1, 3 do
			local prefix = `planters_manual_planter{slot}_`
			if configValues[prefix .. "harvest"] and configValues[prefix .. "planter"] == displayName then
				return planterHarvester.GetConfig(prefix)
			end
		end
	end

	return nil
end

local function getRemainingTime(planter)
	if not configState.planters_enabled then
		return nil
	end

	if
		configState.quest_enabled
		and configState.quest_planters
		and questPlanters.IsForQuests(planter, questTracker.State.Planters)
	then
		return nil
	end

	if configState.planters_method == "Cycles" then
		local cycleIndex, cycleStarted = planterState.Cycle, planterState.CycleStarted
		if not cycleIndex or not cycleStarted then
			return nil
		end

		local cycleConfig = planterHarvester.GetConfig(`planters_cycles_cycle{cycleIndex}_`)
		if not cycleConfig.AfterTime or cycleConfig.IgnoreSmoking and planterHarvester.IsSmoking(planter) then
			return nil
		end

		return math.max(cycleConfig.Hours * 3600 - (os.time() - cycleStarted), 0)
	end

	local planterConfig = getActivePlanterConfig(planter)
	local planterInfo = planterTypes[planter.Type]

	if not planterConfig or not planterConfig.AfterTime or not planterInfo then
		return nil
	end

	if planterConfig.IgnoreSmoking and planterHarvester.IsSmoking(planter) then
		return nil
	end

	if planterHarvester.CanHarvest(planter, planterConfig) and planterHarvester.IsGrown(planter, planterConfig) then
		return nil
	end

	local fullyGrownOnly = planterHarvester.FullyGrownOnly[planter.Type] == true
	local targetGrowth = if fullyGrownOnly then planterInfo.MaxGrowth else math.min(planterConfig.Hours * 3600, planterInfo.MaxGrowth)

	if planterConfig.AtPercentage and not fullyGrownOnly then
		targetGrowth = math.min(targetGrowth, planterInfo.MaxGrowth * planterConfig.Percentage / 100)
	end

	return math.max(targetGrowth - planter.GrowthPercent * planterInfo.MaxGrowth, 0)
end

return function(planter)
	local displayName = planterHarvester.GetName(planter)
	local fieldName = fieldUtils.Find(planter.Pos) or "Unknown Field"
	local remainingTime = getRemainingTime(planter)

	if remainingTime then
		return `{displayName}: {formatTime(remainingTime)} left ({fieldName})`
	end

	local growthPercent = math.floor(planter.GrowthPercent * 1000) / 10
	return `{displayName}: {string.format("%.1f", growthPercent)}% ({fieldName})`
end
