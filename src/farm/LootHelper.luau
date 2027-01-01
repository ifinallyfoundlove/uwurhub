-- @module LootHelper: Reusable field and origin-based loot token collector
local context = Modules.SessionState().Context
local items = Modules.TrackedItemsStore().Items
local heartbeat = Modules.Services().RunService.Heartbeat
local fields = Modules.Fields()
local isWithinRange = Modules.WithinRangeXZ()
local farm = Modules.FarmRunner().Farm

local baseOptions = {
	NoFarm = true,
	LootOnly = true,
	LootTreats = true,
	IgnorePrioBuff = true,

	SkipFlower = true,
	SkipMask = true,
	SkipMats = true,
	SkipConvert = true,
	SkipStatus = true,
	SkipAvoidMobs = true,
}

local rangeOptions = table.clone(baseOptions)
rangeOptions.NoField = true
rangeOptions.IgnorePrio = true
rangeOptions.IgnoreTokenLink = true
rangeOptions.IgnoreHeight = true

local LOOT_RANGE = 60
rangeOptions.Range = LOOT_RANGE

local function hasNearbyLoot(origin)
	for _, fieldBucket in items.Field do
		for _, bucket in { fieldBucket.Sticker, fieldBucket.ItemToken } do
			for _, pos in bucket do
				if isWithinRange(pos, origin, LOOT_RANGE) then
					return true
				end
			end
		end
	end
	return false
end

return function(fieldName, waitTime, timeLimit, origins)
	fields.Set(fieldName)
	local bucket = items.Field[fieldName]
	if not bucket then
		return
	end

	local options = if origins then rangeOptions else baseOptions
	rangeOptions.Origin = if origins then origins[1] else nil

	local start = os.clock()
	local maxTime = start + (timeLimit or math.huge)
	local endTime = start + waitTime

	while not context.Cancelled and os.clock() < maxTime do
		local found = false

		if origins then
			for _, origin in origins do
				if hasNearbyLoot(origin) then
					rangeOptions.Origin = origin
					found = true
					break
				end
			end
		else
			found = next(bucket.Sticker) ~= nil or next(bucket.ItemToken) ~= nil
		end

		if found then
			endTime = os.clock() + 2
		elseif os.clock() >= endTime then
			break
		end

		farm(options)
		heartbeat:Wait()
	end
end
