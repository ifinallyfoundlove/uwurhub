-- @module MemoryMatchSolver: Automatically solves active Memory Match minigames while respecting item blacklists
local configValues = Modules.ConfigManager().Values

local runner = Modules.SessionState()
local context = runner.Context

local services = Modules.Services()
local waitWhile = services.WaitWhile
local replicatedStorage = game:GetService("ReplicatedStorage")
local memoryMatchTileScript = replicatedStorage.Gui.MemoryMatchGui.MemoryMatchGuiTile

local gameModules = Modules.GameBridge()
local callWithEnv = Modules.SecureCall()

task.spawn(function()
	local memoryMatchManager = require(replicatedStorage.MemoryMatchManager)
	setthreadidentity(2)
	memoryMatchManager.InitListeners()
end)

local GAME_TYPE_NAMES = {
	Basic = "Memory Match",
	BadgeGuild = "Mega Memory Match",
	Night = "Night Memory Match",
	["35Zone"] = "Extreme Memory Match",
	Winter = "Winter Memory Match",
}

local MAX_STALL_COUNT = 3
local PROGRESS_TIMEOUT = 10

local function countKeys(tbl)
	local count = 0
	for _ in tbl do
		count += 1
	end
	return count
end

local function findKnownMatchSlots(gameState)
	local slotArray = gameState.Grid.SlotArray
	local matchedTiles = gameState.MatchedTiles
	local revealedTiles = gameState.RevealedTiles

	local blacklist = configValues[`memorymatch_bl_{gameState.GameType.Name}`]
	local _ = type(blacklist) == "table"

	local lastSelectedIndex = gameState.LastSelectedIndex
	if lastSelectedIndex and not matchedTiles[lastSelectedIndex] then
		local lastReward = revealedTiles[lastSelectedIndex]

		if lastReward and not blacklist[lastReward] then
			for slotIndex, slot in slotArray do
				if slotIndex ~= lastSelectedIndex and not matchedTiles[slotIndex] and revealedTiles[slotIndex] == lastReward and slot.Tile.Flipped then
					return { slot }
				end
			end
		end
	end

	for indexA, slotA in slotArray do
		if matchedTiles[indexA] then
			continue
		end

		local rewardA = revealedTiles[indexA]
		if not rewardA or blacklist[rewardA] then
			continue
		end

		for indexB, slotB in slotArray do
			if indexA == indexB or matchedTiles[indexB] then
				continue
			end

			local rewardB = revealedTiles[indexB]
			if not rewardB then
				continue
			end

			if rewardA == rewardB then
				local slotsToFlip = table.create(2)

				if slotA.Tile.Flipped then
					table.insert(slotsToFlip, slotA)
				end

				if slotB.Tile.Flipped then
					table.insert(slotsToFlip, slotB)
				end

				if #slotsToFlip > 0 then
					return slotsToFlip
				end
			end
		end
	end

	return nil
end

local function clickSlot(slot, gameState)
	local button = slot.Tile.Button
	if not button:IsA("ImageButton") then
		local console = runner.Console
		console.Error("Invalid slot button")
		return "error"
	end

	local grid = gameState.Grid
	local prevChances = gameState.Chances
	local prevLastSelectedIndex = gameState.LastSelectedIndex
	local prevRevealed = gameState.RevealedTiles[slot.Index]

	local connections = getconnections(button.Activated)
	for _, connection in connections do
		local callback = connection.Function
		if callback then
			callWithEnv(callback, memoryMatchTileScript)
		end
	end

	local ready = waitWhile(function()
		return not context.Cancelled
			and (not grid.InputActive or gameState.WaitingForResponse)
			and not gameState.Finished
			and grid.Alive
	end, 4)

	if context.Cancelled then
		return "cancelled"
	end

	if
		not ready
		or gameState.Chances == prevChances
		and gameState.LastSelectedIndex == prevLastSelectedIndex
		and gameState.RevealedTiles[slot.Index] == prevRevealed
		and not gameState.Finished
		and grid.Alive
	then
		return "stalled"
	end

	task.wait(0.15)
	return "ok"
end

return function()
	local console = runner.Console
	local gameState = debug.getupvalue(gameModules.MemoryMatchManager, 2)
	local grid = if gameState then gameState.Grid else nil

	if not gameState or not grid then
		console.Error("No active memory match game found")
		return false
	end

	console.Status(true, `Doing {GAME_TYPE_NAMES[gameState.GameType.Name]}: {gameState.Chances} chances remaining`)

	local ready = waitWhile(function()
		return not context.Cancelled
			and (not grid.InputActive or gameState.WaitingForResponse)
			and not gameState.Finished
			and grid.Alive
	end, 4)

	if context.Cancelled or not ready or gameState.Finished or not grid.Alive then
		if not context.Cancelled and not ready then
			console.Error("Memory match timed out waiting for input")
		end
		return false
	end

	local numTiles = gameState.NumTiles
	local slotArray = grid.SlotArray
	local stallCount = 0

	local lastChances = gameState.Chances
	local lastMatchedCount = countKeys(gameState.MatchedTiles)
	local lastRevealedCount = countKeys(gameState.RevealedTiles)
	local lastProgressAt = os.clock()

	local function checkNoProgress()
		local currentChances = gameState.Chances
		local currentMatchedCount = countKeys(gameState.MatchedTiles)
		local currentRevealedCount = countKeys(gameState.RevealedTiles)

		if currentChances ~= lastChances or currentMatchedCount ~= lastMatchedCount or currentRevealedCount ~= lastRevealedCount then
			lastChances, lastMatchedCount, lastRevealedCount = currentChances, currentMatchedCount, currentRevealedCount
			lastProgressAt = os.clock()
			return false
		end

		if os.clock() - lastProgressAt >= PROGRESS_TIMEOUT then
			console.Error("Memory match made no progress")
			return true
		end

		return false
	end

	while not context.Cancelled and gameState.Chances > 0 and grid.Alive and not gameState.Finished do
		if checkNoProgress() then
			return false
		end

		console.Status(true, `Doing {GAME_TYPE_NAMES[gameState.GameType.Name]}: {gameState.Chances} chances remaining`)
		local matchingSlots = findKnownMatchSlots(gameState)

		if matchingSlots then
			for _, slot in matchingSlots do
				local result = clickSlot(slot, gameState)

				if result == "cancelled" or result == "error" then
					return false
				end

				if checkNoProgress() then
					return false
				end

				if result == "stalled" then
					stallCount += 1
					if stallCount >= MAX_STALL_COUNT then
						console.Error("Memory match stalled")
						return false
					end
					break
				end

				stallCount = 0
			end
		else
			local matchedTiles = gameState.MatchedTiles
			local revealedTiles = gameState.RevealedTiles
			local candidates = table.create(numTiles)

			for tileIndex = 1, numTiles do
				if not matchedTiles[tileIndex] and not revealedTiles[tileIndex] then
					table.insert(candidates, tileIndex)
				end
			end

			if #candidates == 0 then
				for tileIndex = 1, numTiles do
					if not matchedTiles[tileIndex] and slotArray[tileIndex].Tile.Flipped then
						table.insert(candidates, tileIndex)
					end
				end
			end

			if #candidates == 0 then
				if countKeys(matchedTiles) == numTiles then
					break
				end

				task.wait(0.15)
				continue
			end

			local randomIndex = candidates[math.random(#candidates)]
			local result = clickSlot(slotArray[randomIndex], gameState)

			if result == "cancelled" or result == "error" then
				return false
			end

			if checkNoProgress() then
				return false
			end

			if result == "stalled" then
				stallCount += 1
				if stallCount >= MAX_STALL_COUNT then
					console.Error("Memory match stalled")
					return false
				end
			else
				stallCount = 0
			end
		end
	end

	if context.Cancelled then
		return false
	end

	local rewardSet = {}
	local rewardList = table.create(#gameState.MatchedTiles / 2)

	for slotIndex in gameState.MatchedTiles do
		local reward = gameState.RevealedTiles[slotIndex]
		rewardSet[reward] = true
	end

	for reward in rewardSet do
		table.insert(rewardList, reward)
	end

	console.Status(true, `{GAME_TYPE_NAMES[gameState.GameType.Name]} Rewards: {table.concat(rewardList, ", ")}`)
	return true
end
