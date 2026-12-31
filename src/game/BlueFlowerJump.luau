-- @module BlueFlowerJump: Navigates across Blue Flower 5 (or its cleared spot) toward a target position.
local playerState = Modules.SessionState()

local movement = Modules.Movement()
local isStopped = movement.Stopped
local walkTo = movement.WalkTo
local jump = movement.Jump

local openPathApproachPos = Vector3.new(219, 4, 125)
local flowerApproachPos = Vector3.new(227, 4, 120)
local flowerHopPos = Vector3.new(219, 18, 132)

return function(targetPos)
	local humanoid, root = playerState.Humanoid, playerState.Root
	local blueFlower = workspace.Decorations.Misc:FindFirstChild("Blue Flower 5")

	if not walkTo(humanoid, root, if blueFlower then flowerApproachPos else openPathApproachPos, 2) then
		return false
	end

	task.wait(0.35)
	if isStopped(humanoid) then
		return false
	end
	jump()

	if blueFlower and not walkTo(humanoid, root, flowerHopPos, 2) then
		return false
	end

	return walkTo(humanoid, root, targetPos, 2)
end
