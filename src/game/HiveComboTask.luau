-- @module HiveComboTask: Automatically discovers Hive Combos using Royal Jelly and/or Slot-Swappers with safe swap-back & restore
local tasks = Modules.TaskQueue()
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

local function getEventsModule()
	local ok, mod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	return if ok then mod else nil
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

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.hive_combos
		or context.Cancelled
		or not sessionState.Humanoid
		or sessionState.Humanoid.Health <= 0
end

local function ensureNearHive()
	local hiveObj = localPlayer:FindFirstChild("Honeycomb")
	local hive = if hiveObj and hiveObj:IsA("ObjectValue") then hiveObj.Value else nil
	if not hive then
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

	return not isAborted()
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

local function swapSlots(eventsMod, statCache, x1, y1, x2, y2)
	local ok, swapped, countOrReason, newHoneycomb, eggUses = pcall(function()
		return eventsMod.ClientCall("SwapHiveSlots", x1, y1, x2, y2)
	end)
	if not ok or swapped ~= true then
		return false, tostring(countOrReason)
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

local function rollCellToBee(eventsMod, statCache, col, row, targetBee, maxAttempts)
	local console = sessionState.Console
	local attempts = 0
	local limit = maxAttempts or 1500

	while attempts < limit and not isAborted() do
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
		if console and attempts % 25 == 1 then
			console.Status(true, `Hive Combos: Rolling ({col},{row}) -> {targetBee} ({attempts})`)
		end

		local ok, newEggCount, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
			return eventsMod.ClientCall("ConstructHiveCellFromEgg", col, row, "RoyalJelly", 1, false, nil)
		end)
		if not ok or not success then
			task.wait(0.25)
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
				task.wait(0.15)
				return true
			end
		end

		task.wait(0.12)
	end

	return false, if isAborted() then "aborted" else "limit"
end

local function restoreSwaps(eventsMod, statCache, appliedSwaps)
	for i = #appliedSwaps, 1, -1 do
		local s = appliedSwaps[i]
		swapSlots(eventsMod, statCache, s.ToCol, s.ToRow, s.FromCol, s.FromRow)
	end
end

tasks.Add("hive_combos", function()
	if not configState.hive_combos then
		return true
	end

	local anchorCol = tonumber(configState.hive_combos_col) or 0
	local anchorRow = tonumber(configState.hive_combos_row) or 0
	if anchorCol < 1 or anchorCol > 5 or anchorRow < 1 or anchorRow > 10 then
		if sessionState.Notify then
			sessionState.Notify("Hive Combos", "Please select a starting cell in the 5x10 Hive Grid first.", { Type = "warning" })
		end
		config.Set("hive_combos", false)
		return true
	end

	if not ensureNearHive() then
		return false
	end

	local eventsMod = getEventsModule()
	local statCache = getClientStatCache()
	if not eventsMod then
		return false
	end

	local console = sessionState.Console
	local options = getOptions()
	local unlockedThisRun = 0
	local originalRolled = {} -- [cellKey] = { Col, Row, Bee }

	while not isAborted() do
		local eval = solver.EvaluateAnchor(anchorCol, anchorRow, options)
		if not eval or #eval.Plans == 0 then
			break
		end

		-- Pick the first affordable plan
		local chosenPlan
		for _, plan in ipairs(eval.Plans) do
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
			if sessionState.Notify then
				sessionState.Notify(
					"Hive Combos",
					`Stopped: need more Royal Jelly or Slot-Swappers (unlocked {unlockedThisRun} combos).`,
					{ Type = "warning" }
				)
			end
			break
		end

		local combo = chosenPlan.Combo
		if console then
			console.Log(`Hive Combos: Working on "{combo.Name}" ({#chosenPlan.Swaps} swaps, {#chosenPlan.Rolls} rolls)`)
			console.Status(true, `Hive Combos: {combo.Name}`)
		end

		-- Step 1: Execute Slot-Swappers (borrowing bees into target slots)
		local appliedSwaps = {}
		local swapFailed = false
		for _, s in ipairs(chosenPlan.Swaps) do
			if isAborted() then
				swapFailed = true
				break
			end
			local okSwap, reason = swapSlots(eventsMod, statCache, s.FromCol, s.FromRow, s.ToCol, s.ToRow)
			if okSwap then
				table.insert(appliedSwaps, s)
			else
				if console then
					console.Warn(`Hive Combos: Swap failed ({reason}), restoring swaps`)
				end
				swapFailed = true
				break
			end
		end

		if swapFailed then
			restoreSwaps(eventsMod, statCache, appliedSwaps)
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
			local okRoll, why = rollCellToBee(eventsMod, statCache, r.Col, r.Row, r.TargetBee, maxCap)
			if not okRoll then
				rollFailed = true
				failReason = why
				break
			end
		end

		-- Step 3: Wait briefly for server to register discovery
		if not rollFailed then
			local deadline = os.clock() + 2.0
			while os.clock() < deadline and not isAborted() do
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
			restoreSwaps(eventsMod, statCache, appliedSwaps)
		end

		if rollFailed then
			if failReason == "no_rj" and sessionState.Notify then
				sessionState.Notify("Hive Combos", `Out of Royal Jelly after unlocking {unlockedThisRun} combos.`, { Type = "warning" })
			end
			break
		end

		task.wait(0.25)
	end

	-- Optional: Restore rolled working cells back to their original bees
	if configState.hive_combos_restore and next(originalRolled) ~= nil and not isAborted() then
		if console then
			console.Log("Hive Combos: Restoring rolled bees...")
		end
		for _, orig in pairs(originalRolled) do
			if isAborted() then
				break
			end
			rollCellToBee(eventsMod, statCache, orig.Col, orig.Row, orig.Bee, 1500)
		end
	end

	if sessionState.Notify then
		sessionState.Notify("Hive Combos", `Finished! Unlocked {unlockedThisRun} Hive Combo(s).`, { Type = "success" })
	end
	config.Set("hive_combos", false)
	return true
end)

local function syncHiveCombos(enabled)
	tasks.Cancel("hive_combos", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncHiveCombos(configState.hive_combos)
config.OnChange("hive_combos", syncHiveCombos)

return nil
