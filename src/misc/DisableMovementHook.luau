-- @module DisableMovementHook: Hooks CameraTools.DisablePlayerMovement to cancel active automation context
local context = Modules.SessionState().Context
local hookedList = Modules.TrackedItemsStore().List

local disablePlayerMovement = Modules.GameBridge().CameraTools.DisablePlayerMovement
local originalDisableMovement

local function onDisablePlayerMovement()
	context.Cancelled = true
	return originalDisableMovement()
end

if disablePlayerMovement then
	originalDisableMovement = hookfunction(disablePlayerMovement, newcclosure(onDisablePlayerMovement))
	hookedList[disablePlayerMovement] = true
end

return nil
