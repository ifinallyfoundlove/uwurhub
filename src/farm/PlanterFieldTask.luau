-- @module PlanterFieldTask: Selects a growing planter's field to farm
local tasks = Modules.TaskQueue()
local botState = Modules.SessionState()
local state = Modules.ConfigManager().State

local gameData = Modules.GameBridge()
local fields = Modules.Fields()

tasks.Add("planter_field", function()
	local isNectarMethod = state.planters_method == "Nectar"
	local manualPlanter = state.planters_manual_planter1_planter

	for _, planter in gameData.GetPlanters() do
		local planterInfo = gameData.PlanterTypes[planter.Type]

		if planter.GrowthPercent < 1 and planterInfo and (isNectarMethod or planterInfo.DisplayName == manualPlanter) then
			local fieldName = fields.Find(planter.Pos)

			if fieldName then
				if fieldName ~= botState.FieldName then
					fields.Set(fieldName, true, true)
				end

				local console = botState.Console
				console.Status(true, `Farming {fieldName} ({planterInfo.DisplayName})`)
				return "farm"
			end
		end
	end

	return true
end)

return nil
