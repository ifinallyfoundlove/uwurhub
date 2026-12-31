-- @module MonsterEventHook: Hooks ServerMonsterEvent to record spawner kill times and suppress damage popups when hidden
local state = Modules.ConfigManager().State

local registry = Modules.TrackedItemsStore()
local hookedList = registry.List
local killTimes = registry.Items.KillTime

local events = Modules.GameBridge().Events
local monsterEventHandler = getconnections(events.ServerMonsterEvent.OnClientEvent)[1].Function
local originalMonsterEventHandler

local function onServerMonsterEvent(payload, ...)
	local action = payload.Action

	if action == "Kill" then
		local spawner = payload.Spawner
		local killTime = payload.KillTime

		if spawner and killTime then
			killTimes[spawner] = killTime
		end
	elseif action == "Damage" and state.hide_main then
		return
	end

	return originalMonsterEventHandler(payload, ...)
end

if monsterEventHandler then
	originalMonsterEventHandler = hookfunction(monsterEventHandler, newcclosure(onServerMonsterEvent))
	hookedList[monsterEventHandler] = true
end

return nil
