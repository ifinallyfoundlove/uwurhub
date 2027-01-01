-- @module TokenLinkTask: Collects the nearest reachable Token Link in the current field before expiry
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local farmParticle = Modules.MovementController().FarmParticle
local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local items = Modules.TrackedItemsStore().Items
local fieldItems = items.Field
local tokensIdMap = items.TokensIdMap

tasks.Add("token_link", function(task)
	local fieldName = playerState.FieldName
	local fieldData = if fieldName then fieldItems[fieldName] else nil
	local tokenLinks = if fieldData then fieldData.TokenLink else nil

	if not tokenLinks then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local now = os.clock()

	local bestId, bestPos
	local bestDistSq

	for id, pos in tokenLinks do
		if not task.IgnoreHeight and math.abs(pos.Y - rootPos.Y) > 6 then
			continue
		end

		local dx = pos.X - rootPos.X
		local dz = pos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			bestDistSq and distSq >= bestDistSq
			or task.XFlame and not isInRange(pos, task.Origin, task.Range)
			or task.Avoid and shouldAvoid(task.Avoid, rootPos, pos)
		then
			continue
		end

		local tokenInfo = tokensIdMap[id]
		if tokenInfo and tokenInfo.End - now - 0.5 < math.sqrt(distSq) / walkSpeed then
			continue
		end

		bestId = id
		bestPos = pos
		bestDistSq = distSq
	end

	if bestPos and bestId then
		farmParticle(bestPos, 4, tokenLinks, bestId, true)
		return false
	end

	return true
end, { "IgnoreTokenLink" })

tasks.EnabledTasks.token_link = true
return nil
