-- @module GingerbreadChecker: Checks Gingerbread House status and notifies ready Gingerbread Bears
local runtime = Modules.SessionState()
local gameApi = Modules.GameBridge()
local formatTime = Modules.FormatUtils().FormatTime

local TOY_NAME = "Gingerbread House"

return function()
	local cache = gameApi.Cache()
	local totalPlaytime = gameApi.StatTools.GetTotalPlaytime(cache, true)
	local notify = runtime.Notify
	local toyModel = workspace.Toys:FindFirstChild(TOY_NAME)
	local playtimeCooldown = if toyModel then toyModel:FindFirstChild("PlaytimeCooldown") else nil
	local requirements = if toyModel then toyModel:FindFirstChild("Requirements") else nil

	if not playtimeCooldown or not playtimeCooldown:IsA("NumberValue") or not requirements or not totalPlaytime then
		notify(TOY_NAME, "Could not be checked", { Type = "error" })
		return
	end

	if not gameApi.StatTools.CheckReqs(cache, (require(requirements))) then
		notify(TOY_NAME, "It is not built yet")
		return
	end

	local elapsedSinceClaim = totalPlaytime - (if cache.ToyPlaytimes then cache.ToyPlaytimes[TOY_NAME] or 0 else 0)
	if elapsedSinceClaim < playtimeCooldown.Value then
		notify(TOY_NAME, `Ready in {formatTime(playtimeCooldown.Value - elapsedSinceClaim)}`)
		return
	end

	local lastBearPlaytime = cache.SystemTimes.GingerbreadPlaytime or totalPlaytime
	local bearProgress = (totalPlaytime - lastBearPlaytime + 10) / playtimeCooldown.Value + (cache.Totals.GBCRem or 0)

	local readyBears = math.max(bearProgress // 1, 1)
	local nextBearIn = formatTime((readyBears + 1 - bearProgress) * playtimeCooldown.Value)
	notify(TOY_NAME, `Gingerbread Bears ready: {readyBears}\nNext one in {nextBearIn}`)
end
