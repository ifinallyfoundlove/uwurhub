-- @module SessionStatsTracker: Tracks session uptime and honey rates and updates home UI labels
local localPlayer = Modules.Services().LocalPlayer
local threadManager = Modules.ThreadManager()

local config = Modules.ConfigManager()
local getUpdateEvent = config.GetUpdateEvent
local onChange = config.OnChange

local formatUtils = Modules.FormatUtils()
local formatNum = formatUtils.FormatNum
local formatTime = formatUtils.FormatTime

local updateUptime = getUpdateEvent("uptime")
local updateServerUptime = getUpdateEvent("server_uptime")
local updateTotalHoney = getUpdateEvent("total_honey")
local updateSessionHoney = getUpdateEvent("session_honey")
local updateHoneyPerHour = getUpdateEvent("honey_per_hour")
local updateHoneyLastHour = getUpdateEvent("honey_last_hour")

if
	not updateUptime
	or not updateServerUptime
	or not updateTotalHoney
	or not updateSessionHoney
	or not updateHoneyPerHour
	or not updateHoneyLastHour
then
	return nil
end

local honeyStat = localPlayer.CoreStats.Honey
local serverTimeValue = workspace.ServerTime

local windowSeconds = 3600
local deltaTimestamps = {}
local deltaValues = {}

local queueHead = 1
local queueTail = 0

local honeyLastHour = 0
local lastHoneyValue = honeyStat.Value

local sessionHoney = 0
local sessionStart = os.clock()

threadManager.Add("home", function()
	while true do
		local now = os.clock()
		local elapsed = now - sessionStart

		local currentHoney = honeyStat.Value
		local honeyDelta = currentHoney - lastHoneyValue
		lastHoneyValue = currentHoney

		if honeyDelta > 0 then
			queueTail += 1
			deltaTimestamps[queueTail] = now
			deltaValues[queueTail] = honeyDelta
			honeyLastHour += honeyDelta
			sessionHoney += honeyDelta
		end

		local cutoffTime = now - windowSeconds
		while queueHead <= queueTail and deltaTimestamps[queueHead] <= cutoffTime do
			honeyLastHour -= deltaValues[queueHead]
			deltaTimestamps[queueHead] = nil
			deltaValues[queueHead] = nil
			queueHead += 1
		end

		if queueHead > queueTail then
			queueHead = 1
			queueTail = 0
			honeyLastHour = 0
		end

		updateUptime(`Uptime: {formatTime(elapsed)}`)
		updateServerUptime(`Server Uptime: {formatTime(serverTimeValue.Value)}`)
		updateTotalHoney(`Total Honey: {formatNum(currentHoney)}`)
		updateSessionHoney(`Session Honey: {formatNum(sessionHoney)}`)
		updateHoneyPerHour(`Honey Per Hour: {formatNum(sessionHoney / math.max(elapsed, 1) * 3600)}`)
		updateHoneyLastHour(`Honey Last Hour: {formatNum(math.max(0, honeyLastHour))}`)
		task.wait(1)
	end
end)

onChange("reset_stats", function()
	honeyLastHour = 0
	sessionHoney = 0

	sessionStart = os.clock()
	lastHoneyValue = honeyStat.Value

	table.clear(deltaTimestamps)
	table.clear(deltaValues)

	queueHead = 1
	queueTail = 0
end)
return nil
