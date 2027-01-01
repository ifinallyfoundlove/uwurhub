-- @module LobsTask: Catches enabled bee ability lobs in the current field using the particle chain planner
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local lobs = Modules.TrackedItemsStore().Items.Lob
local lobDefinitions = Modules.LobTokens()

local configValues = Modules.ConfigManager().Values
local collectParticleChain = Modules.ParticleChainPlanner()

local iconToLobKey = {}
for _, lobDef in lobDefinitions do
	iconToLobKey[lobDef.Icon] = lobDef.Name:gsub(" ", "_"):lower()
end

local function getTarget(id, data)
	local lobKey = if data.Icon then iconToLobKey[data.Icon] else nil
	if not lobKey or not configValues[`lobs_{lobKey}`] then
		lobs[id] = nil
		return nil, 0, 0
	end

	local prio = configValues[`lobs_{lobKey}_prio`]
	return data.Pos, data.End, if type(prio) == "number" then prio else 1
end

tasks.Add("lobs", function(task)
	if not next(lobs) then
		tasks.EnabledTasks.lobs = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	return collectParticleChain(task, lobs, fieldName, getTarget, 16, true)
end, { "NoFarm" })
return nil
