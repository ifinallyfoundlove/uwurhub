-- @module PetalsTask: Collects petal tokens in the current field ordered by color priority and distance
local taskQueue = Modules.TaskQueue()
local configValues = Modules.ConfigManager().Values
local playerState = Modules.SessionState()

local macroTasks = Modules.QuestTracker().State.Tasks
local fieldItems = Modules.TrackedItemsStore().Items.Field
local farmParticle = Modules.MovementController().FarmParticle

local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

taskQueue.Add("petals", function(task)
	local forcePetals = macroTasks.Petals
	if not configValues.petals and not forcePetals then
		return true
	end

	local fieldName = playerState.FieldName
	local fieldData = if fieldName then fieldItems[fieldName] else nil
	local petals = if fieldData then fieldData.Petal else nil

	if not petals then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position

	local bestKey
	local bestPos, bestDistSq
	local bestPrio = -1

	for pos, petal in petals do
		local color = if petal.Color then string.lower(petal.Color) else nil
		if color and not forcePetals and not configValues[`petals_{color}`] then
			continue
		end

		local prioConfig = if color then configValues[`petals_{color}_prio`] else nil
		local prio = if type(prioConfig) == "number" then prioConfig else 0

		local dx = pos.X - rootPos.X
		local dz = pos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			prio < bestPrio
			or (prio == bestPrio and bestDistSq and distSq >= bestDistSq)
			or not isInRange(pos, task.Origin, task.Range)
			or task.Avoid and shouldAvoid(task.Avoid, rootPos, pos)
		then
			continue
		end

		bestKey = pos
		bestPos = pos
		bestPrio = prio
		bestDistSq = distSq
	end

	return if bestPos and bestKey then farmParticle(bestPos, 5, petals, bestKey, true) else true
end, { "NoFarm" })
return nil
