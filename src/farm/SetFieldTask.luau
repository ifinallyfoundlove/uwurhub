-- @module SetFieldTask: Sets the configured target field before farming
local tasks = Modules.TaskQueue()
local state = Modules.ConfigManager().State
local fields = Modules.Fields()
local botState = Modules.SessionState()

tasks.Add("set_field", function()
	local targetField = state.field

	if targetField ~= botState.FieldName then
		fields.Set(targetField, true, true)
	end

	local console = botState.Console
	console.Status(true, `Farming {targetField}`)
	return "farm"
end)

tasks.EnabledTasks.set_field = true
return nil
