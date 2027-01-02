-- @module CombatTasks: Registers boss combat tasks with per-boss Baby Love gating, loot collection, death/cancel exit, and grounded King Beetle circling (no Tween/WalkSpeed/Glider)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local context = sessionState.Context
local services = Modules.Services()
local heartbeat = services.RunService.Heartbeat
local preRender = services.RunService.PreRender
local lighting = services.Lighting
local connections = Modules.ConnectionManager()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local walk = Modules.Movement()
local fields = Modules.Fields()
local fieldSafetyCheck = Modules.FieldSafetyCheck()
local farm = Modules.FarmRunner().Farm
local loot = Modules.LootHelper()
local items = Modules.TrackedItemsStore().Items

local retryAt = {}
local waitingForBabyLove = {}
-- Exact walkable center computed from 49 NavNodes inside King Beetle Cave (X: 160..238, Z: 149..214, Y: 2)
local KB_CAVE_CENTER = Vector3.new(199, 2, 181)
local KB_MIN_X, KB_MAX_X = 166, 232
local KB_MIN_Z, KB_MAX_Z = 155, 208
local KB_ORBIT_RADIUS = 22
local KB_DODGE_DIST = 28
local KB_JUMP_DIST = 20
local KB_BEE_WAIT_SEC = 15
local JUMP_COOLDOWN = 1.1

local kingBeetleWaitBeesUntil = 0

local function isPlayerDead()
	local hum = sessionState.Humanoid
	return not hum or hum.Health <= 0
end

local function stopMoving()
	local hum = sessionState.Humanoid
	if hum then
		local root = sessionState.Root
		if root then
			hum:MoveTo(root.Position)
		end
		hum:Move(Vector3.zero, false)
	end
end

local function getMonsterPosition(monster)
	if not monster or not monster.Parent then
		return nil
	end
	local primary = monster.PrimaryPart or monster:FindFirstChild("HumanoidRootPart") or monster:FindFirstChildWhichIsA("BasePart")
	return if primary then primary.Position else nil
end

local function resolveMonsterInstance(entry)
	if typeof(entry) == "Instance" then
		return entry
	elseif type(entry) == "table" and typeof(entry.Instance) == "Instance" then
		return entry.Instance
	end
	return nil
end

local function isMobAlive(monster)
	if not monster or not monster.Parent then
		return false
	end
	local hum = monster:FindFirstChildOfClass("Humanoid")
	return not hum or hum.Health > 0
end

local function isInKingBeetleCave(pos)
	return pos.X >= 155 and pos.X <= 245 and pos.Z >= 135 and pos.Z <= 225 and pos.Y < 16
end

local function findActiveKingBeetle()
	local tracked = items.KingBeetle
	if isMobAlive(tracked) then
		return tracked
	end
	local monsters = workspace:FindFirstChild("Monsters")
	if not monsters then
		return nil
	end
	local localPlayer = Modules.Services().LocalPlayer
	for _, child in monsters:GetChildren() do
		if child:IsA("Model") and string.find(child.Name, "King Beetle", 1, true) and isMobAlive(child) then
			local targetVal = child:FindFirstChild("Target")
			if not targetVal or not targetVal:IsA("ObjectValue") or targetVal.Value == nil or targetVal.Value == localPlayer then
				return child
			end
		end
	end
	return nil
end

local function waitForBeesAfterDeath(label)
	local console = sessionState.Console
	while sessionState.Active and configState.autofarm and configState.king_beetle and not context.Cancelled and isPlayerDead() do
		task.wait(0.25)
	end
	if not sessionState.Active or not configState.autofarm or not configState.king_beetle or context.Cancelled then
		return false
	end

	kingBeetleWaitBeesUntil = os.clock() + KB_BEE_WAIT_SEC
	local lastShown = -1
	while sessionState.Active and configState.autofarm and configState.king_beetle and not context.Cancelled and os.clock() < kingBeetleWaitBeesUntil do
		if isPlayerDead() then
			return false
		end
		local remaining = math.ceil(kingBeetleWaitBeesUntil - os.clock())
		if console and remaining ~= lastShown then
			lastShown = remaining
			console.Status(true, `Waiting for bees ({remaining}s) before {label}`)
		end
		task.wait(0.25)
	end

	kingBeetleWaitBeesUntil = 0
	return sessionState.Active and configState.autofarm and configState.king_beetle and not context.Cancelled and not isPlayerDead()
end

local function syncBabyLovePrio()
	if not items.TaskPrioTokens then
		return
	end
	if configState.baby_love_farm and next(waitingForBabyLove) ~= nil then
		items.TaskPrioTokens["Baby Love"] = true
	else
		items.TaskPrioTokens["Baby Love"] = nil
	end
end

local function updateBabyLovePrio(bossTaskKey, isWaiting)
	waitingForBabyLove[bossTaskKey] = if isWaiting then true else nil
	syncBabyLovePrio()
end

local function clearBabyLovePrio()
	table.clear(waitingForBabyLove)
	syncBabyLovePrio()
end

local function checkBabyLoveReady(bossTaskKey, bossLabel, bossBabyLoveKey)
	local needBabyLove = bossBabyLoveKey ~= nil and configState[bossBabyLoveKey] == true
	if not needBabyLove then
		updateBabyLovePrio(bossTaskKey, false)
		return true
	end

	local startTick, stacks = gameBridge.GetBuffInfo("Baby Love")
	if startTick or stacks then
		updateBabyLovePrio(bossTaskKey, false)
		return true
	end

	updateBabyLovePrio(bossTaskKey, true)
	local console = sessionState.Console
	if console then
		if configState.baby_love_farm then
			console.Status(true, "Farming Baby Love for", bossLabel)
		else
			console.Status(true, "Waiting for Baby Love for", bossLabel)
		end
	end
	return false
end

local function lootBoss(bossLabel, fieldName, waitTime, timeLimit, origins, extraOptions)
	local console = sessionState.Console
	if console then
		console.Status(true, `Looting {bossLabel}`)
	end
	local spawnWaitDeadline = os.clock() + 0.6
	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < spawnWaitDeadline do
		task.wait(0.1)
	end
	if not sessionState.Active or context.Cancelled or isPlayerDead() then
		return false
	end
	loot(fieldName, waitTime, timeLimit, origins, extraOptions)
	stopMoving()
	if isPlayerDead() then
		return false
	end
	if context.Cancelled then
		return false
	end
	return true
end

local function engageFieldBoss(bossKey, fieldName, statusLabel, maxWaitSec, spawnerName)
	local console = sessionState.Console
	if console then
		console.Status(true, statusLabel)
	end
	if sessionState.FieldName ~= fieldName then
		fields.Set(fieldName)
	end

	local root0 = sessionState.Root
	if not root0 or fields.Find(root0.Position) ~= fieldName then
		local fieldPos = sessionState.FieldPosition
		if not fieldPos or not movement.Move(fieldPos, fieldName, nil, true) then
			stopMoving()
			return if isPlayerDead() then "died" elseif context.Cancelled then "cancelled" else "move_failed"
		end
	end

	local startAt = os.clock()
	local deadline = startAt + (maxWaitSec or 180)
	local sawBoss = false

	while sessionState.Active and configState.autofarm and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local boss = resolveMonsterInstance(items[bossKey])
		if isMobAlive(boss) then
			sawBoss = true
			local bossPos = getMonsterPosition(boss)
			local root = sessionState.Root
			if bossPos and root then
				local angle = os.clock() * 1.4
				local targetPos = bossPos + Vector3.new(math.cos(angle) * 14, 0, math.sin(angle) * 14)
				movement.FarmParticle(targetPos, 4)
			end
		elseif sawBoss then
			stopMoving()
			return "killed"
		else
			if spawnerName then
				local okReady, ready = pcall(gameBridge.IsMobReady, spawnerName)
				if okReady and not ready then
					stopMoving()
					return "killed"
				end
			end
			if os.clock() - startAt >= 5 then
				stopMoving()
				return "missing"
			end
		end
		task.wait(0.1)
	end

	stopMoving()
	if isPlayerDead() then
		return "died"
	end
	if context.Cancelled then
		return "cancelled"
	end
	return "timeout"
end

local function findSpawnerByMonsterType(monsterTypeName)
	local spawners = workspace:FindFirstChild("MonsterSpawners")
	if not spawners then
		return nil, nil
	end
	for _, spawner in spawners:GetChildren() do
		local typeVal = spawner:FindFirstChild("MonsterType")
		if typeVal and typeVal:IsA("StringValue") and typeVal.Value == monsterTypeName then
			local okReady, ready = pcall(gameBridge.IsMobReady, spawner.Name)
			if okReady and ready then
				return spawner.Name, spawner
			end
		end
	end
	return nil, nil
end

local function fightKingBeetleInCircle(spawnerName, maxWaitSec)
	local deadline = os.clock() + (maxWaitSec or 180)
	local lastJumpAt = 0
	local lastReadyCheck = 0
	local lastStatusAt = 0
	local orbitDir = 1
	local lastKbPos = KB_CAVE_CENTER
	local console = sessionState.Console

	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local now = os.clock()
		if now - lastReadyCheck >= 0.4 then
			lastReadyCheck = now
			local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
			if okStill and not stillReady then
				stopMoving()
				return "killed", lastKbPos
			end
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		local char = sessionState.Character
		if not root or not hum or not char then
			break
		end

		local rootPos = root.Position
		-- Vector from cave center to player (XZ)
		local cx = rootPos.X - KB_CAVE_CENTER.X
		local cz = rootPos.Z - KB_CAVE_CENTER.Z
		local cDist = math.sqrt(cx * cx + cz * cz)
		local baseAngle = if cDist > 0.5 then math.atan2(cz, cx) else 0

		-- Smooth circular tangent direction around the open cave floor
		local tangent = Vector3.new(-math.sin(baseAngle) * orbitDir, 0, math.cos(baseAngle) * orbitDir)
		local desiredDir = tangent

		local kb = findActiveKingBeetle()
		local kbPos = getMonsterPosition(kb)
		local kbDist = math.huge

		if kbPos then
			lastKbPos = kbPos
			local ax = rootPos.X - kbPos.X
			local az = rootPos.Z - kbPos.Z
			kbDist = math.sqrt(ax * ax + az * az)

			if kbDist < KB_DODGE_DIST and kbDist > 0.1 then
				local away = Vector3.new(ax / kbDist, 0, az / kbDist)
				-- Flip orbit direction if the opposite tangent moves farther away from King Beetle
				if tangent:Dot(away) < -0.25 then
					orbitDir = -orbitDir
					tangent = -tangent
				end

				-- Blend flee vector with circle tangent when close
				local fleeWeight = if kbDist < 18 then 0.65 else 0.35
				desiredDir = away * fleeWeight + tangent * (1 - fleeWeight)
			end
		end

		-- Pull gently toward the safe orbit ring so player stays clear of cave walls
		local targetX = math.clamp(KB_CAVE_CENTER.X + math.cos(baseAngle + 0.55 * orbitDir) * KB_ORBIT_RADIUS, KB_MIN_X, KB_MAX_X)
		local targetZ = math.clamp(KB_CAVE_CENTER.Z + math.sin(baseAngle + 0.55 * orbitDir) * KB_ORBIT_RADIUS, KB_MIN_Z, KB_MAX_Z)
		local ringVec = Vector3.new(targetX - rootPos.X, 0, targetZ - rootPos.Z)
		if ringVec.Magnitude > 0.5 then
			local ringWeight = if cDist > KB_ORBIT_RADIUS + 4 then 0.7 else 0.35
			desiredDir = desiredDir * (1 - ringWeight) + ringVec.Unit * ringWeight
		end

		-- Clamp steering away from outer walls
		if rootPos.X < KB_MIN_X then
			desiredDir = Vector3.new(math.max(desiredDir.X, 0.8), 0, desiredDir.Z)
		elseif rootPos.X > KB_MAX_X then
			desiredDir = Vector3.new(math.min(desiredDir.X, -0.8), 0, desiredDir.Z)
		end
		if rootPos.Z < KB_MIN_Z then
			desiredDir = Vector3.new(desiredDir.X, 0, math.max(desiredDir.Z, 0.8))
		elseif rootPos.Z > KB_MAX_Z then
			desiredDir = Vector3.new(desiredDir.X, 0, math.min(desiredDir.Z, -0.8))
		end

		if desiredDir.Magnitude > 0.05 then
			local unitDir = desiredDir.Unit
			hum:MoveTo(Vector3.new(rootPos.X + unitDir.X * 18, rootPos.Y, rootPos.Z + unitDir.Z * 18))
		end

		-- Single grounded jump dodge only (never double-jump so glider never opens)
		if kbPos and kbDist < KB_JUMP_DIST and now - lastJumpAt >= JUMP_COOLDOWN
			and hum.FloorMaterial ~= Enum.Material.Air
			and not walk.InAir(char, hum)
		then
			walk.Jump()
			lastJumpAt = now
		end

		if console and now - lastStatusAt >= 1 then
			lastStatusAt = now
			local kbHum = if kb then kb:FindFirstChildOfClass("Humanoid") else nil
			if kbHum and kbHum.MaxHealth > 0 then
				console.Status(true, `Fighting King Beetle (HP: {math.floor(kbHum.Health)})`)
			else
				console.Status(true, "Fighting King Beetle")
			end
		end

		preRender:Wait()
	end

	stopMoving()
	if isPlayerDead() then
		return "died"
	end
	if context.Cancelled then
		return "cancelled"
	end
	return "timeout"
end

local function runSpawnerByType(monsterTypeName, trackedKey, statusLabel, maxWaitSec)
	local spawnerName, spawner = findSpawnerByMonsterType(monsterTypeName)
	if not spawnerName or not spawner then
		return "not_ready", nil
	end
	local part = if spawner:IsA("BasePart") then spawner else spawner:FindFirstChildWhichIsA("BasePart")
	if not part then
		return "not_ready", nil
	end

	local console = sessionState.Console
	if console then
		console.Status(true, statusLabel)
	end
	if not movement.Move(part.Position, spawnerName, nil, true) then
		return "move_failed", nil
	end

	if isPlayerDead() then
		stopMoving()
		return "died", nil
	end
	if context.Cancelled then
		stopMoving()
		return "cancelled", nil
	end

	local lastPos = part.Position
	local deadline = os.clock() + (maxWaitSec or 25)
	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		if trackedKey then
			local inst = resolveMonsterInstance(items[trackedKey])
			local pos = getMonsterPosition(inst)
			if pos then
				lastPos = pos
			end
		end
		local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
		if okStill and not stillReady then
			stopMoving()
			return "killed", lastPos
		end
		task.wait(0.25)
	end

	stopMoving()
	if isPlayerDead() then
		return "died", lastPos
	end
	if context.Cancelled then
		return "cancelled", lastPos
	end
	return "timeout", lastPos
end

tasks.Add("crab", function()
	if not configState.crab or os.clock() < (retryAt.crab or 0) then
		return true
	end
	if not isMobAlive(items.CocoCrab) then
		local okReady, ready = pcall(gameBridge.IsMobReady, "CoconutCrab")
		if not okReady or not ready then
			return true
		end
	end
	local outcome = engageFieldBoss("CocoCrab", "Coconut Field", "Fighting Coconut Crab", 300, "CoconutCrab")
	if outcome == "killed" then
		if configState.crab_loot then
			return lootBoss("Coconut Crab", "Coconut Field", 3.5, 25)
		end
		return true
	end
	if outcome == "died" or outcome == "cancelled" or outcome == "timeout" or outcome == "missing" or outcome == "move_failed" then
		retryAt.crab = os.clock() + (if outcome == "died" then 180 else 30)
		return false
	end
	return true
end)

tasks.Add("king_beetle", function()
	if not configState.king_beetle or os.clock() < (retryAt.king_beetle or 0) then
		updateBabyLovePrio("king_beetle", false)
		return true
	end
	local spawnerName = findSpawnerByMonsterType("King Beetle")
	if not spawnerName then
		updateBabyLovePrio("king_beetle", false)
		return true
	end
	if not checkBabyLoveReady("king_beetle", "King Beetle", "king_beetle_baby_love") then
		return true
	end

	if os.clock() < kingBeetleWaitBeesUntil then
		waitForBeesAfterDeath("King Beetle")
		return false
	end

	local console = sessionState.Console
	if console then
		console.Status(true, "Going to King Beetle Cave")
	end

	local root = sessionState.Root
	if not root or not isInKingBeetleCave(root.Position) then
		movement.Move(KB_CAVE_CENTER, "King Beetle Cave", nil, true)
	end

	if isPlayerDead() then
		waitForBeesAfterDeath("King Beetle")
		return false
	end
	if context.Cancelled then
		return false
	end

	root = sessionState.Root
	if not root or not isInKingBeetleCave(root.Position) then
		retryAt.king_beetle = os.clock() + 10
		return false
	end

	local outcome, lastKbPos = fightKingBeetleInCircle(spawnerName, 180)
	if outcome == "died" then
		waitForBeesAfterDeath("King Beetle")
		return false
	elseif outcome == "killed" then
		if configState.king_beetle_loot then
			local origins = {}
			if lastKbPos and isInKingBeetleCave(lastKbPos) then
				table.insert(origins, lastKbPos)
			end
			table.insert(origins, KB_CAVE_CENTER)
			return lootBoss("King Beetle", nil, 3.0, 20, origins, {
				OnlyNoneField = true,
				IgnoreHeight = false,
				MaxHeight = 8,
				Range = 60,
				WaitTreats = true,
			})
		end
		return true
	elseif outcome == "cancelled" then
		return false
	end
	retryAt.king_beetle = os.clock() + 10
	return false
end)

tasks.Add("tunnel_bear", function()
	if not configState.tunnel_bear or os.clock() < (retryAt.tunnel_bear or 0) then
		updateBabyLovePrio("tunnel_bear", false)
		return true
	end
	local spawnerName = findSpawnerByMonsterType("Tunnel Bear")
	if not spawnerName then
		updateBabyLovePrio("tunnel_bear", false)
		return true
	end
	if not checkBabyLoveReady("tunnel_bear", "Tunnel Bear", "tunnel_bear_baby_love") then
		return true
	end
	local outcome, lastPos = runSpawnerByType("Tunnel Bear", "TunnelBear", "Fighting Tunnel Bear", 60)
	if outcome == "killed" then
		if configState.tunnel_bear_loot and lastPos then
			local origins = { lastPos }
			local root = sessionState.Root
			if root and (root.Position - lastPos).Magnitude > 12 then
				table.insert(origins, root.Position)
			end
			return lootBoss("Tunnel Bear", nil, 3.0, 20, origins, {
				OnlyNoneField = true,
				IgnoreHeight = false,
				MaxHeight = 10,
				Range = 75,
				WaitTreats = true,
			})
		end
		return true
	end
	if outcome == "died" or outcome == "cancelled" or outcome == "move_failed" or outcome == "timeout" then
		retryAt.tunnel_bear = os.clock() + (if outcome == "died" then 180 else 30)
		return false
	end
	return true
end)

local MONDO_SAFE_DIST = 38
local MONDO_JUMP_DIST = 20

local function killMondoChick(maxWaitSec)
	local console = sessionState.Console
	if console then
		console.Status(true, "Fighting Mondo Chick")
	end

	local fieldName = "Mountain Top Field"
	if sessionState.FieldName ~= fieldName then
		fields.Set(fieldName)
	end

	local root0 = sessionState.Root
	if not root0 or fields.Find(root0.Position) ~= fieldName then
		local fieldPos = sessionState.FieldPosition
		if not fieldPos or not movement.Move(fieldPos, fieldName, nil, true) then
			stopMoving()
			return if isPlayerDead() then "died" elseif context.Cancelled then "cancelled" else "move_failed"
		end
	end

	tasks.EnabledTasks.avoid_mondo = true

	local fieldPos = sessionState.FieldPosition
	local fieldSize = sessionState.FieldSize
	local halfX = if fieldSize then math.max(12, fieldSize.X * 0.5 - 4) else 45
	local halfZ = if fieldSize then math.max(12, fieldSize.Z * 0.5 - 4) else 45
	local minX = if fieldPos then fieldPos.X - halfX else -math.huge
	local maxX = if fieldPos then fieldPos.X + halfX else math.huge
	local minZ = if fieldPos then fieldPos.Z - halfZ else -math.huge
	local maxZ = if fieldPos then fieldPos.Z + halfZ else math.huge

	local corners = if fieldPos
		then {
			Vector3.new(minX, fieldPos.Y, minZ),
			Vector3.new(maxX, fieldPos.Y, minZ),
			Vector3.new(minX, fieldPos.Y, maxZ),
			Vector3.new(maxX, fieldPos.Y, maxZ),
		}
		else nil

	local options = {
		SkipMask = true,
		SkipMats = true,
		SkipConvert = true,
		SkipSprinklers = true,
		SkipAvoidMobs = true,
		SkipStatus = true,
	}

	local deadline = os.clock() + (maxWaitSec or 240)
	local lastJumpAt = 0

	while sessionState.Active and configState.autofarm and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local mondo = resolveMonsterInstance(items.Mondo)
		if not isMobAlive(mondo) then
			stopMoving()
			return "killed"
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		local char = sessionState.Character
		local mondoPos = getMonsterPosition(mondo)

		if root and hum and char and mondoPos then
			local rootPos = root.Position
			local dx = rootPos.X - mondoPos.X
			local dz = rootPos.Z - mondoPos.Z
			local dist = math.sqrt(dx * dx + dz * dz)

			if dist < MONDO_SAFE_DIST then
				local fleeDir
				if dist > 0.1 then
					local awayX, awayZ = dx / dist, dz / dist
					local testX = rootPos.X + awayX * 14
					local testZ = rootPos.Z + awayZ * 14
					if testX >= minX and testX <= maxX and testZ >= minZ and testZ <= maxZ then
						fleeDir = Vector3.new(awayX, 0, awayZ)
					end
				end

				-- Near a field edge/corner: steer toward the farthest Mountain Top corner from Mondo Chick
				if not fleeDir and corners then
					local bestCorner
					local bestScore = -math.huge
					for _, corner in corners do
						local cdx = corner.X - mondoPos.X
						local cdz = corner.Z - mondoPos.Z
						local score = cdx * cdx + cdz * cdz
						if score > bestScore then
							bestScore = score
							bestCorner = corner
						end
					end
					if bestCorner then
						local toCorner = Vector3.new(bestCorner.X - rootPos.X, 0, bestCorner.Z - rootPos.Z)
						if toCorner.Magnitude > 0.5 then
							fleeDir = toCorner.Unit
						end
					end
				end

				if fleeDir and fleeDir.Magnitude > 0.05 then
					local unitDir = fleeDir.Unit
					hum:MoveTo(Vector3.new(rootPos.X + unitDir.X * 20, rootPos.Y, rootPos.Z + unitDir.Z * 20))
				end

				local now = os.clock()
				if dist < MONDO_JUMP_DIST and now - lastJumpAt >= JUMP_COOLDOWN
					and hum.FloorMaterial ~= Enum.Material.Air
					and not walk.InAir(char, hum)
				then
					walk.Jump()
					lastJumpAt = now
				end
				preRender:Wait()
			else
				local startFrame = sessionState.Frame
				farm(options)
				if sessionState.Frame == startFrame then
					preRender:Wait()
				end
			end
		else
			preRender:Wait()
		end
	end

	stopMoving()
	if isPlayerDead() then
		return "died"
	end
	if context.Cancelled then
		return "cancelled"
	end
	return "timeout"
end

tasks.Add("mondo", function()
	if not configState.mondo or not isMobAlive(items.Mondo) or os.clock() < (retryAt.mondo or 0) then
		return true
	end
	local outcome = killMondoChick(240)
	if outcome == "killed" then
		if configState.mondo_loot then
			return lootBoss("Mondo Chick", "Mountain Top Field", 4.0, 30)
		end
		return true
	end
	if outcome == "died" or outcome == "cancelled" or outcome == "timeout" or outcome == "missing" or outcome == "move_failed" then
		retryAt.mondo = os.clock() + (if outcome == "died" then 180 else 30)
		return false
	end
	return true
end)

tasks.Add("stump_snail", function()
	if not configState.snail or os.clock() < (retryAt.stump_snail or 0) then
		return true
	end
	if not isMobAlive(items.StumpSnail) then
		local okReady, ready = pcall(gameBridge.IsMobReady, "StumpSnail")
		if not okReady or not ready then
			return true
		end
	end
	local outcome = engageFieldBoss("StumpSnail", "Stump Field", "Training Stump Snail", 180, "StumpSnail")
	if outcome == "killed" then
		if configState.snail_loot then
			return lootBoss("Stump Snail", "Stump Field", 3.5, 25)
		end
		return true
	end
	if outcome == "died" or outcome == "cancelled" or outcome == "timeout" or outcome == "missing" or outcome == "move_failed" then
		retryAt.stump_snail = os.clock() + (if outcome == "died" then 180 else 30)
		return false
	end
	return true
end)

local function isViciousAllowed(vicious)
	if type(vicious) ~= "table" then
		return false
	end
	if
		not configState.vicious
		or (vicious.Lvl or 1) < (tonumber(configState.vicious_min) or 1)
		or (vicious.Lvl or 1) > (tonumber(configState.vicious_max) or 12)
		or (configState.vicious_gifted and not vicious.Gifted)
		or (vicious.Field and not fieldSafetyCheck(vicious.Field))
	then
		return false
	end

	if not configState.vicious_daily or (configState.vicious_ignore and vicious.Gifted) then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	local last = if okCache and type(cache) == "table" and type(cache.SystemTimes) == "table"
		then cache.SystemTimes.DailyVStingers
		else nil
	return not last or workspace:GetServerTimeNow() - last > 24 * 3600
end

local function killViciousBee(data)
	local console = sessionState.Console
	if console then
		console.Status(nil, `Killing Lvl {data.Lvl or 1}{if data.Gifted then " Gifted" else ""} Vicious Bee in {data.Field}`)
	end
	fields.Set(data.Field)

	local instance = data.Instance
	local fieldPos = sessionState.FieldPosition
	local fieldY = if fieldPos then fieldPos.Y else data.Root.Position.Y

	local options = {
		Range = 30,
		SkipMask = true,
		SkipMats = true,
		SkipConvert = true,
		SkipSprinklers = true,
		SkipAvoidMobs = true,
		SkipStatus = true,
	}

	while sessionState.Active and configState.autofarm and instance.Parent and not context.Cancelled and not isPlayerDead() do
		local startFrame = sessionState.Frame
		if data.Root and data.Root.Parent then
			local pos = data.Root.Position
			options.Origin = Vector3.new(pos.X, fieldY, pos.Z)
		end
		farm(options)
		if sessionState.Frame == startFrame then
			preRender:Wait()
		end
	end

	stopMoving()
	if isPlayerDead() then
		return "died"
	end
	if context.Cancelled then
		return "cancelled"
	end
	return "killed"
end

local VICIOUS_SPAWN_FIELDS = {
	"Clover Field",
	"Spider Field",
	"Cactus Field",
	"Rose Field",
	"Mountain Top Field",
	"Pepper Patch",
}
local nextViciousPatrolAt = 0
local wasNightForVicious = false

local function isNightTime()
	local ct = lighting.ClockTime
	return ct >= 18.5 or ct <= 6.0
end

local function isViciousSearchBlockedByDaily()
	if not configState.vicious_daily or configState.vicious_ignore then
		return false
	end
	local okCache, cache = pcall(gameBridge.Cache)
	local last = if okCache and type(cache) == "table" and type(cache.SystemTimes) == "table"
		then cache.SystemTimes.DailyVStingers
		else nil
	return last ~= nil and workspace:GetServerTimeNow() - last <= 24 * 3600
end

local function findWaitingThorn()
	local particles = workspace:FindFirstChild("Particles")
	local wts = if particles then particles:FindFirstChild("WTs") else nil
	if not wts then
		return nil, nil
	end
	for _, child in ipairs(wts:GetChildren()) do
		if child:IsA("BasePart") and string.find(child.Name, "Thorn", 1, true) then
			local fName = fields.Find(child.Position)
			if fName and fields.List()[fName] and fieldSafetyCheck(fName) then
				return child, fName
			end
		end
	end
	return nil, nil
end

local function wakeWaitingThorn(thornPart, fieldName)
	local console = sessionState.Console
	if console then
		console.Log(`Vicious Bee: Found WaitingThorn in {fieldName} — waking up`)
		console.Status(true, `Vicious Bee: Waking thorn in {fieldName}`)
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	fields.Set(fieldName, false)

	if not movement.Move(thornPart.Position, fieldName) then
		if prevFieldName and prevFieldName ~= fieldName then
			fields.Set(prevFieldName, false)
		end
		return false
	end

	-- Walk directly onto the WaitingThorn to trigger Vicious Bee spawn (native MoveTo, zero Tween/WalkSpeed)
	local deadline = os.clock() + 6.0
	local lastMoveTo = 0
	while os.clock() < deadline and not context.Cancelled and not isPlayerDead() and configState.autofarm and configState.vicious do
		if items.Vicious then
			break
		end
		if not thornPart.Parent then
			break
		end
		local root = sessionState.Root
		local hum = sessionState.Humanoid
		if not root or not hum then
			break
		end
		local tPos = thornPart.Position
		local now = os.clock()
		if now - lastMoveTo >= 0.25 then
			hum:MoveTo(Vector3.new(tPos.X, root.Position.Y, tPos.Z))
			lastMoveTo = now
		end
		preRender:Wait()
	end

	stopMoving()

	-- Wait briefly for Vicious Bee monster to finish spawning
	local spawnWait = os.clock() + 4.0
	while not items.Vicious and os.clock() < spawnWait and not context.Cancelled and not isPlayerDead() do
		task.wait(0.15)
	end

	if not items.Vicious and prevFieldName and prevFieldName ~= fieldName then
		fields.Set(prevFieldName, false)
	end
	return items.Vicious ~= nil
end

local function searchAndWakeVicious()
	if not configState.vicious_search or isViciousSearchBlockedByDaily() then
		return false
	end

	local thorn, thornField = findWaitingThorn()
	if thorn and thornField then
		return wakeWaitingThorn(thorn, thornField)
	end

	local nightNow = isNightTime()
	if not nightNow then
		wasNightForVicious = false
		return false
	end
	if not wasNightForVicious then
		wasNightForVicious = true
		nextViciousPatrolAt = 0
	end

	if os.clock() < nextViciousPatrolAt then
		return false
	end

	local console = sessionState.Console
	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	nextViciousPatrolAt = os.clock() + 90

	for _, fName in ipairs(VICIOUS_SPAWN_FIELDS) do
		if context.Cancelled or isPlayerDead() or not configState.autofarm or not configState.vicious or not configState.vicious_search then
			break
		end
		if items.Vicious then
			return true
		end
		if not fields.List()[fName] or not fieldSafetyCheck(fName) then
			continue
		end

		local liveThorn, liveField = findWaitingThorn()
		if liveThorn and liveField then
			return wakeWaitingThorn(liveThorn, liveField)
		end

		if console then
			console.Status(true, `Vicious Bee: Searching {fName}`)
		end

		fields.Set(fName, false)
		local fPos = sessionState.FieldPosition
		if fPos and movement.Move(fPos, fName) then
			local checkEnd = os.clock() + 0.6
			while os.clock() < checkEnd and not context.Cancelled and not isPlayerDead() do
				if items.Vicious then
					return true
				end
				local foundThorn, foundField = findWaitingThorn()
				if foundThorn and foundField then
					return wakeWaitingThorn(foundThorn, foundField)
				end
				task.wait(0.1)
			end
		end
	end

	if not items.Vicious and prevFieldName then
		fields.Set(prevFieldName, false)
	end
	return items.Vicious ~= nil
end

local wtParticles = workspace:FindFirstChild("Particles")
local wtFolder = if wtParticles then wtParticles:FindFirstChild("WTs") else nil
if wtFolder then
	connections.Add("vicious_wt_added", wtFolder.ChildAdded:Connect(function(child)
		if configState.vicious and configState.vicious_search and string.find(child.Name, "Thorn", 1, true) then
			tasks.Cancel("vicious", true, sessionState.Task1, "Cancelled", true)
		end
	end))
end

tasks.Add("vicious", function()
	if not configState.vicious then
		updateBabyLovePrio("vicious", false)
		return true
	end

	local vicious = items.Vicious
	if not vicious then
		if configState.vicious_search then
			searchAndWakeVicious()
			vicious = items.Vicious
		end
		if not vicious then
			updateBabyLovePrio("vicious", false)
			if not configState.vicious_search then
				tasks.EnabledTasks.vicious = nil
			end
			return true
		end
	end
	local viciousInst = resolveMonsterInstance(vicious)
	if not viciousInst or not isMobAlive(viciousInst) then
		updateBabyLovePrio("vicious", false)
		return true
	end
	if type(vicious) == "table" and not isViciousAllowed(vicious) then
		updateBabyLovePrio("vicious", false)
		return true
	end
	if not checkBabyLoveReady("vicious", "Vicious Bee", "vicious_baby_love") then
		return true
	end
	local fieldName = if type(vicious) == "table" and type(vicious.Field) == "string" then vicious.Field else nil
	if not fieldName then
		local pos = getMonsterPosition(viciousInst)
		fieldName = if pos then fields.Find(pos) else nil
	end
	if fieldName then
		local outcome = if type(vicious) == "table" and vicious.Root
			then killViciousBee(vicious)
			else engageFieldBoss("Vicious", fieldName, "Fighting Vicious Bee", 180)
		if outcome == "killed" then
			if configState.vicious_loot then
				return lootBoss("Vicious Bee", fieldName, 3.0, 15)
			end
			return true
		end
		return outcome ~= "died" and outcome ~= "cancelled"
	end
	return true
end)

local BOSS_TOGGLES = {
	{ Config = "crab", Task = "crab" },
	{ Config = "king_beetle", Task = "king_beetle", BabyLove = "king_beetle_baby_love" },
	{ Config = "tunnel_bear", Task = "tunnel_bear", BabyLove = "tunnel_bear_baby_love" },
	{ Config = "mondo", Task = "mondo" },
	{ Config = "snail", Task = "stump_snail" },
}

for _, entry in BOSS_TOGGLES do
	local function syncBoss()
		retryAt[entry.Task] = nil
		if entry.Task == "king_beetle" then
			kingBeetleWaitBeesUntil = 0
		end
		if entry.BabyLove and configState[entry.Config] ~= true then
			updateBabyLovePrio(entry.Task, false)
		end
		tasks.Cancel(entry.Task, configState[entry.Config] == true, sessionState.Task1, "Cancelled", true)
	end
	syncBoss()
	config.OnChange(entry.Config, syncBoss)
	if entry.BabyLove then
		config.OnChange(entry.BabyLove, function(enabled)
			if not enabled then
				updateBabyLovePrio(entry.Task, false)
			end
		end)
	end
end

local function syncVicious()
	if not configState.vicious then
		updateBabyLovePrio("vicious", false)
	end
	local hasVicious = resolveMonsterInstance(items.Vicious) ~= nil
	local shouldEnable = configState.vicious == true and (hasVicious or configState.vicious_search == true)
	tasks.Cancel("vicious", shouldEnable, sessionState.Task1, "Cancelled", true)
end

syncVicious()
config.OnChange("vicious", syncVicious)
config.OnChange("vicious_search", syncVicious)
config.OnChange("vicious_daily", syncVicious)
config.OnChange("vicious_gifted", syncVicious)
config.OnChange("vicious_ignore", syncVicious)
config.OnChange("vicious_min", syncVicious)
config.OnChange("vicious_max", syncVicious)

config.OnChange("vicious_baby_love", function(enabled)
	if not enabled then
		updateBabyLovePrio("vicious", false)
	end
end)

config.OnChange("baby_love_farm", function(enabled)
	if not enabled then
		clearBabyLovePrio()
	else
		syncBabyLovePrio()
	end
end)

return nil
