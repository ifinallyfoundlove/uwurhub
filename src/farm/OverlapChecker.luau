-- @module OverlapChecker: Tracks overlapping balloon and mark zones in the active field
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local configState = Modules.ConfigManager().State
local getFieldAtPosition = Modules.FieldResolver()

local items = Modules.TrackedItemsStore().Items
local balloons = items.Balloon
local marks = items.Mark

local balloonRadius = 10
local updateInterval = 0.25

local activeCluster
local cachedField
local nextUpdateTime = 0

local function getClosestClusterDistSq(origin, cluster)
	local minDistSq = math.huge
	local originX = origin.X
	local originZ = origin.Z

	for _, zone in cluster do
		local dx = zone.x - originX
		local dz = zone.z - originZ
		local distSq = dx * dx + dz * dz

		if distSq < minDistSq then
			minDistSq = distSq
		end
	end

	return minDistSq
end

local function addZone(zones, position, radius)
	local index = zones.count + 1
	zones.count = index
	zones.x[index] = position.X
	zones.z[index] = position.Z
	zones.r[index] = radius
	zones.counts[index] = 1
end

local function collectFieldZones(fieldName)
	local zones = {
		x = {},
		z = {},
		r = {},
		counts = {},
		count = 0,
	}

	if configState.balloons then
		for balloonKey, balloonData in balloons do
			local pos = balloonData.Body.Position
			if getFieldAtPosition(pos, balloonData, balloons, balloonKey) == fieldName then
				addZone(zones, pos, balloonRadius)
			end
		end
	end

	if configState.marks then
		for markKey, markData in marks do
			local pos = markData.Position
			if getFieldAtPosition(pos, markData, marks, markKey) == fieldName then
				addZone(zones, pos, markData.Radius)
			end
		end
	end

	return zones
end

local function buildCluster(zones, centerIndex, overlapCount)
	local xs, zs, radii = zones.x, zones.z, zones.r
	local centerX = xs[centerIndex]
	local centerZ = zs[centerIndex]
	local centerRadius = radii[centerIndex]

	local cluster = {
		{ x = centerX, z = centerZ, radius_sq = centerRadius * centerRadius },
	}

	if overlapCount <= 1 then
		return cluster
	end

	local clusterCount = 1
	for idx = 1, zones.count do
		if idx == centerIndex then
			continue
		end

		local dx = centerX - xs[idx]
		local dz = centerZ - zs[idx]
		local distSq = dx * dx + dz * dz

		local otherRadius = radii[idx]
		local combinedRadius = centerRadius + otherRadius

		if distSq < combinedRadius * combinedRadius then
			clusterCount += 1
			cluster[clusterCount] = { x = xs[idx], z = zs[idx], radius_sq = otherRadius * otherRadius }
		end
	end

	return cluster
end

local function findBestCluster(zones)
	local totalZones = zones.count
	if totalZones == 0 then
		return nil
	end

	local xs = zones.x
	local zs = zones.z
	local radii = zones.r
	local counts = zones.counts

	if totalZones == 1 then
		local radius = radii[1]
		return { { x = xs[1], z = zs[1], radius_sq = radius * radius } }
	end

	local maxOverlap = 0
	local bestIndex = 1
	local tieCount = 0

	for i = 1, totalZones do
		local x1 = xs[i]
		local z1 = zs[i]
		local r1 = radii[i]
		local count1 = counts[i]

		for j = i + 1, totalZones do
			local dx = x1 - xs[j]
			local dz = z1 - zs[j]
			local distSq = dx * dx + dz * dz
			local combinedRadius = r1 + radii[j]

			if distSq < combinedRadius * combinedRadius then
				count1 += 1
				counts[j] += 1
			end
		end

		counts[i] = count1

		if count1 > maxOverlap then
			maxOverlap = count1
			bestIndex = i
			tieCount = 1
		elseif count1 == maxOverlap then
			tieCount += 1
		end
	end

	if tieCount == 1 then
		return buildCluster(zones, bestIndex, maxOverlap)
	end

	local rootPos = playerState.Root.Position
	local bestDistSq = math.huge
	local bestCluster

	for idx = 1, totalZones do
		if counts[idx] ~= maxOverlap then
			continue
		end

		local candidateCluster = buildCluster(zones, idx, maxOverlap)
		local distSq = getClosestClusterDistSq(rootPos, candidateCluster)

		if not bestCluster or distSq < bestDistSq then
			bestDistSq = distSq
			bestCluster = candidateCluster
		end
	end

	return bestCluster
end

local function isInOverlapZone(position)
	if not activeCluster then
		return true
	end

	local posX = position.X
	local posZ = position.Z

	for _, zone in activeCluster do
		local dx = posX - zone.x
		local dz = posZ - zone.z

		if dx * dx + dz * dz < zone.radius_sq then
			return true
		end
	end

	return false
end

taskManager.Add("overlap", function()
	local fieldName = playerState.FieldName
	if not fieldName then
		cachedField = nil
		activeCluster = nil
		return false
	end

	local now = os.clock()
	if cachedField == fieldName and now < nextUpdateTime then
		return true
	end

	activeCluster = findBestCluster(collectFieldZones(fieldName))
	cachedField = fieldName

	nextUpdateTime = now + updateInterval
	return true
end, { "NoFarm" })

return isInOverlapZone
