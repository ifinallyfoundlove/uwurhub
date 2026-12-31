-- @module PassiveAbilityTracker: Monitors X-Flame and Scorching Star passive ability events
local events = Modules.GameBridge().Events
local connections = Modules.ConnectionManager()

local state = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items

local taskManager = Modules.TaskQueue()
local cancelTask2 = taskManager.CancelTask2

local function cancelXFlameLineup()
	if state.xflame then
		cancelTask2("xflame_lineup")
	end
end

local function onPlayerAbilityEvent(abilityEvents)
	for abilityName, eventData in abilityEvents do
		if abilityName == "X-Flame" then
			local action = eventData.Action

			if action == "Use" then
				items.XFlame = nil
				items.XFlameActive = os.clock() + 12
				cancelTask2("xflame")
			elseif action == "Update" then
				items.XFlame = eventData.Values[1]
				cancelXFlameLineup()
			elseif action == "Remove" then
				items.XFlame = nil
			end
		elseif abilityName == "Scorching Star" then
			local action = eventData.Action

			if action == "Update" then
				items.Scorching = eventData.Values[1]
				cancelXFlameLineup()
			elseif action == "Remove" or action == "Use" then
				items.Scorching = nil
			end
		end
	end
end

return function()
	local isEnabled = state.scorching or state.xflame

	taskManager.EnabledTasks.xflame = state.scorching or nil
	taskManager.EnabledTasks.xflame_lineup = state.xflame or nil

	if isEnabled and not connections.Get("passives") then
		local abilityEvent = events.PlayerAbilityEvent.OnClientEvent
		connections.Add("passives", abilityEvent:Connect(onPlayerAbilityEvent))
	elseif not isEnabled then
		items.XFlame = nil
		items.XFlameActive = nil

		items.Scorching = nil

		connections.Disconnect("passives")
	end
end
