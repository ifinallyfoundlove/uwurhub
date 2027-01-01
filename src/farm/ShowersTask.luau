-- @module ShowersTask: Collects falling Shower stars in the active field using the particle chain planner.
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local showerItems = Modules.TrackedItemsStore().Items.Shower
local collectParticleChain = Modules.ParticleChainPlanner()

local function getTarget(pos, data)
	return pos, math.min(data.Start + 1.75, data.End), 1
end

taskManager.Add("showers", function(taskData, requireNearEnd)
	if not next(showerItems) then
		taskManager.EnabledTasks.showers = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	return collectParticleChain(taskData, showerItems, fieldName, getTarget, 25, true, requireNearEnd)
end, { "NoFarm", "NoWait" })

return nil
