-- @module StickerStackerTask: Automates Sticker Stack activation (sticker or tickets, RBC-aware) and optional unplaced sticker discard
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local sessionState = Modules.SessionState()
local context = sessionState.Context
local gameBridge = Modules.GameBridge()
local movement = Modules.MovementController()
local services = Modules.Services()
local localPlayer = services.LocalPlayer
local waitWhile = services.WaitWhile
local replicatedStorage = services.ReplicatedStorage

local fileOk, stickerFile = pcall(function()
	return require(replicatedStorage.Stickers.StickerFile)
end)

local CHECK_INTERVAL = 5
local RETRY_COOLDOWN = 60

local nextCheck = 0
local nextUse = 0
local lastDiscardAt = 0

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
	if not configState.stacker_discard or os.clock() - lastDiscardAt < 20 then
		return
	end
	lastDiscardAt = os.clock()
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

local function isStickerAllowed(sticker)
	return sticker.CosmeticType == "Sticker"
		and not string.find(sticker.Name, "Star Sign", 1, true)
		and configState.stacker_stickers[sticker.Name] == true
end

local function getOffering(data)
	if type(configState.stacker_stickers) == "table" and next(configState.stacker_stickers) ~= nil then
		local okList, files = pcall(gameBridge.GetStackStickers, data)
		if okList and type(files) == "table" then
			for _, file in files do
				local okType, sticker = pcall(gameBridge.GetStickerType, file)
				if okType and sticker and isStickerAllowed(sticker) and not file:IsPlaced() then
					return file, sticker.Name
				end
			end
		end
	end

	local ticketCost = gameBridge.STACK_TICKET_COST or 25
	if configState.stacker_tickets and type(data.Eggs) == "table" and (tonumber(data.Eggs.Ticket) or 0) >= ticketCost then
		return "Tickets", `{ticketCost} tickets`
	end

	return nil, nil
end

local function isUsable(toy)
	local ok, _text, _color, disabled = pcall(gameBridge.Button, "Toys", true, localPlayer, toy)
	return ok and not disabled
end

local function runStacker(taskCtx)
	local inRbc = sessionState.RbcActive == true
	local rbcRound = tonumber(sessionState.RbcRound) or 0
	local allowStackNormal = configState.stacker == true and not configState.rbc_stacker_rbc
	local allowStackRbc = inRbc and configState.rbc_stacker == true and rbcRound >= (tonumber(configState.rbc_stacker_round) or 20)
	local canStack = allowStackNormal or allowStackRbc
	if not canStack and not configState.stacker_discard then
		return true
	end

	local okCache, data = pcall(gameBridge.Cache)
	if not okCache or type(data) ~= "table" then
		return true
	end

	processAutoDiscard(data)
	if not canStack then
		return true
	end

	local now = os.clock()
	if now < nextCheck or now < nextUse then
		return true
	end

	local okCd, cooldown = pcall(gameBridge.GetStackCooldown, data)
	cooldown = if okCd and type(cooldown) == "number" then cooldown else 0
	nextCheck = now + math.max(cooldown, CHECK_INTERVAL)
	if cooldown > 0 then
		return true
	end

	local toy = workspace.Toys:FindFirstChild("Sticker Stack")
	local platform = toy and toy:FindFirstChild("Platform")
	if not toy or not platform or not platform:IsA("BasePart") or not isUsable(toy) then
		return true
	end

	local planned, plannedName = getOffering(data)
	if not planned then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Status(nil, "Doing Sticker Stacker", `({plannedName})`)
	end

	if not movement.Move(platform.Position, "Sticker Stacker") then
		if not (taskCtx and taskCtx.Cancelled) and not context.Cancelled then
			nextCheck = os.clock() + RETRY_COOLDOWN
			if console then
				console.Warn("Failed to reach the Sticker Stacker")
			end
		end
		return false
	end

	local okFresh, freshData = pcall(gameBridge.Cache)
	local offering = if okFresh and type(freshData) == "table" then getOffering(freshData) else nil
	if not offering or not isUsable(toy) then
		return true
	end

	nextUse = os.clock() + RETRY_COOLDOWN
	pcall(gameBridge.ListenToStack)
	pcall(gameBridge.Event.StickerStackActivate, offering)

	local activated = waitWhile(function()
		if context.Cancelled then
			return false
		end
		local okC, c = pcall(gameBridge.GetStackCooldown, gameBridge.Cache())
		return okC and type(c) == "number" and c <= 0
	end, 10)

	if not activated and console then
		console.Warn("Sticker Stack boost did not start, retrying in", RETRY_COOLDOWN, "seconds")
	end

	return not context.Cancelled and not (taskCtx and taskCtx.Cancelled)
end

tasks.Add("stacker", runStacker, { "Passive" })

local function syncStacker()
	nextCheck = 0
	local enabled = configState.stacker == true or configState.rbc_stacker == true or configState.stacker_discard == true
	tasks.Cancel("stacker", enabled, sessionState.Task1, "Cancelled", true)
end
syncStacker()
config.OnChange("stacker", syncStacker)
config.OnChange("stacker_tickets", syncStacker)
config.OnChange("stacker_stickers", syncStacker)
config.OnChange("rbc_stacker", syncStacker)
config.OnChange("rbc_stacker_rbc", syncStacker)
config.OnChange("stacker_discard", syncStacker)

return runStacker
