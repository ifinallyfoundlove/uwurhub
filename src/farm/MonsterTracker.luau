-- @module MonsterTracker: Tracks spawned bosses, special mobs, and field enemies in workspace.Monsters
local state = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items

local runtime = Modules.SessionState()
local context = runtime.Context

local taskController = Modules.TaskQueue()
local enabledTasks = taskController.EnabledTasks

local localPlayer = Modules.Services().LocalPlayer
local connections = Modules.ConnectionManager()
local findField = Modules.Fields().Find
local fieldSafetyCheck = Modules.FieldSafetyCheck()
local gameBridge = Modules.GameBridge()

local function isViciousAllowed(data)
	if
		not state.vicious
		or data.Lvl < (tonumber(state.vicious_min) or 1)
		or data.Lvl > (tonumber(state.vicious_max) or 12)
		or (state.vicious_gifted and not data.Gifted)
		or not fieldSafetyCheck(data.Field)
	then
		return false
	end

	if not state.vicious_daily or (state.vicious_ignore and data.Gifted) then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	local last = if okCache and type(cache) == "table" and type(cache.SystemTimes) == "table"
		then cache.SystemTimes.DailyVStingers
		else nil
	return not last or workspace:GetServerTimeNow() - last > 24 * 3600
end

local mobs = items.Mob
local trackedBosses = {}

local BOSS_NAME_MAP = {
	["Coconut Crab (Lvl 12)"] = "CocoCrab",
	["King Beetle (Lvl 7)"] = "KingBeetle",
	["Stump Snail (Lvl 6)"] = "StumpSnail",
	["Tunnel Bear (Lvl 9)"] = "TunnelBear",
}

local EVENT_MOB_MAP = {
	Stick = items.StickBug,
	Snowbear = items.Snowbear,
	["Windy Bee"] = items.WindyMob,
	["Commando Chick"] = items.Commando,
}

local function findEventMobBucket(mobName)
	for pattern, bucket in EVENT_MOB_MAP do
		if string.find(mobName, pattern, 1, true) then
			return bucket
		end
	end

	return nil
end

local function setBossTarget(itemKey, monster)
	items[itemKey] = monster

	if itemKey == "StumpSnail" then
		enabledTasks.avoid_snail = if monster then true else nil
	end
end

local function onMonsterAdded(monster)
	if not monster:IsA("Model") then
		return
	end

	local monsterName = monster.Name
	if monsterName == "Mondo Chick (Lvl 8)" then
		items.Mondo = monster
		enabledTasks.avoid_mondo = true

		if runtime.Task1 and enabledTasks.mondo then
			context.Cancelled = true
		elseif runtime.Task2 then
			context.Cancelled2 = true
		end

		return
	end

	local bossKey = BOSS_NAME_MAP[monsterName]
	if bossKey then
		local targetValue = monster:WaitForChild("Target", 2)
		if not targetValue or not targetValue:IsA("ObjectValue") or not monster.Parent or not connections.Get("monsters1") then
			return
		end

		if targetValue.Value == localPlayer then
			trackedBosses[monster] = bossKey
			setBossTarget(bossKey, monster)
		end

		return
	end

	local eventBucket = findEventMobBucket(monsterName)
	if eventBucket then
		eventBucket[monster] = true
		return
	end

	local isVicious = string.find(monsterName, "Vicious", 1, true) ~= nil
	local isAphid = not isVicious and string.find(monsterName, "Aphid", 1, true) ~= nil

	if isVicious or isAphid then
		if isAphid and not state.aphid then
			return
		end

		local root = monster:WaitForChild("HumanoidRootPart", 2)
		if not root or not root:IsA("BasePart") or not monster.Parent or not connections.Get("monsters1") then
			return
		end

		local field = findField(root.Position)
		if not field then
			return
		end

		if isVicious then
			local data = {
				Instance = monster,
				Gifted = string.find(monsterName, "Gifted Vicious", 1, true) ~= nil,
				Lvl = tonumber(string.match(monsterName, "%d+")) or 1,
				Field = field,
				Root = root,
			}

			items.Vicious = data
			enabledTasks.vicious = state.vicious
			enabledTasks.avoid_vicious = true

			if not items.SproutLooting and not items.PuffshroomLooting and isViciousAllowed(data) then
				taskController.CancelTask1("vicious")
			end
		else
			items.Aphid[monster] = { Field = field, Root = root }
			enabledTasks.avoid_aphid = true
		end
	else
		mobs[monster] = true
		local task1 = runtime.Task1

		if task1 and task1.Name == "ant_challenge" then
			context.Cancelled = true
		end

		if
			state.avoid_mobs
			and (
				string.find(monsterName, "Ladybug", 1, true)
				or string.find(monsterName, "Rhino", 1, true)
				or monsterName == "Spider (Lvl 4)"
				or string.find(monsterName, "Mantis", 1, true)
				or string.find(monsterName, "Scorpion", 1, true)
				or monsterName == "Werewolf (Lvl 7)"
			)
		then
			local targetValue = monster:WaitForChild("Target", 2)
			if targetValue and targetValue:IsA("ObjectValue") and monster.Parent and connections.Get("monsters1") then
				local targetPlayer = targetValue.Value

				if targetPlayer and targetPlayer.Name == localPlayer.Name then
					taskController.Cancel("avoid_mobs", true, runtime.Task2, "Cancelled2", true)
				end
			end
		end
	end
end

local function onMonsterRemoved(monster)
	local bossKey = trackedBosses[monster]
	local vicious = items.Vicious

	if bossKey then
		trackedBosses[monster] = nil
		setBossTarget(bossKey, nil)
	elseif items.Mondo == monster then
		items.Mondo = nil
		enabledTasks.avoid_mondo = nil
	elseif vicious and vicious.Instance == monster then
		items.Vicious = nil
		enabledTasks.avoid_vicious = nil
		if not (state.vicious and state.vicious_search) then
			enabledTasks.vicious = nil
		end
	elseif items.Aphid[monster] then
		items.Aphid[monster] = nil
		if not next(items.Aphid) then
			enabledTasks.avoid_aphid = nil
		end
	elseif mobs[monster] then
		mobs[monster] = nil
	elseif monster:IsA("Model") then
		local eventBucket = findEventMobBucket(monster.Name)

		if eventBucket then
			eventBucket[monster] = nil
		end
	end
end

local monstersFolder = workspace.Monsters
connections.Add("monsters1", monstersFolder.ChildAdded:Connect(onMonsterAdded))
connections.Add("monsters2", monstersFolder.ChildRemoved:Connect(onMonsterRemoved))

for _, monster in monstersFolder:GetChildren() do
	task.spawn(onMonsterAdded, monster)
end

return nil
