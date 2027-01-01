-- @module PathNodeFinder: Finds unobstructed navigation nodes and checks map obstacles via raycasts.

local createKdTree = Modules.SpatialKdTree()

local defaultNodes = Modules.NavNodes()
local cachedDefaultTree

local obstacleInstances = {
	workspace.Map,
	workspace.Gates,
	workspace:FindFirstChild("Leaderboards"),
}

for _, descendant in workspace.Decorations:GetDescendants() do
	if descendant:IsA("Model") then
		table.insert(obstacleInstances, descendant)
	end
end

local obstacleRaycastParams = RaycastParams.new()
obstacleRaycastParams.IncludeInstances = obstacleInstances
obstacleRaycastParams.RespectCanCollide = true

local directObstacleInstances = table.clone(obstacleInstances)
for _, folderName in { "Toys", "Honeycombs", "HivePlatforms", "NPCs" } do
	local folder = workspace:FindFirstChild(folderName)
	if folder then
		table.insert(directObstacleInstances, folder)
	end
end

local directRaycastParams = RaycastParams.new()
directRaycastParams.IncludeInstances = directObstacleInstances
directRaycastParams.RespectCanCollide = true

local MAX_SEARCH_RADIUS = 100
local MAX_SEARCH_RADIUS_SQ = MAX_SEARCH_RADIUS * MAX_SEARCH_RADIUS

local function findClosestNodes(fromPos, toPos, nodes, excludedIds)
	if nodes == defaultNodes then
		local tree = cachedDefaultTree or createKdTree(defaultNodes)
		cachedDefaultTree = tree

		local startNodeId = tree(fromPos, MAX_SEARCH_RADIUS, obstacleRaycastParams, excludedIds)
		return startNodeId, if startNodeId and toPos then tree(toPos, nil, nil, excludedIds) else nil
	end

	local bestStartId
	local bestStartDistSq = MAX_SEARCH_RADIUS_SQ

	local bestEndId
	local bestEndDistSq = math.huge

	for nodeId, nodePos in nodes do
		if excludedIds and excludedIds[nodeId] then
			continue
		end

		local offset = nodePos - fromPos
		local distSq = offset:Dot(offset)

		if distSq < bestStartDistSq and not workspace:Raycast(fromPos, offset, obstacleRaycastParams) then
			bestStartId = nodeId
			bestStartDistSq = distSq
		end

		if toPos then
			local endOffset = toPos - nodePos
			local endDistSq = endOffset:Dot(endOffset)

			if endDistSq < bestEndDistSq then
				bestEndId = nodeId
				bestEndDistSq = endDistSq
			end
		end
	end

	return bestStartId, bestEndId
end

local function hasObstacle(fromPos, toPos)
	return workspace:Raycast(fromPos, toPos - fromPos, obstacleRaycastParams) ~= nil
end

local BODY_CLEARANCE = Vector3.new(3.2, 3.6, 2.0)
local TORSO_OFFSET = Vector3.new(0, 2.6, 0)
local GROUND_PROBE_UP = Vector3.new(0, 2.5, 0)
local GROUND_PROBE_DOWN = Vector3.new(0, -6.5, 0)

local function canWalkDirect(fromPos, toPos)
	if math.abs(toPos.Y - fromPos.Y) > 2.5 then
		return false
	end

	local flat = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	local dist = flat.Magnitude
	if dist < 2 then
		return true
	end
	if dist > 110 then
		return false
	end

	local origin = fromPos + TORSO_OFFSET
	local segment = toPos - fromPos
	if workspace:Raycast(origin, segment, directRaycastParams) then
		return false
	end

	local boxStart = CFrame.lookAlong(origin, flat.Unit)
	if workspace:Blockcast(boxStart, BODY_CLEARANCE, segment, directRaycastParams) then
		return false
	end

	local steps = math.max(1, math.ceil(dist / 6))
	for step = 1, steps - 1 do
		local sample = fromPos:Lerp(toPos, step / steps)
		local hit = workspace:Raycast(sample + GROUND_PROBE_UP, GROUND_PROBE_DOWN, directRaycastParams)
		if not hit or math.abs(hit.Position.Y - sample.Y) > 3.2 then
			return false
		end
	end

	return true
end

return {
	Find = findClosestNodes,
	HasObstacle = hasObstacle,
	CanWalkDirect = canWalkDirect,
}
