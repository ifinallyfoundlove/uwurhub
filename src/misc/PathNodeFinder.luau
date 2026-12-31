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

return {
	Find = findClosestNodes,
	HasObstacle = hasObstacle,
}
