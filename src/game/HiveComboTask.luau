-- @module HiveComboTask: Automatically discovers Hive Combos using Royal Jelly and/or Slot-Swappers with safe swap-back & restore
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
local solver = Modules.HiveComboSolver()
local comboData = Modules.HiveComboData()

local isRunning = false

local function setStatusLabel(text)
	local updateFn = config.GetUpdateEvent("hive_combos_status")
	if updateFn then
		updateFn(text)
	end
end

local function getClientStatCache()
	local ok, mod = pcall(function()
		return require(replicatedStorage.ClientStatCache)
	end)
	return if ok then mod else nil
end

local function getOptions()
	return {
		UseRoyalJelly = configState.hive_combos_rj == true,
		UseSlotSwapper = configState.hive_combos_swapper == true,
		AllowLegendaryRJ = configState.hive_combos_legendary == true,
		AllowRollGifted = configState.hive_combos_roll_gifted == true,
		AllowRollMythic = false, -- Always protect Mythic bees from accidental rolling
	}
end

local function isAborted(requireAutofarm)
	if not sessionState.Active or not configState.hive_combos then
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

local function ensureNearHive(requireAutofarm)
	local hiveObj = localPlayer:FindFirstChild("Honeycomb")
	local hive = if hiveObj and hiveObj:IsA("ObjectValue") then hiveObj.Value else nil
	if not hive then
		if sessionState.Notify then
			sessionState.Notify("Hive Combos", "Please claim a hive first.", { Type = "warning" })
		end
		return false
	end

	local spawnPosVal = hive:FindFirstChild("SpawnPos")
	if not spawnPosVal or not spawnPosVal:IsA("CFrameValue") then
		return false
	end

	local hivePos = spawnPosVal.Value.Position
	local root = sessionState.Root
	if not root then
		return false
	end

	local dx = root.Position.X - hivePos.X
	local dz = root.Position.Z - hivePos.Z
	if dx * dx + dz * dz > 30 * 30 then
		local target = hivePos + Vector3.new(0, 0, 6)
		if not movement.Move(target, "Hive") then
			return false
		end
	end

	return not isAborted(requireAutofarm)
end

local function tryBuyRoyalJelly(amount)
	if not configState.hive_combos_buy_rj then
		return false
	end
	local buyAmt = math.clamp(amount or 100, 1, 1000)
	local ok = pcall(function()
		gameBridge.Event.ItemPackageEvent("Purchase", {
			Category = "Eggs",
			Type = "RoyalJelly",
			Amount = buyAmt,
		})
	end)
	if ok then
		task.wait(0.35)
	end
	local cache = gameBridge.Cache()
	return type(cache) == "table" and type(cache.Eggs) == "table" and (cache.Eggs.RoyalJelly or 0) > 0
end

local function swapSlots(statCache, x1, y1, x2, y2)
	local ok, swapped, countOrReason, newHoneycomb, eggUses = pcall(function()
		return gameBridge.Event.SwapHiveSlots(x1, y1, x2, y2)
	end)
	if not ok or swapped ~= true then
		return false, tostring(countOrReason or swapped)
	end
	if statCache then
		pcall(function()
			if type(countOrReason) == "number" then
				statCache:Set({ "Eggs", "Slot-Swapper" }, countOrReason)
			end
			if type(newHoneycomb) == "table" then
				statCache:Set("Honeycomb", newHoneycomb)
			end
			if type(eggUses) == "table" then
				statCache:Set({ "Totals", "EggUses" }, eggUses)
			end
		end)
	end
	task.wait(0.45)
	return true
end

local AUTO_JELLY_KEYS = {
	"RollToBeeType",
	"RollToBeeTypeIgnoreHigher",
	"RollToBeeTypeStopRarity",
	"RollToLegendary",
	"RollToMythic",
	"RollToGifted",
	"RollToMutation",
	"RollToMutationType",
	"RollToRarity",
}

local function getAutoJellyModules()
	local boxScript = replicatedStorage:FindFirstChild("Gui") and replicatedStorage.Gui:FindFirstChild("AutoJellySettingsBox")
	local toolsScript = replicatedStorage:FindFirstChild("AutoJellyTools")
	local statToolsScript = replicatedStorage:FindFirstChild("ClientStatTools")

	local okBox, boxMod = pcall(function()
		return if boxScript then require(boxScript) else nil
	end)
	local okTools, toolsMod = pcall(function()
		return if toolsScript then require(toolsScript) else nil
	end)
	local okStatTools, statToolsMod = pcall(function()
		return if statToolsScript then require(statToolsScript) else nil
	end)

	return if okBox then boxMod else nil,
		boxScript,
		if okTools then toolsMod else nil,
		if okStatTools then statToolsMod else nil,
		statToolsScript
end

local function ensureSettingsTable()
	local cache = gameBridge.Cache()
	if type(cache) == "table" and type(cache.Settings) ~= "table" then
		cache.Settings = {}
	end
	return cache
end

local function setPlayerSetting(statCache, key, value)
	local cache = ensureSettingsTable()
	local settings = if type(cache) == "table" and type(cache.Settings) == "table" then cache.Settings else nil
	local current = if settings then settings[key] else nil
	if (current == value) or (current == nil and value == false) then
		return false
	end

	local _, _, _, statToolsMod, statToolsScript = getAutoJellyModules()
	local ok = false
	if statToolsMod and statToolsScript and type(statToolsMod.SetSetting) == "function" then
		ok = pcall(function()
			gameBridge.SecureCall(statToolsMod.SetSetting, statToolsScript, key, value)
		end)
	end

	if not ok then
		if settings then
			settings[key] = value
		end
		pcall(function()
			gameBridge.Event.PlayerSettingsEvent(key, value)
		end)
		if statCache then
			pcall(function()
				statCache:Set({ "Settings", key }, value)
			end)
		end
	end
	return true
end

local function snapshotAutoJellySettings()
	local saved = {}
	local cache = ensureSettingsTable()
	local settings = if type(cache) == "table" and type(cache.Settings) == "table" then cache.Settings else {}
	for _, key in ipairs(AUTO_JELLY_KEYS) do
		local v = settings[key]
		saved[key] = if v == nil then false else v
	end
	return saved
end

local function restoreAutoJellySettings(statCache, saved)
	if type(saved) ~= "table" then
		return
	end
	local boxMod, boxScript = getAutoJellyModules()
	if boxMod and boxScript and type(boxMod.TurnOff) == "function" then
		pcall(function()
			gameBridge.SecureCall(boxMod.TurnOff, boxScript)
		end)
		task.wait(0.08)
	end

	for _, key in ipairs(AUTO_JELLY_KEYS) do
		if setPlayerSetting(statCache, key, saved[key]) then
			task.wait(0.05)
		end
	end
end

local function configureAutoJellyForBee(statCache, targetBee)
	local cache = ensureSettingsTable()
	local boxMod, boxScript, toolsMod = getAutoJellyModules()

	if toolsMod and type(toolsMod.GetSettings) == "function" then
		local okCur, cur = pcall(toolsMod.GetSettings, cache)
		if okCur and type(cur) == "table" then
			if cur.BeeType == targetBee
				and #cur.BeeTypes == 1
				and #cur.Rarities == 0
				and not cur.Gifted
				and not cur.Mutation
				and not cur.StopForHigher
			then
				return true
			end
		end
	end

	-- Use the game's own AutoJellySettingsBox API so both server state AND in-game UI (Auto-Jelly panel + ON/OFF button) update cleanly
	if boxMod and boxScript then
		if type(boxMod.TurnOff) == "function" then
			pcall(function()
				gameBridge.SecureCall(boxMod.TurnOff, boxScript)
			end)
			task.wait(0.1)
		end
		if type(boxMod.ToggleBeeType) == "function" then
			pcall(function()
				gameBridge.SecureCall(boxMod.ToggleBeeType, boxScript, targetBee)
			end)
			task.wait(0.1)
		end
		if type(boxMod.SetStopForHigher) == "function" then
			pcall(function()
				gameBridge.SecureCall(boxMod.SetStopForHigher, boxScript, false)
			end)
			task.wait(0.1)
		end
	end

	-- Fallback/verification: ensure RollToBeeType and companion flags are definitely set
	cache = ensureSettingsTable()
	local settings = if type(cache) == "table" and type(cache.Settings) == "table" then cache.Settings else {}
	if settings.RollToBeeType ~= targetBee then
		for _, key in ipairs({ "RollToLegendary", "RollToMythic", "RollToGifted", "RollToMutation", "RollToMutationType", "RollToRarity", "RollToBeeTypeStopRarity" }) do
			if setPlayerSetting(statCache, key, false) then
				task.wait(0.05)
			end
		end
		setPlayerSetting(statCache, "RollToBeeType", targetBee)
		task.wait(0.08)
		setPlayerSetting(statCache, "RollToBeeTypeIgnoreHigher", true)
		task.wait(0.08)
	end

	return true
end

local function rollCellToBee(statCache, col, row, targetBee, maxAttempts, requireAutofarm)
	local console = sessionState.Console
	local attempts = 0
	local limit = math.min(maxAttempts or 15, 25)

	configureAutoJellyForBee(statCache, targetBee)

	while attempts < limit and not isAborted(requireAutofarm) do
		local cache = gameBridge.Cache()
		local cells = if type(cache) == "table" then solver.ReadHiveCells(cache.Honeycomb) else {}
		local current = cells[solver.CellKey(col, row)]
		if current and current.Type == targetBee then
			return true
		end

		local ownedRJ = if type(cache) == "table" and type(cache.Eggs) == "table" then (cache.Eggs.RoyalJelly or 0) else 0
		if ownedRJ <= 0 then
			if not tryBuyRoyalJelly(100) then
				return false, "no_rj"
			end
		end

		attempts += 1
		if console then
			console.Status(true, `Hive Combos: Auto-Jelly ({col},{row}) -> {targetBee}`)
		end

		local ok, newEggCount, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
			return gameBridge.Event.ConstructHiveCellFromEgg(col, row, "RoyalJelly", 1, false, nil)
		end)
		if not ok or not success then
			task.wait(0.35)
			continue
		end

		if statCache then
			pcall(function()
				if type(newEggCount) == "number" then
					statCache:Set({ "Eggs", "RoyalJelly" }, newEggCount)
				end
				if type(newHoneycomb) == "table" then
					statCache:Set("Honeycomb", newHoneycomb)
				end
				if type(discoveredBees) == "table" then
					statCache:Set("DiscoveredBees", discoveredBees)
				end
				if type(eggUses) == "table" then
					statCache:Set({ "Totals", "EggUses" }, eggUses)
				end
			end)
		end

		if type(newHoneycomb) == "table" then
			local updatedCells = solver.ReadHiveCells(newHoneycomb)
			local updated = updatedCells[solver.CellKey(col, row)]
			if updated and updated.Type == targetBee then
				task.wait(0.2)
				return true
			end
		end

		task.wait(0.35)
	end

	return false, if isAborted(requireAutofarm) then "aborted" else "limit"
end

local function restoreSwaps(statCache, appliedSwaps)
	for i = #appliedSwaps, 1, -1 do
		local s = appliedSwaps[i]
		swapSlots(statCache, s.ToCol, s.ToRow, s.FromCol, s.FromRow)
	end
end

local function runHiveCombosInner(requireAutofarm)
	local anchorCol = tonumber(configState.hive_combos_col) or 1
	local anchorRow = tonumber(configState.hive_combos_row) or 1
	if anchorCol < 1 or anchorCol > 5 or anchorRow < 1 or anchorRow > 10 then
		if sessionState.Notify then
			sessionState.Notify("Hive Combos", "Please select a starting cell in the 5x10 Hive Grid first.", { Type = "warning" })
		end
		config.Set("hive_combos", false)
		return true
	end

	if not configState.hive_combos_rj and not configState.hive_combos_swapper then
		if sessionState.Notify then
			sessionState.Notify("Hive Combos", "Enable Use Royal Jelly and/or Use Slot-Swappers first.", { Type = "warning" })
		end
		config.Set("hive_combos", false)
		return true
	end

	if not ensureNearHive(requireAutofarm) then
		setStatusLabel("Rolling for: Idle")
		if not requireAutofarm then
			config.Set("hive_combos", false)
		end
		return false
	end

	local statCache = getClientStatCache()
	local savedAutoJelly = snapshotAutoJellySettings()
	local console = sessionState.Console
	local options = getOptions()
	local unlockedThisRun = 0
	local originalRolled = {} -- [cellKey] = { Col, Row, Bee }
	local completedThisSession = {} -- [combo.Id] = true (prevents ever re-picking an already-completed combo)
	local stopMessage

	while not isAborted(requireAutofarm) do
		local eval = solver.EvaluateAnchor(anchorCol, anchorRow, options)
		if not eval or #eval.Plans == 0 then
			if unlockedThisRun == 0 then
				stopMessage = `No unlockable combos at anchor ({anchorCol}, {anchorRow}). Pick another cell in the 5x10 Hive Grid or adjust methods.`
			end
			break
		end

		-- Pick the first affordable plan not already completed this session
		local chosenPlan
		for _, plan in ipairs(eval.Plans) do
			if completedThisSession[plan.Combo.Id] then
				continue
			end
			if plan.SwappersNeeded > eval.OwnedSwappers then
				continue
			end
			if #plan.Rolls > 0 and eval.OwnedRJ <= 0 and not configState.hive_combos_buy_rj then
				continue
			end
			chosenPlan = plan
			break
		end

		if not chosenPlan then
			if unlockedThisRun > 0 then
				stopMessage = nil
			else
				stopMessage = `Need more Royal Jelly ({eval.OwnedRJ} owned) or Slot-Swappers ({eval.OwnedSwappers} owned). Unlocked {unlockedThisRun} combo(s).`
			end
			break
		end

		local combo = chosenPlan.Combo
		setStatusLabel(`Rolling for: {combo.Name}`)
		if console then
			console.Log(`Hive Combos: Working on "{combo.Name}" ({#chosenPlan.Swaps} swaps, {#chosenPlan.Rolls} rolls)`)
			console.Status(true, `Hive Combos: {combo.Name}`)
		end

		-- Step 1: Execute Slot-Swappers (borrowing bees into target slots)
		local appliedSwaps = {}
		local swapFailed = false
		for _, s in ipairs(chosenPlan.Swaps) do
			if isAborted(requireAutofarm) then
				swapFailed = true
				break
			end
			setStatusLabel(`Rolling for: {combo.Name} (Swapping {s.Bee} Bee)`)
			local okSwap, reason = swapSlots(statCache, s.FromCol, s.FromRow, s.ToCol, s.ToRow)
			if okSwap then
				table.insert(appliedSwaps, s)
			else
				if console then
					console.Warn(`Hive Combos: Swap failed ({reason}), restoring swaps`)
				end
				stopMessage = `Slot-Swapper failed ({reason}). Restored swapped bees.`
				swapFailed = true
				break
			end
		end

		if swapFailed then
			restoreSwaps(statCache, appliedSwaps)
			break
		end

		-- Step 2: Execute Royal Jelly rolls on safe working slots
		local rollFailed = false
		local failReason
		for _, r in ipairs(chosenPlan.Rolls) do
			local k = solver.CellKey(r.Col, r.Row)
			if not originalRolled[k] and not r.OriginalGifted then
				local rarity = comboData.BeeRarity[r.OriginalBee]
				if rarity == "Rare" or rarity == "Epic" or (rarity == "Legendary" and options.AllowLegendaryRJ) then
					originalRolled[k] = { Col = r.Col, Row = r.Row, Bee = r.OriginalBee }
				end
			end

			local maxCap = if comboData.BeeRarity[r.TargetBee] == "Legendary" then 1500 else 400
			setStatusLabel(`Rolling for: {combo.Name} ({r.TargetBee} Bee)`)
			local okRoll, why = rollCellToBee(statCache, r.Col, r.Row, r.TargetBee, maxCap, requireAutofarm)
			if not okRoll then
				rollFailed = true
				failReason = why
				break
			end
		end

		-- Step 3: Wait briefly for server to register discovery
		if not rollFailed then
			completedThisSession[combo.Id] = true
			local deadline = os.clock() + 2.0
			while os.clock() < deadline and not isAborted(requireAutofarm) do
				if solver.IsComboDiscovered(gameBridge.Cache(), combo) then
					break
				end
				task.wait(0.2)
			end
			unlockedThisRun += 1
			if console then
				console.Log(`Hive Combos: Unlocked "{combo.Name}" ({combo.Reward})`)
			end
		end

		-- Step 4: Always restore swapped bees back to original slots
		if #appliedSwaps > 0 then
			setStatusLabel(`Rolling for: {combo.Name} (Restoring swaps)`)
			restoreSwaps(statCache, appliedSwaps)
		end

		if rollFailed then
			if failReason == "no_rj" then
				stopMessage = `Out of Royal Jelly after unlocking {unlockedThisRun} combo(s).`
			end
			break
		end

		task.wait(0.25)
	end

	-- Optional: Restore rolled working cells back to their original bees
	if configState.hive_combos_restore and next(originalRolled) ~= nil and not isAborted(requireAutofarm) then
		if console then
			console.Log("Hive Combos: Restoring rolled bees...")
		end
		for _, orig in pairs(originalRolled) do
			if isAborted(requireAutofarm) then
				break
			end
			setStatusLabel(`Rolling for: Restoring {orig.Bee} Bee`)
			rollCellToBee(statCache, orig.Col, orig.Row, orig.Bee, 1500, requireAutofarm)
		end
	end

	restoreAutoJellySettings(statCache, savedAutoJelly)
	setStatusLabel(if unlockedThisRun > 0 then `Rolling for: Idle (Unlocked {unlockedThisRun})` else "Rolling for: Idle")

	if sessionState.Notify then
		if stopMessage then
			sessionState.Notify("Hive Combos", stopMessage, { Type = "warning" })
		elseif not isAborted(requireAutofarm) then
			sessionState.Notify("Hive Combos", `Finished! Unlocked {unlockedThisRun} Hive Combo(s).`, { Type = "success" })
		end
	end

	if configState.hive_combos then
		config.Set("hive_combos", false)
	end
	return true
end

local function runHiveCombos(requireAutofarm)
	if isRunning or not configState.hive_combos then
		return true
	end
	isRunning = true

	local prevIdentity = if getthreadidentity then getthreadidentity() else nil
	local ok, result = xpcall(function()
		return runHiveCombosInner(requireAutofarm)
	end, function(err)
		return debug.traceback(tostring(err), 2)
	end)

	if prevIdentity and setthreadidentity then
		pcall(setthreadidentity, prevIdentity)
	end
	isRunning = false

	if not ok then
		setStatusLabel("Rolling for: Idle")
		if sessionState.Console then
			sessionState.Console.Error("Hive Combos", result)
		end
		if configState.hive_combos then
			config.Set("hive_combos", false)
		end
		return false
	end

	return result
end

tasks.Add("hive_combos", function()
	return runHiveCombos(true)
end)

local function syncHiveCombos(enabled)
	tasks.Cancel("hive_combos", enabled == true, sessionState.Task1, "Cancelled", true)

	if enabled == true then
		-- If Autofarm is OFF, run standalone so toggling Auto Unlock Hive Combos works immediately!
		if not configState.autofarm then
			threads.Cancel("hive_combos_starter")
			threads.Add("hive_combos_starter", function()
				-- Wait briefly for any previous run that is finishing its current RJ/swap call to exit cleanly
				local deadline = os.clock() + 3.0
				while isRunning and os.clock() < deadline do
					if not configState.hive_combos then
						return
					end
					task.wait(0.1)
				end
				if isRunning then
					threads.Cancel("hive_combos_standalone")
					isRunning = false
				end
				if configState.hive_combos and not configState.autofarm then
					threads.Add("hive_combos_standalone", function()
						runHiveCombos(false)
					end)
				end
			end)
		end
	else
		threads.Cancel("hive_combos_starter")
		-- Let the running loop abort gracefully via isAborted() so Auto-Jelly restores & isRunning resets cleanly
		setStatusLabel(if isRunning then "Rolling for: Stopping..." else "Rolling for: Idle")
	end
end

syncHiveCombos(configState.hive_combos)
config.OnChange("hive_combos", syncHiveCombos)

return nil
