-- @module PrioTokenTask: Collects stickers, priority tokens, and expiring buff tokens in the current field
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local farmParticle = Modules.MovementController().FarmParticle
local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()
local getBuffTile = Modules.GameBridge().GetBuffTile

local items = Modules.TrackedItemsStore().Items
local fieldItems = items.Field
local tokensIdMap = items.TokensIdMap

tasks.Add("prio_token", function(task)
	local fieldName = playerState.FieldName
	local fieldData = if fieldName then fieldItems[fieldName] else nil

	if not fieldData then
		return false
	end

	local root = playerState.Root
	local rootPos = root.Position

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local now = os.clock()

	local bestTable
	local bestId, bestPos, bestDistSq

	local stickers = fieldData.Sticker
	for id, pos in stickers do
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

		bestTable = stickers
		bestId = id
		bestPos = pos
		bestDistSq = distSq
	end

	local lootOnly = task.LootOnly
	local priorityTokens = fieldData.PriorityToken
	local itemTokens = fieldData.ItemToken

	for id, pos in priorityTokens do
		if lootOnly and not itemTokens[id] then
			continue
		end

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

		bestTable = priorityTokens
		bestId = id
		bestPos = pos
		bestDistSq = distSq
	end

	if not task.IgnorePrioBuff then
		local buffTokens = fieldData.BuffToken
		local bestBuffRatio, bestBuffDistSq

		local serverTime = workspace:GetServerTimeNow()
		local maxDistSq = bestDistSq

		for id, buffToken in buffTokens do
			local pos = buffToken.Pos
			if not task.IgnoreHeight and math.abs(pos.Y - rootPos.Y) > 6 then
				continue
			end

			local dx = pos.X - rootPos.X
			local dz = pos.Z - rootPos.Z
			local distSq = dx * dx + dz * dz

			if maxDistSq and distSq >= maxDistSq then
				continue
			end

			local buffTile = getBuffTile(buffToken.Name)
			local remaining = if buffTile then (buffTile.TimerDur - (serverTime - buffTile.TimerStart)) else 0
			local ratio = if buffTile then (remaining / buffTile.TimerDur) else 0

			if
				remaining > 4
				or bestBuffRatio and ratio > bestBuffRatio
				or bestBuffRatio and ratio == bestBuffRatio and bestBuffDistSq and distSq >= bestBuffDistSq
				or not isInRange(pos, task.Origin, task.Range)
				or task.Avoid and shouldAvoid(task.Avoid, rootPos, pos)
			then
				continue
			end

			local tokenInfo = tokensIdMap[id]
			if tokenInfo and tokenInfo.End - now - 0.5 < math.sqrt(distSq) / walkSpeed then
				continue
			end

			bestBuffRatio = ratio
			bestBuffDistSq = distSq

			bestTable = buffTokens
			bestId = id
			bestPos = pos
			bestDistSq = distSq
		end
	end

	if bestPos and bestId then
		farmParticle(bestPos, 4, bestTable, bestId, true)
		return false
	end

	return true
end, { "IgnorePrio" })

tasks.EnabledTasks.prio_token = true
return nil
