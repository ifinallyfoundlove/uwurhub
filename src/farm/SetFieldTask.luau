-- @module SetFieldTask: Sets the configured target field before farming, switching away if a field boss is alive
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local state = config.State
local fields = Modules.Fields()
local isMobReady = Modules.GameBridge().IsMobReady
local botState = Modules.SessionState()

tasks.Add("set_field", function()
	local targetField = state.field
	local console = botState.Console

	local reason
	if targetField == "Coconut Field" and isMobReady("CoconutCrab") then
		targetField = "Spider Field"
		reason = "Coconut Crab is alive"
	elseif targetField == "Stump Field" and not state.snail and isMobReady("StumpSnail") then
		targetField = "Pine Tree Forest"
		reason = "Stump Snail is alive"
	end

	if reason then
		local previous = state.field
		config.Set("field", targetField, true)

		local notify = botState.Notify
		if notify then
			notify("Field switched", `Switched from {previous} to {targetField} because {reason}.`, { Persistent = true })
		end
		if console then
			console.Log(`Switched from {previous} to {targetField} ({reason})`)
		end
	end

	if targetField ~= botState.FieldName then
		fields.Set(targetField, true, true)
	end

	if console then
		console.Status(true, `Farming {targetField}`)
	end
	return "farm"
end)

tasks.EnabledTasks.set_field = true
return nil
