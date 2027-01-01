-- @module PreciseTask: Handles Precise Bee target collection, purple precise pathing, and standing conversion
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local configState = Modules.ConfigManager().State
local farmParticle = Modules.MovementController().FarmParticle
local shouldAvoid = Modules.PathAvoidanceCheck()

local items = Modules.TrackedItemsStore().Items
local preciseItems = items.Precise
local preciseCollected = items.PreciseCollected

local getFieldWaypoints = Modules.FieldNavCache()
local getPath = Modules.Pathfinder_bO().GetPath
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local services = Modules.Services()
local runService = services.RunService
local waitWhile = services.WaitWhile

local coreStats = services.LocalPlayer.CoreStats
local capacity = coreStats.Capacity
local pollen = coreStats.Pollen

tasks.Add("precise", function(task)
	local precise = task.Precise
	if not precise then
		return true
	end

	-- Prevent subsequent Precise target spawns ("Make" #2/#3) and lower tasks from cancelling mid-step
	task.Priority = tasks.Priorities.precise_avoid

	local shouldConvertStand = configState.convert_precise_stand
		and pollen.Value / capacity.Value * 100 >= configState.convert_precise_stand_at

	local preciseId = precise.ID
	local targetPos = precise.Pos

	if precise.Action == "Purple" then
		local fieldPos = playerState.FieldPosition
		local fieldSize = playerState.FieldSize

		if not fieldPos or not fieldSize then
			return true
		end

		local graph = getFieldWaypoints(fieldPos, fieldSize, task.Avoid)
		local path = getPath(playerState.Root.Position, targetPos, nil, nil, graph.Waypoints, graph.Connections)

		if task.Cancelled or task.Cancelled2 then
			return false
		elseif not path then
			local console = playerState.Console
			console.Warn("No path to precise found")

			preciseCollected[preciseId] = true
			return false
		else
			for _, waypoint in path do
				if not farmParticle(waypoint.Position, 4, preciseItems, preciseId) then
					return false
				end
			end

			shouldConvertStand = configState.convert_precise_stand
				and pollen.Value / capacity.Value * 100 >= configState.convert_precise_stand_at

			preciseCollected[preciseId] = true

			if shouldConvertStand or configState.convert_precise_stand and not getBuffInfo("Scorching Star Aura") then
				task.Priority = tasks.Priorities.precise_avoid
				local deadline = os.clock() + 4
				playerState.Humanoid:MoveTo(playerState.Root.Position)
				playerState.Humanoid:Move(Vector3.zero, false)

				while not task.Cancelled and not task.Cancelled2 and preciseItems[preciseId] and os.clock() < deadline do
					runService.PreRender:Wait()
				end
			end

			return true
		end
	elseif shouldConvertStand then
		local fieldName = playerState.FieldName
		if not fieldName then
			return false
		end

		local root = playerState.Root
		local walkSpeed = playerState.Humanoid.WalkSpeed
		local deadline = os.clock() + 4

		while targetPos and os.clock() < deadline do
			local startFrame = playerState.Frame
			if not farmParticle(targetPos, 6, preciseItems, preciseId, nil, true) then
				return false
			end

			local validCount, totalCount = 0, 0
			local bestId, bestPos, bestDistSq

			for id, item in preciseItems do
				totalCount += 1

				if
					not item.Touched
					and item.Field == fieldName
					and not preciseCollected[id]
					and not (task.Avoid and shouldAvoid(task.Avoid, root.Position, item.Position))
				then
					local dx = item.Position.X - root.Position.X
					local dz = item.Position.Z - root.Position.Z
					local distSq = dx * dx + dz * dz

					if item.End - os.clock() - 0.5 < math.sqrt(distSq) / walkSpeed then
						continue
					end

					validCount += 1
					if not bestDistSq or distSq < bestDistSq then
						bestPos = item.Position
						bestDistSq = distSq
						bestId = id
					end
				end
			end

			if totalCount > 2 and validCount == 0 then
				task.Priority = tasks.Priorities.precise_avoid
				playerState.Humanoid:MoveTo(root.Position)
				playerState.Humanoid:Move(Vector3.zero, false)

				waitWhile(function()
					return not task.Cancelled and not task.Cancelled2 and preciseId ~= nil and preciseItems[preciseId] ~= nil
				end, 4)

				return true
			else
				targetPos = bestPos
				preciseId = bestId
			end

			if playerState.Frame == startFrame then
				runService.PreRender:Wait()
			end
		end
	else
		farmParticle(targetPos, 6, preciseItems, preciseId, nil, true)
		return false
	end

	return true
end, { "NoFarm" })
return nil
