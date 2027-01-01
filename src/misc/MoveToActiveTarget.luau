-- @module MoveToActiveTarget: Moves the character to an active target position and holds on target until it expires
local CharacterState = Modules.SessionState()
local RunService = Modules.Services().RunService

local function stopCharacter(humanoid, root)
	humanoid:MoveTo(root.Position)
	humanoid:Move(Vector3.zero, false)
end

return function(
	taskCtx,
	itemMap,
	itemId,
	targetPos,
	stopDistSq,
	stopAtTarget
)
	local root, humanoid = CharacterState.Root, CharacterState.Humanoid
	local lastPos = root.Position

	local startTime = os.clock()
	local stuckTime = 0
	local lastMoveToTime = 0
	local stopDist = math.sqrt(stopDistSq)
	local resumeDistSq = (stopDist + 1.5) * (stopDist + 1.5)

	while true do
		if taskCtx.Cancelled or taskCtx.Cancelled2 or not itemMap[itemId] then
			stopCharacter(humanoid, root)
			return false
		end

		local currentPos = root.Position
		local deltaX = targetPos.X - currentPos.X
		local deltaZ = targetPos.Z - currentPos.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		if distSq < stopDistSq then
			stopCharacter(humanoid, root)
			break
		end

		local now = os.clock()
		if now - lastMoveToTime >= 0.5 then
			humanoid:MoveTo(Vector3.new(targetPos.X, currentPos.Y, targetPos.Z))
			lastMoveToTime = now
		end

		local dt = RunService.PreRender:Wait()

		local newPos = root.Position
		local moveDelta = newPos - lastPos

		if os.clock() - startTime > 0.2 and moveDelta:Dot(moveDelta) < 0.01 then
			stuckTime += dt
			if stuckTime > 0.1 then
				stopCharacter(humanoid, root)
				return false
			end
		else
			lastPos = newPos
			stuckTime = 0
		end
	end

	local isHolding = true
	lastMoveToTime = 0

	while not taskCtx.Cancelled and not taskCtx.Cancelled2 and itemMap[itemId] do
		local currentPos = root.Position
		local deltaX = targetPos.X - currentPos.X
		local deltaZ = targetPos.Z - currentPos.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		if isHolding then
			if distSq > resumeDistSq then
				isHolding = false
				humanoid:MoveTo(Vector3.new(targetPos.X, currentPos.Y, targetPos.Z))
				lastMoveToTime = os.clock()
			end
		else
			if distSq < stopDistSq then
				isHolding = true
				stopCharacter(humanoid, root)
			elseif os.clock() - lastMoveToTime >= 0.5 then
				humanoid:MoveTo(Vector3.new(targetPos.X, currentPos.Y, targetPos.Z))
				lastMoveToTime = os.clock()
			end
		end

		RunService.PreRender:Wait()
	end

	stopCharacter(humanoid, root)
	return not taskCtx.Cancelled and not taskCtx.Cancelled2
end
