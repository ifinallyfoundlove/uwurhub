-- @module PassiveInterruptTask: Flags passive aura state when star passives are active in field
local taskManager = Modules.TaskQueue()
local runtime = Modules.SessionState()

local state = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items
local getBuffInfo = Modules.GameBridge().GetBuffInfo

taskManager.Add("interrupt", function(taskParams)
	local farmingField = runtime.FarmingField
	local root = runtime.Root

	if not farmingField or (root.Position - farmingField.Position).Magnitude > 200 then
		return true
	end

	if
		state.scorching and (items.Scorching and items.Scorching >= 26 or getBuffInfo("Scorching Star Aura"))
		or state.pop_star and getBuffInfo("Pop Star Aura")
		or state.gummy_star and getBuffInfo("Gummy Star Aura")
	then
		taskParams.Passive = true
		return true
	end

	return true
end)

taskManager.EnabledTasks.interrupt = state.scorching or state.pop_star or state.gummy_star or nil
return nil
