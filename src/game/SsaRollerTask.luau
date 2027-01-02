-- @module SsaRollerTask: Automates Supreme Star Amulet rolling (10B or 500B Double Passive) and stops with the offer open when desired passives & stats match
local tasks = Modules.TaskQueue()
local threads = Modules.ThreadManager()
local config = Modules.ConfigManager()
local configState = config.State

local sessionState = Modules.SessionState()
local context = sessionState.Context

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local replicatedStorage = services.ReplicatedStorage

local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()

local SINGLE_COST = 10000000000 -- 10B Honey
local DOUBLE_COST = 500000000000 -- 500B Honey

local PASSIVE_NAMES = {
	"Pop Star",
	"Scorching Star",
	"Gummy Star",
	"Star Saw",
	"Star Shower",
	"Guiding Star",
}

local isRunning = false
local lastOfferId = 0
local lastOfferAmulet = nil

local function setStatusLabel(text)
	local updateFn = config.GetUpdateEvent("ssa_status")
	if updateFn then
		updateFn(text)
	end
end

-- Listen directly to ServerOfferReward for structured amulet Mods data
task.spawn(function()
	local ok, eventsMod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	if not ok or not eventsMod or not eventsMod.ClientListen then
		return
	end
	eventsMod.ClientListen("ServerOfferReward", function(rewards)
		if type(rewards) ~= "table" then
			return
		end
		for _, reward in ipairs(rewards) do
			if type(reward) == "table" and reward.Category == "Amulet" and reward.Type == "Supreme Star Amulet" then
				lastOfferId += 1
				lastOfferAmulet = reward
				break
			end
		end
	end)
end)

local function isAborted(requireAutofarm)
	if not sessionState.Active or not configState.ssa_roll then
		return true
	end
	if requireAutofarm and (not configState.autofarm or context.Cancelled) then
		return true
	end
	if not sessionState.Humanoid or sessionState.Humanoid.Health <= 0 then
		return true
	end
	return false
end

local function extractStatsAndPassivesFromOffer(amulet, infoText)
	local stats = {}
	local passives = {}

	if type(amulet) == "table" and type(amulet.Mods) == "table" then
		for _, mod in ipairs(amulet.Mods) do
			if type(mod) ~= "table" then
				continue
			end
			local mType = mod.Type
			local params = if type(mod.Params) == "table" then mod.Params else {}

			if mType == "BaseProductionRate" then
				stats["Convert Rate"] = true
			elseif mType == "BeeAbilityRate" then
				stats["Bee Ability Rate"] = true
			elseif mType == "CriticalChance" then
				stats["Critical Chance"] = true
			elseif mType == "PollenConversion" then
				stats["Instant Conversion"] = true
			elseif mType == "PollenBonus" then
				if params.Color == "Blue" then
					stats["Blue Pollen"] = true
				elseif params.Color == "Red" then
					stats["Red Pollen"] = true
				elseif params.Color == "White" then
					stats["White Pollen"] = true
				elseif params.Tag == "Bee Gather" then
					stats["Bee Gather Pollen"] = true
				else
					stats["Pollen"] = true
				end
			elseif mType == "PlayerAbility" and type(params.Ability) == "string" then
				passives[params.Ability] = true
			end
		end
	end

	-- Fallback / supplement from RewardsPopUp.AmuletFrame.InfoNew.Text
	if type(infoText) == "string" and infoText ~= "" then
		for line in string.gmatch(infoText, "[^\r\n]+") do
			local lower = string.lower(line)
			for _, pName in ipairs(PASSIVE_NAMES) do
				if string.find(lower, string.lower(pName), 1, true) then
					passives[pName] = true
				end
			end
			if string.find(lower, "blue pollen", 1, true) then
				stats["Blue Pollen"] = true
			elseif string.find(lower, "red pollen", 1, true) then
				stats["Red Pollen"] = true
			elseif string.find(lower, "white pollen", 1, true) then
				stats["White Pollen"] = true
			elseif string.find(lower, "bee gather pollen", 1, true) then
				stats["Bee Gather Pollen"] = true
			elseif string.find(lower, "convert rate", 1, true) then
				stats["Convert Rate"] = true
			elseif string.find(lower, "critical chance", 1, true) then
				stats["Critical Chance"] = true
			elseif string.find(lower, "bee ability rate", 1, true) then
				stats["Bee Ability Rate"] = true
			elseif string.find(lower, "instant conversion", 1, true) then
				stats["Instant Conversion"] = true
			elseif string.find(lower, "pollen", 1, true) and not string.find(lower, "capacity", 1, true) then
				stats["Pollen"] = true
			end
		end
	end

	return stats, passives
end

local function evaluateAmulet(stats, passives)
	local reqP1 = configState.ssa_passive_1
	local reqP2 = configState.ssa_passive_2

	local needP1 = type(reqP1) == "string" and reqP1 ~= "" and reqP1 ~= "Any"
	local needP2 = type(reqP2) == "string" and reqP2 ~= "" and reqP2 ~= "None (Any)" and reqP2 ~= "Any"

	if needP1 and not passives[reqP1] then
		return false, 0, 0
	end
	if needP2 and not passives[reqP2] then
		return false, 0, 0
	end

	local desiredMap = configState.ssa_stats
	local selectedCount = 0
	local matchedCount = 0

	if type(desiredMap) == "table" then
		for statName, enabled in pairs(desiredMap) do
			if enabled then
				selectedCount += 1
				if stats[statName] then
					matchedCount += 1
				end
			end
		end
	end

	local minStats = tonumber(configState.ssa_min_stats) or 0
	local effectiveMin = if selectedCount > 0 then math.min(minStats, selectedCount) else 0

	return matchedCount >= effectiveMin, matchedCount, selectedCount
end

local function clickGuiButton(btn)
	if not btn or not btn:IsA("GuiButton") or not getconnections then
		return false
	end
	local clicked = false
	for _, conn in ipairs(getconnections(btn.MouseButton1Click)) do
		if conn.Function then
			pcall(conn.Function)
			clicked = true
		end
	end
	return clicked
end

local function getRewardsPopUp()
	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	return if screen then screen:FindFirstChild("RewardsPopUp") else nil
end

local function getQuestionBox()
	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	return if screen then screen:FindFirstChild("QuestionBox") else nil
end

local function handleDoublePassivePrompt(wantDouble)
	local qBox = getQuestionBox()
	if not qBox or not qBox.Visible then
		return false
	end
	local box = qBox:FindFirstChild("Box")
	local textBox = if box then box:FindFirstChild("TextBox") else nil
	if not textBox or not textBox:IsA("TextLabel") then
		return false
	end
	if not string.find(string.lower(textBox.Text), "500 billion", 1, true) then
		return false
	end
	local btnName = if wantDouble then "YesButton" else "NoButton"
	local btn = box:FindFirstChild(btnName)
	return clickGuiButton(btn)
end

local function formatPassiveList(passives)
	local list = {}
	for pName in pairs(passives) do
		table.insert(list, pName)
	end
	table.sort(list)
	return if #list > 0 then table.concat(list, " + ") else "None"
end

local function runSsaRollerInner(requireAutofarm)
	local toys = workspace:FindFirstChild("Toys")
	local generator = if toys then toys:FindFirstChild("Supreme Star Amulet Generator") else nil
	local platform = if generator then generator:FindFirstChild("Platform") else nil
	if not generator or not platform or not platform:IsA("BasePart") then
		if sessionState.Notify then
			sessionState.Notify("Auto SSA", "Supreme Star Amulet Generator not found.", { Type = "error" })
		end
		config.Set("ssa_roll", false)
		return true
	end

	local console = sessionState.Console
	local rolls = 0
	local wantDouble = configState.ssa_double == true
	local minHoney = if wantDouble then DOUBLE_COST else SINGLE_COST

	-- Move to the Supreme Star Amulet Generator platform
	local root = sessionState.Root
	if root and (root.Position - platform.Position).Magnitude > 10 then
		setStatusLabel("SSA Status: Moving to Generator")
		if not movement.Move(platform.Position + Vector3.new(0, 1, 0), "Supreme Star Amulet Generator") then
			setStatusLabel("SSA Status: Idle")
			if not requireAutofarm then
				config.Set("ssa_roll", false)
			end
			return false
		end
	end

	while not isAborted(requireAutofarm) do
		wantDouble = configState.ssa_double == true
		minHoney = if wantDouble then DOUBLE_COST else SINGLE_COST

		local cache = gameBridge.Cache()
		local honey = if type(cache) == "table" then (tonumber(cache.Honey) or 0) else 0
		if honey < minHoney then
			local needLabel = if wantDouble then "500B" else "10B"
			setStatusLabel(`SSA Status: Out of Honey (Need {needLabel})`)
			if sessionState.Notify then
				sessionState.Notify("Auto SSA", `Not enough Honey (need {needLabel}). Stopped after {rolls} roll(s).`, { Type = "warning" })
			end
			config.Set("ssa_roll", false)
			return true
		end

		-- If a RewardsPopUp is already open (e.g. leftover), evaluate it first!
		local rewards = getRewardsPopUp()
		if not (rewards and rewards.Visible) then
			rolls += 1
			setStatusLabel(`SSA Status: Rolling #{rolls}...`)
			if console then
				console.Status(true, `Auto SSA: Rolling #{rolls}`)
			end

			local beforeOfferId = lastOfferId
			pcall(function()
				gameBridge.Event.ToyEvent("Supreme Star Amulet Generator")
			end)

			-- Wait for either the 500B Double Passive prompt OR RewardsPopUp to appear
			local waitEnd = os.clock() + 8.0
			local handledPrompt = false
			while os.clock() < waitEnd and not isAborted(requireAutofarm) do
				if not handledPrompt and handleDoublePassivePrompt(wantDouble) then
					handledPrompt = true
					task.wait(0.15)
				end
				rewards = getRewardsPopUp()
				if rewards and rewards.Visible and lastOfferId > beforeOfferId then
					break
				end
				if rewards and rewards.Visible and os.clock() - (waitEnd - 8.0) > 1.2 then
					break
				end
				task.wait(0.08)
			end
		end

		if isAborted(requireAutofarm) then
			break
		end

		rewards = getRewardsPopUp()
		if not (rewards and rewards.Visible) then
			task.wait(0.5)
			continue
		end

		local amuletFrame = rewards:FindFirstChild("AmuletFrame")
		local titleLbl = if amuletFrame then amuletFrame:FindFirstChild("Title") else nil
		local infoNewLbl = if amuletFrame then amuletFrame:FindFirstChild("InfoNew") else nil
		local titleText = if titleLbl and titleLbl:IsA("TextLabel") then titleLbl.Text else ""
		local infoText = if infoNewLbl and infoNewLbl:IsA("TextLabel") then infoNewLbl.Text else ""

		-- Safety: if the popup is NOT a Supreme Star Amulet, stop and let the user handle it
		if titleText ~= "" and not string.find(titleText, "Supreme Star Amulet", 1, true) then
			setStatusLabel("SSA Status: Non-SSA popup detected")
			config.Set("ssa_roll", false)
			return true
		end

		local stats, passives = extractStatsAndPassivesFromOffer(lastOfferAmulet, infoText)
		local isMatch, matchedCount, selectedCount = evaluateAmulet(stats, passives)
		local passiveSummary = formatPassiveList(passives)
		local statSummary = if selectedCount > 0 then `{matchedCount}/{selectedCount} stats` else "any stats"

		if isMatch then
			-- MATCH FOUND: Do NOT click Yes or No — leave popup open for the player!
			setStatusLabel(`SSA Status: MATCH! {passiveSummary} ({statSummary})`)
			if console then
				console.Log(`Auto SSA: MATCH FOUND on roll #{rolls}! {passiveSummary} | {statSummary}`)
			end
			if sessionState.Notify then
				sessionState.Notify(
					"Auto SSA — Match Found!",
					`Roll #{rolls}: {passiveSummary} ({statSummary}). Left open for you to Equip or Keep Old.`,
					{ Type = "success", Persistent = true }
				)
			end
			config.Set("ssa_roll", false)
			return true
		end

		if console then
			console.Log(`Auto SSA #{rolls}: Skipped ({passiveSummary}, {statSummary})`)
		end

		-- Wait past RewardsPopUp's 0.5s debounce before clicking Keep Old (NoButton)
		task.wait(0.6)
		if isAborted(requireAutofarm) then
			break
		end

		local noBtn = rewards:FindFirstChild("NoButton")
		clickGuiButton(noBtn)

		local closeWait = os.clock() + 3.0
		while os.clock() < closeWait and not isAborted(requireAutofarm) do
			if not rewards.Visible then
				break
			end
			task.wait(0.08)
		end

		task.wait(0.2)
	end

	setStatusLabel("SSA Status: Idle")
	return true
end

local function runSsaRoller(requireAutofarm)
	if isRunning or not configState.ssa_roll then
		return true
	end
	isRunning = true

	local prevIdentity = if getthreadidentity then getthreadidentity() else nil
	local ok, result = xpcall(function()
		return runSsaRollerInner(requireAutofarm)
	end, function(err)
		return debug.traceback(tostring(err), 2)
	end)

	if prevIdentity and setthreadidentity then
		pcall(setthreadidentity, prevIdentity)
	end
	isRunning = false

	if not ok then
		setStatusLabel("SSA Status: Idle")
		if sessionState.Console then
			sessionState.Console.Error("Auto SSA", result)
		end
		if configState.ssa_roll then
			config.Set("ssa_roll", false)
		end
		return false
	end

	return result
end

tasks.Add("ssa_roll", function()
	return runSsaRoller(true)
end)

local function syncSsaRoll(enabled)
	tasks.Cancel("ssa_roll", enabled == true, sessionState.Task1, "Cancelled", true)

	if enabled == true then
		if not configState.autofarm then
			threads.Cancel("ssa_starter")
			threads.Add("ssa_starter", function()
				local deadline = os.clock() + 3.0
				while isRunning and os.clock() < deadline do
					if not configState.ssa_roll then
						return
					end
					task.wait(0.1)
				end
				if isRunning then
					threads.Cancel("ssa_standalone")
					isRunning = false
				end
				if configState.ssa_roll and not configState.autofarm then
					threads.Add("ssa_standalone", function()
						runSsaRoller(false)
					end)
				end
			end)
		end
	else
		threads.Cancel("ssa_starter")
		setStatusLabel(if isRunning then "SSA Status: Stopping..." else "SSA Status: Idle")
	end
end

syncSsaRoll(configState.ssa_roll)
config.OnChange("ssa_roll", syncSsaRoll)

return nil
