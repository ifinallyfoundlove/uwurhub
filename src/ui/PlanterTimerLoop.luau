-- @module PlanterTimerLoop: Periodically updates the three UI planter timer display events
local threadManager = Modules.ThreadManager()
local getUpdateEvent = Modules.ConfigManager().GetUpdateEvent

local getPlanters = Modules.GameBridge().GetPlanters
local formatPlanterTimer = Modules.PlanterTimerFormatter()

local timerUpdaters = {
	getUpdateEvent("planter_timer1"),
	getUpdateEvent("planter_timer2"),
	getUpdateEvent("planter_timer3"),
}

threadManager.Add("planter_timers", function()
	while true do
		local planters = getPlanters()

		for index, updateTimer in timerUpdaters do
			local planter = planters[index]
			updateTimer(if planter then formatPlanterTimer(planter) else `Planter {index}: 0?`)
		end

		task.wait(1)
	end
end)

return nil
