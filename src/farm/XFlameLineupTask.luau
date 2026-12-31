-- @module XFlameLineupTask: Positions the player on Precise targets near the field center during X-Flame / Scorching Star.
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local items = Modules.TrackedItemsStore().Items
local preciseTargets = items.Precise

local state = Modules.ConfigManager().State
local shouldAvoid = Modules.PathAvoidanceCheck()

local farmParticle = Modules.MovementController().FarmParticle
local getBuffInfo = Modules.GameBridge().GetBuffInfo
local waitWhile = Modules.Services().WaitWhile

taskManager.Add("xflame_lineup", function(taskData)
	local fieldName = playerState.FieldName
	local fieldPosition = playerState.FieldPosition

	if not fieldName or not fieldPosition then
		return false
	end

	local xFlameCount = items.XFlame
	local scorchingCount = items.Scorching

	if
		not xFlameCount
		or xFlameCount < 18
		or (not getBuffInfo("Scorching Star Aura") and (not scorchingCount or scorchingCount < state.xflame_tokens))
	then
		return true
	end

	local range = if xFlameCount >= 22 then 30 else 40
	taskData.Range = range
	taskData.Origin = fieldPosition
	taskData.XFlame = true

	if not taskManager.EnabledTasks.precise then
		return true
	end

	if not next(preciseTargets) then
		taskManager.EnabledTasks.precise_avoid = nil
		taskManager.EnabledTasks.precise_maintain = nil
		taskManager.EnabledTasks.precise = nil
		return false
	end

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local rootPos = playerState.Root.Position

	local bestId
	local bestPos, bestDistSq

	for targetId, target in preciseTargets do
		if target.Field ~= fieldName then
			continue
		end

		local targetPos = target.Position
		local dx = targetPos.X - fieldPosition.X
		local dz = targetPos.Z - fieldPosition.Z
		local distSq = dx * dx + dz * dz

		local playerDist = Vector3.new(targetPos.X - rootPos.X, 0, targetPos.Z - rootPos.Z).Magnitude

		if target.End - os.clock() - 0.5 < playerDist / walkSpeed then
			continue
		end

		if
			(bestDistSq and distSq >= bestDistSq)
			or distSq > range * range
			or (taskData.Avoid and shouldAvoid(taskData.Avoid, rootPos, targetPos))
		then
			continue
		end

		bestId = targetId
		bestPos = targetPos
		bestDistSq = distSq
	end

	if not bestPos or not farmParticle(bestPos, 6, preciseTargets, bestId, nil, true) then
		return true
	end

	waitWhile(function()
		return not taskData.Cancelled and not taskData.Cancelled2 and bestId ~= nil and preciseTargets[bestId] ~= nil
	end, 4)

	return true
end, { "Avoid", "NoFarm", "Range", "Origin" })

return nil
