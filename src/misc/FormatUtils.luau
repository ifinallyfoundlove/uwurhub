-- @module FormatUtils: Formats large numbers with suffixes and durations as HH:MM:SS
local numberSuffixes = { "k", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "O", "N" }

local function formatNum(value)
	value = math.round(value)

	if value == 0 then
		return "0"
	end

	local absValue = math.abs(value)
	if absValue < 1000 then
		return tostring(value)
	end

	local suffixIndex = 1
	local divisor = 1000

	while absValue >= divisor * 1000 do
		suffixIndex += 1
		divisor *= 1000
	end

	local signPrefix = if value < 0 then "-" else ""
	local scaledValue = math.floor(absValue / (divisor / 100)) / 100
	return `{signPrefix}{scaledValue}{numberSuffixes[suffixIndex] or "?"}`
end

local function formatTime(seconds)
	return string.format("%02i:%02i:%02i", seconds // 3600, (seconds // 60) % 60, math.floor(seconds) % 60)
end

return {
	FormatNum = formatNum,
	FormatTime = formatTime,
}
