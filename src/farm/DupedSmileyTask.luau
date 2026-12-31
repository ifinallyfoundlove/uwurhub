-- @module DupedSmileyTask: Collects duped Honey Bee smiley tokens based on buff/mark conditions or expiration
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local playerState = Modules.SessionState()

local items = Modules.TrackedItemsStore().Items
local dupedSmiley = items.DupedSmiley

local smileyConditions = Modules.BuffConditions()
local morphBuffs = Modules.BearMorphIcons()

local farmParticle = Modules.MovementController().FarmParticle
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local getItemField = Modules.FieldResolver()
local isInRange = Modules.WithinRangeXZ()
local shouldAvoid = Modules.PathAvoidanceCheck()

local services = Modules.Services()
local runService = services.RunService
local waitWhile = services.WaitWhile

local buffNameMap = {
	scorching = "Scorching Star Aura",
	inspire = "Inspire",
	focus = "Focus",
	red = "Red Boost",
	blue = "Blue Boost",
}

tasks.Add("duped_smiley", function(task)
	if not next(dupedSmiley) then
		tasks.EnabledTasks.duped_smiley = nil
		return false
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local conditionsMet = true
	if config.State.smiley then
		for _, condition in smileyConditions do
			local condValue = condition.value
			if not config.Values[`smiley_{condValue}`] then
				continue
			end

			if condValue == "morph" then
				for buffName in morphBuffs do
					if getBuffInfo(buffName) then
						conditionsMet = false
						break
					end
				end

				if not conditionsMet then
					break
				end
			elseif condValue == "love" and not getBuffInfo("Baby Love") then
				conditionsMet = false
				break
			elseif buffNameMap[condValue] then
				local minStacks = config.Values[`smiley_{condValue}_min`]
				if type(minStacks) ~= "number" then
					continue
				end
				local _, stacks = getBuffInfo(buffNameMap[condValue])
				if not stacks or stacks < minStacks then
					conditionsMet = false
					break
				end
			elseif condValue == "duped" then
				local dupedCount = 0

				for _ in items.DupedIdMap do
					dupedCount += 1
				end

				if dupedCount < config.State.smiley_duped_min then
					conditionsMet = false
					break
				end
			elseif condValue == "marks" then
				local markCount = 0

				for _ in items.Mark do
					markCount += 1
				end

				if markCount < config.State.smiley_marks_min then
					conditionsMet = false
					break
				end
			end
		end
	end

	local rootPos = playerState.Root.Position

	local bestId
	local bestItem, bestDistSq

	for id, item in dupedSmiley do
		if not conditionsMet and item.End - os.clock() > 6 then
			continue
		end

		local itemPos = item.Position
		if getItemField(itemPos, item, dupedSmiley, id) ~= fieldName then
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

	if not bestItem then
		return true
	end

	if not farmParticle(bestItem.Position, 4, dupedSmiley, bestId) then
		return false
	end

	waitWhile(function()
		return not task.Cancelled
			and not task.Cancelled2
			and bestItem ~= nil
			and not bestItem.ChargeStart
			and bestId ~= nil
			and dupedSmiley[bestId] ~= nil
	end, 1.5)

	while
		not task.Cancelled
		and not task.Cancelled2
		and bestItem.ChargeStart
		and os.clock() - bestItem.ChargeStart < 1
	do
		runService.Heartbeat:Wait()
	end

	return not task.Cancelled and not task.Cancelled2
end, { "NoFarm" })
return nil
