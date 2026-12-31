-- @module ToyScheduler: Schedules and runs automated toy, dispenser, memory match, sticker printer, and wind shrine tasks
local taskScheduler = Modules.TaskQueue()
local env = Modules.SessionState()

local config = Modules.ConfigManager()
local configState = config.State

local gummyHelper = Modules.MovementController()
local getPath = Modules.Pathfinder_bO().GetPath
local locations = Modules.ShopLocations()

local playerData = Modules.GameBridge()
local toyRunner = Modules.ToyRunner()
local windShrine = Modules.WindShrine()

local nextToysCheck, nextWealthClockCheck = 0, 0
local gummyClaimerPlatform

local failCounts = {}
local backoffUntil = {}

local function recordFailure(toyName)
	local count = (failCounts[toyName] or 0) + 1
	failCounts[toyName] = count
	backoffUntil[toyName] = os.clock() + math.min(60 * 2 ^ (count - 1), 1800)
end

local TOY_CONFIG_KEYS = {
	["Wealth Clock"] = "wealth_clock",
	Honeystorm = "honeystorm",
	["Sprout Summoner"] = "sprout_summoner",
	["Mythic Meteor Shower"] = "meteor",

	["Beesmas Feast"] = "beesmas_feast",
	["Honeyday Candles"] = "candles",
	["Gingerbread House"] = "gingerbread_house",
	["Onett's Lid Art"] = "onett_lid_art",
	Samovar = "samovar",
	Stockings = "stockings",
	["Snow Machine"] = "snow_machine",

	["Blueberry Dispenser"] = "dispenser_blueberry",
	["Honey Dispenser"] = "dispenser_honey",
	["Strawberry Dispenser"] = "dispenser_strawberry",
	["Treat Dispenser"] = "dispenser_treat",
	["Coconut Dispenser"] = "dispenser_coconut",
	["Free Ant Pass Dispenser"] = "dispenser_antpass",
	["Free Robo Pass Dispenser"] = "dispenser_robopass",
	["Free Royal Jelly Dispenser"] = "dispenser_royaljelly",
	["Glue Dispenser"] = "dispenser_glue",

	["Memory Match"] = "memorymatch_basic",
	["Mega Memory Match"] = "memorymatch_mega",
	["Night Memory Match"] = "memorymatch_night",
	["Extreme Memory Match"] = "memorymatch_extreme",
	["Winter Memory Match"] = "memorymatch_winter",

	["Sticker Printer"] = "printer",
	["Wind Shrine"] = "windshrine",
}

local WEALTH_CLOCK_TOYS = {
	["Wealth Clock"] = TOY_CONFIG_KEYS["Wealth Clock"],
}

local function getReadyToys(playerCache, wealthClockOnly)
	local readyToys = {}
	local minCooldown = 300
	local toyMap = if wealthClockOnly then WEALTH_CLOCK_TOYS else TOY_CONFIG_KEYS

	for toyName, configKey in toyMap do
		if not config.Values[configKey] then
			continue
		end

		local toyModel = if toyName == "Wind Shrine"
			then workspace.NPCs:FindFirstChild(toyName)
			else workspace.Toys:FindFirstChild(toyName)

		local platformObj = if toyModel then toyModel:FindFirstChild("Platform") else nil
		local platform = if platformObj and platformObj:IsA("BasePart") then platformObj else nil

		if toyModel and platform then
			local backoffRemaining = (backoffUntil[toyName] or 0) - os.clock()
			local cooldown = math.max(toyRunner.GetCooldown(toyName, toyModel, playerCache), backoffRemaining)

			if cooldown > 0 then
				minCooldown = math.min(minCooldown, cooldown)
			else
				readyToys[toyName] = {
					Instance = toyModel,
					Position = platform.Position,
				}
			end
		end
	end

	return readyToys, minCooldown
end

local function selectNextToy(readyToys)
	local rootPos = env.Root.Position
	local bestToy
	local bestDistance = math.huge

	for toyName, toyData in readyToys do
		local isGlueDispenser = toyName == "Glue Dispenser"
		local needsGummyClaimer = isGlueDispenser and (rootPos - toyData.Position).Magnitude > 500

		if needsGummyClaimer and not gummyClaimerPlatform then
			local claimerModel = workspace.Toys:FindFirstChild("Gummy Bee Claimer")
			local claimerPlatform = if claimerModel then claimerModel:FindFirstChild("Platform") else nil

			if claimerPlatform and claimerPlatform:IsA("BasePart") then
				gummyClaimerPlatform = claimerPlatform
			else
				continue
			end
		end

		local targetPos = if needsGummyClaimer and gummyClaimerPlatform
			then assert(gummyClaimerPlatform).Position
			else toyData.Position
		local directDist = (rootPos - targetPos).Magnitude

		local waypoints
		local pathDist = directDist

		if directDist > 9 and not (isGlueDispenser and targetPos == toyData.Position) then
			waypoints = getPath(rootPos, targetPos, configState.cannon, configState.jump_shortcuts)

			if not waypoints then
				recordFailure(toyName)
				readyToys[toyName] = nil
				continue
			end

			pathDist = 0
			local prevPos = rootPos

			for _, waypoint in waypoints do
				pathDist += (waypoint.Position - prevPos).Magnitude
				prevPos = waypoint.Position
			end
		end

		if toyName == "Night Memory Match" then
			return {
				Name = toyName,
				Waypoints = waypoints,
			}
		end

		if pathDist < bestDistance then
			local candidate = {
				Name = toyName,
				Waypoints = if isGlueDispenser then nil else waypoints,
			}

			bestDistance = pathDist
			bestToy = candidate
		end
	end

	return bestToy
end

taskScheduler.Add("toys", function(taskCtx, wealthClockOnly)
	local isWealthClockOnly = wealthClockOnly == true
	local nextCheckTime = if isWealthClockOnly then nextWealthClockCheck else nextToysCheck

	if os.clock() < nextCheckTime then
		return true
	end

	local playerCache = playerData.Cache()
	local readyToys, minCooldown = getReadyToys(playerCache, isWealthClockOnly)

	while next(readyToys) and not taskCtx.Cancelled do
		local inGummyLair = (env.Root.Position - locations.GummyBearShop).Magnitude < 500
		if inGummyLair and not readyToys["Glue Dispenser"] and not gummyHelper.GummyLeave() then
			return false
		end

		local nextToy = if inGummyLair and readyToys["Glue Dispenser"]
			then { Name = "Glue Dispenser" }
			else selectNextToy(readyToys)

		if not nextToy then
			break
		end

		local toyData = readyToys[nextToy.Name]
		local toyName = nextToy.Name
		readyToys[toyName] = nil

		if not toyRunner.DoToy(toyName, toyData, nextToy.Waypoints) then
			if not taskCtx.Cancelled then
				recordFailure(toyName)
			end
			return false
		end
		failCounts[toyName] = nil
	end

	if taskCtx.Cancelled then
		return false
	end

	if isWealthClockOnly then
		nextWealthClockCheck = os.clock() + minCooldown
	else
		nextToysCheck = os.clock() + minCooldown
	end

	return true
end, { "Passive" })

local function resetAndSync(newValue, _oldValue, isInit)
	if newValue == true and not isInit then
		config.Set("toys_enabled", true, true)
	end

	table.clear(failCounts)
	table.clear(backoffUntil)

	nextToysCheck, nextWealthClockCheck = 0, 0
	taskScheduler.Cancel("toys", configState.toys_enabled, env.Task1, "Cancelled", true)
end

resetAndSync()
config.OnChange("toys_enabled", resetAndSync)

for _toyName, configKey in TOY_CONFIG_KEYS do
	config.OnChange(configKey, resetAndSync)
end

config.OnChange("printer_eggs", resetAndSync)
config.OnChange("windshrine_amount", resetAndSync)

config.OnChange("windshrine_item", function(itemName, _oldValue, isInit)
	if not isInit and not windShrine.FindItem() then
		local notify = env.Notify
		notify("Wind Shrine", `"{itemName}" can't be donated`, { Type = "error" })
	end

	resetAndSync()
end)

config.OnChange("windshrine_check_favour", windShrine.CheckFavour)
config.OnChange("check_gingerbread_house", Modules.GingerbreadChecker())

return nil
