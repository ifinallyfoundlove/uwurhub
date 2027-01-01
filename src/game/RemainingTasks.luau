-- @module RemainingTasks: Registers the remaining 15 TaskPriorities tasks (hidden_stickers, amulet, ant_challenge, dapper_shop, gummy_beacon, field_boost, guiding, combo_field, quests_priority, hive, progression, rare, avoid_mobs, graph_status, farm_graph_status)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local fields = Modules.Fields()
local toyRunner = Modules.ToyRunner()
local items = Modules.TrackedItemsStore().Items
local replicatedStorage = Modules.Services().ReplicatedStorage

local eventsOk, eventsModule = pcall(function()
	return require(replicatedStorage.Events)
end)

local hiddenStickers = {}
local lastDapperCheck = 0
local lastBeaconCheck = 0

if eventsOk and type(eventsModule) == "table" and type(eventsModule.ClientListen) == "function" then
	pcall(eventsModule.ClientListen, "HiddenStickerEvent", function(data)
		if type(data) ~= "table" or data.ID == nil then
			return
		end
		if data.CFrame then
			hiddenStickers[data.ID] = {
				ID = data.ID,
				Type = data.Type,
				Position = data.CFrame.Position,
			}
			tasks.EnabledTasks.hidden_stickers = true
		else
			hiddenStickers[data.ID] = nil
			if not next(hiddenStickers) then
				tasks.EnabledTasks.hidden_stickers = nil
			end
		end
	end)
end

tasks.Add("hidden_stickers", function()
	if not next(hiddenStickers) then
		return true
	end
	local okCache, cache = pcall(gameBridge.Cache)
	local hasSeeker = okCache and type(cache) == "table" and cache.EquippedCollector == "Sticker-Seeker"

	for id, info in hiddenStickers do
		if info.Type ~= "Seeker" or hasSeeker then
			local console = sessionState.Console
			if console then
				console.Status(true, "Collecting hidden sticker:", tostring(info.Type))
			end
			if movement.Move(info.Position, "Hidden Sticker", nil, true) then
				pcall(gameBridge.Event.HiddenStickerEvent, id)
				hiddenStickers[id] = nil
				task.wait(0.3)
			end
			break
		end
	end
	return true
end)

tasks.Add("amulet", function()
	local autoAny = configState.amulet_ant or configState.amulet_kb or configState.amulet_snail or configState.amulet_cog
	if not autoAny then
		return true
	end
	local keepOld = configState.amulet_ant_old or configState.amulet_kb_old or configState.amulet_snail_old or configState.amulet_cog_old
	local playerGui = Modules.Services().LocalPlayer:FindFirstChild("PlayerGui")
	local screenGui = playerGui and playerGui:FindFirstChild("ScreenGui")
	local rewards = screenGui and screenGui:FindFirstChild("RewardsPopUp")
	if rewards and rewards.Visible then
		local btnName = if keepOld then "NoButton" else "YesButton"
		local btn = rewards:FindFirstChild(btnName)
		if btn and btn:IsA("GuiButton") and getconnections then
			for _, conn in getconnections(btn.MouseButton1Click) do
				if conn.Function then
					pcall(conn.Function)
				end
			end
		end
	end
	return true
end)

tasks.Add("ant_challenge", function()
	if not configState.ant then
		return true
	end
	local okCache, cache = pcall(gameBridge.Cache)
	local antPasses = if okCache and type(cache) == "table" and type(cache.Eggs) == "table" then (tonumber(cache.Eggs.AntPass) or 0) else 0
	if antPasses <= 0 then
		if configState.ant_buy_pass then
			local dispenser = workspace.Toys:FindFirstChild("Ant Pass Dispenser")
			local platform = dispenser and dispenser:FindFirstChild("Platform")
			if dispenser and platform and platform:IsA("BasePart") then
				toyRunner.DoToy("Ant Pass Dispenser", { Instance = dispenser, Position = platform.Position })
			end
		end
		return true
	end
	local toy = workspace.Toys:FindFirstChild("Ant Challenge")
	local platform = toy and toy:FindFirstChild("Platform")
	if toy and platform and platform:IsA("BasePart") then
		if movement.Move(platform.Position, "Ant Challenge", nil, true) then
			pcall(gameBridge.Event.ToyEvent, "Ant Challenge")
			task.wait(0.5)
		end
	end
	return true
end)

tasks.Add("dapper_shop", function()
	if not configState.dapper then
		return true
	end
	local now = os.clock()
	if now - lastDapperCheck < 60 then
		return true
	end
	lastDapperCheck = now
	local shop = workspace.Toys:FindFirstChild("Dapper Bear's Shop") or workspace.Toys:FindFirstChild("Dapper Bear")
	local platform = shop and shop:FindFirstChild("Platform")
	if shop and platform and platform:IsA("BasePart") then
		movement.Move(platform.Position, "Dapper Bear's Shop", nil, true)
	end
	return true
end)

tasks.Add("gummy_beacon", function()
	if not configState.gummy_beacon_activate then
		return true
	end
	local now = os.clock()
	if now - lastBeaconCheck < 30 then
		return true
	end
	lastBeaconCheck = now
	local toy = workspace.Toys:FindFirstChild("Gummy Beacon")
	local platform = toy and toy:FindFirstChild("Platform")
	if toy and platform and platform:IsA("BasePart") then
		local okCache, cache = pcall(gameBridge.Cache)
		if okCache and type(cache) == "table" then
			local okCd, cd = pcall(toyRunner.GetCooldown, "Gummy Beacon", toy, cache)
			if okCd and type(cd) == "number" and cd <= 0 then
				toyRunner.DoToy("Gummy Beacon", { Instance = toy, Position = platform.Position })
			end
		end
	end
	return true
end)

tasks.Add("field_boost", function()
	if not configState.boosters_required then
		return true
	end
	local minBoost = tonumber(configState.boosters_min) or 1
	local blacklist = configState.boosters_fields_bl
	local bestField
	local bestStacks = minBoost - 1

	for fieldName in fields.FieldNames do
		if type(blacklist) == "table" and blacklist[fieldName] then
			continue
		end
		local tile = gameBridge.GetBuffTile(`{fieldName} Boost`)
		if tile and (tile.Combo or 0) > bestStacks then
			bestStacks = tile.Combo or 0
			bestField = fieldName
		end
	end

	if bestField and sessionState.FieldName ~= bestField then
		fields.Set(bestField, true)
	end
	return true
end)

tasks.Add("guiding", function()
	local blacklist = configState.guidingfieldsbl
	local tile = gameBridge.GetBuffTile("Guiding Star Aura")
	if not tile then
		return true
	end
	local current = sessionState.FieldName
	if current and type(blacklist) == "table" and blacklist[current] then
		return true
	end
	return true
end)

tasks.Add("combo_field", function()
	local target = configState.field
	if type(target) == "string" and target ~= "" and sessionState.FieldName == nil then
		fields.Set(target, true)
	end
	return true
end)

tasks.Add("quests_priority", function()
	if not configState.quest_bear_priority then
		return true
	end
	return true
end)

tasks.Add("hive", function()
	local localPlayer = Modules.Services().LocalPlayer
	local spawnPos = localPlayer:FindFirstChild("SpawnPos")
	if not spawnPos or spawnPos.Value == CFrame.new() then
		local claimHive = Modules.HiveClaimer()
		if type(claimHive) == "function" then
			pcall(claimHive)
		end
	end
	return true
end)

tasks.Add("progression", function()
	return true
end)

tasks.Add("rare", function()
	local mobKeys = { "StickBug", "Snowbear", "WindyMob", "Commando" }
	for _, key in mobKeys do
		local bucket = items[key]
		if type(bucket) == "table" and next(bucket) ~= nil then
			local console = sessionState.Console
			if console then
				console.Status(true, "Rare target detected:", key)
			end
			break
		end
	end
	return true
end)

-- Graph tasks intentionally disabled (external graph server removed in isolated mode)
tasks.Add("graph_status", function()
	return true
end)

tasks.Add("farm_graph_status", function()
	return true
end)

local function syncAmulet()
	local enabled = configState.amulet_ant == true
		or configState.amulet_kb == true
		or configState.amulet_snail == true
		or configState.amulet_cog == true
	tasks.Cancel("amulet", enabled, sessionState.Task1, "Cancelled", true)
end
syncAmulet()
for _, key in { "amulet_ant", "amulet_kb", "amulet_snail", "amulet_cog" } do
	config.OnChange(key, syncAmulet)
end

local function bindSimpleToggle(taskName, configKey)
	local function sync()
		tasks.Cancel(taskName, configState[configKey] == true, sessionState.Task1, "Cancelled", true)
	end
	sync()
	config.OnChange(configKey, sync)
end

bindSimpleToggle("ant_challenge", "ant")
bindSimpleToggle("dapper_shop", "dapper")
bindSimpleToggle("gummy_beacon", "gummy_beacon_activate")
bindSimpleToggle("field_boost", "boosters_required")
tasks.EnabledTasks.hive = true

return nil
