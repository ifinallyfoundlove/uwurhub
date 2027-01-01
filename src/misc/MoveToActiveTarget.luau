-- @module MoveToActiveTarget: Moves the character to an active target position and holds on target until it expires
local CharacterState = Modules.SessionState()
local RunService = Modules.Services().RunService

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

	while true do
		if taskCtx.Cancelled or taskCtx.Cancelled2 or not itemMap[itemId] then
			humanoid:Move(Vector3.zero, false)
			return false
		end

		local currentPos = root.Position
		local deltaX = targetPos.X - currentPos.X
		local deltaZ = targetPos.Z - currentPos.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		if distSq < stopDistSq then
			humanoid:Move(Vector3.zero, false)
			break
		end

		humanoid:Move(Vector3.new(deltaX, 0, deltaZ).Unit, false)
		local dt = RunService.PreRender:Wait()

		local newPos = root.Position
		local moveDelta = newPos - lastPos

		if os.clock() - startTime > 0.2 and moveDelta:Dot(moveDelta) < 0.01 then
			stuckTime += dt
			if stuckTime > 0.1 then
				humanoid:Move(Vector3.zero, false)
				return false
			end
		else
			lastPos = newPos
			stuckTime = 0
		end
	end

	while not taskCtx.Cancelled and not taskCtx.Cancelled2 and itemMap[itemId] do
		local currentPos = root.Position
		local deltaX = targetPos.X - currentPos.X
		local deltaZ = targetPos.Z - currentPos.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		if distSq < stopDistSq then
			humanoid:Move(Vector3.zero, false)
		else
			humanoid:Move(Vector3.new(deltaX, 0, deltaZ).Unit, false)
		end

		RunService.PreRender:Wait()
	end

	humanoid:Move(Vector3.zero, false)
	return not taskCtx.Cancelled and not taskCtx.Cancelled2
end
