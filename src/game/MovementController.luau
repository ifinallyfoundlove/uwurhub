-- @module MovementController: High-level navigation including Gummy Lair entry/exit and particle farming

local itemsState = Modules.TrackedItemsStore().Items

local playerState = Modules.SessionState()
local context = playerState.Context

local services = Modules.Services()
local runService = services.RunService
local localPlayer = services.LocalPlayer
local waitWhile = services.WaitWhile

local gameBridge = Modules.GameBridge()
local locations = Modules.ShopLocations()

local pathfind = Modules.Pathfinder_bO().Pathfind
local pathIntersectsAvoid = Modules.PathAvoidanceCheck()
local movement = Modules.Movement()
local isStopped = movement.Stopped

local dialogController = Modules.NpcDialog()
local runDialog = dialogController.Run

local GUMMY_LAIR_DISTANCE = 500
local GUMMY_CLAIMER_OFFSET = Vector3.new(-2, 0, 8)

local caveRaycastParams = RaycastParams.new()
caveRaycastParams.IncludeInstances = { workspace.Cave }

local gummyLeave
local enterGummyLair

local function moveTo(targetPos, targetName, precomputedPath, skipGummyLeave)
	if targetName == "Glue Dispenser" or targetName == "Gummy Mask" or targetName == "Gummyballer" then
		return enterGummyLair(targetPos)
	end

	if not skipGummyLeave and (playerState.Root.Position - targetPos).Magnitude > 9 and not gummyLeave() then
		return false
	end

	local rootPart = playerState.Root
	if (rootPart.Position - targetPos).Magnitude > 9 then
		if not pathfind(targetPos, targetName, precomputedPath) then
			return false
		end

		waitWhile(function()
			return rootPart.AssemblyLinearVelocity.Magnitude > 0.1
		end, 2)

		if (rootPart.Position - targetPos).Magnitude > 9 then
			return false
		end
	end
	return true
end

enterGummyLair = function(targetPos)
	local character = playerState.Character
	local humanoid = playerState.Humanoid
	local rootPart = playerState.Root

	if (rootPart.Position - targetPos).Magnitude > GUMMY_LAIR_DISTANCE then
		local claimer = workspace.Toys:FindFirstChild("Gummy Bee Claimer")
		local platform = if claimer then claimer:FindFirstChild("Platform") else nil

		if
			not platform
			or not platform:IsA("BasePart")
			or not moveTo(platform.Position + GUMMY_CLAIMER_OFFSET, "Gummy Bee Claimer", nil, true)
		then
			return false
		end

		local now = workspace:GetServerTimeNow()
		local lastGumdropTime = gameBridge.Cache().PlayerActiveTimes.Gumdrops
		local cooldownRemaining = if type(lastGumdropTime) == "number" then math.clamp(2 - (now - lastGumdropTime), 0, 2) else 0

		while cooldownRemaining > 0 and not isStopped(humanoid) do
			cooldownRemaining -= runService.Heartbeat:Wait()
		end

		if not movement.WaitUntilLanded(character, humanoid) then
			return false
		end

		movement.Jump()
		local deadline = os.clock() + 4

		while not itemsState.GummyBee and os.clock() < deadline and runService.Heartbeat:Wait() do
			if isStopped(humanoid) then
				return false
			end
		end

		if not itemsState.GummyBee then
			return false
		end

		gameBridge.Event.PlayerActivesCommand({
			Name = "Gumdrops",
		})

		if
			not waitWhile(function()
				return not isStopped(humanoid) and (rootPart.Position - targetPos).Magnitude > GUMMY_LAIR_DISTANCE
			end, 4) or isStopped(humanoid)
		then
			return false
		end

		if not movement.WaitUntilLanded(character, humanoid) then
			return false
		end
	end

	return movement.WalkTo(humanoid, rootPart, targetPos, 8, true)
end

gummyLeave = function()
	if (playerState.Root.Position - locations.GummyBearShop).Magnitude >= GUMMY_LAIR_DISTANCE then
		return true
	end

	if table.find(gameBridge.Cache().Accessories, "Gummy Mask") then
		local gummyBear = workspace.NPCs["Gummy Bear"]
		if not moveTo(gummyBear.Platform.Position, "Gummy Bear", nil, true) then
			return false
		end

		gameBridge.Button("NPCs", nil, localPlayer, gummyBear)
		local dialogOpened = waitWhile(function()
			return not dialogController.Gui.Visible
		end, 4)

		if not dialogOpened then
			return false
		end

		local rootPart = playerState.Root
		local dialogSucceeded = runDialog()

		if not dialogSucceeded then
			return false
		end

		if
			not waitWhile(function()
				return (rootPart.Position - gummyBear.Platform.Position).Magnitude < GUMMY_LAIR_DISTANCE
			end, 4)
		then
			return false
		end
	else
		playerState.Humanoid.Health = 0
		localPlayer.CharacterAdded:Wait()
		task.wait(1)
		if playerState.Active and playerState.Humanoid and playerState.Humanoid.Health > 0 then
			context.Cancelled = nil
			return true
		end
		return false
	end

	return not context.Cancelled
end

local CLOUD_BOOST_BUFFS = {
	"Cloud Boost",
	"Cloud Boost+",
}

local function stopCharacter(humanoid, rootPart)
	if rootPart then
		humanoid:MoveTo(rootPart.Position)
	end
	humanoid:Move(Vector3.zero, false)
end

local function farmParticle(
	target,
	radius,
	activeMap,
	key,
	clearOnCollect,
	markPreciseCollected,
	isInstanceTarget,
	checkCloudBoost
)
	local rootPart = playerState.Root
	local humanoid = playerState.Humanoid

	local startTime = os.clock()
	local lastPos, wasMoving = rootPart.Position
	local stuckTime = 0
	local lastMoveTarget
	local lastMoveToTime = 0

	while true do
		if context.Cancelled or context.Cancelled2 or activeMap and key and not activeMap[key] then
			return false
		end

		local currentPos = rootPart.Position
		local targetPos = if isInstanceTarget then target.Position else target

		local deltaX = targetPos.X - currentPos.X
		local deltaZ = targetPos.Z - currentPos.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		-- Dynamic speed-scaled reach for collectible tokens (prevents high-haste overshoot/jitter)
		local effectiveRadius = if clearOnCollect
			then math.clamp(math.max(radius, humanoid.WalkSpeed / 13), radius, 6.5)
			else radius
		local radiusSq = effectiveRadius * effectiveRadius

		if distSq < radiusSq then
			if checkCloudBoost then
				local now = workspace:GetServerTimeNow()
				for _, buffName in CLOUD_BOOST_BUFFS do
					local buffTime = gameBridge.GetBuffInfo(buffName)
					if buffTime and now - buffTime < 1 then
						checkCloudBoost = nil
						break
					end
				end

				if not checkCloudBoost then
					stopCharacter(humanoid, rootPart)
					return true
				end

				if not (wasMoving and distSq > 9) then
					wasMoving = nil
					lastMoveTarget = nil
					stopCharacter(humanoid, rootPart)
					runService.PreRender:Wait()
					continue
				end
			else
				if markPreciseCollected and key then
					itemsState.PreciseCollected[key] = true
				elseif clearOnCollect and activeMap and key then
					activeMap[key] = nil
				end

				return true
			end
		end

		local avoid = if context.AvoidMobs then context.Avoid else nil
		if avoid and pathIntersectsAvoid(avoid, currentPos, targetPos) then
			return false
		end

		wasMoving = true
		local nowClock = os.clock()
		local moveTarget = Vector3.new(targetPos.X, currentPos.Y, targetPos.Z)
		if
			not lastMoveTarget
			or (moveTarget - lastMoveTarget).Magnitude > 0.25
			or nowClock - lastMoveToTime >= 0.5
		then
			humanoid:MoveTo(moveTarget)
			lastMoveTarget = moveTarget
			lastMoveToTime = nowClock
		end

		local dt = runService.PreRender:Wait()

		if os.clock() - startTime > 0.2 and (rootPart.Position - lastPos).Magnitude < 0.1 then
			stuckTime += dt
			if stuckTime > 0.1 then
				return false
			end
		else
			lastPos = rootPart.Position
			stuckTime = 0
		end
	end
end

return {
	Move = moveTo,
	GummyLeave = gummyLeave,
	FarmParticle = farmParticle,
}
