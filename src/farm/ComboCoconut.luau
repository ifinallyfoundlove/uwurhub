-- @module ComboCoconut: Registers the combo farm task to catch Combo Coconuts in the current field
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()

local ConfigState = Modules.ConfigManager().State
local comboCoconuts = Modules.TrackedItemsStore().Items.ComboCoconut

local getItemField = Modules.FieldResolver()
local pathIntersectsAvoid = Modules.PathAvoidanceCheck()

local getBuffInfo = Modules.GameBridge().GetBuffInfo
local moveToActiveTarget = Modules.MoveToActiveTarget()

Tasks.Add("combo", function(taskCtx, waitForCatch)
	if not next(comboCoconuts) then
		Tasks.EnabledTasks.combo = nil
		return true
	end

	local fieldName = CharacterState.FieldName
	if not fieldName then
		return false
	end

	if ConfigState.combo_amount < 100 then
		local buffTime, buffStacks = getBuffInfo("Coconut Combo")
		if buffTime and buffStacks and workspace:GetServerTimeNow() - buffTime < 10 and buffStacks >= ConfigState.combo_amount then
			return true
		end
	end

	local walkSpeed = CharacterState.Humanoid.WalkSpeed
	local rootPos = CharacterState.Root.Position

	local now = os.clock()
	local selectedTarget

	for targetPos, coconutData in comboCoconuts do
		if getItemField(targetPos, coconutData, comboCoconuts, targetPos) ~= fieldName then
			continue
		end

		if waitForCatch then
			local deltaX = targetPos.X - rootPos.X
			local deltaZ = targetPos.Z - rootPos.Z
			local distSq = deltaX * deltaX + deltaZ * deltaZ

			local travelTime = math.sqrt(distSq) / walkSpeed
			local arrivalTime = now + travelTime

			if coconutData.End - arrivalTime > 1 then
				continue
			end
		end

		if taskCtx.Avoid and pathIntersectsAvoid(taskCtx.Avoid, rootPos, targetPos) then
			continue
		end

		selectedTarget = targetPos
		break
	end

	if not selectedTarget then
		return true
	end

	return moveToActiveTarget(taskCtx, comboCoconuts, selectedTarget, selectedTarget, 64, waitForCatch)
end, { "NoFarm", "NoWait" })
return nil
