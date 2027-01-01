-- @module NectarCondenserTask: Condenses full nectar buffs (>= 12h) into vials via NectarCondenser remote
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local nectarTypes = Modules.NectarTypes()

local NECTAR_COST = 43200 -- 12 hours in seconds
local MAX_VIALS = 10
local lastAttempt = 0

local function getRemainingSeconds(nectarName)
	local tile = gameBridge.GetBuffTile(`{nectarName} Nectar`)
	if not tile or not tile.TimerStart or not tile.TimerDur then
		return 0
	end
	return (tile.TimerStart + tile.TimerDur) - workspace:GetServerTimeNow()
end

tasks.Add("nectar_condenser", function()
	if not configState.condenser then
		return true
	end

	local now = os.clock()
	if now - lastAttempt < 15 then
		return true
	end

	local selected = configState.condenser_nectars
	if type(selected) ~= "table" or next(selected) == nil then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	if not okCache or type(cache) ~= "table" or type(cache.Eggs) ~= "table" then
		return true
	end

	local targetNectar
	for _, nectarName in nectarTypes do
		if selected[nectarName] then
			local vials = tonumber(cache.Eggs[`{nectarName}Vial`]) or 0
			if vials < MAX_VIALS and getRemainingSeconds(nectarName) >= NECTAR_COST then
				targetNectar = nectarName
				break
			end
		end
	end

	if not targetNectar then
		return true
	end

	local toy = workspace.Toys:FindFirstChild("Nectar Condenser")
	local platform = toy and toy:FindFirstChild("Platform")
	if not platform or not platform:IsA("BasePart") then
		return true
	end

	lastAttempt = now
	local console = sessionState.Console
	if console then
		console.Status(true, "Condensing", targetNectar, "Nectar")
	end

	if not movement.Move(platform.Position, "Nectar Condenser", nil, true) then
		return false
	end

	pcall(gameBridge.Event.NectarCondenser, targetNectar)
	task.wait(0.5)
	return true
end)

local function syncCondenser()
	tasks.Cancel("nectar_condenser", configState.condenser == true, sessionState.Task1, "Cancelled", true)
end
syncCondenser()
config.OnChange("condenser", syncCondenser)

return nil
