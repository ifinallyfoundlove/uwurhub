-- @module MarkTracker: Hooks StationEvent to track and optionally hide field marks and precise marks
local runtime = Modules.SessionState()
local state = Modules.ConfigManager().State
local localPlayer = Modules.Services().LocalPlayer

local hookRegistry = Modules.TrackedItemsStore()
local hookedFunctions = hookRegistry.List

local marks = hookRegistry.Items.Mark
local preciseMarks = hookRegistry.Items.PreciseMark

local PRECISE_MARK_TEXTURE = "http://www.roblox.com/asset/?id=8173559749"
local events = Modules.GameBridge().Events

local onStationEventFn = getconnections(events.StationEvent.OnClientEvent)[1].Function
local origStationEventFn

local function handleStationEvent(payload, eventType, ...)
	if eventType == "Spawn" then
		if not state.hide_marks then
			origStationEventFn(payload, eventType, ...)
		end

		local spawnData = payload
		local model = spawnData.Model
		local markId = spawnData.Id

		if spawnData.Targets then
			local isTargeted = false
			for _, targetPlayer in spawnData.Targets do
				if targetPlayer == localPlayer then
					isTargeted = true
					break
				end
			end

			if not isTargeted then
				if state.hide_marks then
					model:Destroy()
				end
				return
			end
		end

		local basePart = model:WaitForChild("Base", 1)
		if not basePart or not basePart:IsA("Part") or not runtime.Active then
			if state.hide_marks then
				model:Destroy()
			end
			return
		end

		marks[markId] = {
			Position = basePart.Position,
			Radius = spawnData.Radius,
			Model = if state.hide_marks then nil else model,
		}

		local sign = model:WaitForChild("Sign", 1)
		local frontDecal = if sign then sign:WaitForChild("FrontDecal", 1) else nil

		if frontDecal and frontDecal:IsA("Decal") and runtime.Active and frontDecal.Texture == PRECISE_MARK_TEXTURE then
			preciseMarks[markId] = true
		end

		if state.hide_marks then
			model:Destroy()
		end
	else
		if eventType == "AnimDestroy" then
			local destroyData = payload
			local markId = destroyData.Id

			marks[markId] = nil
			preciseMarks[markId] = nil
		end

		if eventType == "AnimDestroy" or not state.hide_marks then
			return origStationEventFn(payload, eventType, ...)
		end
	end
end

return function()
	if onStationEventFn then
		if state.hide_marks then
			for _, markEntry in marks do
				if markEntry then
					local model = markEntry.Model
					if model then
						model:Destroy()
						markEntry.Model = nil
					end
				end
			end
		end

		local isHooked = isfunctionhooked(onStationEventFn)

		if
			not state.marks
			and not state.hide_marks
			and not state.smiley_marks
			and not state.scorching
		then
			if isHooked then
				restorefunction(onStationEventFn)
				hookedFunctions[onStationEventFn] = nil
			end

			table.clear(marks)
			table.clear(preciseMarks)
		elseif not isHooked then
			origStationEventFn = hookfunction(onStationEventFn, newcclosure(handleStationEvent))
			hookedFunctions[onStationEventFn] = true
		end
	end
end
