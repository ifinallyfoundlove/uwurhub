-- @module CloudTask: Farm task that collects active cloud tokens/boosts in the current field
local taskQueue = Modules.TaskQueue()
local playerState = Modules.SessionState()

local clouds = Modules.TrackedItemsStore().Items.Cloud
local getFieldAtPosition = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local farmParticle = Modules.MovementController().FarmParticle
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local function hasCloudBoost()
	local now = workspace:GetServerTimeNow()
	local cloudBoost = getBuffInfo("Cloud Boost")

	if cloudBoost and now - cloudBoost < 3 then
		return true
	end

	local cloudBoostPlus = getBuffInfo("Cloud Boost+")
	return cloudBoostPlus ~= nil and now - cloudBoostPlus < 3
end

taskQueue.Add("clouds", function(taskArgs)
	if not next(clouds) then
		taskQueue.EnabledTasks.clouds = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName or hasCloudBoost() then
		return true
	end

	local root = playerState.Root
	local rootPos = root.Position

	local closestKey
	local closestPlane, closestDistSq

	for cloudKey, cloudData in clouds do
		local planePos = cloudData.Plane.Position

		if getFieldAtPosition(planePos, cloudData, clouds, cloudKey) ~= fieldName then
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

		closestKey = cloudKey
		closestPlane = cloudData.Plane
		closestDistSq = distSq
	end

	return if closestPlane and closestKey
		then farmParticle(closestPlane, 8, clouds, closestKey, nil, nil, true, true)
		else true
end, { "NoFarm" })

return nil
