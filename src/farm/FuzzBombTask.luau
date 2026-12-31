-- @module FuzzBombTask: Farm task that collects fuzz bombs in the current field
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local getFieldAtPosition = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local fuzzBombs = Modules.TrackedItemsStore().Items.Fuzzbomb
local farmParticle = Modules.MovementController().FarmParticle

taskManager.Add("fuzz_bombs", function(taskArgs)
	if not next(fuzzBombs) then
		taskManager.EnabledTasks.fuzz_bombs = nil
		return true
	end

	local root = playerState.Root
	local rootPos = root.Position

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local closestKey
	local closestPlane, closestDistSq

	for bombKey, bombData in fuzzBombs do
		local planePos = bombData.Plane.Position

		if getFieldAtPosition(planePos, bombData, fuzzBombs, bombKey) ~= fieldName then
			continue
		end

		local dx = planePos.X - rootPos.X
		local dz = planePos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			closestDistSq and distSq >= closestDistSq
			or not isWithinRange(planePos, taskArgs.Origin, taskArgs.Range)
			or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, planePos)
		then
			continue
		end

		closestKey = bombKey
		closestPlane = bombData.Plane
		closestDistSq = distSq
	end

	return if closestPlane and closestKey
		then farmParticle(closestPlane, 2, fuzzBombs, closestKey, true, nil, true)
		else true
end, { "NoFarm" })

return nil
