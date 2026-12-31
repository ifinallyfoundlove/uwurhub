-- @module Shutdown: Deactivates runtime state, disconnects signals, restores hooked functions, and clears UI
local state = Modules.SessionState()
local hookedFunctions = Modules.TrackedItemsStore().List

local connections = Modules.ConnectionManager()
local tasks = Modules.ThreadManager()

local services = Modules.Services()
local waitWhile = services.WaitWhile
local runService = services.RunService
local closeUi = Modules.WebSocketStub().Close

return function(screenGui)
	state.Active = false
	pcall(runService.Set3dRenderingEnabled, runService, true)
	closeUi()

	connections.DisconnectAll()
	tasks.CancelAll()

	local gyro = state.Gyro
	local root = state.Root

	if gyro then
		gyro:Destroy()
		state.Gyro = nil
	end

	if root then
		waitWhile(function()
			return root.AssemblyLinearVelocity.Magnitude > 0.1
		end, 2)
	end

	for hookedFn in hookedFunctions do
		restorefunction(hookedFn)
	end

	if _G.atlas == screenGui then
		_G.atlas = nil
	end
end
