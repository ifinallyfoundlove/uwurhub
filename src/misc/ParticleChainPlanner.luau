-- @module ParticleChainPlanner: Uses dynamic programming to plan optimal multi-catch chains for falling particles.
local playerState = Modules.SessionState()

local collectParticle = Modules.MoveToActiveTarget()
local getFieldOfItem = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local function getHorizontalDist(posA, posB)
	local dx, dz = posB.X - posA.X, posB.Z - posA.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function canCatchInTime(node, arrivalTime, requireNearEnd)
	return arrivalTime < node.ArriveTime and (not requireNearEnd or node.EndTime - arrivalTime <= 1)
end

local function isBetterChain(weightA, endTimeA, weightB, endTimeB)
	return weightA > weightB or (weightA == weightB and endTimeA < endTimeB)
end

-- getTarget(id, data) returns position, latest arrival time, and weight
return function(
	taskData,
	particles,
	fieldName,
	getTarget,
	radiusSq,
	checkRange,
	requireNearEnd,
	priority
)
	local collectRadius = math.sqrt(radiusSq)

	while not taskData.Cancelled and not taskData.Cancelled2 do
		local rootPos = playerState.Root.Position
		local walkSpeed = playerState.Humanoid.WalkSpeed

		local now = os.clock()
		local avoidMap = taskData.Avoid
		local candidates = {}

		for id, data in particles do
			local pos, arriveTime, weight = getTarget(id, data)
			if
				not pos
				or arriveTime <= now
				or (checkRange and not isWithinRange(pos, taskData.Origin, taskData.Range))
			then
				continue
			end

			if getFieldOfItem(pos, data, particles, id) == fieldName then
				candidates[#candidates + 1] = {
					Id = id,
					Pos = pos,
					Weight = weight,
					ArriveTime = arriveTime,
					EndTime = data.End,
				}
			end
		end

		local count = #candidates
		if count == 0 then
			return true
		end

		table.sort(candidates, function(nodeA, nodeB)
			return nodeA.EndTime < nodeB.EndTime
		end)

		local bestChainWeight, bestChainEndTime, bestStartArrival = 0, math.huge, math.huge

		local dpWeight = table.create(count, 0)
		local dpEndTime = table.create(count, 0)
		local bestNode

		for idx = count, 1, -1 do
			local currentNode = candidates[idx]
			local currentPos = currentNode.Pos

			local maxChainEndTime = currentNode.EndTime
			local maxChainWeight = currentNode.Weight

			if walkSpeed > 0 then
				for nextIdx = idx + 1, count do
					local nextNode = candidates[nextIdx]
					if nextNode.ArriveTime <= currentNode.EndTime then
						continue
					end

					local candidateWeight = currentNode.Weight + dpWeight[nextIdx]
					local candidateEndTime = dpEndTime[nextIdx]

					if not isBetterChain(candidateWeight, candidateEndTime, maxChainWeight, maxChainEndTime) then
						continue
					end

					local stepDist = getHorizontalDist(currentPos, nextNode.Pos)
					local nextArrival = currentNode.EndTime + stepDist / walkSpeed

					if
						not canCatchInTime(nextNode, nextArrival, requireNearEnd)
						or (avoidMap and shouldAvoid(avoidMap, currentPos, nextNode.Pos))
					then
						continue
					end

					maxChainWeight = candidateWeight
					maxChainEndTime = candidateEndTime
				end
			end

			dpWeight[idx] = maxChainWeight
			dpEndTime[idx] = maxChainEndTime

			if isBetterChain(bestChainWeight, bestChainEndTime, maxChainWeight, maxChainEndTime) then
				continue
			end

			local isTie = bestChainWeight == maxChainWeight and bestChainEndTime == maxChainEndTime
			local distFromPlayer = getHorizontalDist(rootPos, currentPos)

			local playerArrival = if distFromPlayer < collectRadius
				then now
				elseif walkSpeed > 0 then now + (distFromPlayer - collectRadius + 0.1) / walkSpeed
				else math.huge

			if
				not canCatchInTime(currentNode, playerArrival, requireNearEnd)
				or (isTie and playerArrival >= bestStartArrival)
				or (avoidMap and shouldAvoid(avoidMap, rootPos, currentPos))
			then
				continue
			end

			bestNode = currentNode
			bestChainWeight = maxChainWeight
			bestChainEndTime = maxChainEndTime
			bestStartArrival = playerArrival
		end

		if not bestNode then
			return true
		end

		if priority then
			taskData.Priority = priority
		end

		if not collectParticle(taskData, particles, bestNode.Id, bestNode.Pos, radiusSq, requireNearEnd) then
			return false
		end
	end

	return not taskData.Cancelled and not taskData.Cancelled2
end
