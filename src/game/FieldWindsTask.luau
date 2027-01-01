-- @module FieldWindsTask: Selects and farms the highest-priority field with active field winds
local taskScheduler = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State
local env = Modules.SessionState()

local fieldManager = Modules.Fields()
local fieldNames = fieldManager.FieldNames

local isFieldAllowed = Modules.FieldSafetyCheck()
local getBuffTile = Modules.GameBridge().GetBuffTile

local MIN_WIND_DURATION = 60

taskScheduler.Add("field_winds", function(_taskCtx)
	local serverTime = workspace:GetServerTimeNow()
	local blacklist = configState.winds_fields_bl
	local configuredField = configState.field

	local bestCombo, bestRemaining = 0, 0
	local bestField

	for fieldName in fieldNames do
		if blacklist[fieldName] then
			continue
		end

		local windTile = getBuffTile(`{fieldName} Winds`)
		if not windTile then
			continue
		end

		local combo = windTile.Combo
		local remaining = windTile.TimerDur - (serverTime - windTile.TimerStart)

		if remaining <= 0 then
			continue
		end

		local rank = if fieldName == configuredField then math.huge else remaining

		if
			combo < bestCombo
			or combo == bestCombo and rank <= bestRemaining
			or remaining < MIN_WIND_DURATION and fieldName ~= env.FieldName
			or not isFieldAllowed(fieldName)
		then
			continue
		end

		bestField = fieldName
		bestCombo = combo
		bestRemaining = rank
	end

	if not bestField then
		return true
	end

	if bestField ~= env.FieldName then
		fieldManager.Set(bestField, true, true)
	end

	local console = env.Console
	console.Status(true, `Farming {bestField} (winds x{bestCombo})`)
	return "farm"
end)

local function refreshFieldWinds()
	taskScheduler.Cancel("field_winds", configState.winds_farm, env.Task1, "Cancelled", true)
end

refreshFieldWinds()
config.OnChange("winds_farm", refreshFieldWinds)

return nil
