-- @module TaskQueue: Priority queue and cancellation manager for main and farm tasks
local TaskPriorities = Modules.TaskPriorities()

local State = Modules.SessionState()
local context = State.Context

local queue = {}
local fallback = {}
local enabledTasks = {}
local priorities = {}

local function indexPriorities(names)
	local indexes = {}
	for i, name in names do
		indexes[name] = indexes[name] or i
	end
	return indexes
end

local farmPriorityIndex = indexPriorities(TaskPriorities.farm)
local mainPriorityIndex = indexPriorities(TaskPriorities.main)

local function binarySearchPriority(list, priority, high, insertAfterEqual)
	local low = 1

	while low <= high do
		local mid = bit32.rshift(low + high, 1)
		local entryPriority = list[mid].Priority

		if entryPriority < priority or (insertAfterEqual and entryPriority == priority) then
			low = mid + 1
		else
			high = mid - 1
		end
	end

	return low
end

local function addTask(name, fn, skipConditions)
	local farmIndex = farmPriorityIndex[name]
	local priority = farmIndex or mainPriorityIndex[name]
	local targetList = if farmIndex then fallback else queue

	priorities[name] = priority

	local entry = {
		Name = name,
		SkipConditions = skipConditions,
		Priority = priority,
		FN = fn,
	}

	local count = #targetList
	if count == 0 or targetList[count].Priority <= priority then
		targetList[count + 1] = entry
		return
	end

	local insertIndex = binarySearchPriority(targetList, priority, count - 1, true)
	table.insert(targetList, insertIndex, entry)
end

local function removeTask(name)
	local priority = priorities[name]
	if not priority then
		return
	end

	priorities[name] = nil
	local targetList = if farmPriorityIndex[name] then fallback else queue
	local startIndex = binarySearchPriority(targetList, priority, #targetList, false)

	for index = startIndex, #targetList do
		local entry = targetList[index]
		if entry.Priority ~= priority then
			break
		end

		if entry.Name == name then
			table.remove(targetList, index)
			break
		end
	end
end

local function setOrder(orderedNames)
	local requested = indexPriorities(orderedNames)
	local indices = {}
	local slotPriorities = {}
	local entriesByName = {}

	for index, entry in fallback do
		if requested[entry.Name] then
			table.insert(indices, index)
			table.insert(slotPriorities, entry.Priority)
			entriesByName[entry.Name] = entry
		end
	end

	local slotIndex = 0
	for _, name in orderedNames do
		local entry = entriesByName[name]
		if not entry then
			continue
		end

		slotIndex += 1
		entry.Priority = slotPriorities[slotIndex]
		priorities[entry.Name] = slotPriorities[slotIndex]
		fallback[indices[slotIndex]] = entry
	end
end

local function cancelTask(name, enabled, activeTask, flagKey, trackEnabled)
	if trackEnabled then
		enabledTasks[name] = enabled or nil
	end

	if not activeTask or context[flagKey] then
		return
	end

	local shouldCancel
	if enabled then
		local taskPriority = priorities[name]
		shouldCancel = if taskPriority then taskPriority <= activeTask.Priority else nil
	else
		shouldCancel = activeTask.Name == name and priorities[name] == activeTask.Priority
	end

	if shouldCancel then
		context[flagKey] = true
	end
end

local function cancelTask1(name)
	local task1 = State.Task1
	local taskPriority = priorities[name]

	if task1 and taskPriority and taskPriority < task1.Priority then
		context.Cancelled = true
	end
end

local NO_PRIO_CORE_TASKS = {
	convert = true,
	mask = true,
	move_to_field = true,
	avoid_mondo = true,
	avoid_snail = true,
	avoid_vicious = true,
	avoid_aphid = true,
	avoid_mobs = true,
	sprinklers = true,
	precise_avoid = true,
}

local function cancelTask2(name)
	if State.NoFarmPriority and not NO_PRIO_CORE_TASKS[name] then
		return
	end

	local task2 = State.Task2
	local taskPriority = priorities[name]

	if task2 and taskPriority and taskPriority < (context.Priority or task2.Priority) then
		context.Cancelled2 = true
	end
end

return {
	Queue = queue,
	Fallback = fallback,
	EnabledTasks = enabledTasks,
	Priorities = priorities,

	Add = addTask,
	Remove = removeTask,
	SetOrder = setOrder,

	Cancel = cancelTask,
	CancelTask1 = cancelTask1,
	CancelTask2 = cancelTask2,
}
