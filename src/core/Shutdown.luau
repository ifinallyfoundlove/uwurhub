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
	state.Context.Cancelled = true
	pcall(runService.Set3dRenderingEnabled, runService, true)
	local coreGui = services.CoreGui
	local overlayParent = if gethui then gethui() else coreGui
	local afkOverlay = overlayParent and overlayParent:FindFirstChild("uwurhubAfkOverlay")
	if afkOverlay then
		pcall(afkOverlay.Destroy, afkOverlay)
	end
	if setfpscap then
		pcall(setfpscap, 999)
	end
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

	if _G.uwurhub == screenGui then
		_G.uwurhub = nil
	end
end
