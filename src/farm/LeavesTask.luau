-- @module LeavesTask: Farm task that collects rustling leaves in the current field
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local leaves = Modules.TrackedItemsStore().Items.Leaves
local configState = Modules.ConfigManager().State

local farmParticle = Modules.MovementController().FarmParticle
local runService = Modules.Services().RunService

local isInOverlapZone = Modules.OverlapChecker()
local isWithinRange = Modules.WithinRangeXZ()

local getFieldAtPosition = Modules.FieldResolver()
local shouldAvoid = Modules.PathAvoidanceCheck()

taskManager.Add("leaves", function(taskArgs)
	if not next(leaves) then
		taskManager.EnabledTasks.leaves = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position

	local closestLeaf
	local closestPos, closestDistSq

	local ignoreOverlap = taskArgs.NoFarm
		or taskArgs.Avoid
		or not configState.balloons and not configState.marks

	for leafObj, leafData in leaves do
		local leafPos = leafObj.Position

		if getFieldAtPosition(leafPos, leafData, leaves, leafObj) ~= fieldName then
			continue
		end

		local dx = leafPos.X - rootPos.X
		local dz = leafPos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			closestDistSq and distSq >= closestDistSq
			or not isWithinRange(leafPos, taskArgs.Origin, taskArgs.Range)
			or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, leafPos)
		then
			continue
		end

		if ignoreOverlap or isInOverlapZone(leafPos) then
			closestLeaf = leafObj
			closestPos = leafPos
			closestDistSq = distSq
		end
	end

	if not closestPos then
		return true
	end

	if not farmParticle(closestPos, 4, leaves, closestLeaf) then
		return false
	end

	while not taskArgs.Cancelled and not taskArgs.Cancelled2 and closestLeaf and leaves[closestLeaf] do
		runService.Heartbeat:Wait()
	end

	return true
end, { "NoFarm" })

return nil
