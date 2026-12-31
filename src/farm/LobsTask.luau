-- @module LobsTask: Catches enabled bee ability lobs in the current field by priority and distance
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local lobs = Modules.TrackedItemsStore().Items.Lob
local lobDefinitions = Modules.LobTokens()

local waitWhile = Modules.Services().WaitWhile
local farmParticle = Modules.MovementController().FarmParticle
local configValues = Modules.ConfigManager().Values

local getItemField = Modules.FieldResolver()
local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local iconToLobKey = {}
for _, lobDef in lobDefinitions do
	iconToLobKey[lobDef.Icon] = lobDef.Name:gsub(" ", "_"):lower()
end

tasks.Add("lobs", function(task)
	if not next(lobs) then
		tasks.EnabledTasks.lobs = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position

	local bestId
	local bestPos, bestDistSq
	local bestPrio = -1
	for id, lob in lobs do
		local lobKey = if lob.Icon then iconToLobKey[lob.Icon] else nil
		if not lobKey or not configValues[`lobs_{lobKey}`] then
			lobs[id] = nil
			continue
		end

		local lobPos = lob.Pos

		if getItemField(lobPos, lob, lobs, id) ~= fieldName then
			continue
		end

		local prioConfig = configValues[`lobs_{lobKey}_prio`]
		local prio = if type(prioConfig) == "number" then prioConfig else 0

		local dx = lobPos.X - rootPos.X
		local dz = lobPos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			prio < bestPrio
			or (prio == bestPrio and bestDistSq and distSq >= bestDistSq)
			or not isInRange(lobPos, task.Origin, task.Range)
			or task.Avoid and shouldAvoid(task.Avoid, rootPos, lobPos)
		then
			continue
		end

		bestId = id
		bestPos = lobPos
		bestPrio = prio
		bestDistSq = distSq
	end

	if bestPos and bestId then
		if not farmParticle(bestPos, 4, lobs, bestId) then
			return false
		end

		waitWhile(function()
			return not task.Cancelled and not task.Cancelled2 and bestId ~= nil and lobs[bestId] ~= nil
		end, 4)
	end

	return not task.Cancelled and not task.Cancelled2
end, { "NoFarm" })
return nil
