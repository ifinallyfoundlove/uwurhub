-- @module StickerStackerTask: Automates Sticker Stack activation (sticker or 25 tickets) and optional unplaced sticker discard
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local replicatedStorage = Modules.Services().ReplicatedStorage

local stackOk, stickerStack = pcall(function()
	return require(replicatedStorage.StickerStack)
end)
local fileOk, stickerFile = pcall(function()
	return require(replicatedStorage.Stickers.StickerFile)
end)

local lastAttempt = 0

local function toStickerFile(entry)
	if type(entry) ~= "table" then
		return nil
	end
	if entry.GetTypeName then
		return entry
	end
	if fileOk and type(stickerFile) == "table" and type(entry[1]) == "number" then
		local ok, sf = pcall(stickerFile.FromData, { entry[1], entry[2], entry[3], entry[4] })
		if ok then
			return sf
		end
	end
	return nil
end

local function processAutoDiscard(cache)
	if not configState.stacker_discard then
		return
	end
	local discardList = configState.discard_stickers
	if type(discardList) ~= "table" or next(discardList) == nil then
		return
	end
	local book = cache.Stickers and cache.Stickers.Book
	if type(book) ~= "table" then
		return
	end

	local console = sessionState.Console
	for _, rawEntry in book do
		local sf = toStickerFile(rawEntry)
		if sf and not sf:IsPlaced() then
			local typeName = sf:GetTypeName()
			if typeName and discardList[typeName] then
				if console then
					console.Log("Discarding sticker:", typeName)
				end
				pcall(gameBridge.Event.StickerDiscard, sf, false)
				task.wait(0.35)
				break
			end
		end
	end
end

local function runStacker()
	local inRbc = sessionState.RbcActive == true
	local rbcRound = tonumber(sessionState.RbcRound) or 0
	local allowStackNormal = configState.stacker == true and not configState.rbc_stacker_rbc
	local allowStackRbc = inRbc and configState.rbc_stacker == true and rbcRound >= (tonumber(configState.rbc_stacker_round) or 20)
	local canStack = allowStackNormal or allowStackRbc
	if not canStack and not configState.stacker_discard then
		return true
	end

	local now = os.clock()
	if now - lastAttempt < 20 then
		return true
	end

	local okCache, cache = pcall(gameBridge.Cache)
	if not okCache or type(cache) ~= "table" or type(cache.Stickers) ~= "table" then
		return true
	end

	lastAttempt = now
	processAutoDiscard(cache)

	if not canStack or not stackOk or type(stickerStack) ~= "table" then
		return true
	end

	local okCd, offCd = pcall(stickerStack.IsOffCooldown, cache)
	if not okCd or not offCd then
		return true
	end

	local selected = configState.stacker_stickers
	local targetArg

	if type(selected) == "table" and next(selected) ~= nil then
		local okList, donatables = pcall(stickerStack.GetDonatableStickerFiles, cache)
		if okList and type(donatables) == "table" then
			for _, sf in donatables do
				local okName, typeName = pcall(sf.GetTypeName, sf)
				if okName and typeName and selected[typeName] then
					targetArg = sf
					break
				end
			end
		end
	end

	if not targetArg and configState.stacker_tickets then
		local tickets = cache.Eggs and tonumber(cache.Eggs.Ticket) or 0
		if tickets >= (stickerStack.BOOST_TICKET_COST or 25) then
			targetArg = "Tickets"
		end
	end

	if not targetArg then
		return true
	end

	local toy = workspace.Toys:FindFirstChild("Sticker Stack")
	local platform = toy and toy:FindFirstChild("Platform")
	if not (platform and platform:IsA("BasePart")) and toy then
		local stackModel = toy:FindFirstChild("StackModel")
		platform = if stackModel then stackModel:FindFirstChildWhichIsA("BasePart") else toy:FindFirstChildWhichIsA("BasePart")
	end
	if not (platform and platform:IsA("BasePart")) then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Status(true, "Activating Sticker Stack", if type(targetArg) == "string" then "(Tickets)" else "")
	end
	if not movement.Move(platform.Position, "Sticker Stack", nil, true) then
		return false
	end

	pcall(gameBridge.Event.StickerStackActivate, targetArg)
	task.wait(0.5)
	return true
end

tasks.Add("stacker", runStacker)

local function syncStacker()
	local enabled = configState.stacker == true or configState.rbc_stacker == true or configState.stacker_discard == true
	tasks.Cancel("stacker", enabled, sessionState.Task1, "Cancelled", true)
end
syncStacker()
config.OnChange("stacker", syncStacker)
config.OnChange("rbc_stacker", syncStacker)
config.OnChange("rbc_stacker_rbc", syncStacker)
config.OnChange("stacker_discard", syncStacker)

return runStacker
