-- @module SetFieldTask: Sets the configured target field before farming, temporarily avoiding field bosses until they are gone
local tasks = Modules.TaskQueue()
local state = Modules.ConfigManager().State
local fields = Modules.Fields()
local isMobReady = Modules.GameBridge().IsMobReady
local botState = Modules.SessionState()

local lastReason
local dismissNotice

local function avoidBoss(field)
	if field == "Coconut Field" and isMobReady("CoconutCrab") then
		return "Spider Field", "Coconut Crab is alive"
	elseif field == "Stump Field" and not state.snail and isMobReady("StumpSnail") then
		return "Pine Tree Forest", "Stump Snail is alive"
	end

	return field, nil
end

tasks.Add("set_field", function()
	local wanted = state.field
	local targetField, reason = avoidBoss(wanted)
	local console = botState.Console

	if reason ~= lastReason then
		lastReason = reason

		if dismissNotice then
			dismissNotice()
			dismissNotice = nil
		end

		if reason then
			local message = `Farming {targetField} instead of {wanted}: {reason}`
			local notify = botState.Notify
			if notify then
				dismissNotice = notify("Field switched", message, { Persistent = true })
			end
			if console then
				console.Log(message)
			end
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
