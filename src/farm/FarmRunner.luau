-- @module FarmRunner: Executes main autofarm queue and fallback farming tasks
local configState = Modules.ConfigManager().State

local farmEngine = Modules.SessionState()
local context = farmEngine.Context

local taskRegistry = Modules.TaskQueue()
local enabledTasks = taskRegistry.EnabledTasks
local taskQueue = taskRegistry.Queue
local fallbackTasks = taskRegistry.Fallback

local isPlayerFrozen = Modules.GameBridge().IsPlayerFrozen
local threadManager = Modules.ThreadManager()
local connectionManager = Modules.ConnectionManager()

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local runService = services.RunService

local frameCount = 0
farmEngine.Frame = 0
connectionManager.Add("farm_frame", runService.PreRender:Connect(function()
	frameCount += 1
	farmEngine.Frame = frameCount
end))

local errorCooldown = 1
local lastErrorTimes = {}

local function hasSkipCondition(skipConditions)
	for _, condition in skipConditions do
		if context[condition] then
			return true
		end
	end

	return false
end

local function canRunFarm()
	return farmEngine.Active and configState.autofarm and farmEngine.Humanoid.Health > 0
end

local function runTask(taskObj, isFallback)
	if not isFallback then
		context.Cancelled = nil
	end
	context.Cancelled2 = nil

	if isFallback then
		farmEngine.Task2 = taskObj
		local movePriority = taskRegistry.Priorities.move_to_field

		if movePriority and taskObj.Priority > movePriority then
			farmEngine.Status = "farm"
		end
	else
		farmEngine.Task1 = taskObj
		farmEngine.Task2 = nil
	end

	local prevIdentity = getthreadidentity()

	local ok, result = xpcall(taskObj.FN, function(err)
		return debug.traceback(tostring(err), 2)
	end, context)

	setthreadidentity(prevIdentity)
	farmEngine.Status = nil

	if isFallback then
		farmEngine.Task2 = nil
		context.Priority = nil
	end

	if ok then
		return result
	end

	local now = os.clock()
	local lastLogged = lastErrorTimes[taskObj.Name]

	if not lastLogged or now - lastLogged >= errorCooldown then
		lastErrorTimes[taskObj.Name] = now

		local notifyOk, notifyErr = pcall(function()
			local notify = farmEngine.Notify
			notify(`Task Error: {taskObj.Name}`, tostring(result), { Type = "error", Persistent = true })
		end)

		if not notifyOk then
			warn("Task Error:", taskObj.Name, result, "(not shown:", notifyErr, ")")
		end
	end

	return nil
end

local noPrioCursor = 1

local function runFallbackTasks()
	if not farmEngine.NoFarmPriority then
		for _, taskObj in fallbackTasks do
			if not canRunFarm() or context.Cancelled or context.Cancelled2 then
				return false
			end

			if
				enabledTasks[taskObj.Name]
				and not (taskObj.SkipConditions and hasSkipCondition(taskObj.SkipConditions))
			then
				if not runTask(taskObj, true) or context.Cancelled or context.Cancelled2 then
					return false
				end
			end
		end

		return true
	end

	local splitPriority = taskRegistry.Priorities.precise_maintain or 0
	local rotating = {}

	for _, taskObj in fallbackTasks do
		if taskObj.Priority <= splitPriority then
			if not canRunFarm() or context.Cancelled or context.Cancelled2 then
				return false
			end

			if
				enabledTasks[taskObj.Name]
				and not (taskObj.SkipConditions and hasSkipCondition(taskObj.SkipConditions))
			then
				if not runTask(taskObj, true) or context.Cancelled or context.Cancelled2 then
					return false
				end
			end
		else
			table.insert(rotating, taskObj)
		end
	end

	local count = #rotating
	if count == 0 then
		return true
	end

	if noPrioCursor > count then
		noPrioCursor = 1
	end

	for offset = 0, count - 1 do
		if not canRunFarm() or context.Cancelled or context.Cancelled2 then
			return false
		end

		local idx = ((noPrioCursor + offset - 1) % count) + 1
		local taskObj = rotating[idx]

		if
			enabledTasks[taskObj.Name]
			and not (taskObj.SkipConditions and hasSkipCondition(taskObj.SkipConditions))
		then
			local ok = runTask(taskObj, true)
			if not ok or context.Cancelled or context.Cancelled2 then
				noPrioCursor = (idx % count) + 1
				return false
			end
		end
	end

	noPrioCursor = (noPrioCursor % count) + 1
	return true
end

local function farm(overrides)
	if context.Cancelled then
		return false
	end

	table.clear(context)

	if overrides then
		for key, value in overrides do
			context[key] = value
		end
	end

	return runFallbackTasks()
end

local function start()
	threadManager.Add("farm", function()
		local wasFarming = false
		while true do
			local startFrame = frameCount

			if farmEngine.Humanoid.Health == 0 then
				wasFarming = false
				task.wait(1)
				continue
			end

			if canRunFarm() then
				wasFarming = true
				table.clear(context)

				for _, taskObj in taskQueue do
					if not canRunFarm() then
						break
					end

					if
						enabledTasks[taskObj.Name]
						and (taskObj.Name == "menus" or not isPlayerFrozen())
						and not (taskObj.SkipConditions and hasSkipCondition(taskObj.SkipConditions))
					then
						local result = runTask(taskObj, false)
						if result == "farm" then
							runFallbackTasks()
						end
						farmEngine.Task1 = nil

						if not result or result == "farm" or context.Cancelled then
							break
						end
					end
				end

				if frameCount == startFrame then
					runService.PreRender:Wait()
				end
			else
				if wasFarming then
					wasFarming = false
					local hum = farmEngine.Humanoid
					local root = farmEngine.Root
					if hum then
						if root then
							hum:MoveTo(root.Position)
						end
						hum:Move(Vector3.zero, false)
					end
				end
				task.wait(0.05)
			end
		end
	end)
end

return {
	Farm = farm,
	Start = start,
}
