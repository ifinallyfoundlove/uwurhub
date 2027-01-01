-- @module PreciseAvoidTask: Selects optimal Precise targets and populates avoid zones for Precision mark preservation.
local taskQueue = Modules.TaskQueue()
local playerState = Modules.SessionState()

local state = Modules.ConfigManager().State
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local items = Modules.TrackedItemsStore().Items
local preciseCollected = items.PreciseCollected
local preciseGroup = items.PreciseGroup
local preciseTargets = items.Precise

local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local core = Modules.Services()
local coreStats = core.LocalPlayer.CoreStats
local capacity = coreStats.Capacity
local pollen = coreStats.Pollen

taskQueue.Add("precise_avoid", function(taskData)
	if not next(preciseTargets) then
		taskQueue.EnabledTasks.precise_avoid = nil
		taskQueue.EnabledTasks.precise_maintain = nil
		taskQueue.EnabledTasks.precise = nil
		return false
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local shouldConvertStand = state.convert_precise_stand
		and pollen.Value / capacity.Value * 100 >= state.convert_precise_stand_at

	if not state.precise and not shouldConvertStand then
		return true
	end

	local precisionStart, precisionStacks = getBuffInfo("Precision")

	local hasScorchingMark = if state.scorching then getBuffInfo("Scorching Star Aura") else nil

	if hasScorchingMark then
		local markCount = 0
		for _ in items.PreciseMark do
			markCount += 1
		end

		if markCount < 3 then
			hasScorchingMark = false
		end
	end

	local shouldAvoidMarks = precisionStart
		and not hasScorchingMark
		and state.precise_mark
		and precisionStacks == 10
		and workspace:GetServerTimeNow() - precisionStart < 30

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local rootPos = playerState.Root.Position

	local actions = {}

	for targetId, target in preciseTargets do
		if target.Touched or target.Field ~= fieldName or preciseCollected[targetId] then
			continue
		end

		local action = "Collect"
		if shouldAvoidMarks then
			action = nil
			local groupSize = 0
			local groupId = preciseGroup[targetId]

			for memberId, memberGroup in preciseGroup do
				if groupId == memberGroup then
					groupSize += 1
					local memberTarget = preciseTargets[memberId]

					if memberTarget and not memberTarget.Mark and memberTarget.Touched then
						action = "Collect"
					end
				end
			end

			if not action then
				if groupSize == 3 and target.Mark then
					action = "Purple"
				else
					local avoidMap = taskData.Avoid or {}
					taskData.Avoid = avoidMap

					avoidMap[target.Position] = 8
				end
			end
		end

		if action then
			actions[targetId] = action
		end
	end

	local bestId, bestAction
	local bestPos, bestDistSq

	for targetId, action in actions do
		local target = preciseTargets[targetId]
		if not target then
			continue
		end

		local targetPos = target.Position
		local dx = targetPos.X - rootPos.X
		local dz = targetPos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if target.End - os.clock() - 0.5 < math.sqrt(distSq) / walkSpeed then
			continue
		end

		local hitStart = if action == "Purple" and not taskData.AvoidMobs then targetPos else rootPos

		if
			(bestDistSq and distSq >= bestDistSq)
			or (taskData.XFlame and not isWithinRange(targetPos, taskData.Origin, taskData.Range))
			or (taskData.Avoid and shouldAvoid(taskData.Avoid, hitStart, targetPos))
		then
			continue
		end

		bestId = targetId
		bestPos = targetPos
		bestDistSq = distSq
		bestAction = action
	end

	if bestId and bestAction and bestPos then
		taskData.Precise = {
			ID = bestId,
			Action = bestAction,
			Pos = bestPos,
		}
	end

	return true
end, { "NoFarm" })

return nil
