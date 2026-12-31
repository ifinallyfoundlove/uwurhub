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

local function isBetterChain(countA, endTimeA, countB, endTimeB)
	return countA > countB or (countA == countB and endTimeA < endTimeB)
end

return function(
	taskData,
	particles,
	fieldName,
	fallDuration,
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

		for pos, data in particles do
			local arriveTime = math.min(data.Start + fallDuration, data.End)
			if arriveTime <= now or (checkRange and not isWithinRange(pos, taskData.Origin, taskData.Range)) then
				continue
			end

			if getFieldOfItem(pos, data, particles, pos) == fieldName then
				candidates[#candidates + 1] = { Pos = pos, ArriveTime = arriveTime, EndTime = data.End }
			end
		end

		table.sort(candidates, function(nodeA, nodeB)
			return nodeA.EndTime < nodeB.EndTime
		end)

		local count = #candidates
		local bestChainCount, bestChainEndTime, bestStartArrival = 0, math.huge, math.huge

		local dpCount = table.create(count, 1)
		local dpEndTime = table.create(count, 0)
		local bestPos

		for idx = count, 1, -1 do
			local currentNode = candidates[idx]
			local currentPos = currentNode.Pos

			local maxChainEndTime = currentNode.EndTime
			local maxChainCount = 1

			if walkSpeed > 0 then
				for nextIdx = idx + 1, count do
					local nextNode = candidates[nextIdx]
					if nextNode.ArriveTime <= currentNode.EndTime then
						continue
					end

					local candidateCount = 1 + dpCount[nextIdx]
					local candidateEndTime = dpEndTime[nextIdx]

					if not isBetterChain(candidateCount, candidateEndTime, maxChainCount, maxChainEndTime) then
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

					maxChainCount = candidateCount
					maxChainEndTime = candidateEndTime
				end
			end

			dpCount[idx] = maxChainCount
			dpEndTime[idx] = maxChainEndTime

			if isBetterChain(bestChainCount, bestChainEndTime, maxChainCount, maxChainEndTime) then
				continue
			end

			local isTie = bestChainCount == maxChainCount and bestChainEndTime == maxChainEndTime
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

			bestPos = currentPos
			bestChainCount = maxChainCount
			bestChainEndTime = maxChainEndTime
			bestStartArrival = playerArrival
		end

		if not bestPos then
			return true
		end

		if priority then
			taskData.Priority = priority
		end

		if not collectParticle(taskData, particles, bestPos, radiusSq, requireNearEnd) then
			return false
		end
	end

	return true
end
