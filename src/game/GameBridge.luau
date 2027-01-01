-- @module GameBridge: Interface to client game modules, stat cache, events, buffs, and world queries
local services = Modules.Services()
local secureCall = Modules.SecureCall()

local replicatedStorage = game:GetService("ReplicatedStorage")
local activatables = replicatedStorage.Activatables

local events = replicatedStorage.Events
local clientCall = require(events).ClientCall

local clientStatCache = require(replicatedStorage.ClientStatCache)
local statToolsModule = require(replicatedStorage.StatTools)
local statModifiersModule = require(replicatedStorage.StatModifiers)

local buffTileModule = require(replicatedStorage.Gui.TileDisplay.BuffTile)
local clientMonsterTools = require(replicatedStorage.ClientMonsterTools)
local checkForNearbyHarvestablePlanters = require(replicatedStorage.LocalPlanters).CheckForNearbyHarvestablePlanters
local isBeesmas = services.ReplicatedFirst.IsBeesmas.Value

local cameraTools = require(replicatedStorage.CameraTools)
local newLocalFlyingEntity = require(replicatedStorage.LocalFlyingEntity).new

local stickerModule = require(replicatedStorage.Stickers.StickerTypes)
local stickerStackModule = require(replicatedStorage.StickerStack)
local stickerStackMachine = require(replicatedStorage.StickerStack.StickerStackMachine)

local localAnimation = replicatedStorage.LocalAnimation
local localBees = require(localAnimation.LocalBees)

local questsModule = require(replicatedStorage.Quests)
local npcsModule = require(replicatedStorage.NPCs)
local cyclingShopCache = {}
local okCycling, cyclingShopModule = pcall(function()
	return require(replicatedStorage.ShopTools.CyclingShopTools)
end)
if okCycling and type(cyclingShopModule) == "table" and type(cyclingShopModule.Cache) == "table" then
	cyclingShopCache = cyclingShopModule.Cache
end
local gateRequirementsCache = {}

local activatableModules = {
	Hives = require(activatables.Hives),
	NPCs = require(activatables.NPCs),
	Shops = require(activatables.Shops),
	Toys = require(activatables.Toys),
}

local triggerButton = function(category, isTextOnly, ...)
	local methodName = if isTextOnly then "ButtonText" else "ButtonEffect"
	return secureCall(activatableModules[category][methodName], activatables, ...)
end

local function getStatCache()
	return debug.getupvalue(clientStatCache.Get, 1)
end

local statToolsProxy = setmetatable({}, {
	__index = function(_, methodName)
		return function(statsTable, ...)
			local method = statToolsModule[methodName]
			return secureCall(method, replicatedStorage.ClientStatCache, statsTable or getStatCache(), ...)
		end
	end,
})

local eventProxy = setmetatable({}, {
	__index = function(_, eventName)
		return function(...)
			return secureCall(clientCall, replicatedStorage.ClientStatTools, eventName, ...)
		end
	end,
})

local buffTilesByTag = debug.getupvalue(buffTileModule.GetBuffTile, 1).TilesByTag
local secondaryTilesByTag = debug.getupvalue(buffTileModule.GetBuffTile, 2).TilesByTag

local function getBuffInfo(tag, useSecondary)
	if useSecondary then
		local tile = secondaryTilesByTag[tag]
		if tile then
			return tile.TimerStart, tile.Combo
		end
	else
		local tile = buffTilesByTag[tag]
		if tile then
			return tile.TimerStart, tile.Combo
		end
	end
	return nil, nil
end

local function getBuffTile(tag)
	return buffTilesByTag[tag]
end

local function isPlayerFrozen()
	return cameraTools.PlayerFrozen
end

local function isGateOpen(toyName, stats)
	local requirements = gateRequirementsCache[toyName]
	if not requirements then
		local toy = workspace.Toys:FindFirstChild(toyName)
		local hideRequirements = if toy then toy:FindFirstChild("HideRequirements") else nil

		if hideRequirements then
			local loadedReqs = require(hideRequirements)
			requirements = loadedReqs
			gateRequirementsCache[toyName] = loadedReqs
		end
	end

	if requirements then
		return statToolsProxy.CheckReqs(stats, requirements)
	end
	return false
end

local function getAlignedServerTime()
	local serverTime = workspace:GetServerTimeNow()
	local netOffset = workspace:GetAttribute("ClockNetOffset")
	if type(netOffset) == "number" and netOffset == netOffset then
		return serverTime + netOffset
	end
	return serverTime
end

local function getMobCooldownRemaining(monsterName)
	local cooldown = secureCall(
		clientMonsterTools.GetSpawnerCooldown,
		replicatedStorage.ClientScripts.Listeners.MonsterListener,
		monsterName
	)

	if type(cooldown) ~= "number" then
		return nil, nil
	end

	local cache = getStatCache()
	local monsterTimes = if type(cache) == "table" then cache.MonsterTimes else nil
	local lastTime = if type(monsterTimes) == "table" then monsterTimes[monsterName] else nil
	if type(lastTime) ~= "number" then
		return 0, cooldown
	end

	local remaining = math.max(0, cooldown - (getAlignedServerTime() - lastTime))
	return remaining, cooldown
end

local function isMobReady(monsterName)
	local remaining = getMobCooldownRemaining(monsterName)
	return remaining ~= nil and remaining <= 0
end

local function getQuestProgress(arg1, arg2, arg3, arg4)
	return secureCall(
		questsModule.GetProgression,
		replicatedStorage.Quests,
		questsModule.GetProgression,
		arg1,
		arg2,
		arg3,
		arg4
	)
end

local function getNextEventPhase(npcName, arg2)
	return secureCall(npcsModule.GetNextEventPhase, replicatedStorage.NPCs, npcName, arg2)
end

local function resolveOverrideEvent(npcName)
	return secureCall(npcsModule.ResolveOverrideEvent, replicatedStorage.NPCs, npcName)
end

local function getPlanters()
	return debug.getupvalue(checkForNearbyHarvestablePlanters, 1)
end

local function getStackCooldown(data)
	local mods = secureCall(statModifiersModule.GetModsBySource, replicatedStorage.StatModifiers, data, stickerStackModule.BUFF_NAME)
	local boost = if type(mods) == "table" then mods[1] else nil
	return if boost then math.max(0, boost.Dur - (workspace:GetServerTimeNow() - boost.Start)) else 0
end

local function getStackStickers(data)
	return secureCall(stickerStackModule.GetDonatableStickerFiles, replicatedStorage.StickerStack, data)
end

local function getStickerType(file)
	return secureCall(stickerModule.GetByID, replicatedStorage.Stickers.StickerTypes, file.TypeID)
end

local function listenToStack()
	secureCall(stickerStackMachine.InitListeners, replicatedStorage.StickerStack.StickerStackMachine)
end

local function createLocalFlyingEntity(arg1, arg2, arg3, arg4)
	return secureCall(newLocalFlyingEntity, replicatedStorage.LocalFlyingEntity, arg1, arg2, arg3, arg4)
end

return {
	SecureCall = secureCall,
	IsBeesmas = isBeesmas,
	Events = events,

	Button = triggerButton,
	Cache = getStatCache,
	StatTools = statToolsProxy,
	Event = eventProxy,

	GetBuffInfo = getBuffInfo,
	GetBuffTile = getBuffTile,

	IsPlayerFrozen = isPlayerFrozen,
	IsGateOpen = isGateOpen,
	GetMobCooldownRemaining = getMobCooldownRemaining,
	IsMobReady = isMobReady,

	LocalAnimation = localAnimation,
	CreateLocalFlyingEntity = createLocalFlyingEntity,
	FlyingEntitiesByID = debug.getupvalue(require(replicatedStorage.LocalFlyingEntity).new, 1),

	GetPlanters = getPlanters,
	PlanterTypes = debug.getupvalue(require(replicatedStorage.PlanterTypes).GetTypes, 1),

	LocalCollect = require(replicatedStorage.Collectors.LocalCollect),

	CameraTools = require(replicatedStorage.CameraTools),

	CameraCutScenes = require(replicatedStorage.CameraTools.CameraCutScenes).ZoomDisplay,

	MemoryMatchManager = require(replicatedStorage.MemoryMatchManager).SetActiveGame,
	MemoryMatchGameTypes = require(replicatedStorage.MemoryMatchGameTypes),

	StickerTypes = debug.getupvalue(stickerModule.GetTypes, 1),
	STACK_TICKET_COST = stickerStackModule.BOOST_TICKET_COST,
	GetStackCooldown = getStackCooldown,
	GetStackStickers = getStackStickers,
	GetStickerType = getStickerType,
	ListenToStack = listenToStack,
	HiddenStickers = (function()
		local ok, list = pcall(function()
			return debug.getupvalue(require(replicatedStorage.Stickers.HiddenStickers).ClientInit, 1)
		end)
		return if ok and type(list) == "table" then list else {}
	end)(),

	StickerPrinterAnimator = require(replicatedStorage.Stickers.StickerPrinters.StickerPrinterAnimator),

	EggTypes = debug.getupvalue(require(replicatedStorage.EggTypes).Get, 1),

	Collectors = debug.getupvalue(require(replicatedStorage.Collectors).Get, 1),
	NPCData = debug.getupvalue(npcsModule.Get, 1),
	QuestData = debug.getupvalue(questsModule.Get, 1),
	StickersTaken = require(replicatedStorage.Gui.StickerGiveWarning).StickersTaken,
	CyclingShop = cyclingShopCache,

	GetNextEventPhase = getNextEventPhase,
	ResolveOverrideEvent = resolveOverrideEvent,
	QuestProgress = getQuestProgress,

	LocalBees = localBees,
	UpdateFieldBoostParticles = require(replicatedStorage.LocalFlowerTools).UpdateFieldBoostParticles,
}
