-- @module CombatTasks: Registers boss and mob combat tasks using walking MovementController (no Tween/WalkSpeed writes)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local fields = Modules.Fields()
local items = Modules.TrackedItemsStore().Items

local retryAt = {}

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
	if not configState.crab or os.clock() < (retryAt.crab or 0) then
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
		retryAt.crab = os.clock() + 30
	end
	return ok
end)

tasks.Add("king_beetle", function()
	if not configState.king_beetle or os.clock() < (retryAt.king_beetle or 0) then
		return true
	end
	local ok = runSpawnerByType("King Beetle", "Fighting King Beetle", 45)
	if not ok then
		retryAt.king_beetle = os.clock() + 30
	end
	return ok
end)

tasks.Add("tunnel_bear", function()
	if not configState.tunnel_bear or os.clock() < (retryAt.tunnel_bear or 0) then
		return true
	end
	local ok = runSpawnerByType("Tunnel Bear", "Fighting Tunnel Bear", 60)
	if not ok then
		retryAt.tunnel_bear = os.clock() + 30
	end
	return ok
end)

tasks.Add("mondo", function()
	if not configState.mondo or not isMobAlive(items.Mondo) or os.clock() < (retryAt.mondo or 0) then
		return true
	end
	local ok = engageFieldBoss("Mondo", "Mountain Top Field", "Fighting Mondo Chick", 240)
	if not ok then
		retryAt.mondo = os.clock() + 30
	end
	return ok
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
	local ok = engageFieldBoss("StumpSnail", "Stump Field", "Training Stump Snail", 180)
	if not ok then
		retryAt.stump_snail = os.clock() + 30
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

return nil
