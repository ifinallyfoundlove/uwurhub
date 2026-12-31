-- @module BubbleTask: Farm task that pops reachable bubbles in the current field
local taskManager = Modules.TaskQueue()
local playerState = Modules.SessionState()

local bubbles = Modules.TrackedItemsStore().Items.Bubble
local configState = Modules.ConfigManager().State

local farmParticle = Modules.MovementController().FarmParticle
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local getFieldAtPosition = Modules.FieldResolver()
local isWithinRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local bubbleRadius = 8.5

taskManager.Add("bubbles", function(taskArgs)
	if not next(bubbles) then
		taskManager.EnabledTasks.bubbles = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	if
		not configState.bubbles
		and not (configState.pop_star and (getBuffInfo("Pop Star Aura") or getBuffInfo("Tidal Surge")))
	then
		return true
	end

	local root = playerState.Root
	local rootPos = root.Position

	local walkSpeed = playerState.Humanoid.WalkSpeed
	local now = os.clock()

	local closestKey
	local closestPos, closestDistSq

	for bubbleKey, bubbleData in bubbles do
		local bubblePos = bubbleData.Position

		if getFieldAtPosition(bubblePos, bubbleData, bubbles, bubbleKey) ~= fieldName then
			continue
		end

		local dx = bubblePos.X - rootPos.X
		local dz = bubblePos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			closestDistSq and distSq >= closestDistSq
			or bubbleData.End - now < (math.sqrt(distSq) - bubbleRadius) / walkSpeed
			or not isWithinRange(bubblePos, taskArgs.Origin, taskArgs.Range)
			or taskArgs.Avoid and shouldAvoid(taskArgs.Avoid, rootPos, bubblePos)
		then
			continue
		end

		closestKey = bubbleKey
		closestPos = bubblePos
		closestDistSq = distSq
	end

	return if closestPos and closestKey
		then farmParticle(closestPos, bubbleRadius, bubbles, closestKey, true)
		else true
end, { "NoFarm" })

return nil
