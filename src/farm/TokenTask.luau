-- @module TokenTask: Farm task that finds and collects the closest reachable field tokens
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local configState = Modules.ConfigManager().State
local isInOverlapZone = Modules.OverlapChecker()
local isWithinRange = Modules.WithinRangeXZ()
local farmParticle = Modules.MovementController().FarmParticle
local shouldAvoid = Modules.PathAvoidanceCheck()

local items = Modules.TrackedItemsStore().Items
local fieldItems = items.Field
local tokensIdMap = items.TokensIdMap

local function findBestToken(
	taskArgs,
	fieldData,
	bestDistSq,
	rootPos,
	walkSpeed,
	now
)
	local bestGroup
	local bestTokenId, bestTokenPos

	local ignoreOverlap = taskArgs.NoFarm
		or taskArgs.Avoid
		or not configState.balloons and not configState.marks

	local tokenGroups = {
		if taskArgs.LootOnly then fieldData.ItemToken else fieldData.Token,
	}

	local fallbackTreats = taskArgs.LootOnly and taskArgs.LootTreats == true
	if not fallbackTreats and (taskArgs.LootTreats or configState.honey_tokens) then
		table.insert(tokenGroups, fieldData.TreatToken)
	end

	local maxHeight = taskArgs.MaxHeight or 6

	local function scanGroups(groups)
		for _, tokenGroup in groups do
			for tokenId, tokenEntry in tokenGroup do
				local tokenPos = if typeof(tokenEntry) == "Vector3" then tokenEntry else tokenEntry.Pos

				if not taskArgs.IgnoreHeight and math.abs(tokenPos.Y - rootPos.Y) > maxHeight then
					continue
				end

				local dx = tokenPos.X - rootPos.X
				local dz = tokenPos.Z - rootPos.Z
				local distSq = dx * dx + dz * dz

				if
					bestDistSq and distSq >= bestDistSq
					or not isWithinRange(tokenPos, taskArgs.Origin, taskArgs.Range)
					or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, tokenPos)
				then
					continue
				end

				if ignoreOverlap or isInOverlapZone(tokenPos) then
					local tokenInfo = tokensIdMap[tokenId]
					if tokenInfo and tokenInfo.End - now - 0.5 < math.sqrt(distSq) / walkSpeed then
						continue
					end

					bestGroup = tokenGroup
					bestTokenId = tokenId
					bestTokenPos = tokenPos
					bestDistSq = distSq
				end
			end
		end
	end

	scanGroups(tokenGroups)
	-- In LootOnly mode, always collect all ItemTokens strictly before falling back to Treat/Honey tokens
	if fallbackTreats and not bestTokenPos then
		scanGroups({ fieldData.TreatToken })
	end

	if taskArgs.IgnorePrio or taskArgs.IgnorePrioBuff or taskArgs.IgnoreTokenLink then
		local priorityGroups = {}

		if not taskArgs.LootOnly then
			if taskArgs.IgnorePrio then
				table.insert(priorityGroups, fieldData.PriorityToken)
				table.insert(priorityGroups, fieldData.Sticker)
			end

			if taskArgs.IgnorePrio or taskArgs.IgnorePrioBuff then
				table.insert(priorityGroups, fieldData.BuffToken)
			end

			if taskArgs.IgnorePrio or taskArgs.IgnoreTokenLink then
				table.insert(priorityGroups, fieldData.TokenLink)
			end
		elseif taskArgs.IgnorePrio then
			table.insert(priorityGroups, fieldData.Sticker)
		end

		for _, tokenGroup in priorityGroups do
			for tokenId, tokenEntry in tokenGroup do
				local tokenPos = if typeof(tokenEntry) == "Vector3" then tokenEntry else tokenEntry.Pos

				if not taskArgs.IgnoreHeight and math.abs(tokenPos.Y - rootPos.Y) > maxHeight then
					continue
				end

				local dx = tokenPos.X - rootPos.X
				local dz = tokenPos.Z - rootPos.Z
				local distSq = dx * dx + dz * dz

				if
					bestDistSq and distSq >= bestDistSq
					or not isWithinRange(tokenPos, taskArgs.Origin, taskArgs.Range)
					or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, tokenPos)
				then
					continue
				end

				local tokenInfo = tokensIdMap[tokenId]
				if tokenInfo and tokenInfo.End - now - 0.5 < math.sqrt(distSq) / walkSpeed then
					continue
				end

				bestGroup = tokenGroup
				bestTokenId = tokenId
				bestTokenPos = tokenPos
				bestDistSq = distSq
			end
		end
	end

	return bestGroup, bestTokenId, bestTokenPos, bestDistSq
end

taskManager.Add("token", function(taskArgs)
	local root = playerState.Root
	local rootPos = root.Position

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local now = os.clock()

	local bestGroup
	local bestTokenId, bestTokenPos, bestDistSq

	if taskArgs.NoField then
		if taskArgs.OnlyNoneField then
			local fieldData = fieldItems.None
			if fieldData then
				bestGroup, bestTokenId, bestTokenPos, bestDistSq = findBestToken(taskArgs, fieldData, bestDistSq, rootPos, walkSpeed, now)
			end
		else
			for _, fieldData in fieldItems do
				local group, tokenId, tokenPos, distSq = findBestToken(taskArgs, fieldData, bestDistSq, rootPos, walkSpeed, now)

				if tokenPos then
					bestGroup, bestTokenId, bestTokenPos, bestDistSq = group, tokenId, tokenPos, distSq
				end
			end
		end
	else
		local fieldName = playerState.FieldName
		local fieldData = if fieldName then fieldItems[fieldName] else nil

		if not fieldData then
			return false
		end

		bestGroup, bestTokenId, bestTokenPos, bestDistSq = findBestToken(taskArgs, fieldData, bestDistSq, rootPos, walkSpeed, now)
	end

	if bestTokenPos and bestTokenId then
		farmParticle(bestTokenPos, 4, bestGroup, bestTokenId, true)
		return false
	end

	return true
end)

taskManager.EnabledTasks.token = true
return nil
