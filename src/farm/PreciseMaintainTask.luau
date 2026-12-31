-- @module PreciseMaintainTask: Triggers the fallback precise task when Precision stacks need refreshing.
local taskQueue = Modules.TaskQueue()
local playerState = Modules.SessionState()
local getBuffInfo = Modules.GameBridge().GetBuffInfo

taskQueue.Add("precise_maintain", function(taskData)
	if not taskData.Precise then
		return true
	end

	local precisionStart, precisionStacks = getBuffInfo("Precision")
	if precisionStart and precisionStacks and precisionStacks >= 10 and workspace:GetServerTimeNow() - precisionStart <= 40 then
		return true
	end

	for _, fallbackTask in taskQueue.Fallback do
		if fallbackTask.Name == "precise" then
			playerState.Task2 = fallbackTask
			return fallbackTask.FN(taskData)
		end
	end

	return true
end, { "NoFarm" })

return nil
