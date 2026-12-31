-- @module FlyingEntityHooks: Hooks flying entity remotes to hide bees and track RBC mobs
local configState = Modules.ConfigManager().State

local hubState = Modules.SessionState()
local hubContext = hubState.Context

local gameClient = Modules.GameBridge()
local localAnimation = gameClient.LocalAnimation
local gameEvents = gameClient.Events

local hookTracker = Modules.TrackedItemsStore()
local hookedList = hookTracker.List
local trackedItems = hookTracker.Items

local origMoveHandler = getconnections(gameEvents.FlyingEntityMove.OnClientEvent)[1].Function
local origMoveToPartHandler = getconnections(gameEvents.FlyingEntityMoveToPart.OnClientEvent)[1].Function
local origCreateHandler = getconnections(gameEvents.FlyingEntityCreate.OnClientEvent)[1].Function
local origDestroyHandler = getconnections(gameEvents.FlyingEntityDestroy.OnClientEvent)[1].Function

local rbcMobsIdToBucket = trackedItems.RbcMobsIdToBucket
local goldCogBucket = trackedItems.GoldCog

local cogBucket = trackedItems.Cog
local cogTurretBucket = trackedItems.CogTurret
local mechBucket = trackedItems.Mech
local megaMechBucket = trackedItems.MegaMech
local partyCogBucket = trackedItems.PartyCog
local partyCogTurretBucket = trackedItems.PartyCogTurret
local partyMechBucket = trackedItems.PartyMech
local partyMegaMechBucket = trackedItems.PartyMegaMech

local function onFlyingEntityMove(entityId, ...)
	local entity = gameClient.FlyingEntitiesByID[entityId]
	if entity then
		local typeName = entity.TypeName
		if typeName ~= "Bee" or not configState.hide_bees then
			entity:MoveTo(...)
		end

		if (typeName == "Cogmower" or typeName == "Cogturret") and hubState.Status == "farm" then
			local task1 = hubState.Task1
			if task1 and task1.Name == "rbc" then
				hubContext.Cancelled2 = true
			end
		end
	end
end

local function onFlyingEntityMoveToPart(
	entityId,
	part,
	offset,
	arg4,
	arg5,
	...
)
	local entity = gameClient.FlyingEntitiesByID[entityId]
	if entity then
		local typeName = entity.TypeName
		if typeName ~= "Bee" or not configState.hide_bees then
			entity:MoveToPart(part, offset, arg5, arg4, ...)
		end

		if (typeName == "Cogmower" or typeName == "Cogturret") and hubState.Status == "farm" then
			local task1 = hubState.Task1
			if task1 and task1.Name == "rbc" then
				hubContext.Cancelled2 = true
			end
		end
	end
end

local function onFlyingEntityCreate(entityId, position, target, entityData)
	local entity = gameClient.CreateLocalFlyingEntity(entityId, position, target, entityData)
	local typeName = entityData.TypeName

	if typeName ~= "Bee" then
		local clientParams = entityData.ClientParams

		local bucket = (
			typeName == "Cogmower" and (clientParams and (clientParams.Gold and goldCogBucket or (clientParams.Party and partyCogBucket)) or cogBucket)
			or typeName == "Cogturret" and (clientParams and (clientParams.Party and partyCogTurretBucket) or cogTurretBucket)
			or typeName == "Mechsquito" and (clientParams and (clientParams.Party and partyMechBucket or mechBucket) or mechBucket)
			or typeName == "Mega Mechsquito" and (clientParams and (clientParams.Party and partyMegaMechBucket or megaMechBucket) or megaMechBucket)
		)

		if bucket then
			bucket[entityId] = entity
			rbcMobsIdToBucket[entityId] = bucket
		end
	end
end

local function onFlyingEntityDestroy(entityId)
	local entity = gameClient.FlyingEntitiesByID[entityId]
	if entity then
		if entity.TypeName ~= "Bee" then
			local bucket = rbcMobsIdToBucket[entityId]
			if bucket then
				bucket[entityId] = nil
				rbcMobsIdToBucket[entityId] = nil
			end
		end

		entity:Destroy()
	end
end

local localEntityTables, localEntityModuleNames = {}, {
	"LocalCogmowers",
	"LocalCogturrets",
	"LocalMechsquitos",
	"LocalMegaMechsquitos",
}

for _, moduleName in localEntityModuleNames do
	local entityModule = require(localAnimation[moduleName])
	localEntityTables[moduleName] = debug.getupvalue(entityModule.Init, 1)
end

local function indexExistingRbcMobs()
	for _, entityMap in localEntityTables do
		for _, mobEntry in entityMap do
			local modelName = mobEntry.Model.Name
			local isParty = string.find(modelName, "Party")
			local isGold = string.find(modelName, "Gold")

			local bucket = (
				string.find(modelName, "Cogmower") and (isGold and goldCogBucket or (isParty and partyCogBucket) or cogBucket)
				or string.find(modelName, "Cogturret") and (isParty and partyCogTurretBucket or cogTurretBucket)
				or string.find(modelName, "Mechsquito") and (isParty and partyMechBucket or mechBucket)
				or string.find(modelName, "Mega Mechsquito") and (isParty and partyMegaMechBucket or megaMechBucket)
			)

			if bucket then
				local entityId = mobEntry.Entity.ID
				bucket[entityId] = mobEntry
				rbcMobsIdToBucket[entityId] = bucket
			end
		end
	end
end

return function(enabled)
	if origMoveHandler and origMoveToPartHandler and origCreateHandler and origDestroyHandler then
		local isHooked = isfunctionhooked(origMoveHandler)

		if not enabled then
			if isHooked then
				for _, fn in { origMoveHandler, origMoveToPartHandler, origCreateHandler, origDestroyHandler } do
					restorefunction(fn)
					hookedList[fn] = nil
				end
			end

			table.clear(rbcMobsIdToBucket)
			table.clear(goldCogBucket)

			table.clear(cogBucket)
			table.clear(cogTurretBucket)
			table.clear(mechBucket)
			table.clear(megaMechBucket)

			table.clear(partyCogBucket)
			table.clear(partyCogTurretBucket)
			table.clear(partyMechBucket)
			table.clear(partyMegaMechBucket)
		elseif not isHooked then
			indexExistingRbcMobs()

			hookfunction(origMoveHandler, newcclosure(onFlyingEntityMove))
			hookedList[origMoveHandler] = true

			hookfunction(origMoveToPartHandler, newcclosure(onFlyingEntityMoveToPart))
			hookedList[origMoveToPartHandler] = true

			hookfunction(origCreateHandler, newcclosure(onFlyingEntityCreate))
			hookedList[origCreateHandler] = true

			hookfunction(origDestroyHandler, newcclosure(onFlyingEntityDestroy))
			hookedList[origDestroyHandler] = true
		end
	end
end
