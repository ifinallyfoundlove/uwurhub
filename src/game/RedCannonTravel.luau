-- @module RedCannonTravel: Launches from the Red Cannon and reliably opens/closes glider to steer to target
local playerState = Modules.SessionState()
local services = Modules.Services()
local waitWhile = services.WaitWhile
local preRender = services.RunService.PreRender
local useToy = Modules.ToyActivator()

local movement = Modules.Movement()
local horizontalDistanceSquared = movement.HorizontalDistanceSquared
local isStopped = movement.Stopped
local moveTowardFor = movement.MoveTowardFor
local waitUntilLanded = movement.WaitUntilLanded

local function setGliderState(humanoid, root, wantOpen, timeoutSec)
	local deadline = os.clock() + (timeoutSec or 0.5)
	while not isStopped(humanoid) and os.clock() < deadline do
		local isOpen = root:FindFirstChild("SteeringVelocity") ~= nil
		if isOpen == wantOpen then
			humanoid.Jump = false
			return true
		end
		humanoid.Jump = false
		preRender:Wait()
		if isStopped(humanoid) then
			return false
		end
		humanoid.Jump = true
		preRender:Wait()
	end
	humanoid.Jump = false
	return (root:FindFirstChild("SteeringVelocity") ~= nil) == wantOpen
end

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

		setGliderState(humanoid, root, true, 0.6)

		if not moveTowardFor(humanoid, root, targetPos, steerDuration) then
			setGliderState(humanoid, root, false, 0.3)
			return false
		end

		setGliderState(humanoid, root, false, 0.4)
	end

	return waitUntilLanded(character, humanoid) and root.Position.Y >= targetPos.Y - 6
end
