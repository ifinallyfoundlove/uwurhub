-- @module ThreadManager: Named coroutine lifecycle manager with error reporting
local State = Modules.SessionState()
local threads = {}

local function cancelThread(name)
	local thread = threads[name]
	if thread then
		pcall(task.cancel, thread)
		threads[name] = nil
	end
end

local function addThread(name, fn)
	cancelThread(name)

	local thread = coroutine.create(function()
		local savedIdentity = getthreadidentity()

		local success, errTrace = xpcall(function()
			fn()
			return nil
		end, function(err)
			return debug.traceback(tostring(err), 2)
		end)

		setthreadidentity(savedIdentity)

		if threads[name] == coroutine.running() then
			threads[name] = nil
		end

		if not success then
			local notify = State.Notify
			notify(`Task Failed`, `{name}: {errTrace}`, { Type = "error", Persistent = true })
		end
	end)

	threads[name] = thread
	task.spawn(thread)
end

local function getThread(name)
	return threads[name]
end

local function cancelAllThreads()
	for name in threads do
		cancelThread(name)
	end
end

return {
	Add = addThread,
	Get = getThread,
	Cancel = cancelThread,
	CancelAll = cancelAllThreads,
}
