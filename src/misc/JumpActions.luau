-- @module JumpActions: Handles character reset, multi-jumping, and coconut jump movement.

local playerState = Modules.SessionState()

local services = Modules.Services()
local runService = services.RunService
local localPlayer = services.LocalPlayer

local movement = Modules.Movement()
local isStopped = movement.Stopped
local jump = movement.Jump

local function resetCharacter(_targetPos)
	playerState.Humanoid.Health = 0
	localPlayer.CharacterAdded:Wait()

	task.wait(1)
	return not isStopped(playerState.Humanoid)
end

local function jumpMoveTo(targetPos, isCoconut)
	local humanoid, root = playerState.Humanoid, playerState.Root
	local targetX, targetY, targetZ = targetPos.X, targetPos.Y, targetPos.Z + (if isCoconut then 10 else 0)
	local deadline = os.clock() + 2

	while not isStopped(humanoid) and os.clock() < deadline do
		local currentPos = root.Position
		local verticalDiff = math.abs(currentPos.Y - targetY)

		local deltaX = targetX - currentPos.X
		local deltaZ = targetZ - currentPos.Z
		local horizontalDistSq = deltaX * deltaX + deltaZ * deltaZ

		if
			isCoconut and verticalDiff < 2 and humanoid:GetState() == Enum.HumanoidStateType.Landed
			or not isCoconut and horizontalDistSq < 16
		then
			return true
		end

		if isCoconut or verticalDiff > 2 then
			jump()
		end

		humanoid:Move(Vector3.new(deltaX, 0, deltaZ).Unit, false)
		runService.PreRender:Wait()
	end

	return false
end

local function multiJump(targetPos)
	return jumpMoveTo(targetPos, false)
end

local function coconutJump(targetPos)
	return jumpMoveTo(targetPos, true)
end

return {
	Reset = resetCharacter,
	MultiJump = multiJump,
	CoconutJump = coconutJump,
}
