-- @module FieldNavCache: Caches generated field navigation grids and invalidates when field bounds or avoid targets move.
local buildNavGrid = Modules.FieldNavGrid()

local cachedNavData

local function isCacheValid(cache, fieldPosition, fieldSize, avoidMap)
	if cache.FieldPosition ~= fieldPosition or cache.FieldSize ~= fieldSize then
		return false
	end

	local avoidCount = 0

	if avoidMap then
		for target, radius in avoidMap do
			avoidCount += 1

			if
				cache.Avoid[target] ~= radius
				or (typeof(target) ~= "Vector3" and cache.Positions[target] ~= target.Position)
			then
				return false
			end
		end
	end

	return avoidCount == cache.AvoidCount
end

return function(fieldPosition, fieldSize, avoidMap)
	local cached = cachedNavData
	if cached and isCacheValid(cached, fieldPosition, fieldSize, avoidMap) then
		return cached
	end

	local trackedPositions = {}
	local avoidCount = 0

	if avoidMap then
		for target in avoidMap do
			avoidCount += 1
			if typeof(target) ~= "Vector3" then
				trackedPositions[target] = target.Position
			end
		end
	end

	local waypoints, connections = buildNavGrid(fieldPosition, fieldSize, avoidMap)
	local pointIds = {}

	for pointId in waypoints do
		table.insert(pointIds, pointId)
	end

	local navData = {
		FieldPosition = fieldPosition,
		FieldSize = fieldSize,
		Avoid = if avoidMap then table.clone(avoidMap) else {},
		Positions = trackedPositions,
		AvoidCount = avoidCount,
		Waypoints = waypoints,
		Connections = connections,
		PointIds = pointIds,
	}

	cachedNavData = navData
	return navData
end
