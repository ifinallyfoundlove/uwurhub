-- @module FarmPrioritySync: Syncs farm_priorities config changes to task order and cancels conflicting secondary tasks
local configManager = Modules.ConfigManager()
local taskScheduler = Modules.TaskQueue()

local gameState = Modules.SessionState()
local parseList = Modules.FarmPriorities().Parse

local OVERLAP_TASKS = {
	token = true,
	leaves = true,
	flower = true,
}

local function updateFarmPriorities(rawPriorities)
	if type(rawPriorities) ~= "string" then
		return
	end

	local priorityOrder = {}
	local insertedOverlap = false

	for _, taskName in parseList(rawPriorities) do
		if not insertedOverlap and OVERLAP_TASKS[taskName] then
			table.insert(priorityOrder, "overlap")
			insertedOverlap = true
		end

		table.insert(priorityOrder, taskName)
	end

	taskScheduler.SetOrder(priorityOrder)

	local secondaryTask = gameState.Task2
	if secondaryTask and table.find(priorityOrder, secondaryTask.Name) then
		gameState.Context.Cancelled2 = true
	end
end

local function updateNoFarmPriority(enabled)
	gameState.NoFarmPriority = enabled == true
	if gameState.Task2 then
		gameState.Context.Cancelled2 = true
	end
end

configManager.OnChange("farm_priorities", updateFarmPriorities)
configManager.OnChange("no_farm_priority", updateNoFarmPriority)
updateFarmPriorities(configManager.State.farm_priorities)
updateNoFarmPriority(configManager.State.no_farm_priority)

return nil
