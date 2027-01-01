-- @module FlameTask: Farm task that moves to optimal positions overlapping field flames
local taskQueue = Modules.TaskQueue()
local playerState = Modules.SessionState()

local flames = Modules.TrackedItemsStore().Items.Flame
local configState = Modules.ConfigManager().State

local getFieldAtPosition = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local getBuffInfo = Modules.GameBridge().GetBuffInfo
local farmParticle = Modules.MovementController().FarmParticle

local flameRadius = 15
local flameRadiusSq = flameRadius * flameRadius

taskQueue.Add("flames", function(taskArgs)
	if not next(flames) then
		taskQueue.EnabledTasks.flames = nil
		return true
	end

	local fieldName = playerState.FieldName
	local fieldPos = playerState.FieldPosition
	local fieldSize = playerState.FieldSize

	if not fieldName or not fieldPos or not fieldSize then
		return false
	end

	local flameHeatTime = if configState.flames then getBuffInfo("Flame Heat") else nil
	local _, scorchingScore

	if configState.scorching then
		_, scorchingScore = getBuffInfo("Scorching Star Aura")
	end

	if
		(not configState.flames or flameHeatTime and workspace:GetServerTimeNow() - flameHeatTime <= 4)
		and (not scorchingScore or configState.scorching_score ~= 0 and scorchingScore >= configState.scorching_score)
	then
		return true
	end

	local validFlames = {}
	local refreshEnabled = configState.flames_refresh == true
	local refreshDelay = tonumber(configState.flames_refresh_delay) or 3.5
	local now = os.clock()

	for flamePos, flameData in flames do
		if
			getFieldAtPosition(flamePos, flameData, flames, flamePos) ~= fieldName
			or not isWithinRange(flamePos, taskArgs.Origin, taskArgs.Range)
		then
			continue
		end

		if refreshEnabled and not flameData.Dark and flameData.Start then
			local age = now - flameData.Start
			local remaining = flameData.End - now
			if age < refreshDelay and remaining > 1.5 then
				continue
			end
		end

		validFlames[flamePos] = true
	end

	if not next(validFlames) then
		return true
	end

	local rootPos = playerState.Root.Position
	local rootY = rootPos.Y

	local halfSizeX = fieldSize.X * 0.5
	local halfSizeZ = fieldSize.Z * 0.5

	local bestCount = 0
	local bestPos, bestDistSum

	for gridX = fieldPos.X - halfSizeX, fieldPos.X + halfSizeX, 3 do
		for gridZ = fieldPos.Z - halfSizeZ, fieldPos.Z + halfSizeZ, 3 do
			local count = 0
			local distSum = 0

			for flamePos in validFlames do
				local dx = flamePos.X - gridX
				local dz = flamePos.Z - gridZ
				local distSq = dx * dx + dz * dz

				if distSq <= flameRadiusSq then
					count += 1
					distSum += distSq
				end
			end

			if
				(count > bestCount or bestDistSum and count == bestCount and count > 0 and distSum < bestDistSum)
				and not (taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, Vector3.new(gridX, rootY, gridZ)))
			then
				bestDistSum = distSum
				bestCount = count
				bestPos = Vector3.new(gridX, 0, gridZ)
			end
		end
	end

	return if bestPos then farmParticle(bestPos, 5) else true
end, { "NoFarm" })

return nil
