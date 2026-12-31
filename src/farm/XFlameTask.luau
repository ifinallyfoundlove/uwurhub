-- @module XFlameTask: Farms X-Flame / Scorching Star flames and maintains Precision stacks in the active field.
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local items = Modules.TrackedItemsStore().Items
local flames = items.Flame

local getFieldOfItem = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local state = Modules.ConfigManager().State
local getBuffInfo = Modules.GameBridge().GetBuffInfo
local farmParticle = Modules.MovementController().FarmParticle

local FLAME_RADIUS = 15
local FLAME_RADIUS_SQ = FLAME_RADIUS * FLAME_RADIUS

taskManager.Add("xflame", function(taskData)
	local fieldName = playerState.FieldName
	local fieldPosition = playerState.FieldPosition
	local fieldSize = playerState.FieldSize

	if not fieldName or not fieldPosition or not fieldSize then
		return false
	end

	local _, scorchingCount = getBuffInfo("Scorching Star Aura")
	if not scorchingCount or (state.scorching_score ~= 0 and scorchingCount > state.scorching_score) then
		return true
	end

	local precisionStart, precisionStacks = getBuffInfo("Precision")
	local needsPrecisionRefresh = precisionStart
		and state.precise
		and precisionStacks == 10
		and workspace:GetServerTimeNow() - precisionStart > 40

	if needsPrecisionRefresh then
		if taskManager.EnabledTasks.precise then
			local preciseTargets = items.Precise
			local preciseCollected = items.PreciseCollected

			if not next(preciseTargets) then
				taskManager.EnabledTasks.precise_avoid = nil
				taskManager.EnabledTasks.precise_maintain = nil
				taskManager.EnabledTasks.precise = nil
			else
				local walkSpeed = playerState.Humanoid.WalkSpeed
				local rootPos = playerState.Root.Position

				local bestId
				local bestPos, bestDistSq

				for targetId, target in preciseTargets do
					if target.Touched or target.Field ~= fieldName or preciseCollected[targetId] then
						continue
					end

					local targetPos = target.Position
					local dx = targetPos.X - rootPos.X
					local dz = targetPos.Z - rootPos.Z
					local distSq = dx * dx + dz * dz

					if target.End - os.clock() - 0.5 < math.sqrt(distSq) / walkSpeed then
						continue
					end

					if (bestDistSq and distSq >= bestDistSq) or (taskData.Avoid and shouldAvoid(taskData.Avoid, rootPos, targetPos)) then
						continue
					end

					bestId = targetId
					bestPos = targetPos
					bestDistSq = distSq
				end

				if bestPos then
					farmParticle(bestPos, 6, preciseTargets, bestId, nil, true)
					return false
				end
			end
		end

		local fieldItems = items.Field[fieldName]
		if not fieldItems then
			return false
		end

		local buffTokens = fieldItems.BuffToken
		local rootPos = playerState.Root.Position

		local bestTokenId
		local bestTokenPos, bestTokenDistSq

		for tokenId, token in buffTokens do
			local tokenPos = token.Pos
			if token.Name ~= "Precision" or (not taskData.IgnoreHeight and math.abs(tokenPos.Y - rootPos.Y) > 6) then
				continue
			end

			local dx = tokenPos.X - rootPos.X
			local dz = tokenPos.Z - rootPos.Z
			local distSq = dx * dx + dz * dz

			if (bestTokenDistSq and distSq >= bestTokenDistSq) or (taskData.Avoid and shouldAvoid(taskData.Avoid, rootPos, tokenPos)) then
				continue
			end

			bestTokenId = tokenId
			bestTokenPos = tokenPos
			bestTokenDistSq = distSq
		end

		if bestTokenPos and not farmParticle(bestTokenPos, 4, buffTokens, bestTokenId, true) then
			return true
		end
	end

	local validFlames = {}

	for flamePos, flameData in flames do
		if getFieldOfItem(flamePos, flameData, flames, flamePos) ~= fieldName
			or not isWithinRange(flamePos, taskData.Origin, taskData.Range)
		then
			continue
		end

		validFlames[flamePos] = true
	end

	local rootPos = playerState.Root.Position
	local rootY = rootPos.Y

	local halfWidth = fieldSize.X * 0.5
	local halfDepth = fieldSize.Z * 0.5

	local bestCount = 0
	local bestSpot, bestDistSum

	for gridX = fieldPosition.X - halfWidth, fieldPosition.X + halfWidth, 3 do
		for gridZ = fieldPosition.Z - halfDepth, fieldPosition.Z + halfDepth, 3 do
			local count = 0
			local distSum = 0

			for flamePos in validFlames do
				local dx = flamePos.X - gridX
				local dz = flamePos.Z - gridZ
				local distSq = dx * dx + dz * dz

				if distSq <= FLAME_RADIUS_SQ then
					count += 1
					distSum += distSq
				end
			end

			if
				(count > bestCount or (bestDistSum and count == bestCount and count > 0 and distSum < bestDistSum))
				and not (taskData.Avoid and shouldAvoid(taskData.Avoid, rootPos, Vector3.new(gridX, rootY, gridZ)))
			then
				bestDistSum = distSum
				bestCount = count
				bestSpot = Vector3.new(gridX, 0, gridZ)
			end
		end
	end

	return if bestSpot then farmParticle(bestSpot, 5) else true
end, { "NoFarm" })

return nil
