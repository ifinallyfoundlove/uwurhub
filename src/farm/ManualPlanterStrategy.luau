-- @module ManualPlanterStrategy: Manual slot-based planter validation, harvesting, and planting logic
local values = Modules.ConfigManager().Values

local planterManager = Modules.PlanterManager()
local planterState = planterManager.State

local planterHarvest = Modules.PlanterHarvester()
local planterPlant = Modules.PlanterDeployer()

local function check()
	local hasHarvest, hasPlant = false, false

	for slotIndex = 1, 3 do
		local prefix = `planters_manual_planter{slotIndex}_`
		hasPlant = hasPlant or values[prefix .. "plant"] == true

		if values[prefix .. "harvest"] then
			local harvestConfig = planterHarvest.GetConfig(prefix)
			if not harvestConfig.AtPercentage and not harvestConfig.AfterTime then
				return `You must select a harvest condition for planter {slotIndex}`
			end
			hasHarvest = true
		end
	end

	if not hasHarvest then
		return "You must enable at least one planter to harvest"
	elseif not hasPlant then
		return "You must enable at least one planter to plant"
	end
	return nil
end

local function harvest(activePlanters)
	for slotIndex = 1, 3 do
		local prefix = `planters_manual_planter{slotIndex}_`
		if not values[prefix .. "harvest"] then
			continue
		end

		local planterName = values[prefix .. "planter"]
		local harvestConfig = planterHarvest.GetConfig(prefix)

		for _, planter in activePlanters do
			if
				planterHarvest.GetName(planter) == planterName
				and planterHarvest.CanHarvest(planter, harvestConfig)
				and planterHarvest.IsGrown(planter, harvestConfig)
				and planterHarvest.Harvest(planter)
			then
				return true
			end
		end
	end

	return false
end

local function plant()
	for slotIndex = 1, 3 do
		if not planterPlant.CanPlant() then
			break
		end

		local prefix = `planters_manual_planter{slotIndex}_`
		local planterName = values[prefix .. "planter"]

		if not values[prefix .. "plant"] or type(planterName) ~= "string" then
			continue
		end

		local fields = {}
		for fieldIndex = 1, 4 do
			local fieldName = values[`{prefix}field{fieldIndex}`]
			if type(fieldName) == "string" and fieldName ~= "None" then
				table.insert(fields, fieldName)
			end
		end

		local lastField = planterState.LastFields[planterName]
		local lastIndex = if lastField then table.find(fields, lastField) else nil

		local nextField = fields[(lastIndex or 0) + 1] or fields[1]
		if not nextField then continue end

		local selectedPlanter, selectedField = planterManager.FindSpecific(planterName, nextField)
		if selectedPlanter and selectedField and not planterPlant.Plant(selectedPlanter, selectedField) then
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
