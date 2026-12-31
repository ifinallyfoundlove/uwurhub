-- @module DupedTokenCollector: Finds and collects the nearest valid duped token in the current field
local playerState = Modules.SessionState()
local farmParticle = Modules.MovementController().FarmParticle

local getItemField = Modules.FieldResolver()
local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local services = Modules.Services()
local runService = services.RunService
local waitWhile = services.WaitWhile

return function(task, tokenMap, shouldSkip)
	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local rootPos = playerState.Root.Position

	local bestId
	local bestItem, bestDistSq

	for id, item in tokenMap do
		if shouldSkip(id, item) then
			continue
		end

		local itemPos = item.Position
		if getItemField(itemPos, item, tokenMap, id) ~= fieldName then
			continue
		end

		local dx = itemPos.X - rootPos.X
		local dz = itemPos.Z - rootPos.Z
		local distSq = dx * dx + dz * dz

		if
			bestDistSq and distSq >= bestDistSq
			or task.XFlame and not isInRange(itemPos, task.Origin, task.Range)
			or task.Avoid and shouldAvoid(task.Avoid, rootPos, itemPos)
		then
			continue
		end

		bestId = id
		bestItem = item
		bestDistSq = distSq
	end

	if not bestItem or not bestId then
		return true
	end

	if not farmParticle(bestItem.Position, 4, tokenMap, bestId) then
		return false
	end

	waitWhile(function()
		return not task.Cancelled
			and not task.Cancelled2
			and bestItem ~= nil
			and not bestItem.ChargeStart
			and bestId ~= nil
			and tokenMap[bestId] ~= nil
	end, 1.5)

	while
		not task.Cancelled
		and not task.Cancelled2
		and bestItem.ChargeStart
		and os.clock() - bestItem.ChargeStart < 1
	do
		runService.Heartbeat:Wait()
	end

	return true
end
