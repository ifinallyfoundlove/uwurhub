-- @module MobsTask: Hunts selected Combat-tab and quest mobs by field with smart avoidance and drop looting
local taskQueue = Modules.TaskQueue()
local items = Modules.TrackedItemsStore().Items
local preRender = Modules.Services().RunService.PreRender

local config = Modules.ConfigManager()
local configState = config.State
local configValues = config.Values

local playerState = Modules.SessionState()
local context = playerState.Context

local gameBridge = Modules.GameBridge()
local fields = Modules.Fields()
local questTracker = Modules.QuestTracker()

local farm = Modules.FarmRunner().Farm
local loot = Modules.LootHelper()
local avoidMobs = Modules.AvoidMobsTask()

local mobConstants = Modules.MobConstants()
local mobSettings = mobConstants.Settings
local mobSpawners = mobConstants.Spawners

local flowerZones = workspace.FlowerZones
local skippedUntil = {}
local nextCheck = 0

local function getEnabledMobs()
	local enabled = {}
	for _, settingId in mobSettings do
		enabled[settingId] = configValues[settingId] == true
	end

	if configState.quest_enabled and configState.quest_mobs then
		questTracker.Refresh()
		for _, quest in questTracker.State.Priority do
			local settingId = if quest.MonsterType then mobSettings[quest.MonsterType] else nil
			if settingId then
				enabled[settingId] = true
			end
		end
	end

	return enabled
end

local function findTargetField()
	local now = os.clock()
	local startPos = playerState.Root.Position
	local enabled = getEnabledMobs()
	local cache = gameBridge.Cache()
	local killTimes = if type(cache) == "table" and type(cache.MonsterTimes) == "table" then cache.MonsterTimes else {}

	local nearestField
	local nearestDistSq = math.huge
	local nearestSpawners = {}

	for fieldName, spawners in mobSpawners do
		if not fields.FieldNames[fieldName] then
			continue
		end

		local ready = {}
		for spawnerName, settingId in spawners do
			if enabled[settingId] and now >= (skippedUntil[spawnerName] or 0) and gameBridge.IsMobReady(spawnerName) then
				ready[spawnerName] = killTimes[spawnerName] or 0
			end
		end

		if next(ready) then
			local zone = flowerZones:FindFirstChild(fieldName)
			if zone then
				local pos = zone.Position
				local dx = pos.X - startPos.X
				local dz = pos.Z - startPos.Z
				local distSq = dx * dx + dz * dz
				if distSq < nearestDistSq then
					nearestField = fieldName
					nearestDistSq = distSq
					nearestSpawners = ready
				end
			end
		end
	end

	return nearestField, nearestSpawners
end

local function skipSpawnersFor(spawners, seconds)
	local endTime = os.clock() + seconds
	for spawnerName in spawners do
		skippedUntil[spawnerName] = endTime
	end
end

taskQueue.Add("mobs", function()
	if os.clock() < nextCheck then
		return true
	end
	nextCheck = os.clock() + 3

	local fieldName, remaining = findTargetField()
	if not fieldName then
		return true
	end

	local console = playerState.Console
	if console then
		console.Status(nil, "Killing mobs in", fieldName)
	end
	fields.Set(fieldName)

	local start = os.clock()
	local lastActive = start
	local mobRoots = {}
	local killed = 0

	while playerState.Active and configState.autofarm and next(remaining) and os.clock() - start < 90 do
		for mob in items.Mob do
			local root = if avoidMobs.IsChasing(mob) then mob:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and (root.Position - playerState.Root.Position).Magnitude < 90 then
				mobRoots[root] = true
				lastActive = os.clock()
			end
		end

		local avoid = avoidMobs.GetAvoid()
		if fields.Find(playerState.Root.Position) ~= fieldName then
			lastActive = os.clock()
		elseif os.clock() - lastActive > 10 then
			break
		end

		local startFrame = playerState.Frame
		farm({
			SkipConvert = true,
			SkipSprinklers = true,
			SkipMats = true,
			Avoid = avoid,
			AvoidMobs = avoid ~= nil,
		})
		if playerState.Frame == startFrame then
			preRender:Wait()
		end

		if playerState.Humanoid.Health <= 0 then
			if console then
				console.Warn("Died while killing mobs in", fieldName)
			end
			skipSpawnersFor(remaining, 900)
			return false
		elseif context.Cancelled then
			return false
		end

		local cache = gameBridge.Cache()
		local killTimes = if type(cache) == "table" and type(cache.MonsterTimes) == "table" then cache.MonsterTimes else {}
		for spawnerName, lastKill in remaining do
			if (killTimes[spawnerName] or 0) ~= lastKill then
				remaining[spawnerName] = nil
				killed += 1
			end
		end
	end

	if not playerState.Active or not configState.autofarm then
		return false
	end

	skipSpawnersFor(remaining, 180)

	if killed > 0 then
		if console then
			console.Log("Killed", killed, "mobs in", fieldName)
		end
		local origins = {}
		for root in mobRoots do
			table.insert(origins, root.Position)
		end
		if #origins == 0 then
			table.insert(origins, playerState.Root.Position)
		end
		loot(fieldName, 2, 12, origins)
	else
		nextCheck = os.clock() + 60
	end

	return false
end, { "Passive" })

local function refresh()
	table.clear(skippedUntil)
	local enabled = configState.quest_enabled and configState.quest_mobs
	for _, settingId in mobSettings do
		enabled = enabled or configValues[settingId] == true
	end
	nextCheck = 0
	taskQueue.Cancel("mobs", enabled, playerState.Task1, "Cancelled", true)
end

for _, settingId in mobSettings do
	config.OnChange(settingId, refresh)
end
config.OnChange("quest_mobs", refresh)
config.OnChange("quest_enabled", refresh)

refresh()
return refresh
