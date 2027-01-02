-- @module HiveComboSolver: Exact hex-grid placement, cost estimation, and swap/roll planning for BSS Hive Combos
local comboData = Modules.HiveComboData()
local gameBridge = Modules.GameBridge()

local COMBOS = comboData.Combos
local BEE_RARITY = comboData.BeeRarity
local EXPECTED_RJ = comboData.ExpectedRJ

local function cellKey(col, row)
	return col * 100 + row
end

local function isCellUnlocked(col, row, unlockedCells)
	if col < 1 or col > 5 or row < 1 or row > 10 then
		return false
	end
	local limit = if type(unlockedCells) == "number" then unlockedCells else 25
	return (row - 1) * 5 + (col - 1) + 1 <= limit
end

local function readHiveCells(honeycomb)
	local cells = {}
	if type(honeycomb) ~= "table" then
		return cells
	end
	for xKey, colTable in pairs(honeycomb) do
		local col = if type(xKey) == "string" then tonumber(string.sub(xKey, 2)) else nil
		if col and type(colTable) == "table" then
			for yKey, cell in pairs(colTable) do
				local row = if type(yKey) == "string" then tonumber(string.sub(yKey, 2)) else nil
				if row and type(cell) == "table" and cell.Type and cell.Type ~= "Empty" then
					cells[cellKey(col, row)] = cell
				end
			end
		end
	end
	return cells
end

local function isBeeGifted(cell)
	if type(cell) ~= "table" or type(cell.Traits) ~= "table" then
		return false
	end
	return table.find(cell.Traits, "Gifted") ~= nil
end

local function beeHasMutationGroup(cell, groupName)
	if not groupName then
		return true
	end
	if type(cell) ~= "table" or type(cell.Mutas) ~= "table" then
		return false
	end
	local ok, beeMutations = pcall(function()
		return require(game.ReplicatedStorage.BeeStats.BeeMutations)
	end)
	if not ok or not beeMutations then
		return false
	end
	for mutaName in pairs(cell.Mutas) do
		local def = beeMutations.GetMutationDef(mutaName)
		if def and def.Group == groupName then
			return true
		end
	end
	return false
end

-- Exact hex offset placement matching ReplicatedStorage.HiveCombos.placeSlots
local function placeComboAt(combo, anchorCol, anchorRow)
	local first = combo.Slots[1]
	if not first then
		return nil
	end
	local baseCol, baseRow = first[1], first[2]
	local baseDoubleY = if baseCol % 2 == 0 then baseRow * 2 + 1 else baseRow * 2
	local anchorDoubleY = if anchorCol % 2 == 0 then anchorRow * 2 + 1 else anchorRow * 2

	local placed = {}
	for i, slot in ipairs(combo.Slots) do
		local sCol, sRow = slot[1], slot[2]
		local sDoubleY = if sCol % 2 == 0 then sRow * 2 + 1 else sRow * 2
		local stepCol = sCol - baseCol
		local stepDoubleY = sDoubleY - baseDoubleY

		local targetCol = anchorCol + stepCol
		local targetDoubleY = anchorDoubleY + stepDoubleY
		if targetCol % 2 == 0 then
			targetDoubleY -= 1
		end
		if targetDoubleY % 2 ~= 0 then
			return nil
		end
		local targetRow = targetDoubleY / 2
		if targetCol < 1 or targetCol > 5 or targetRow < 1 or targetRow > 10 then
			return nil
		end
		placed[i] = {
			Col = targetCol,
			Row = targetRow,
			Bee = slot[3],
			Gifted = slot[4] == true,
		}
	end
	return placed
end

local function getHiveShownComboNames()
	local names = {}
	local players = game:GetService("Players")
	local localPlayer = players.LocalPlayer
	local honeycombs = workspace:FindFirstChild("Honeycombs")
	if not localPlayer or not honeycombs then
		return names
	end
	local ok, hcMod = pcall(function()
		return require(game.ReplicatedStorage.HiveCombos)
	end)
	if not ok or not hcMod or type(hcMod.DecodeShown) ~= "function" then
		return names
	end
	for _, hive in ipairs(honeycombs:GetChildren()) do
		local okDec, userId, activeList, lockedList = pcall(hcMod.DecodeShown, hive:GetAttribute("HiveCombos"))
		if okDec and userId == localPlayer.UserId then
			if type(activeList) == "table" then
				for _, entry in ipairs(activeList) do
					if type(entry) == "table" and entry.Name then
						names[entry.Name] = true
					end
				end
			end
			if type(lockedList) == "table" then
				for _, entry in ipairs(lockedList) do
					if type(entry) == "table" and entry.Name then
						names[entry.Name] = true
					end
				end
			end
		end
	end
	return names
end

local function isComboDiscovered(cache, combo, shownNames)
	local hc = if type(cache) == "table" then cache.HiveCombos else nil
	if type(hc) == "table" then
		for _, fieldName in ipairs({ "Discovered", "Rewarded", "Unopened" }) do
			local list = hc[fieldName]
			if type(list) == "table" then
				if table.find(list, combo.Id) ~= nil or table.find(list, combo.Name) ~= nil then
					return true
				end
			end
		end
	end
	local shown = shownNames or getHiveShownComboNames()
	if shown[combo.Id] or shown[combo.Name] then
		return true
	end
	return false
end

local function canRollCell(cell, options)
	if not cell then
		return false
	end
	local rarity = BEE_RARITY[cell.Type]
	if rarity == "Event" then
		return false
	end
	if rarity == "Mythic" and not options.AllowRollMythic then
		return false
	end
	if isBeeGifted(cell) and not options.AllowRollGifted then
		return false
	end
	return true
end

local function canRollTargetBee(beeType, needGifted, needMutation, options)
	if not options.UseRoyalJelly then
		return false, 0
	end
	if needGifted or needMutation then
		return false, 0
	end
	local rarity = BEE_RARITY[beeType]
	if rarity == "Rare" or rarity == "Epic" then
		return true, EXPECTED_RJ[rarity] or 40
	end
	if rarity == "Legendary" and options.AllowLegendaryRJ then
		return true, EXPECTED_RJ.Legendary or 267
	end
	return false, 0
end

-- Check if a single combo can be formed at (anchorCol, anchorRow)
local function planComboPlacement(combo, anchorCol, anchorRow, hiveCells, unlockedCells, options)
	local placed = placeComboAt(combo, anchorCol, anchorRow)
	if not placed then
		return nil
	end

	-- Verify all slots are unlocked and occupied (cannot jelly empty cells)
	local targetKeys = {}
	for _, slot in ipairs(placed) do
		if not isCellUnlocked(slot.Col, slot.Row, unlockedCells) then
			return nil
		end
		local k = cellKey(slot.Col, slot.Row)
		if not hiveCells[k] then
			return nil
		end
		targetKeys[k] = true
	end

	-- Track which existing hive cells have been claimed as swap sources
	local usedSources = {}
	local swaps = {}
	local rolls = {}
	local estRJ = 0
	local alreadyMatched = 0

	for _, slot in ipairs(placed) do
		local k = cellKey(slot.Col, slot.Row)
		local current = hiveCells[k]
		local lvlOk = (current.Lvl or 1) >= combo.Level
		local giftedOk = (not slot.Gifted) or isBeeGifted(current)
		local mutaOk = beeHasMutationGroup(current, combo.Mutation)

		if current.Type == slot.Bee and lvlOk and giftedOk and mutaOk then
			alreadyMatched += 1
			usedSources[k] = true
			continue
		end

		-- Try borrowing an existing matching bee via Slot-Swapper first (if enabled)
		local swapped = false
		if options.UseSlotSwapper then
			local bestSrcCol, bestSrcRow, bestSrcKey, bestScore
			for srcKey, srcCell in pairs(hiveCells) do
				if usedSources[srcKey] or targetKeys[srcKey] then
					continue
				end
				if srcCell.Type ~= slot.Bee then
					continue
				end
				if (srcCell.Lvl or 1) < combo.Level then
					continue
				end
				if slot.Gifted and not isBeeGifted(srcCell) then
					continue
				end
				if not beeHasMutationGroup(srcCell, combo.Mutation) then
					continue
				end
				local score = if isBeeGifted(srcCell) and not slot.Gifted then 1 else 0
				if not bestScore or score < bestScore then
					bestScore = score
					bestSrcKey = srcKey
					bestSrcCol = math.floor(srcKey / 100)
					bestSrcRow = srcKey % 100
				end
			end

			if bestSrcKey then
				usedSources[bestSrcKey] = true
				table.insert(swaps, {
					FromCol = bestSrcCol,
					FromRow = bestSrcRow,
					ToCol = slot.Col,
					ToRow = slot.Row,
					Bee = slot.Bee,
				})
				swapped = true
			end
		end

		if swapped then
			continue
		end

		-- Otherwise try rolling with Royal Jelly if this cell is safe to roll
		if (current.Lvl or 1) < combo.Level then
			return nil
		end
		if not canRollCell(current, options) then
			return nil
		end
		local rollable, rjCost = canRollTargetBee(slot.Bee, slot.Gifted, combo.Mutation, options)
		if not rollable then
			return nil
		end

		table.insert(rolls, {
			Col = slot.Col,
			Row = slot.Row,
			TargetBee = slot.Bee,
			OriginalBee = current.Type,
			OriginalGifted = isBeeGifted(current),
			OriginalRarity = BEE_RARITY[current.Type] or "Rare",
			EstRJ = rjCost,
		})
		estRJ += rjCost
	end

	return {
		Combo = combo,
		AnchorCol = anchorCol,
		AnchorRow = anchorRow,
		Placed = placed,
		Swaps = swaps,
		Rolls = rolls,
		AlreadyMatched = alreadyMatched,
		EstRJ = estRJ,
		SwappersNeeded = #swaps * 2, -- swap in + swap back
	}
end

-- Find the best placement for a combo that includes (anchorCol, anchorRow)
local function findBestPlacementNear(combo, anchorCol, anchorRow, hiveCells, unlockedCells, options)
	local bestPlan
	local bestCost = math.huge

	-- Try placing any slot of the combo onto (anchorCol, anchorRow)
	for row = 1, 10 do
		for col = 1, 5 do
			local placed = placeComboAt(combo, col, row)
			if not placed then
				continue
			end
			local touchesAnchor = false
			for _, slot in ipairs(placed) do
				if slot.Col == anchorCol and slot.Row == anchorRow then
					touchesAnchor = true
					break
				end
			end
			if not touchesAnchor then
				continue
			end

			local plan = planComboPlacement(combo, col, row, hiveCells, unlockedCells, options)
			if plan then
				local cost = plan.SwappersNeeded * 500 + plan.EstRJ + #plan.Rolls * 10
				if cost < bestCost then
					bestCost = cost
					bestPlan = plan
				end
			end
		end
	end

	return bestPlan
end

-- Evaluate all undiscovered combos achievable at anchor (anchorCol, anchorRow)
local function evaluateAnchor(anchorCol, anchorRow, options)
	local cache = gameBridge.Cache()
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil
	end

	local hiveCells = readHiveCells(cache.Honeycomb)
	local unlockedCells = cache.UnlockedCells or 25

	local plans = {}
	local whiteCells = {}
	local purpleCells = {}
	local totalEstRJ = 0
	local maxSwappersSingle = 0
	local totalSwappersAll = 0
	local plainCount = 0
	local giftedComboCount = 0

	local shownNames = getHiveShownComboNames()

	for _, combo in ipairs(COMBOS) do
		if isComboDiscovered(cache, combo, shownNames) then
			continue
		end

		local plan = findBestPlacementNear(combo, anchorCol, anchorRow, hiveCells, unlockedCells, options)
		if plan then
			table.insert(plans, plan)
			local hasGiftedReq = false
			for _, slot in ipairs(combo.Slots) do
				if slot[4] then
					hasGiftedReq = true
					break
				end
			end
			if hasGiftedReq then
				giftedComboCount += 1
			else
				plainCount += 1
			end

			totalEstRJ += plan.EstRJ
			totalSwappersAll += plan.SwappersNeeded
			if plan.SwappersNeeded > maxSwappersSingle then
				maxSwappersSingle = plan.SwappersNeeded
			end

			for _, r in ipairs(plan.Rolls) do
				whiteCells[cellKey(r.Col, r.Row)] = true
			end
			for _, s in ipairs(plan.Swaps) do
				purpleCells[cellKey(s.FromCol, s.FromRow)] = true
			end
		end
	end

	-- Sort plans: cheapest (0 swaps & fewest RJ) first
	table.sort(plans, function(a, b)
		if a.SwappersNeeded ~= b.SwappersNeeded then
			return a.SwappersNeeded < b.SwappersNeeded
		end
		if a.EstRJ ~= b.EstRJ then
			return a.EstRJ < b.EstRJ
		end
		return #a.Combo.Slots < #b.Combo.Slots
	end)

	local rolledBees, rolledGifted, rolledMythic = 0, 0, 0
	for k in pairs(whiteCells) do
		local c = hiveCells[k]
		if c then
			rolledBees += 1
			if isBeeGifted(c) then
				rolledGifted += 1
			end
			if BEE_RARITY[c.Type] == "Mythic" then
				rolledMythic += 1
			end
		end
	end

	local borrowedBees = 0
	for _ in pairs(purpleCells) do
		borrowedBees += 1
	end

	local ownedRJ = (cache.Eggs and cache.Eggs.RoyalJelly) or 0
	local ownedSwappers = (cache.Eggs and cache.Eggs["Slot-Swapper"]) or 0

	return {
		AnchorCol = anchorCol,
		AnchorRow = anchorRow,
		Plans = plans,
		TotalCombos = #plans,
		PlainCombos = plainCount,
		GiftedCombos = giftedComboCount,
		WhiteCells = whiteCells,
		PurpleCells = purpleCells,
		RolledBees = rolledBees,
		RolledGifted = rolledGifted,
		RolledMythic = rolledMythic,
		BorrowedBees = borrowedBees,
		TotalEstRJ = totalEstRJ,
		TotalSwappers = totalSwappersAll,
		OwnedRJ = ownedRJ,
		OwnedSwappers = ownedSwappers,
		HiveCells = hiveCells,
		UnlockedCells = unlockedCells,
	}
end

local function getHiveSnapshot()
	local cache = gameBridge.Cache()
	if type(cache) ~= "table" or type(cache.Honeycomb) ~= "table" then
		return nil
	end
	local discoveredCount = 0
	if type(cache.HiveCombos) == "table" and type(cache.HiveCombos.Discovered) == "table" then
		discoveredCount = #cache.HiveCombos.Discovered
	end
	return {
		Cells = readHiveCells(cache.Honeycomb),
		UnlockedCells = cache.UnlockedCells or 25,
		DiscoveredCount = discoveredCount,
		TotalCombos = #COMBOS,
		OwnedRJ = (cache.Eggs and cache.Eggs.RoyalJelly) or 0,
		OwnedSwappers = (cache.Eggs and cache.Eggs["Slot-Swapper"]) or 0,
	}
end

return {
	CellKey = cellKey,
	IsCellUnlocked = isCellUnlocked,
	IsBeeGifted = isBeeGifted,
	ReadHiveCells = readHiveCells,
	PlaceComboAt = placeComboAt,
	IsComboDiscovered = isComboDiscovered,
	EvaluateAnchor = evaluateAnchor,
	FindBestPlacementNear = findBestPlacementNear,
	GetHiveSnapshot = getHiveSnapshot,
}
