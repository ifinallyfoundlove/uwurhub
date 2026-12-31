-- @module SpatialKdTree: Builds a 3D KD-tree for nearest-node queries with optional raycast and exclusion filters.

local function buildTree(points)
	local count = #points
	if count == 0 then
		return nil
	end

	if count == 1 then
		return { Entry = points[1], Axis = "X" }
	end

	local firstPos = points[1].Position
	local minBound, maxBound = firstPos, firstPos

	for index = 2, count do
		local pos = points[index].Position
		minBound = minBound:Min(pos)
		maxBound = maxBound:Max(pos)
	end

	local span = maxBound - minBound
	local axis = if span.X >= span.Y and span.X >= span.Z then "X" elseif span.Y >= span.Z then "Y" else "Z"

	table.sort(points, function(left, right)
		return left.Position[axis] < right.Position[axis]
	end)

	local midIndex = (count + 1) // 2
	local leftPoints = {}
	local rightPoints = {}

	table.move(points, 1, midIndex - 1, 1, leftPoints)
	table.move(points, midIndex + 1, count, 1, rightPoints)

	return {
		Entry = points[midIndex],
		Axis = axis,
		Left = buildTree(leftPoints),
		Right = buildTree(rightPoints),
	}
end

local function searchNearest(node, queryPos, bestId, bestDistSq, raycastParams, excludedIds)
	local entry, axis = node.Entry, node.Axis
	local nearBranch, farBranch = node.Left, node.Right

	local axisDelta = (queryPos)[axis] - (entry).Position[axis]
	local axisDistSq = axisDelta * axisDelta

	if axisDelta > 0 then
		nearBranch, farBranch = farBranch, nearBranch
	end

	if nearBranch then
		bestId, bestDistSq = searchNearest(nearBranch, queryPos, bestId, bestDistSq, raycastParams, excludedIds)
	end

	if not (axisDistSq <= bestDistSq) then
		return bestId, bestDistSq
	end

	local offset = entry.Position - queryPos
	local distSq = offset:Dot(offset)
	if
		distSq < bestDistSq
		and not (excludedIds and excludedIds[entry.Id])
		and not (raycastParams and workspace:Raycast(queryPos, offset, raycastParams))
	then
		bestId, bestDistSq = entry.Id, distSq
	end

	if farBranch and axisDistSq <= bestDistSq then
		return searchNearest(farBranch, queryPos, bestId, bestDistSq, raycastParams, excludedIds)
	end

	return bestId, bestDistSq
end

return function(positionsById)
	local points = {}
	for id, position in positionsById do
		points[#points + 1] = { Id = id, Position = position }
	end

	local root = buildTree(points)
	return function(queryPos, maxDistance, raycastParams, excludedIds)
		if not root then
			return nil
		end

		local maxDist = maxDistance or math.huge
		return (searchNearest(root, queryPos, nil, maxDist * maxDist, raycastParams, excludedIds))
	end
end
