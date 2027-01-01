-- @module FlowerFarmTask: Registers the flower farming task with avoid-pathing and random field roaming
local taskQueue = Modules.TaskQueue()
local gameState = Modules.SessionState()

local isValidTarget = Modules.OverlapChecker()
local isInRange = Modules.WithinRangeXZ()
local pathIntersectsAvoid = Modules.PathAvoidanceCheck()
local waitWhile = Modules.Services().WaitWhile

local getAvoidGraph = Modules.FieldNavCache()
local getPath = Modules.Pathfinder_bO().GetPath
local farmParticle = Modules.MovementController().FarmParticle

local configState = Modules.ConfigManager().State
local MAX_ATTEMPTS = 100

taskQueue.Add("flower", function(taskContext)
	local fieldName = gameState.FieldName
	local fieldPosition = gameState.FieldPosition
	local fieldSize = gameState.FieldSize

	if not fieldName or not fieldPosition or not fieldSize then
		return false
	end

	local rootPosition = gameState.Root.Position
	local sizeX, sizeZ = fieldSize.X, fieldSize.Z

	local avoid = taskContext.Avoid
	if avoid and not taskContext.AvoidMobs then
		local avoidGraph = getAvoidGraph(fieldPosition, fieldSize, avoid)
		local pointIds = avoidGraph.PointIds
		local pointCount = #pointIds

		if pointCount > 0 then
			for _ = 1, MAX_ATTEMPTS do
				local waypoint = avoidGraph.Waypoints[pointIds[math.random(1, pointCount)]]
				local dx = waypoint.X - rootPosition.X
				local dz = waypoint.Z - rootPosition.Z
				local distSq = dx * dx + dz * dz

				if distSq < 36 or not isInRange(waypoint, taskContext.Origin, taskContext.Range) then
					continue
				end

				local path = getPath(rootPosition, waypoint, nil, nil, avoidGraph.Waypoints, avoidGraph.Connections)

				if taskContext.Cancelled or taskContext.Cancelled2 then
					return false
				end

				if not path then
					continue
				end

				for _, node in path do
					if not farmParticle(node.Position, 4) then
						return false
					end
				end

				return true
			end
		end
	else
		local maxRange = if taskContext.Origin then taskContext.Range else nil
		local maxRangeSq = if maxRange then maxRange * maxRange else math.huge

		local originPos = if maxRange then taskContext.Origin or rootPosition else rootPosition
		local skipTargetCheck = taskContext.NoFarm or avoid or not configState.balloons and not configState.marks
		local halfSizeX, halfSizeZ = sizeX / 2, sizeZ / 2

		for _ = 1, MAX_ATTEMPTS do
			local targetX = fieldPosition.X + math.random(-halfSizeX, halfSizeX)
			local targetZ = fieldPosition.Z + math.random(-halfSizeZ, halfSizeZ)

			local dx = targetX - originPos.X
			local dz = targetZ - originPos.Z
			local distSq = dx * dx + dz * dz

			if distSq > 36 and distSq < maxRangeSq then
				local targetPos = Vector3.new(targetX, fieldPosition.Y, targetZ)
				if avoid and pathIntersectsAvoid(avoid, rootPosition, targetPos) then
					continue
				end
				if skipTargetCheck or isValidTarget(targetPos) then
					return farmParticle(targetPos, 4)
				end
			end
		end
	end

	taskContext.Priority = taskQueue.Priorities.precise_avoid
	waitWhile(function()
		return not taskContext.Cancelled and not taskContext.Cancelled2
	end, 0.25)

	return true
end, { "SkipFlower" })

taskQueue.EnabledTasks.flower = true
return nil
