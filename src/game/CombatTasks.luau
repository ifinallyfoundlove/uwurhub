-- @module CombatTasks: Registers boss and mob combat tasks using walking MovementController (no Tween/WalkSpeed writes)
local tasks = Modules.TaskQueue()
local configState = Modules.ConfigManager().State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local fields = Modules.Fields()
local items = Modules.TrackedItemsStore().Items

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
	local root = sessionState.Root
	while sessionState.Active and os.clock() < deadline do
		local boss = resolveMonsterInstance(items[bossKey])
		if not isMobAlive(boss) then
			return true
		end
		local bossPos = getMonsterPosition(boss)
		if bossPos and root then
			-- Orbit at safe walking distance around boss
			local angle = os.clock() * 1.4
			local targetPos = bossPos + Vector3.new(math.cos(angle) * 14, 0, math.sin(angle) * 14)
			movement.FarmParticle(targetPos, 4)
		end
		task.wait(0.2)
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

	local deadline = os.clock() + (maxWaitSec or 25)
	while sessionState.Active and os.clock() < deadline do
		local okStill, stillReady = pcall(gameBridge.IsMobReady, spawnerName)
		if okStill and not stillReady then
			return true
		end
		task.wait(0.5)
	end
	return true
end

tasks.Add("crab", function()
	if not configState.crab or not isMobAlive(items.CocoCrab) then
		return true
	end
	return engageFieldBoss("CocoCrab", "Coconut Field", "Fighting Coconut Crab", 300)
end)

tasks.Add("king_beetle", function()
	if not configState.king_beetle then
		return true
	end
	return runSpawnerByType("King Beetle", "Fighting King Beetle", 45)
end)

tasks.Add("tunnel_bear", function()
	if not configState.tunnel_bear then
		return true
	end
	return runSpawnerByType("Tunnel Bear", "Fighting Tunnel Bear", 60)
end)

tasks.Add("mondo", function()
	if not configState.mondo or not isMobAlive(items.Mondo) then
		return true
	end
	return engageFieldBoss("Mondo", "Mountain Top Field", "Fighting Mondo Chick", 240)
end)

tasks.Add("stump_snail", function()
	if not configState.snail or not isMobAlive(items.StumpSnail) then
		return true
	end
	return engageFieldBoss("StumpSnail", "Stump Field", "Training Stump Snail", 180)
end)

local MOB_TYPES = {
	{ Config = "ladybug", MonsterType = "Ladybug" },
	{ Config = "beetle", MonsterType = "Rhino Beetle" },
	{ Config = "spider", MonsterType = "Spider" },
	{ Config = "mantis", MonsterType = "Mantis" },
	{ Config = "scorpion", MonsterType = "Scorpion" },
	{ Config = "werewolf", MonsterType = "Werewolf" },
}

tasks.Add("mobs", function()
	for _, entry in MOB_TYPES do
		if configState[entry.Config] then
			local spawnerName = findSpawnerByMonsterType(entry.MonsterType)
			if spawnerName then
				return runSpawnerByType(entry.MonsterType, `Hunting {entry.MonsterType}`, 25)
			end
		end
	end
	return true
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

return nil
