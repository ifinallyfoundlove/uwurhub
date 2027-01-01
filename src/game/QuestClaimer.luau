-- @module QuestClaimer: Automates starting and claiming NPC quests when ready
local scheduler = Modules.TaskQueue()

local runtime = Modules.SessionState()
local context = runtime.Context

local config = Modules.ConfigManager()
local state = config.State

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local waitWhile = services.WaitWhile

local gameApi = Modules.GameBridge()
local secureCall = Modules.SecureCall()
local moveTo = Modules.MovementController().Move
local dialogGui = Modules.NpcDialog().Gui
local questionBox = localPlayer.PlayerGui.ScreenGui.QuestionBox
local npcControllerMask = localPlayer.PlayerGui.Camera.Controllers.NPC

local SCAN_COOLDOWN = 1
local NPC_RETRY_COOLDOWN = 60

local nextScanAt = 0
local npcRetryAt = {}

local NPC_REQUIREMENTS = {
	["Panda Bear"] = { Bees = 5 },
	["Science Bear"] = { Bees = 10 },
	["Dapper Bear"] = { Bees = 10, Gate = "Dapper Shop" },
	["Polar Bear"] = { Bees = 15 },
	["Honey Bee"] = { Bees = 15 },
	["Riley Bee"] = { Bees = 15, Gate = "Red HQ" },
	["Bucko Bee"] = { Gate = "Blue HQ" },
	Onett = { Bees = 30 },
	["Spirit Bear"] = { Bees = 35 },
}

local function canAccessNpc(npcName, cache)
	local reqs = NPC_REQUIREMENTS[npcName]
	if not reqs then
		return true
	end

	if reqs.Bees and runtime.Bees < reqs.Bees then
		return false
	end

	return not reqs.Gate or gameApi.IsGateOpen(reqs.Gate, cache)
end

local function findNpcData(npcName)
	if npcName ~= "Bee Bear" then
		return gameApi.NPCData[npcName]
	end

	for _, npcData in gameApi.NPCData do
		if npcData.DisplayName == "Bee Bear" and npcData.Model then
			return npcData
		end
	end

	return nil
end

local function getQuestDisplayName(questId)
	local questInfo = gameApi.QuestData[questId]
	local displayName = if questInfo then questInfo.DisplayName else nil
	return if type(displayName) == "string" then displayName else questId
end

local function getActiveQuestInPool(poolName, cache)
	local quests = cache and cache.Quests
	local activeList = quests and quests.Active
	if type(activeList) ~= "table" then
		return nil
	end
	for _, active in activeList do
		local quest = gameApi.QuestData[active.Name]
		if quest and quest.Pool == poolName then
			return active.Name
		end
	end
	return nil
end

local function getPendingQuestAction(npcData, cache)
	local eventId, phase = gameApi.GetNextEventPhase(npcData.Name, cache)
	local eventData = if eventId then npcData.Events[eventId] else nil

	if eventData and (phase == "Start" or phase == "Finish") then
		if eventData.Type == "Single Quest" then
			return phase, eventData.Quest
		elseif eventData.Type == "Repeat Quest" then
			return phase, getActiveQuestInPool(eventData.QuestPool, cache)
		end
	end

	local overrideEvent, overridePhase = gameApi.ResolveOverrideEvent(npcData.Name)
	if overrideEvent and overrideEvent.Type == "Single Quest" and (overridePhase == "Start" or overridePhase == "Finish") then
		return overridePhase, overrideEvent.Quest
	end

	return nil, nil
end

local function isAskingForStickers()
	return questionBox.Visible and questionBox.Box:FindFirstChild("StickerRow") ~= nil
end

local function formatStickersTaken(questId)
	local cache = gameApi.Cache()
	local ok, stickers = pcall(secureCall, gameApi.StickersTaken, npcControllerMask, { CompleteQuest = questId }, cache)
	if not ok or type(stickers) ~= "table" then
		return "stickers"
	end
	local names = {}
	for _, sticker in stickers do
		table.insert(names, `{sticker.Amount}x {sticker.Type}`)
	end
	return if #names > 0 then table.concat(names, ", ") else "stickers"
end

local function interactWithNpc(npcName, npcData, action, questId)
	local model = npcData.Model
	local platform = if model then model:FindFirstChild("Platform") else nil

	if not model or not platform or not platform:IsA("BasePart") then
		return false
	end

	local console = runtime.Console
	local questDisplayName = if questId then getQuestDisplayName(questId) else "quest"
	console.Status(nil, if action == "Start" then "Starting" else "Claiming", questDisplayName, "from", npcName)

	if not moveTo(platform.Position, npcName) then
		return false
	end

	gameApi.Button("NPCs", nil, localPlayer, model)
	waitWhile(function()
		return not context.Cancelled and not dialogGui.Visible and not isAskingForStickers()
	end, 4)

	if isAskingForStickers() then
		console.Log("Giving", npcName, formatStickersTaken(questId), "for", questDisplayName)
		local yesButton = questionBox.Box.YesButton

		waitWhile(function()
			local conns = getconnections(yesButton.MouseButton1Click)
			for _, conn in conns do
				local fn = conn.Function
				if fn then
					secureCall(fn, npcControllerMask)
				end
			end

			return isAskingForStickers()
		end)

		waitWhile(function()
			return not context.Cancelled and not dialogGui.Visible
		end)
	end

	if context.Cancelled then
		return false
	end

	if not dialogGui.Visible then
		console.Error("Failed to open", npcName, "dialog")
		return false
	end

	task.wait(0.2)
	return true
end

scheduler.Add("claim_quests", function(_task)
	if os.clock() < nextScanAt then
		return true
	end

	local cache = gameApi.Cache()

	for npcName in state.quest_claim do
		if os.clock() < (npcRetryAt[npcName] or 0) or not canAccessNpc(npcName, cache) then
			continue
		end

		local npcData = findNpcData(npcName)
		if not npcData then
			continue
		end

		local action, questDisplayName = getPendingQuestAction(npcData, cache)
		if action then
			if not interactWithNpc(npcName, npcData, action, questDisplayName) and not context.Cancelled then
				npcRetryAt[npcName] = os.clock() + NPC_RETRY_COOLDOWN
			end

			return false
		end
	end

	nextScanAt = os.clock() + SCAN_COOLDOWN
	return true
end, { "Passive" })

local function resetClaimQuests()
	table.clear(npcRetryAt)
	nextScanAt = 0
	scheduler.Cancel("claim_quests", next(state.quest_claim) ~= nil, runtime.Task1, "Cancelled", true)
end

resetClaimQuests()
config.OnChange("quest_claim", resetClaimQuests)

return nil
