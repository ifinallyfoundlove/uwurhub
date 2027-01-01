-- @module DropActions: Handles drop, Tunnel Bear ledge descent, and night jump transitions.

local playerState = Modules.SessionState()
local preRender = Modules.Services().RunService.PreRender
local forwardOffset = Vector3.new(0, 0, 2)

local movement = Modules.Movement()
local isStopped = movement.Stopped
local moveTowardFor = movement.MoveTowardFor
local jump = movement.Jump
local waitUntilLanded = movement.WaitUntilLanded
local horizontalDistanceSquared = movement.HorizontalDistanceSquared

local edgeParams = RaycastParams.new()
edgeParams.RespectCanCollide = true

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
	edgeParams.ExcludeInstances = { character }

	local endTime = os.clock() + 1
	local dt = 1 / 60

	while not isStopped(humanoid) and os.clock() < endTime do
		local pos = root.Position
		local offset = Vector3.new(targetPos.X - pos.X, 0, targetPos.Z - pos.Z)

		if offset.Magnitude < 4 then
			return true
		end

		local dir = offset.Unit
		humanoid:Move(dir, false)

		if humanoid.FloorMaterial == Enum.Material.Air then
			break
		end

		local lookahead = math.max(0.1, humanoid.WalkSpeed * math.min(dt, 0.05))
		local edgePos = pos + dir * lookahead

		if not workspace:Raycast(edgePos, Vector3.new(0, -6, 0), edgeParams) then
			break
		end

		dt = preRender:Wait()
	end

	if isStopped(humanoid) then
		return false
	end

	local dist = math.sqrt(horizontalDistanceSquared(root.Position, targetPos))
	local duration = math.max(1, dist / math.max(humanoid.WalkSpeed, 1) + 0.5)

	jump()
	return moveTowardFor(humanoid, root, targetPos, duration)
		and waitUntilLanded(character, humanoid)
		and horizontalDistanceSquared(root.Position, targetPos) <= 12 * 12
		and root.Position.Y >= targetPos.Y - 6
end

return {
	DropWait = dropWait,
	TunnelBearDrop = tunnelBearDrop,
	Night = nightJump,
}
