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

local function runBoosters()
	local inRbc = sessionState.RbcActive == true
	local rbcRound = tonumber(sessionState.RbcRound) or 0
	local allowNormal = configState.boosters_enabled == true and not (configState.rbc_booster_srbc and not inRbc)
	local allowRbc = inRbc and configState.rbc_boosters == true and rbcRound >= (tonumber(configState.rbc_boosters_round) or 20)
	if not allowNormal and not allowRbc then
		return true
	end

	local now = os.clock()
	if now - lastCheck < 10 then
		return true
	end
	lastCheck = now

	local allowed = configState.boosters_allowed
	local hasAllowed = type(allowed) == "table" and next(allowed) ~= nil
	if not hasAllowed and not allowRbc then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	if not okCache or type(cache) ~= "table" then
		return true
	end

	for _, boosterName in BOOSTER_NAMES do
		if (hasAllowed and allowed[boosterName]) or (not hasAllowed and allowRbc) then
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
end

tasks.Add("boosters", runBoosters)

local function syncBoosters()
	local enabled = configState.boosters_enabled == true or configState.rbc_boosters == true
	tasks.Cancel("boosters", enabled, sessionState.Task1, "Cancelled", true)
end
syncBoosters()
config.OnChange("boosters_enabled", syncBoosters)
config.OnChange("rbc_boosters", syncBoosters)
config.OnChange("rbc_booster_srbc", syncBoosters)

return runBoosters
