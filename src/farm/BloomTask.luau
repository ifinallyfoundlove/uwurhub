-- @module BloomTask: Farm task that prioritizes and targets blooms in the current field
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local taskState = Modules.QuestTracker().State.Tasks
local blooms = Modules.TrackedItemsStore().Items.Bloom
local configValues = Modules.ConfigManager().Values

local getFieldAtPosition = Modules.FieldResolver()
local shouldAvoid = Modules.PathAvoidanceCheck()

local function getBloomPriority(petals)
	if not petals or #petals == 0 then
		return 0
	end

	local bestPriority
	for _, petal in petals do
		local petalKey = string.lower(petal)
		if not configValues[`blooms_{petalKey}`] then
			continue
		end

		local rawPrio = configValues[`blooms_{petalKey}_prio`]
		local prio = if type(rawPrio) == "number" then rawPrio else 1

		if not bestPriority or prio > bestPriority then
			bestPriority = prio
		end
	end

	return bestPriority
end

taskManager.Add("blooms", function(taskArgs)
	if not next(blooms) then
		taskManager.EnabledTasks.blooms = nil
		return true
	end

	if not configValues.blooms and not taskState.Blooms then
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position
	local bestPos, bestDistSq
	local bestPriority = -1

	for bloomKey, bloomData in blooms do
		local bloomPos = bloomData.Position

		if getFieldAtPosition(bloomPos, bloomData, blooms, bloomKey) ~= fieldName then
			continue
		end

		local priority = getBloomPriority(bloomData.Petals)
		if not priority then
			continue
		end

		local dx = bloomPos.X - rootPos.X
		local dz = bloomPos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			priority < bestPriority
			or (priority == bestPriority and bestDistSq and distSq >= bestDistSq)
			or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, bloomPos)
		then
			continue
		end

		bestPos = bloomPos
		bestPriority = priority
		bestDistSq = distSq
	end

	if bestPos then
		taskArgs.Origin = bestPos
		taskArgs.Range = 25
	end

	return true
end, { "Avoid", "NoFarm", "Range", "Origin", "Passive" })

return nil
