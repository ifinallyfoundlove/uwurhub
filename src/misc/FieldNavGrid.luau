-- @module FieldNavGrid: Generates a 2D navigation waypoint grid and adjacency graph over a field while excluding avoid zones.
local GRID_STEP = 3
local BRIDGE_DIST_SQ = (GRID_STEP * 2) ^ 2
local HEIGHT_OFFSET = 1

local function connectNodes(connections, nodeA, nodeB)
	connections[nodeA][nodeB] = ""
	connections[nodeB][nodeA] = ""
end

local function computeGridAxis(centerCoord, totalSpan)
	local adjustedSpan = if totalSpan > GRID_STEP then totalSpan - GRID_STEP else totalSpan
	local intervals = adjustedSpan // GRID_STEP
	local startCoord = centerCoord - (intervals * GRID_STEP) * 0.5
	return startCoord, intervals + 1
end

local function isPointBlocked(obstacles, point)
	local px, py, pz = point.X, point.Y, point.Z

	for _, obstacle in obstacles do
		local dx = obstacle.X - px
		local dy = obstacle.Y - py
		local dz = obstacle.Z - pz

		if dx * dx + dy * dy + dz * dz < obstacle.RadiusSquared then
			return true
		end
	end

	return false
end

return function(fieldPosition, fieldSize, avoidMap)
	local startX, countX = computeGridAxis(fieldPosition.X, fieldSize.X)
	local startZ, countZ = computeGridAxis(fieldPosition.Z, fieldSize.Z)
	local gridY = math.floor(fieldPosition.Y - fieldSize.Y * 0.5 + HEIGHT_OFFSET)

	local waypoints = {}
	local connections = {}

	local grid = {}
	local obstacles = {}

	if avoidMap then
		for target, radius in avoidMap do
			local pos = if typeof(target) == "Vector3" then target else target.Position

			table.insert(obstacles, {
				X = pos.X,
				Y = pos.Y,
				Z = pos.Z,
				RadiusSquared = radius * radius,
			})
		end
	end

	local hasObstacles = #obstacles > 0
	local nextNodeId = 1

	for ix = 1, countX do
		local posX = math.floor(startX + GRID_STEP * (ix - 1))
		local row = {}

		for iz = 1, countZ do
			local posZ = math.floor(startZ + GRID_STEP * (iz - 1))
			local point = Vector3.new(posX, gridY, posZ)

			if not hasObstacles or not isPointBlocked(obstacles, point) then
				local nodeId = nextNodeId
				nextNodeId += 1

				waypoints[nodeId] = point
				connections[nodeId] = {}
				row[iz] = nodeId
			end
		end

		grid[ix] = row
	end

	for ix = 1, countX do
		local prevRow = grid[ix - 1]
		local currRow = grid[ix]
		local nextRow = grid[ix + 1]

		for iz = 1, countZ do
			local nodeId = currRow[iz]
			if not nodeId then
				continue
			end

			local upId = currRow[iz + 1]
			if upId then
				connectNodes(connections, nodeId, upId)
			end

			if nextRow then
				local rightId = nextRow[iz]
				if rightId then
					connectNodes(connections, nodeId, rightId)
				end

				local diagUpRightId = nextRow[iz + 1]
				if diagUpRightId then
					connectNodes(connections, nodeId, diagUpRightId)
				end
			end

			if prevRow then
				local diagUpLeftId = prevRow[iz + 1]
				if diagUpLeftId then
					connectNodes(connections, nodeId, diagUpLeftId)
				end
			end
		end
	end

	local borderNodes = {}
	local borderCount = 0

	for ix = 1, countX do
		local row = grid[ix]
		local isOuterX = ix == 1 or ix == countX

		for iz = 1, countZ do
			local nodeId = row[iz]
			if not nodeId then
				continue
			end

			if not next(connections[nodeId]) then
				waypoints[nodeId] = nil
				connections[nodeId] = nil
			elseif isOuterX or iz == 1 or iz == countZ then
				borderCount += 1
				borderNodes[borderCount] = nodeId
			end
		end
	end

	for idxA = 1, borderCount - 1 do
		local nodeA = borderNodes[idxA]
		local adjA = connections[nodeA]
		local posA = waypoints[nodeA]
		local ax, ay, az = posA.X, posA.Y, posA.Z

		for idxB = idxA + 1, borderCount do
			local nodeB = borderNodes[idxB]

			if not adjA[nodeB] then
				local posB = waypoints[nodeB]
				local dx = posB.X - ax
				local dy = posB.Y - ay
				local dz = posB.Z - az

				if dx * dx + dy * dy + dz * dz < BRIDGE_DIST_SQ then
					connectNodes(connections, nodeA, nodeB)
				end
			end
		end
	end

	return waypoints, connections
end
