-- @module QuestPlanters: Matches, harvests, and plants planters for active quest objectives
local configState = Modules.ConfigManager().State
local fieldUtils = Modules.Fields()

local gameApi = Modules.GameBridge()
local planterTypes = gameApi.PlanterTypes
local getPlanters = gameApi.GetPlanters

local planterState = Modules.PlanterManager()
local questFields = planterState.State.QuestFields

local planterHarvester = Modules.PlanterHarvester()
local planterDeployer = Modules.PlanterDeployer()

local planterItemRules = Modules.PlanterItemRules()
local nectarFields = Modules.NectarFields()

local function matchesQuestObjective(planter, objective)
	local fieldName = fieldUtils.Find(planter.Pos)

	if objective.Type == "Planter Items" then
		local rules = if objective.Item then planterItemRules[objective.Item] else nil

		if rules then
			for _, rule in rules do
				if
					(not rule.Planter or rule.Planter == planter.Type)
					and (not rule.Fields or fieldName and table.find(rule.Fields, fieldName))
				then
					return true
				end
			end
		end
	elseif objective.Type == "Planter Tokens" then
		local targetPlanter = objective.Planter
		local planterInfo = planterTypes[planter.Type]

		local fieldMatches = not objective.Field or objective.Field == fieldName
		local planterMatches = not targetPlanter or targetPlanter == "Planter" or planterInfo ~= nil and planterInfo.DisplayName == targetPlanter

		return fieldMatches and planterMatches
	elseif objective.Type == "Planter Nectar" then
		return fieldName ~= nil and planterState.GetNectar(fieldName) == objective.NectarType
	end

	return false
end

local function isReadyToHarvest(planter)
	return planter.GrowthPercent >= 1
		and not (configState.quest_planters_ignore_smoking and planterHarvester.IsSmoking(planter))
end

local function matchesOrTokenHarvestable(planter, objective)
	return matchesQuestObjective(planter, objective)
		or objective.Type == "Planter Tokens" and isReadyToHarvest(planter)
end

local function isForQuests(planter, objectives)
	for _, objective in objectives do
		if matchesOrTokenHarvestable(planter, objective) then
			return true
		end
	end

	return false
end

local function harvest(objectives)
	for _, objective in objectives do
		for _, planter in getPlanters() do
			if isReadyToHarvest(planter) and matchesOrTokenHarvestable(planter, objective) and planterHarvester.Harvest(planter) then
				return true
			end
		end
	end

	for _, planter in getPlanters() do
		local savedField = questFields[planter.Type]

		if savedField and savedField == fieldUtils.Find(planter.Pos) and isReadyToHarvest(planter) and planterHarvester.Harvest(planter) then
			return true
		end
	end

	return false
end

local function findBestForItem(itemName, availablePlanters)
	local rules = planterItemRules[itemName]
	if not rules then
		return nil, nil
	end

	for _, rule in rules do
		local requiredPlanter = rule.Planter
		local candidateFields = rule.Fields or fieldUtils.AllFields
		local planterPool = if requiredPlanter then { [requiredPlanter] = availablePlanters[requiredPlanter] } else availablePlanters

		local bestPlanter, bestField = planterState.FindBest(planterPool, candidateFields)
		if bestPlanter then
			return bestPlanter, bestField
		end
	end

	return nil, nil
end

local function findBestForNectar(objective, availablePlanters)
	local nectarType, progress = objective.NectarType, objective.Progress
	local candidateFields = if nectarType then nectarFields[nectarType] else nil

	if not nectarType or not progress or not candidateFields then
		return nil, nil
	end

	local remainingGrowth = progress[3] - progress[2]

	for _, planter in getPlanters() do
		local planterInfo = planterTypes[planter.Type]

		if planterInfo and matchesQuestObjective(planter, objective) then
			local multiplier = planterInfo.NectarMultipliers[nectarType] or 1
			remainingGrowth -= planterInfo.MaxGrowth * multiplier
		end
	end

	if remainingGrowth <= 0 then
		return nil, nil
	end

	return planterState.FindBest(availablePlanters, candidateFields, nectarType)
end

local function selectPlanterAndField(objective, allowedPlanters)
	local selectedPlanter, selectedField
	local reasonLabel

	if objective.Type == "Planter Items" and objective.Item then
		reasonLabel = objective.Item
		selectedPlanter, selectedField = findBestForItem(objective.Item, planterState.GetAvailable(allowedPlanters))
	elseif objective.Type == "Planter Tokens" then
		local filteredPlanters = allowedPlanters
		local targetPlanter = objective.Planter

		if targetPlanter and targetPlanter ~= "Planter" then
			filteredPlanters = { [targetPlanter] = allowedPlanters[targetPlanter] }
		end

		local availablePlanters = planterState.GetAvailable(filteredPlanters)
		local candidateFields = if objective.Field then { objective.Field } else fieldUtils.AllFields

		reasonLabel = "Tokens"
		selectedPlanter, selectedField = planterState.FindBest(availablePlanters, candidateFields)
	elseif objective.Type == "Planter Nectar" and objective.NectarType then
		reasonLabel = objective.NectarType
		selectedPlanter, selectedField = findBestForNectar(objective, planterState.GetAvailable(allowedPlanters))
	end

	return selectedPlanter, selectedField, reasonLabel
end

local function plant(objectives)
	for _, objective in objectives do
		for _ = 1, if objective.Type == "Planter Nectar" then 3 else 1 do
			if not planterDeployer.CanPlant() then
				return true
			end

			local selectedPlanter, selectedField, reasonLabel = selectPlanterAndField(objective, configState.quest_allowed_planters)
			if not selectedPlanter or not selectedField then
				break
			end

			if not planterDeployer.Plant(selectedPlanter, selectedField, `{objective.Title}: {reasonLabel}`) then
				return false
			end

			questFields[selectedPlanter] = selectedField
			planterState.SaveState()
		end
	end

	return true
end

return {
	IsForQuests = isForQuests,
	Harvest = harvest,
	Plant = plant,
}
