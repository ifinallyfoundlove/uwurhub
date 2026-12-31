-- @module BloomTracker: Hooks PoppablePlant remote handlers to track and optionally hide blooms
local tasks = Modules.TaskQueue()
local state = Modules.ConfigManager().State

local hookRegistry = Modules.TrackedItemsStore()
local hookedFunctions = hookRegistry.List
local blooms = hookRegistry.Items.Bloom

local events = Modules.GameBridge().Events
local onBloomSpawnFn = getconnections(events.PoppablePlant_Spawn.OnClientEvent)[1].Function
local onBloomUpdateFn = getconnections(events.PoppablePlant_Update.OnClientEvent)[1].Function
local onBloomRemoveFn = getconnections(events.PoppablePlant_Remove.OnClientEvent)[1].Function

local origSpawnFn
local origUpdateFn
local origRemoveFn

local function handleBloomSpawn(bloomData, ...)
	local shouldTrack = state.blooms or state.quest_near_blooms

	if shouldTrack or state.face_blooms then
		blooms[bloomData.ID] = {
			Position = bloomData.Pos,
			Petals = bloomData.Petals,
		}

		if shouldTrack then
			tasks.EnabledTasks.blooms = true
			tasks.CancelTask2("blooms")
		end
	end

	if not state.hide_blooms then
		return origSpawnFn(bloomData, ...)
	end
end

local function handleBloomUpdate(...)
	if not state.hide_blooms then
		return origUpdateFn(...)
	end
end

local function handleBloomRemove(bloomId, ...)
	blooms[bloomId] = nil
	return origRemoveFn(bloomId, ...)
end

return function()
	if onBloomSpawnFn and onBloomUpdateFn and onBloomRemoveFn then
		local isHooked = isfunctionhooked(onBloomSpawnFn)

		if
			not state.blooms
			and not state.quest_near_blooms
			and not state.face_blooms
			and not state.hide_blooms
		then
			if isHooked then
				for _, fn in { onBloomSpawnFn, onBloomUpdateFn, onBloomRemoveFn } do
					restorefunction(fn)
					hookedFunctions[fn] = nil
				end
			end

			table.clear(blooms)
		elseif not isHooked then
			origSpawnFn = hookfunction(onBloomSpawnFn, newcclosure(handleBloomSpawn))
			hookedFunctions[onBloomSpawnFn] = true

			origUpdateFn = hookfunction(onBloomUpdateFn, newcclosure(handleBloomUpdate))
			hookedFunctions[onBloomUpdateFn] = true

			origRemoveFn = hookfunction(onBloomRemoveFn, newcclosure(handleBloomRemove))
			hookedFunctions[onBloomRemoveFn] = true
		end
	end
end
