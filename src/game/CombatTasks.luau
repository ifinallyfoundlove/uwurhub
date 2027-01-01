-- @module CombatTasks: Registers boss combat tasks with Baby Love gating, death/cancel exit, and grounded King Beetle circling (no Tween/WalkSpeed/Glider)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local context = sessionState.Context
local heartbeat = Modules.Services().RunService.Heartbeat
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local walk = Modules.Movement()
local fields = Modules.Fields()
local items = Modules.TrackedItemsStore().Items

local retryAt = {}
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
	while sessionState.Active and configState.king_beetle and isPlayerDead() do
		task.wait(0.25)
	end
	if not sessionState.Active or not configState.king_beetle then
		return false
	end

	kingBeetleWaitBeesUntil = os.clock() + KB_BEE_WAIT_SEC
	local lastShown = -1
	while sessionState.Active and configState.king_beetle and os.clock() < kingBeetleWaitBeesUntil do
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
	if context.Cancelled and not isPlayerDead() and configState.king_beetle then
		context.Cancelled = nil
	end
	return sessionState.Active and configState.king_beetle and not isPlayerDead()
end

local function clearBabyLovePrio()
	if items.TaskPrioTokens then
		items.TaskPrioTokens["Baby Love"] = nil
	end
end

local function checkBabyLoveReady(bossLabel)
	if not configState.baby_love then
		clearBabyLovePrio()
		return true
	end

	local startTick, stacks = gameBridge.GetBuffInfo("Baby Love")
	if startTick or stacks then
		clearBabyLovePrio()
		return true
	end

	if configState.baby_love_farm and items.TaskPrioTokens then
		items.TaskPrioTokens["Baby Love"] = true
		local console = sessionState.Console
		if console then
			console.Status(true, "Farming Baby Love for", bossLabel)
		end
	else
		clearBabyLovePrio()
	end
	return false
end

local function engageFieldBoss(bossKey, fieldName, statusLabel, maxWaitSec)
	local console = sessionState.Console
	if console then
		console.Status(true, statusLabel)
	end
	if sessionState.FieldName ~= fieldName then
		fields.Set(fieldName, true)
	end

	local deadline = os.clock() + (maxWaitSec or 180)
	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local boss = resolveMonsterInstance(items[bossKey])
		if not isMobAlive(boss) then
			stopMoving()
			return true
		end
		local bossPos = getMonsterPosition(boss)
		local root = sessionState.Root
		if bossPos and root then
			local angle = os.clock() * 1.4
			local targetPos = bossPos + Vector3.new(math.cos(angle) * 14, 0, math.sin(angle) * 14)
			movement.FarmParticle(targetPos, 4)
		end
		task.wait(0.1)
	end

	stopMoving()
	if isPlayerDead() or context.Cancelled then
		return false
	end
	return true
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
	local console = sessionState.Console

	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local now = os.clock()
		if now - lastReadyCheck >= 0.4 then
			lastReadyCheck = now
			local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
			if okStill and not stillReady then
				stopMoving()
				return "killed"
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
			hum:Move(desiredDir.Unit, false)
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

		heartbeat:Wait()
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

local function runSpawnerByType(monsterTypeName, statusLabel, maxWaitSec)
	local spawnerName, spawner = findSpawnerByMonsterType(monsterTypeName)
	if not spawnerName or not spawner then
		return true
	end
	local part = if spawner:IsA("BasePart") then spawner else spawner:FindFirstChildWhichIsA("BasePart")
	if not part then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Status(true, statusLabel)
	end
	if not movement.Move(part.Position, spawnerName, nil, true) then
		return false
	end

	if isPlayerDead() or context.Cancelled then
		stopMoving()
		return false
	end

	local deadline = os.clock() + (maxWaitSec or 25)
	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
		if okStill and not stillReady then
			stopMoving()
			return true
		end
		task.wait(0.25)
	end

	stopMoving()
	if isPlayerDead() or context.Cancelled then
		return false
	end
	return true
end

tasks.Add("crab", function()
	if not configState.crab or os.clock() < (retryAt.crab or 0) then
		return true
	end
	if not checkBabyLoveReady("Coconut Crab") then
		return true
	end
	if not isMobAlive(items.CocoCrab) then
		local okReady, ready = pcall(gameBridge.IsMobReady, "CoconutCrab")
		if not okReady or not ready then
			return true
		end
	end
	local ok = engageFieldBoss("CocoCrab", "Coconut Field", "Fighting Coconut Crab", 300)
	if not ok then
		retryAt.crab = os.clock() + (if isPlayerDead() then 180 else 30)
	end
	return ok
end)

tasks.Add("king_beetle", function()
	if not configState.king_beetle or os.clock() < (retryAt.king_beetle or 0) then
		return true
	end
	local spawnerName = findSpawnerByMonsterType("King Beetle")
	if not spawnerName then
		return true
	end
	if not checkBabyLoveReady("King Beetle") then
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

	local outcome = fightKingBeetleInCircle(spawnerName, 180)
	if outcome == "died" then
		waitForBeesAfterDeath("King Beetle")
		return false
	elseif outcome == "killed" then
		return true
	elseif outcome == "cancelled" then
		return false
	end
	retryAt.king_beetle = os.clock() + 10
	return false
end)

tasks.Add("tunnel_bear", function()
	if not configState.tunnel_bear or os.clock() < (retryAt.tunnel_bear or 0) then
		return true
	end
	if not checkBabyLoveReady("Tunnel Bear") then
		return true
	end
	local ok = runSpawnerByType("Tunnel Bear", "Fighting Tunnel Bear", 60)
	if not ok then
		retryAt.tunnel_bear = os.clock() + (if isPlayerDead() then 180 else 30)
	end
	return ok
end)

tasks.Add("mondo", function()
	if not configState.mondo or not isMobAlive(items.Mondo) or os.clock() < (retryAt.mondo or 0) then
		return true
	end
	local ok = engageFieldBoss("Mondo", "Mountain Top Field", "Fighting Mondo Chick", 240)
	if not ok then
		retryAt.mondo = os.clock() + (if isPlayerDead() then 180 else 30)
	end
	return ok
end)

tasks.Add("stump_snail", function()
	if not configState.snail or os.clock() < (retryAt.stump_snail or 0) then
		return true
	end
	if not checkBabyLoveReady("Stump Snail") then
		return true
	end
	if not isMobAlive(items.StumpSnail) then
		local okReady, ready = pcall(gameBridge.IsMobReady, "StumpSnail")
		if not okReady or not ready then
			return true
		end
	end
	local ok = engageFieldBoss("StumpSnail", "Stump Field", "Training Stump Snail", 180)
	if not ok then
		retryAt.stump_snail = os.clock() + (if isPlayerDead() then 180 else 30)
	end
	return ok
end)

tasks.Add("vicious", function()
	if not configState.vicious then
		return true
	end
	local vicious = items.Vicious
	local viciousInst = resolveMonsterInstance(vicious)
	if not viciousInst or not isMobAlive(viciousInst) then
		return true
	end
	local fieldName = if type(vicious) == "table" and type(vicious.Field) == "string" then vicious.Field else nil
	if not fieldName then
		local pos = getMonsterPosition(viciousInst)
		fieldName = if pos then fields.Find(pos) else nil
	end
	if fieldName then
		return engageFieldBoss("Vicious", fieldName, "Fighting Vicious Bee", 180)
	end
	return true
end)

local BOSS_TOGGLES = {
	{ Config = "crab", Task = "crab" },
	{ Config = "king_beetle", Task = "king_beetle" },
	{ Config = "tunnel_bear", Task = "tunnel_bear" },
	{ Config = "mondo", Task = "mondo" },
	{ Config = "snail", Task = "stump_snail" },
}

for _, entry in BOSS_TOGGLES do
	local function syncBoss()
		retryAt[entry.Task] = nil
		if entry.Task == "king_beetle" then
			kingBeetleWaitBeesUntil = 0
		end
		tasks.Cancel(entry.Task, configState[entry.Config] == true, sessionState.Task1, "Cancelled", true)
	end
	syncBoss()
	config.OnChange(entry.Config, syncBoss)
end

config.OnChange("vicious", function(enabled)
	local hasVicious = resolveMonsterInstance(items.Vicious) ~= nil
	tasks.Cancel("vicious", enabled == true and hasVicious, sessionState.Task1, "Cancelled", true)
end)

config.OnChange("baby_love", function(enabled)
	if not enabled then
		clearBabyLovePrio()
	end
end)

config.OnChange("baby_love_farm", function(enabled)
	if not enabled then
		clearBabyLovePrio()
	end
end)

return nil
