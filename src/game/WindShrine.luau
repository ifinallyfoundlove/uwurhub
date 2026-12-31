-- @module WindShrine: Handles Wind Shrine item lookup, cooldown checks, donations, and favor notifications
local state = Modules.ConfigManager().State

local runtime = Modules.SessionState()
local context = runtime.Context

local gameApi = Modules.GameBridge()
local waitWhile = Modules.Services().WaitWhile
local formatNum = Modules.FormatUtils().FormatNum

local function normalizeName(text)
	return (string.gsub(string.lower(text), "%s", ""))
end

local function findItem()
	local targetName = normalizeName(state.windshrine_item)

	for itemKey, eggData in gameApi.EggTypes do
		if
			eggData.DonatableToWindShrine
			and (
				normalizeName(itemKey) == targetName
				or normalizeName(eggData.DisplayName) == targetName
				or normalizeName(eggData.PluralDisplayName) == targetName
			)
		then
			return itemKey, eggData.DisplayName
		end
	end

	return nil, nil
end

local function getShrineCooldown(cache)
	local lastDonationTime = cache.SystemTimes.WindShrine
	return if lastDonationTime then math.max(3600 - (workspace:GetServerTimeNow() - lastDonationTime), 0) else 0
end

local function getCooldown(cache)
	local remaining = getShrineCooldown(cache)
	if remaining > 0 then
		return remaining
	end

	local itemKey = findItem()
	local amount = math.floor(state.windshrine_amount)

	local canDonate = itemKey and amount >= 1 and (cache.Eggs[itemKey] or 0) >= amount
	return if canDonate then 0 else 30
end

local function donate()
	local itemKey, displayName = findItem()
	local amount = math.floor(state.windshrine_amount)

	local console = runtime.Console
	console.Status(nil, `Donating {amount}x {displayName} to Wind Shrine`)

	gameApi.Event.WindShrineDonation(itemKey, amount)
	gameApi.Event.WindShrineTrigger()

	return waitWhile(function()
		return not context.Cancelled and getShrineCooldown(gameApi.Cache()) <= 0
	end, 4) and not context.Cancelled
end

local function checkFavour()
	local shrineData = gameApi.Cache().WindShrine
	local notify = runtime.Notify
	notify("Wind Shrine", `Favour: {formatNum(if shrineData then shrineData.WindyFavor or 0 else 0)}`)
end

return {
	FindItem = findItem,
	GetCooldown = getCooldown,
	Donate = donate,
	CheckFavour = checkFavour,
}
