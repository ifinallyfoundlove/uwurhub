-- @module GliderNavigation: Optimizes routes with glider shortcuts and executes mid-air glider flights.

local playerState = Modules.SessionState()
local playerData = Modules.GameBridge()

local preRender = Modules.Services().RunService.PreRender
local setShiftLock = Modules.ShiftLock().ShiftLock

local movement = Modules.Movement()
local horizontalDistanceSquared = movement.HorizontalDistanceSquared
local isStopped = movement.Stopped

local GLIDE_SPEED = 70
local GLIDE_FALL_SPEED = 24
local MIN_OPEN_DELAY = 0.24
local TAKEOFF_TIMEOUT = 0.65
local GLIDE_TRANSITION_TIME = 0.11
local GLIDE_DECEL = 145
local MAX_STEP_HEIGHT = 3

local raycastParams = RaycastParams.new()
raycastParams.RespectCanCollide = true

local glideCooldownUntil = 0

local function horizontalDistance(posA, posB)
	return math.sqrt(horizontalDistanceSquared(posA, posB))
end

local function getGliderStats()
	if playerData.Cache().EquippedParachute ~= "Glider" then
		return nil
	end

	local humanoid = playerState.Humanoid
	local gravity = workspace.Gravity

	return {
		WalkSpeed = humanoid.WalkSpeed,
		JumpSpeed = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * gravity * humanoid.JumpHeight),
		Gravity = gravity,
		RootHeight = humanoid.HipHeight + playerState.Root.Size.Y / 2,
	}
end

local function updateRaycastParams()
	raycastParams.ExcludeInstances = { playerState.Character }
	raycastParams.CollisionGroup = playerState.Root.CollisionGroup
end

local function coastDistance(stats, duration)
	local decelTime = math.min(duration, math.max(GLIDE_SPEED - stats.WalkSpeed, 0) / GLIDE_DECEL)
	return GLIDE_SPEED * decelTime - GLIDE_DECEL / 2 * decelTime * decelTime + stats.WalkSpeed * (duration - decelTime)
end

local function fallTime(stats, dropHeight)
	local initialFallSpeed, gravity = GLIDE_FALL_SPEED, stats.Gravity
	return (math.sqrt(initialFallSpeed * initialFallSpeed + 2 * gravity * math.max(dropHeight, 0)) - initialFallSpeed) / gravity
end

local function computeFlight(stats, distance, heightDiff)
	local walkSpeed, jumpSpeed, gravity = stats.WalkSpeed, stats.JumpSpeed, stats.Gravity

	local apexTime = jumpSpeed / gravity
	local glideSlope = GLIDE_FALL_SPEED / GLIDE_SPEED
	local decelDuration = (GLIDE_SPEED - walkSpeed) / GLIDE_DECEL

	local openTime = MIN_OPEN_DELAY
	while true do
		local remainingDist = distance - walkSpeed * openTime
		if remainingDist <= 0 then
			return nil
		end

		local heightAboveTarget = jumpSpeed * openTime - gravity / 2 * openTime * openTime - heightDiff
		local verticalMargin = heightAboveTarget - remainingDist * glideSlope - 3

		if verticalMargin >= 0 then
			local coastTime = math.sqrt(verticalMargin / (gravity / 2 + glideSlope * GLIDE_DECEL / 2))

			if coastTime > decelDuration then
				local adjustedFallSpeed = GLIDE_FALL_SPEED - glideSlope * walkSpeed
				local extraCoastDist = coastDistance(stats, decelDuration) - walkSpeed * decelDuration

				local adjustedMargin = verticalMargin + glideSlope * extraCoastDist
				coastTime = (math.sqrt(adjustedFallSpeed * adjustedFallSpeed + 2 * gravity * adjustedMargin) - adjustedFallSpeed) / gravity
			end

			local coastDist = coastDistance(stats, coastTime)
			if coastDist < remainingDist then
				local glideDist = remainingDist - coastDist

				return {
					Time = openTime + GLIDE_TRANSITION_TIME + glideDist / GLIDE_SPEED + coastTime,
					OpenTime = openTime,
					CoastDistance = coastDist,
					CloseHeight = heightAboveTarget - glideDist * glideSlope,
				}
			end

			return nil
		end

		if openTime >= apexTime then
			return nil
		end

		openTime = math.min(openTime + 0.04, apexTime)
	end
end

local function findGround(position, maxDrop, rootHeight)
	local result = workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -maxDrop - rootHeight - 3, 0), raycastParams)
	return if result then Vector3.new(position.X, result.Position.Y + rootHeight, position.Z) else nil
end

local function hasClearFlight(startPos, targetPos, flight, stats)
	local direction = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z).Unit

	if not findGround(targetPos + direction * 6, MAX_STEP_HEIGHT, stats.RootHeight) then
		return false
	end

	local function jumpArcPos(elapsed)
		local offsetY = stats.JumpSpeed * elapsed - stats.Gravity / 2 * elapsed * elapsed
		return startPos + direction * stats.WalkSpeed * elapsed + Vector3.new(0, offsetY, 0)
	end

	local waypoints = {
		jumpArcPos(flight.OpenTime / 2),
		jumpArcPos(flight.OpenTime),
		targetPos - direction * flight.CoastDistance + Vector3.new(0, flight.CloseHeight, 0),
		targetPos + Vector3.yAxis,
	}

	local boxOrientation = CFrame.lookAlong(Vector3.zero, direction)
	local prevPos = startPos

	for _, waypoint in waypoints do
		local segment = waypoint - prevPos
		if
			workspace:Raycast(prevPos, segment, raycastParams)
			or workspace:Blockcast(boxOrientation + prevPos, Vector3.new(3, 4, 3), segment, raycastParams)
		then
			return false
		end

		prevPos = waypoint
	end

	return true
end

local function findLedgeEdge(highPos, lowPos, stats)
	local maxDrop = highPos.Y - lowPos.Y + MAX_STEP_HEIGHT
	local flatTarget = Vector3.new(lowPos.X, highPos.Y, lowPos.Z)
	local lowAlpha, highAlpha = 0, 1

	for _ = 1, 4 do
		local midAlpha = (lowAlpha + highAlpha) / 2
		local groundPos = findGround(highPos:Lerp(flatTarget, midAlpha), maxDrop, stats.RootHeight)

		if groundPos and highPos.Y - groundPos.Y < MAX_STEP_HEIGHT then
			lowAlpha = midAlpha
		else
			highAlpha = midAlpha
		end
	end

	return highPos:Lerp(flatTarget, lowAlpha)
end

local function appendNode(nodes, position, usable, pathIndex, stats)
	local prevNode = nodes[#nodes]
	if prevNode then
		local prevPos = prevNode.Position
		local isDrop = prevPos.Y - position.Y > MAX_STEP_HEIGHT
		local segmentDist = if isDrop then horizontalDistance(prevPos, position) else (position - prevPos).Magnitude
		prevNode.WalkTime = segmentDist / stats.WalkSpeed
	end

	table.insert(nodes, {
		Position = position,
		Usable = usable,
		PathIndex = pathIndex,
		WalkTime = 0,
	})
end

local function sampleSegment(nodes, fromPos, toPos, stats)
	local topY = math.max(fromPos.Y, toPos.Y)
	local maxDrop = math.abs(fromPos.Y - toPos.Y) + MAX_STEP_HEIGHT

	local steps = math.ceil(horizontalDistance(fromPos, toPos) / 5)
	local lastGround = fromPos

	for step = 1, steps do
		local interpPos = fromPos:Lerp(toPos, step / steps)
		local probePos = Vector3.new(interpPos.X, topY, interpPos.Z)
		local groundPos = if step == steps then toPos else findGround(probePos, maxDrop, stats.RootHeight)

		if groundPos and lastGround.Y - groundPos.Y > MAX_STEP_HEIGHT then
			local ledgePos = findLedgeEdge(lastGround, groundPos, stats)

			if horizontalDistance(lastGround, ledgePos) > 1 then
				appendNode(nodes, ledgePos, true, nil, stats)
			end
		end

		if step < steps then
			appendNode(nodes, groundPos or interpPos, groundPos ~= nil, nil, stats)
			lastGround = groundPos or lastGround
		end
	end
end

local function planOptimalGlides(nodes, stats)
	local nodeCount = #nodes
	local glideTargets = {}

	local minTimeFrom = {
		[nodeCount] = 0,
	}

	local candidates = {}
	for i = nodeCount - 1, 1, -1 do
		local startNode = nodes[i]
		local startPos = startNode.Position
		local bestTime = startNode.WalkTime + minTimeFrom[i + 1]

		if startNode.Usable then
			table.clear(candidates)
			local walkDist = 0

			for j = i + 1, nodeCount do
				walkDist += nodes[j - 1].WalkTime * stats.WalkSpeed
				if walkDist > 400 then
					break
				end

				if not nodes[j].Usable then
					continue
				end

				local endPos = nodes[j].Position
				local horizDist = horizontalDistance(startPos, endPos)
				local suffixTime = minTimeFrom[j] + 0.15

				if horizDist / GLIDE_SPEED + MIN_OPEN_DELAY + GLIDE_TRANSITION_TIME + suffixTime >= bestTime then
					continue
				end

				local flight = computeFlight(stats, horizDist, endPos.Y - startPos.Y)
				if flight and flight.Time + suffixTime < bestTime then
					table.insert(candidates, { Landing = j, TotalTime = flight.Time + suffixTime, Flight = flight })
				end
			end

			table.sort(candidates, function(left, right)
				return left.TotalTime < right.TotalTime
			end)

			for candidateIndex = 1, math.min(#candidates, 12) do
				local candidate = candidates[candidateIndex]

				if hasClearFlight(startPos, nodes[candidate.Landing].Position, candidate.Flight, stats) then
					bestTime = candidate.TotalTime
					glideTargets[i] = candidate.Landing
					break
				end
			end
		end

		minTimeFrom[i] = bestTime
	end

	return glideTargets
end

local function emitSegmentRoute(outputRoute, rawRoute, nodes, stats)
	local glideTargets = planOptimalGlides(nodes, stats)
	local index = 1

	while index <= #nodes do
		local landingIndex = glideTargets[index]

		if landingIndex then
			table.insert(outputRoute, { Position = nodes[index].Position, Label = "" })
			table.insert(outputRoute, { Position = nodes[landingIndex].Position, Label = "Glide" })
			index = landingIndex
		else
			index += 1
			local nextNode = nodes[index]

			if nextNode and nextNode.PathIndex then
				table.insert(outputRoute, rawRoute[nextNode.PathIndex])
			end
		end
	end
end

local function getRoute(startPos, rawRoute)
	local stats = getGliderStats()
	if not stats or stats.WalkSpeed <= 0 or GLIDE_SPEED <= stats.WalkSpeed or os.clock() < glideCooldownUntil then
		return rawRoute
	end

	updateRaycastParams()
	local outputRoute = {}
	local segmentNodes = {}

	local function addGroundNode(position, pathIndex, previousPos)
		local groundPos = findGround(position, MAX_STEP_HEIGHT, stats.RootHeight)
		local resolvedPos = groundPos or position

		if previousPos then
			sampleSegment(segmentNodes, previousPos, resolvedPos, stats)
		end

		appendNode(segmentNodes, resolvedPos, groundPos ~= nil, pathIndex, stats)
		return resolvedPos
	end

	local prevPos = addGroundNode(startPos)

	for pathIndex, waypoint in rawRoute do
		local label = waypoint.Label

		if label == "" then
			prevPos = addGroundNode(waypoint.Position, pathIndex, prevPos)
		elseif label == "Jump" or label == "Jump1" then
			prevPos = addGroundNode(waypoint.Position, pathIndex)
		else
			emitSegmentRoute(outputRoute, rawRoute, segmentNodes, stats)
			table.insert(outputRoute, waypoint)

			segmentNodes = {}
			prevPos = addGroundNode(waypoint.Position)
		end
	end

	emitSegmentRoute(outputRoute, rawRoute, segmentNodes, stats)
	return outputRoute
end

local function waitUntilRunning(humanoid, timeout)
	local deadline = os.clock() + timeout

	while not isStopped(humanoid) and os.clock() < deadline do
		if humanoid:GetState() == Enum.HumanoidStateType.Running then
			return true
		end
		preRender:Wait()
	end

	return false
end

local function setGliderEquipped(humanoid, root, active)
	humanoid.Jump = false
	if (root:FindFirstChild("SteeringVelocity") ~= nil) == active then
		return true
	end

	humanoid.Jump = true
	return false
end

local function waitForFlight(humanoid, root, targetPos, stats)
	local startPos = root.Position
	local deadline = os.clock() + 1

	while not isStopped(humanoid) and os.clock() < deadline and horizontalDistanceSquared(startPos, root.Position) < 36 do
		local currentPos = root.Position
		local flight = computeFlight(stats, horizontalDistance(currentPos, targetPos), targetPos.Y - currentPos.Y)

		if flight and hasClearFlight(currentPos, targetPos, flight, stats) then
			return flight
		end

		local toTarget = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
		if toTarget.Magnitude < 4 then
			break
		end

		humanoid:Move(toTarget.Unit, false)
		preRender:Wait()
	end

	return nil
end

local function executeGlide(humanoid, root, targetPos, stats, flight)
	local startTime = os.clock()
	local deadline = startTime + flight.Time + 2

	local startPos = root.Position
	local moveDir = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z).Unit

	local openTime = flight.OpenTime
	local shouldOpen, isOpen, shouldClose, isClosed = false, false, false, false
	local airborne, pressed = false, false
	movement.Jump()

	while os.clock() < deadline do
		if isStopped(humanoid) then
			humanoid.Jump = false
			return false
		end

		local currentPos = root.Position
		local toTarget = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)

		local elapsed = os.clock() - startTime

		if humanoid.FloorMaterial == Enum.Material.Air then
			airborne = true
		elseif elapsed > (if airborne then MIN_OPEN_DELAY else TAKEOFF_TIMEOUT) then
			break
		end

		local distance = toTarget.Magnitude
		local moveDirection = if distance > 0 then toTarget.Unit else Vector3.zero
		humanoid:Move(if distance > 1 then moveDirection else Vector3.zero, false)

		if not isOpen and airborne then
			if not shouldOpen and elapsed >= openTime then
				shouldOpen = root.CFrame.LookVector:Dot(moveDirection) > 0.97
			end

			if shouldOpen or (not pressed and elapsed < MIN_OPEN_DELAY) then
				pressed = true
				isOpen = setGliderEquipped(humanoid, root, true)
			end
		elseif isOpen and not isClosed then
			if not shouldClose then
				local dropDuration = fallTime(stats, currentPos.Y - targetPos.Y)
				shouldClose = toTarget:Dot(moveDir) <= coastDistance(stats, dropDuration)
			end

			if shouldClose then
				isClosed = setGliderEquipped(humanoid, root, false)
			end
		end

		preRender:Wait()
	end

	humanoid.Jump = false

	if not isOpen and os.clock() - startTime > openTime + 0.5 then
		glideCooldownUntil = os.clock() + 30
	end

	return waitUntilRunning(humanoid, 2) and movement.WalkTo(humanoid, root, targetPos, 4, false)
end

local function glide(targetPos)
	local humanoid, root = playerState.Humanoid, playerState.Root
	local stats = getGliderStats()

	if not waitUntilRunning(humanoid, 2) then
		return false
	end

	updateRaycastParams()
	local flight = if stats then waitForFlight(humanoid, root, targetPos, stats) else nil

	if not stats or not flight then
		return movement.WalkTo(humanoid, root, targetPos, 4, false)
	end

	return executeGlide(humanoid, root, targetPos, stats, flight)
end

local function glideOnly(targetPos)
	local humanoid, root = playerState.Humanoid, playerState.Root
	local stats = getGliderStats()

	if not stats or not setShiftLock(false) or not waitUntilRunning(humanoid, 2) then
		return false
	end

	updateRaycastParams()
	local groundTarget = findGround(targetPos, MAX_STEP_HEIGHT, stats.RootHeight)
	local flight = if groundTarget then waitForFlight(humanoid, root, groundTarget, stats) else nil

	if not groundTarget or not flight then
		return false
	end

	return executeGlide(humanoid, root, groundTarget, stats, flight) and math.abs(root.Position.Y - groundTarget.Y) < MAX_STEP_HEIGHT
end

return {
	GetRoute = getRoute,
	Glide = glide,
	GlideOnly = glideOnly,
}
