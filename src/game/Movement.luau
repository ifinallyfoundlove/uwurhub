-- @module Movement: Character movement, jumping, stuck detection, and route walking helpers
local State = Modules.SessionState()
local context = State.Context

local Services = Modules.Services()
local UserInputService = Services.UserInputService
local Heartbeat = Services.RunService.Heartbeat
local PreRender = Services.RunService.PreRender

local function inAir(character, humanoid)
	if humanoid.Jump then
		return true
	end

	local humanoidState = humanoid:GetState()
	return humanoidState == Enum.HumanoidStateType.Jumping
		or humanoidState == Enum.HumanoidStateType.Freefall
		or humanoidState == Enum.HumanoidStateType.Landed
		or character:FindFirstChild("Glider") ~= nil
end

local function horizontalDistanceSquared(posA, posB)
	local dx, dz = posB.X - posA.X, posB.Z - posA.Z
	return dx * dx + dz * dz
end

local function isStopped(humanoid)
	return humanoid.Health == 0 or context.Cancelled == true
end

local function jump()
	local disabledConnections = {}
	for _, connection in getconnections(UserInputService.JumpRequest) do
		table.insert(disabledConnections, connection)
		connection:Disable()
	end

	State.Humanoid.Jump = true
	for _, connection in disabledConnections do
		connection:Enable()
	end
end

local function waitUntilLanded(character, humanoid)
	local deadline = os.clock() + 4

	while not isStopped(humanoid) and os.clock() < deadline do
		if not inAir(character, humanoid) then
			return true
		end

		Heartbeat:Wait()
	end

	return false
end

local function moveTowardFor(humanoid, rootPart, targetPos, duration)
	local targetX, targetZ = targetPos.X, targetPos.Z

	while not isStopped(humanoid) do
		local currentPos = rootPart.Position
		local dx, dz = targetX - currentPos.X, targetZ - currentPos.Z

		if dx * dx + dz * dz < 16 or duration <= 0 then
			return true
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		duration -= PreRender:Wait()
	end

	return false
end

local MAX_STUCK_TICKS = 6

local function walkTo(
	humanoid,
	rootPart,
	targetPos,
	reachRadius,
	checkY,
	referencePos,
	referenceY,
	checkCancel2
)
	local reachRadiusSq = reachRadius * reachRadius
	local hasTimeout = not referenceY and not checkCancel2
	local targetX, targetY, targetZ = targetPos.X, targetPos.Y, targetPos.Z
	local elapsed, stuckTime, stuckTicks = 0, 0, 0
	local lastPos = rootPart.Position
	local currentPos = lastPos

	while not isStopped(humanoid) and not (checkCancel2 and context.Cancelled2) do
		local dx, dz = targetX - currentPos.X, targetZ - currentPos.Z
		local dy = if checkY then targetY - currentPos.Y else 0
		local horizDistSq = dx * dx + dz * dz

		if horizDistSq + dy * dy < reachRadiusSq then
			return true
		end

		if referencePos and referenceY and referenceY > currentPos.Y + 2 then
			if horizDistSq > horizontalDistanceSquared(currentPos, referencePos) then
				return true
			end
		end

		if (hasTimeout and elapsed >= 6) or (stuckTime > 0.1 and stuckTicks >= MAX_STUCK_TICKS) or horizDistSq == 0 then
			break
		end

		humanoid:Move(Vector3.new(dx, 0, dz).Unit, false)
		local dt = PreRender:Wait()
		elapsed += dt

		currentPos = rootPart.Position
		if elapsed > 0.2 and (currentPos - lastPos).Magnitude < 0.1 then
			stuckTime += dt
			stuckTicks += 1

			if not hasTimeout and stuckTime > 0.1 and stuckTicks >= MAX_STUCK_TICKS then
				break
			end
		else
			lastPos = currentPos
			stuckTime, stuckTicks = 0, 0
		end
	end

	return false
end

local function walkRoute(
	humanoid,
	rootPart,
	targetPos,
	referencePos,
	referenceY,
	radius
)
	radius = radius or 4
	local reached = walkTo(humanoid, rootPart, targetPos, radius, false, referencePos, referenceY)
	local failedJumps = 0

	for _ = 1, 12 do
		local startY = rootPart.Position.Y
		if reached or failedJumps >= 3 or isStopped(humanoid) or targetPos.Y < startY + 3 then
			break
		end

		jump()
		reached = walkTo(humanoid, rootPart, targetPos, radius, false, referencePos, referenceY)
		failedJumps = if rootPart.Position.Y > startY + 1 then 0 else failedJumps + 1
	end

	return reached
end

return {
	InAir = inAir,
	HorizontalDistanceSquared = horizontalDistanceSquared,
	Stopped = isStopped,
	Jump = jump,
	WaitUntilLanded = waitUntilLanded,

	MoveTowardFor = moveTowardFor,
	WalkTo = walkTo,
	WalkRoute = walkRoute,
}
