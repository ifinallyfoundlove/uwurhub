-- @module DropActions: Handles drop, Tunnel Bear ledge descent, and night jump transitions.

local playerState = Modules.SessionState()
local forwardOffset = Vector3.new(0, 0, 2)

local movement = Modules.Movement()
local isStopped = movement.Stopped
local moveTowardFor = movement.MoveTowardFor
local jump = movement.Jump
local waitUntilLanded = movement.WaitUntilLanded

local function dropWait(_targetPos)
	task.wait(0.5)
	return waitUntilLanded(playerState.Character, playerState.Humanoid)
end

local function tunnelBearDrop(targetPos)
	task.wait(0.2)
	local humanoid, root = playerState.Humanoid, playerState.Root
	return moveTowardFor(humanoid, root, targetPos, 0.2) and moveTowardFor(humanoid, root, targetPos + forwardOffset, 0.2)
end

local function nightJump(targetPos)
	local character, humanoid, root = playerState.Character, playerState.Humanoid, playerState.Root
	task.wait(0.25)

	if isStopped(humanoid) then
		return false
	end

	jump()
	return moveTowardFor(humanoid, root, targetPos, 1) and waitUntilLanded(character, humanoid)
end

return {
	DropWait = dropWait,
	TunnelBearDrop = tunnelBearDrop,
	Night = nightJump,
}
