-- @module LootHelper: Reusable field and origin-based loot token collector (supports None-field cave drops)
local sessionState = Modules.SessionState()
local context = sessionState.Context
local configState = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items
local preRender = Modules.Services().RunService.PreRender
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

local function hasLootInBucket(fieldBucket, origin, range, rootY, maxHeight, waitTreats)
	if not fieldBucket then
		return false
	end
	local buckets = if waitTreats
		then { fieldBucket.Sticker, fieldBucket.ItemToken, fieldBucket.TreatToken }
		else { fieldBucket.Sticker, fieldBucket.ItemToken }
	for _, bucket in buckets do
		for _, pos in bucket do
			if isWithinRange(pos, origin, range) and (not maxHeight or not rootY or math.abs(pos.Y - rootY) <= maxHeight) then
				return true
			end
		end
	end
	return false
end

local function hasNearbyLoot(origin, range, onlyNoneField, rootY, maxHeight, waitTreats)
	if onlyNoneField then
		return hasLootInBucket(items.Field.None, origin, range, rootY, maxHeight, waitTreats)
	end
	for _, fieldBucket in items.Field do
		if hasLootInBucket(fieldBucket, origin, range, rootY, maxHeight, waitTreats) then
			return true
		end
	end
	return false
end

return function(fieldName, waitTime, timeLimit, origins, extraOptions)
	local onlyNoneField = extraOptions and extraOptions.OnlyNoneField == true
	local isNone = onlyNoneField or fieldName == nil or fieldName == "None"
	local resolvedField = if isNone then "None" else fieldName

	if not isNone then
		fields.Set(fieldName)
	end

	local bucket = items.Field[resolvedField]
	if not bucket then
		return
	end

	if isNone and (not origins or #origins == 0) then
		return
	end

	local useRange = origins ~= nil
	local options = if useRange then table.clone(rangeOptions) else table.clone(baseOptions)
	local range = if extraOptions and extraOptions.Range then extraOptions.Range else LOOT_RANGE
	local waitTreats = extraOptions ~= nil and extraOptions.WaitTreats == true
	local maxHeight = if extraOptions then extraOptions.MaxHeight else nil

	if extraOptions and extraOptions.IgnoreTokenLink then
		options.IgnoreTokenLink = true
	end
	if extraOptions and extraOptions.LootTreats ~= nil then
		options.LootTreats = extraOptions.LootTreats
	end

	if useRange then
		options.Origin = origins[1]
		options.Range = range
		if onlyNoneField then
			options.OnlyNoneField = true
		end
		if extraOptions and extraOptions.IgnoreHeight ~= nil then
			options.IgnoreHeight = extraOptions.IgnoreHeight
		end
		if maxHeight then
			options.MaxHeight = maxHeight
		end
	end

	local start = os.clock()
	local maxTime = start + (timeLimit or math.huge)
	local endTime = start + waitTime

	while sessionState.Active and configState.autofarm and not context.Cancelled and os.clock() < maxTime do
		local hum = sessionState.Humanoid
		if hum and hum.Health <= 0 then
			break
		end

		local found = false
		local root = sessionState.Root
		local rootY = if root and not options.IgnoreHeight then root.Position.Y else nil

		if useRange then
			local checkHeight = if options.IgnoreHeight then nil else (maxHeight or 6)
			for _, origin in origins do
				if hasNearbyLoot(origin, range, onlyNoneField, rootY, checkHeight, waitTreats) then
					options.Origin = origin
					found = true
					break
				end
			end
		else
			found = next(bucket.Sticker) ~= nil or next(bucket.ItemToken) ~= nil
			if not found and waitTreats then
				found = next(bucket.TreatToken) ~= nil
			end
		end

		if found then
			endTime = os.clock() + 2
		elseif os.clock() >= endTime then
			break
		end

		local startFrame = sessionState.Frame
		farm(options)
		if sessionState.Frame == startFrame then
			preRender:Wait()
		end
	end
end
