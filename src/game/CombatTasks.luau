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
local KING_BEETLE_ORBIT_RADIUS = 16
local KING_BEETLE_ORBIT_SPEED = 2.2
local KING_BEETLE_DODGE_DIST_SQ = 18 * 18
local JUMP_COOLDOWN = 1.2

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

local function fightKingBeetleInCircle(spawnerName, centerPos, maxWaitSec)
	local deadline = os.clock() + (maxWaitSec or 60)
	local lastJumpAt = 0
	local lastReadyCheck = 0
	local angle = 0

	while sessionState.Active and not context.Cancelled and not isPlayerDead() and os.clock() < deadline do
		local now = os.clock()
		if now - lastReadyCheck >= 0.4 then
			lastReadyCheck = now
			local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
			if okStill and not stillReady then
				stopMoving()
				return true
			end
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		local char = sessionState.Character
		if not root or not hum or not char then
			break
		end

		-- Smooth circular walking inside cave (zero glider/Tween/WalkSpeed)
		angle += KING_BEETLE_ORBIT_SPEED * (1 / 60)
		local targetPos = Vector3.new(
			centerPos.X + math.cos(angle) * KING_BEETLE_ORBIT_RADIUS,
			root.Position.Y,
			centerPos.Z + math.sin(angle) * KING_BEETLE_ORBIT_RADIUS
		)

		local dx = targetPos.X - root.Position.X
		local dz = targetPos.Z - root.Position.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist > 0.25 then
			hum:Move(Vector3.new(dx / dist, 0, dz / dist), false)
		end

		-- Single grounded jump dodge only (never double-jump so glider never opens)
		local kbPos = getMonsterPosition(items.KingBeetle)
		if kbPos and now - lastJumpAt >= JUMP_COOLDOWN then
			local kdx = kbPos.X - root.Position.X
			local kdz = kbPos.Z - root.Position.Z
			if (kdx * kdx + kdz * kdz) < KING_BEETLE_DODGE_DIST_SQ
				and hum.FloorMaterial ~= Enum.Material.Air
				and not walk.InAir(char, hum)
			then
				walk.Jump()
				lastJumpAt = now
			end
		end

		local dt = heartbeat:Wait()
		if dt and dt > 0 and dt < 0.2 then
			angle += KING_BEETLE_ORBIT_SPEED * (dt - 1 / 60)
		end
	end

	stopMoving()
	if isPlayerDead() or context.Cancelled then
		return false
	end
	return true
end

local function runSpawnerByType(monsterTypeName, statusLabel, maxWaitSec, circleDodge)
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

	if circleDodge then
		return fightKingBeetleInCircle(spawnerName, part.Position, maxWaitSec)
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
	if not checkBabyLoveReady("King Beetle") then
		return true
	end
	local ok = runSpawnerByType("King Beetle", "Fighting King Beetle", 60, true)
	if not ok then
		retryAt.king_beetle = os.clock() + (if isPlayerDead() then 180 else 30)
	end
	return ok
end)

tasks.Add("tunnel_bear", function()
	if not configState.tunnel_bear or os.clock() < (retryAt.tunnel_bear or 0) then
		return true
	end
	if not checkBabyLoveReady("Tunnel Bear") then
		return true
	end
	local ok = runSpawnerByType("Tunnel Bear", "Fighting Tunnel Bear", 60, false)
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
