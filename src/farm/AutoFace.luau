-- @module AutoFace: Faces the player toward bubbles, balloons, blooms, flames, field center, or a cardinal direction while farming

local playerState = Modules.SessionState()
local configState = Modules.ConfigManager().State
local taskManager = Modules.ThreadManager()

local services = Modules.Services()
local runService = services.RunService
local userInputService = services.UserInputService

local setShiftLock = Modules.ShiftLock().ShiftLock
local getBuffInfo = Modules.GameBridge().GetBuffInfo
local getFieldName = Modules.FieldResolver()

local trackedItems = Modules.TrackedItemsStore().Items
local bubbles = trackedItems.Bubble
local balloons = trackedItems.Balloon
local blooms = trackedItems.Bloom
local flames = trackedItems.Flame

local cardinalDirections = {
	North = Vector3.new(0, 0, -1),
	West = Vector3.new(-1, 0, 0),
	South = Vector3.new(0, 0, 1),
	East = Vector3.new(1, 0, 0),
}

local function clearBodyGyro()
	local gyro = playerState.Gyro
	if gyro then
		playerState.Humanoid.AutoRotate = true
		gyro:Destroy()
		playerState.Gyro = nil
	end
end

local function faceLoop()
	local wasMouseLocked = false
	local cameraUnlockResumeTime = 0

	while runService.Heartbeat:Wait() do
		if playerState.Status == "farm" then
			playerState.StopDig = nil

			local isMouseLocked = userInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
			if wasMouseLocked and not isMouseLocked then
				cameraUnlockResumeTime = os.clock() + 2
			end
			wasMouseLocked = isMouseLocked

			local fieldName = playerState.FieldName
			local fieldPosition = playerState.FieldPosition

			if not fieldName or not fieldPosition then
				continue
			end

			local root = playerState.Root
			local rootPos = root.Position
			local targetPos, bestDistSq

			local faceBubbles = configState.face_bubbles
			local faceGoldBubbles = configState.face_gbubbles

			if faceBubbles or faceGoldBubbles then
				for bubbleKey, bubbleData in bubbles do
					if not faceBubbles and not bubbleData.Gold then
						continue
					end

					local bubblePos = bubbleData.Position

					if getFieldName(bubblePos, bubbleData, bubbles, bubbleKey) ~= fieldName then
						continue
					end

					local dx = bubblePos.X - rootPos.X
					local dz = bubblePos.Z - rootPos.Z
					local distSq = dx * dx + dz * dz

					if distSq > 36 and (not bestDistSq or distSq > bestDistSq) then
						targetPos = bubblePos
						bestDistSq = distSq
					end
				end
			end

			local faceBalloons = configState.face_balloons
			local faceGoldBalloons = configState.face_gballoons

			if (faceBalloons or faceGoldBalloons) and getBuffInfo("Tidal Surge") then
				for balloonKey, balloonModel in balloons do
					if not faceBalloons and balloonModel.Body.BrickColor.Name ~= "Gold" then
						continue
					end

					local balloonPos = balloonModel.Body.Position

					if getFieldName(balloonPos, balloonModel, balloons, balloonKey) ~= fieldName then
						continue
					end

					local dx = balloonPos.X - rootPos.X
					local dz = balloonPos.Z - rootPos.Z
					local distSq = dx * dx + dz * dz

					if distSq > 25 and (not bestDistSq or distSq > bestDistSq) then
						targetPos = balloonPos
						bestDistSq = distSq
					end
				end
			end

			if configState.face_blooms then
				for bloomKey, bloomData in blooms do
					local bloomPos = bloomData.Position

					if getFieldName(bloomPos, bloomData, blooms, bloomKey) ~= fieldName then
						continue
					end

					local dx = bloomPos.X - rootPos.X
					local dz = bloomPos.Z - rootPos.Z
					local distSq = dx * dx + dz * dz

					if distSq > 36 and (not bestDistSq or distSq > bestDistSq) then
						targetPos = bloomPos
						bestDistSq = distSq
					end
				end
			end

			if configState.face_fires then
				if configState.face_refresh then
					local hasActiveNearbyFlame = false
					local isExpiringTarget

					for flamePos, flameData in flames do
						if not flameData.Active or flameData.Dark or getFieldName(flamePos, flameData, flames, flamePos) ~= fieldName then
							continue
						end

						local remainingTime = flameData.End - os.clock()
						local dx = flamePos.X - rootPos.X
						local dz = flamePos.Z - rootPos.Z
						local distSq = dx * dx + dz * dz

						if remainingTime > 3 and distSq < 900 then
							hasActiveNearbyFlame = true
						end

						if distSq > 25 then
							if
								remainingTime < 3
								and distSq < 900
								and (not bestDistSq or not isExpiringTarget or distSq < bestDistSq)
							then
								isExpiringTarget = true
								targetPos = flamePos
								bestDistSq = distSq
							elseif not bestDistSq or not isExpiringTarget and distSq < bestDistSq then
								isExpiringTarget = nil
								targetPos = flamePos
								bestDistSq = distSq
							end
						end
					end

					if targetPos and isExpiringTarget then
						playerState.StopDig = nil
					else
						playerState.StopDig = hasActiveNearbyFlame
					end
				else
					for flamePos, flameData in flames do
						if not flameData.Active or flameData.Dark or getFieldName(flamePos, flameData, flames, flamePos) ~= fieldName then
							continue
						end

						local dx = flamePos.X - rootPos.X
						local dz = flamePos.Z - rootPos.Z
						local distSq = dx * dx + dz * dz

						if distSq > 25 and (not bestDistSq or distSq > bestDistSq) then
							targetPos = flamePos
							bestDistSq = distSq
						end
					end
				end
			end

			if not targetPos and configState.face_center then
				local dx = fieldPosition.X - rootPos.X
				local dz = fieldPosition.Z - rootPos.Z
				local distSq = dx * dx + dz * dz

				if distSq > 36 then
					targetPos = fieldPosition
				end
			end

			if configState.face_method ~= "BodyGyro" then
				clearBodyGyro()
			end

			if configState.face_method == "BodyGyro" then
				local gyro = playerState.Gyro
				if not gyro or not gyro.Parent then
					setShiftLock(false)
					gyro = Instance.new("BodyGyro")
					playerState.Gyro = gyro

					gyro.D = 0
					gyro.P = 5000
					gyro.Parent = root
				end

				if targetPos or configState.face_direction then
					local lookTarget = if targetPos
						then targetPos
						else rootPos + (cardinalDirections[configState.face_direction_dir] or cardinalDirections.North)

					playerState.Humanoid.AutoRotate = false
					gyro.MaxTorque = Vector3.new(0, math.huge, 0)
					gyro.CFrame = CFrame.new(rootPos, lookTarget)
				else
					playerState.Humanoid.AutoRotate = true
					gyro.MaxTorque = Vector3.new(0, 0, 0)
				end
			elseif (targetPos or configState.face_direction) and os.clock() >= cameraUnlockResumeTime then
				local lookDirection = if targetPos
					then Vector3.new(targetPos.X - rootPos.X, 0, targetPos.Z - rootPos.Z).Unit
					else cardinalDirections[configState.face_direction_dir] or cardinalDirections.North

				local currentRootPos = root.Position
				local cameraPos = currentRootPos - lookDirection * 12 + Vector3.new(0, 8, 0)

				setShiftLock(true)
				local camera = workspace.CurrentCamera
				camera.CFrame = CFrame.lookAt(cameraPos, currentRootPos)
			end
		else
			wasMouseLocked = false
			playerState.StopDig = nil
			clearBodyGyro()
			setShiftLock(false)
		end
	end
end

return function(enabled)
	if enabled and not taskManager.Get("face") then
		taskManager.Add("face", faceLoop)
	elseif
		not enabled
		and not configState.face_balloons
		and not configState.face_gballoons
		and not configState.face_bubbles
		and not configState.face_gbubbles
		and not configState.face_blooms
		and not configState.face_center
		and not configState.face_direction
		and not configState.face_fires
	then
		taskManager.Cancel("face")
		playerState.StopDig = false
		clearBodyGyro()
		setShiftLock(false)
	end
end
