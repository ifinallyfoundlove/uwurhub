-- @module Pathfinder: Runs A* or Dijkstra pathfinding over the navigation node graph.
local playerState = Modules.SessionState()
local calculateEdgeCost = Modules.TransportDuration()

local function isHigherPriority(nodeA, nodeB)
	return nodeA.Priority < nodeB.Priority or (nodeA.Priority == nodeB.Priority and nodeA.Serial < nodeB.Serial)
end

local function heapSiftUp(heap, node)
	local index = node.Index

	while index > 1 do
		local parentIndex = index // 2
		local parentNode = heap[parentIndex]

		if not isHigherPriority(node, parentNode) then
			break
		end

		heap[index] = parentNode
		parentNode.Index = index
		index = parentIndex
	end

	heap[index] = node
	node.Index = index
end

local function heapPop(heap)
	local topNode = heap[1]
	local lastNode = table.remove(heap)
	local heapSize = #heap

	if heapSize > 0 and lastNode then
		local index = 1

		while index * 2 <= heapSize do
			local childIndex = index * 2
			if childIndex < heapSize and isHigherPriority(heap[childIndex + 1], heap[childIndex]) then
				childIndex += 1
			end

			local childNode = heap[childIndex]
			if not isHigherPriority(childNode, lastNode) then
				break
			end

			heap[index] = childNode
			childNode.Index = index
			index = childIndex
		end

		heap[index] = lastNode
		lastNode.Index = index
	end

	return topNode
end

local function buildPath(
	nodeRecords,
	positions,
	startSerial,
	goalSerial,
	destinationPos,
	shouldPrependStart
)
	local waypoints = {}
	local currentSerial = goalSerial
	local currentRecord = nodeRecords[currentSerial]

	while currentRecord do
		local parentSerial = currentRecord.Parent
		if not parentSerial then
			break
		end

		local waypoint = {
			Position = positions[currentSerial],
			Label = currentRecord.Label,
		}

		currentSerial = parentSerial
		currentRecord = nodeRecords[currentSerial]
		waypoints[#waypoints + 1] = waypoint
	end

	local waypointCount = #waypoints
	for i = 1, waypointCount // 2 do
		local swapIndex = waypointCount - i + 1
		waypoints[i], waypoints[swapIndex] = waypoints[swapIndex], waypoints[i]
	end

	local finalWaypoint = {
		Position = destinationPos,
		Label = "",
	}

	waypoints[waypointCount + 1] = finalWaypoint

	local firstWaypoint = waypoints[1]
	if firstWaypoint and (firstWaypoint.Label ~= "" or (shouldPrependStart and shouldPrependStart(firstWaypoint.Position))) then
		local startWaypoint = {
			Position = positions[startSerial],
			Label = "",
		}

		table.insert(waypoints, 1, startWaypoint)
	end

	return waypoints
end

return function(
	positions,
	adjacencyList,
	startSerial,
	goalSerial,
	_startPos,
	destinationPos,
	specialEdges,
	blockedGraph,
	shouldPrependStart
)
	local blockedEdges = if blockedGraph then blockedGraph.Edges else nil
	local blockedNodes = if blockedGraph then blockedGraph.Nodes else nil

	if blockedNodes and (blockedNodes[startSerial] or blockedNodes[goalSerial]) then
		return nil
	end

	local goalPos = positions[goalSerial]
	local walkSpeed = if specialEdges and playerState.Humanoid then math.max(playerState.Humanoid.WalkSpeed, 16) else 16

	local startRecord = {
		Serial = startSerial,
		Cost = 0,
		Heuristic = 0,
		Priority = 0,
		Index = 1,
		Label = "",
	}

	local openHeap = { startRecord }
	local nodeRecords = { [startSerial] = startRecord }

	while #openHeap > 0 do
		local currentRecord = heapPop(openHeap)
		local currentSerial = currentRecord.Serial

		if currentSerial == goalSerial then
			return buildPath(nodeRecords, positions, startSerial, currentSerial, destinationPos, shouldPrependStart)
		end

		currentRecord.Index = 0
		local neighbors = adjacencyList[currentSerial]
		local blockedNeighbors = if blockedEdges then blockedEdges[currentSerial] else nil

		if not neighbors then
			continue
		end

		local currentPos = positions[currentSerial]
		local specialNeighbors = if specialEdges then specialEdges[currentSerial] else nil

		for neighborSerial, edgeLabel in neighbors do
			if (blockedNeighbors and blockedNeighbors[neighborSerial]) or (blockedNodes and blockedNodes[neighborSerial]) then
				continue
			end

			local neighborRecord = nodeRecords[neighborSerial]
			local neighborPos = positions[neighborSerial]

			if (neighborRecord and neighborRecord.Index == 0) or not neighborPos then
				continue
			end

			local edgeCost = (neighborPos - currentPos).Magnitude
			if specialNeighbors and specialNeighbors[neighborSerial] == edgeLabel then
				edgeCost = calculateEdgeCost(edgeLabel, edgeCost, walkSpeed)
			end

			local tentativeCost = currentRecord.Cost + edgeCost

			if neighborRecord then
				if tentativeCost >= neighborRecord.Cost then
					continue
				end

				neighborRecord.Cost = tentativeCost
				neighborRecord.Priority = tentativeCost + neighborRecord.Heuristic
				neighborRecord.Parent = currentSerial
				neighborRecord.Label = edgeLabel
				heapSiftUp(openHeap, neighborRecord)
			else
				local heuristic = if specialEdges then 0 else (neighborPos - goalPos).Magnitude

				local newRecord = {
					Serial = neighborSerial,
					Cost = tentativeCost,
					Heuristic = heuristic,
					Priority = tentativeCost + heuristic,
					Index = #openHeap + 1,
					Parent = currentSerial,
					Label = edgeLabel,
				}

				nodeRecords[neighborSerial] = newRecord
				heapSiftUp(openHeap, newRecord)
			end
		end
	end

	return nil
end
