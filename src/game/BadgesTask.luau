-- @module BadgesTask: Auto-claims collectible badges via Badges.GetSetData and BadgeEvent
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local replicatedStorage = Modules.Services().ReplicatedStorage

local badgesOk, badgesModule = pcall(function()
	return require(replicatedStorage.Badges)
end)

local lastCheck = 0

tasks.Add("badges", function()
	if not configState.badges_claim or not badgesOk or type(badgesModule) ~= "table" then
		return true
	end

	local now = os.clock()
	if now - lastCheck < 30 then
		return true
	end
	lastCheck = now

	local okCache, cache = pcall(gameBridge.Cache)
	if not okCache or type(cache) ~= "table" then
		return true
	end

	local okSets, sets = pcall(badgesModule.GetSets)
	if not okSets or type(sets) ~= "table" then
		return true
	end

	local console = sessionState.Console
	for badgeName in sets do
		local okData, setData = pcall(badgesModule.GetSetData, badgeName, cache)
		if okData and type(setData) == "table" and setData.Collectible then
			if console then
				console.Log("Claiming badge:", badgeName)
			end
			pcall(gameBridge.Event.BadgeEvent, "Collect", badgeName)
			task.wait(0.35)
		end
	end

	return true
end)

local function syncBadges()
	tasks.Cancel("badges", configState.badges_claim == true, sessionState.Task1, "Cancelled", true)
end
syncBadges()
config.OnChange("badges_claim", syncBadges)

return nil
