-- @module PlanterManager: Manages planter state persistence, nectar queries, and optimal planter-field selection
local runtime = Modules.SessionState()
local nectarFields = Modules.NectarFields()

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local httpService = services.HttpService

local gameBridge = Modules.GameBridge()
local planterTypes = gameBridge.PlanterTypes

local fields = Modules.Fields()
local fieldNames = fields.FieldNames
local fieldColors = fields.FieldColors

local planterState = {
	LastFields = {},
	QuestFields = {},
}

local retryAt = {}
local savePath = `uwurhub/_planters_{localPlayer.UserId}.json`

if isfile(savePath) then
	local success, decoded = pcall(function()
		return httpService:JSONDecode(readfile(savePath))
	end)

	if success and type(decoded) == "table" then
		local cycle = decoded.Cycle
		local cycleStarted = decoded.CycleStarted
		local lastFields = decoded.LastFields

		if type(cycle) == "number" and type(cycleStarted) == "number" then
			planterState.Cycle = cycle
			planterState.CycleStarted = cycleStarted
		end

		if type(lastFields) == "table" then
			for key, value in lastFields do
				if type(key) == "string" and type(value) == "string" then
					planterState.LastFields[key] = value
				end
			end
		end

		if type(decoded.QuestFields) == "table" then
			for key, value in decoded.QuestFields do
				if type(key) == "string" and type(value) == "string" then
					planterState.QuestFields[key] = value
				end
			end
		end
	end
end

local function saveState()
	local success, err = pcall(function()
		writefile(savePath, httpService:JSONEncode(planterState))
	end)

	if not success then
		local notify = runtime.Notify
		notify("Failed to save planters", tostring(err), { Type = "error" })
	end
end

local function getNectar(fieldName)
	for nectarName, fieldList in nectarFields do
		if table.find(fieldList, fieldName) then
			return nectarName
		end
	end

	return nil
end

local function getNectarHours(nectarName)
	local buffTile = gameBridge.GetBuffTile(`{nectarName} Nectar`)
	if not buffTile then
		return 0
	end

	local remainingSeconds = buffTile.TimerDur - (workspace:GetServerTimeNow() - buffTile.TimerStart)
	return math.max(remainingSeconds, 0) / 3600
end

local function getGrowthMultiplier(planterInfo, fieldName)
	local growthMultipliers = planterInfo.GrowthMultipliers
	local zoneMultiplier = growthMultipliers.Zones[fieldName]

	if zoneMultiplier then
		return zoneMultiplier
	end

	local fieldColor = fieldColors[fieldName]
	local colorMultiplier = if fieldColor then growthMultipliers.Colors[fieldColor] else nil

	return colorMultiplier or 1
end

local function getAvailable(allowedDisplayNames)
	local eggs = gameBridge.Cache().Eggs
	local available = {}

	for planterId, planterInfo in planterTypes do
		if allowedDisplayNames[planterInfo.DisplayName] and (eggs[`{planterId}Planter`] or 0) > 0 then
			available[planterId] = planterInfo
		end
	end

	for _, activePlanter in gameBridge.GetPlanters() do
		available[activePlanter.Type] = nil
	end

	return available
end

local function isFieldReady(fieldName)
	if os.clock() < (retryAt[fieldName] or 0) then
		return false
	end

	for _, activePlanter in gameBridge.GetPlanters() do
		if fields.Find(activePlanter.Pos) == fieldName then
			return false
		end
	end

	return true
end

local function findBest(
	planterPool,
	candidateFields,
	targetNectar
)
	local bestPlanterId, bestFieldName
	local bestScore, bestIsReusable = 0, false

	for _, fieldName in candidateFields do
		if not fieldNames[fieldName] or not isFieldReady(fieldName) then
			continue
		end

		for planterId, planterInfo in planterPool do
			local score = getGrowthMultiplier(planterInfo, fieldName)
			if targetNectar then
				score *= planterInfo.NectarMultipliers[targetNectar] or 1
			end

			if score > bestScore or score == bestScore and planterInfo.Reusable and not bestIsReusable then
				bestPlanterId = planterId
				bestFieldName = fieldName
				bestScore = score
				bestIsReusable = planterInfo.Reusable
			end
		end
	end

	return bestPlanterId, bestFieldName
end

local function findSpecific(planterDisplayName, fieldName)
	return findBest(getAvailable({ [planterDisplayName] = true }), { fieldName })
end

return {
	State = planterState,
	SaveState = saveState,

	GetNectar = getNectar,
	GetNectarHours = getNectarHours,

	RetryAt = retryAt,
	GetAvailable = getAvailable,

	FindBest = findBest,
	FindSpecific = findSpecific,
}
