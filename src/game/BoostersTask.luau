-- @module BoostersTask: Activates allowed field boosters using existing ToyRunner movement and cooldown checks
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local toyRunner = Modules.ToyRunner()

local BOOSTER_NAMES = {
	"Field Booster",
	"Red Field Booster",
	"Blue Field Booster",
}

local lastCheck = 0

tasks.Add("boosters", function()
	if not configState.boosters_enabled then
		return true
	end

	local now = os.clock()
	if now - lastCheck < 10 then
		return true
	end
	lastCheck = now

	local allowed = configState.boosters_allowed
	if type(allowed) ~= "table" or next(allowed) == nil then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	if not okCache or type(cache) ~= "table" then
		return true
	end

	for _, boosterName in BOOSTER_NAMES do
		if allowed[boosterName] then
			local toy = workspace.Toys:FindFirstChild(boosterName)
			local platform = toy and toy:FindFirstChild("Platform")
			if toy and platform and platform:IsA("BasePart") then
				local okCd, cd = pcall(toyRunner.GetCooldown, boosterName, toy, cache)
				if okCd and type(cd) == "number" and cd <= 0 then
					toyRunner.DoToy(boosterName, {
						Instance = toy,
						Position = platform.Position,
					})
					task.wait(0.5)
					break
				end
			end
		end
	end

	return true
end)

local function syncBoosters()
	tasks.Cancel("boosters", configState.boosters_enabled == true, sessionState.Task1, "Cancelled", true)
end
syncBoosters()
config.OnChange("boosters_enabled", syncBoosters)

return nil
