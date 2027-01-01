-- @module RedCannonTravel: Launches from the Red Cannon and steers/glides to a target position.
local playerState = Modules.SessionState()
local waitWhile = Modules.Services().WaitWhile
local useToy = Modules.ToyActivator()

local movement = Modules.Movement()
local horizontalDistanceSquared = movement.HorizontalDistanceSquared
local isStopped = movement.Stopped
local moveTowardFor = movement.MoveTowardFor
local waitUntilLanded = movement.WaitUntilLanded

return function(targetPos, flightWaitTime, steerDuration)
	if not useToy("Red Cannon") then
		return false
	end

	local character = playerState.Character
	local humanoid = playerState.Humanoid
	local root = playerState.Root

	if steerDuration == 0 then
		waitWhile(function()
			return horizontalDistanceSquared(root.Position, targetPos) > 16
				and not isStopped(humanoid)
		end, flightWaitTime)
	else
		task.wait(flightWaitTime)

		if isStopped(humanoid) then
			return false
		end

		humanoid.Jump = true
		humanoid.Jump = false
		humanoid.Jump = true
		humanoid.Jump = false

		if not moveTowardFor(humanoid, root, targetPos, steerDuration) then
			return false
		end

		humanoid.Jump = true
	end

	return waitUntilLanded(character, humanoid) and root.Position.Y >= targetPos.Y - 6
end
