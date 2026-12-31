-- @module Fields: Field zone lookup, color classification, and active field tracking
local State = Modules.SessionState()
local GameBridge = Modules.GameBridge()

local flowerZones = workspace.FlowerZones
local fieldNames = {}
local fieldColors = {}

local SharedState = Modules.SharedState()
local onFollowCallback

local fieldSearch = {}

local allFields = {}
local blueFields = {}
local redFields = {}
local whiteFields = {}

local DEFAULT_FIELD_PADDING = Vector3.new(-4, 0, -4)
local FIELD_SIZE_OFFSETS = {
	["Ant Field"] = Vector3.new(1, 0, 9),
	["Bamboo Field"] = Vector3.new(-11, 0, -4),
	["Blue Flower Field"] = Vector3.new(-4, 0, -5),
	["Coconut Field"] = Vector3.new(-10, 0, -6),
	["Rose Field"] = Vector3.new(-10, 0, -6),
	["Spider Field"] = Vector3.new(-4, 0, -10),
	["Strawberry Field"] = Vector3.new(-10, 0, -4),
	["Stump Field"] = Vector3.new(-25, 0, -25),
}

local FIELD_MIN_Y_OFFSET = 10
local DEFAULT_BOUNDS_PADDING = Vector3.new(5, 100, 5)

local FIELD_BOUNDS_PADDING = {
	["Clover Field"] = Vector3.new(2, 100, 5),
	["Blue Flower Field"] = Vector3.new(5, 100, 2),
	["Stump Field"] = Vector3.new(2, 100, 2),
	["Pepper Patch"] = Vector3.new(5, 100, 15),
}

local EXCLUDED_COLOR_FIELDS = {
	["Clover Field"] = true,
	["Cactus Field"] = true,
	["Mountain Top Field"] = true,
}

local BEE_GATE_FIELDS = {
	{ req = 0, fields = { "Blue Flower Field", "Clover Field", "Dandelion Field", "Sunflower Field", "Mushroom Field" } },
	{ req = 5, fields = { "Bamboo Field", "Spider Field", "Strawberry Field" } },
	{ req = 10, fields = { "Pineapple Patch", "Stump Field" } },
	{ req = 15, fields = { "Pine Tree Forest", "Rose Field", "Cactus Field", "Pumpkin Patch" } },
	{ req = 25, fields = { "Mountain Top Field" } },
	{ req = 35, fields = { "Coconut Field", "Pepper Patch" } },
}

local function setField(fieldName, isFarming, notifyFollow)
	local sizeOffset = FIELD_SIZE_OFFSETS[fieldName] or DEFAULT_FIELD_PADDING
	local zone = flowerZones[fieldName]
	local zoneSize = zone.Size

	State.Field = zone
	State.FieldPosition = zone.Position
	State.FieldName = fieldName
	State.FieldSize = Vector3.new(zoneSize.X + sizeOffset.X, 0, zoneSize.Z + sizeOffset.Z)

	if isFarming then
		State.FarmingField = zone
		State.FarmingFieldName = fieldName
	end

	if notifyFollow and onFollowCallback and SharedState.Followed then
		onFollowCallback(fieldName)
	end
end

local function findField(position)
	local px, py, pz = position.X, position.Y, position.Z
	local bestField
	local bestHeightDiff = math.huge

	for _, entry in fieldSearch do
		local minBound, maxBound = entry.min, entry.max
		if px >= minBound.X and px <= maxBound.X and py >= minBound.Y and py <= maxBound.Y and pz >= minBound.Z and pz <= maxBound.Z then
			local heightDiff = math.abs(py - entry.height)
			if heightDiff < bestHeightDiff then
				bestField, bestHeightDiff = entry.name, heightDiff
			end
		end
	end

	return bestField
end

local function loadFields()
	table.clear(fieldSearch)
	table.clear(allFields)

	table.clear(blueFields)
	table.clear(redFields)
	table.clear(whiteFields)

	local beeCount = GameBridge.StatTools.CountBees() or 0
	State.Bees = beeCount

	for _, gate in BEE_GATE_FIELDS do
		table.move(gate.fields, 1, #gate.fields, #allFields + 1, allFields)
		local requiredBees = gate.req

		if beeCount < requiredBees then
			break
		end

		for _, fieldName in gate.fields do
			fieldNames[fieldName] = true

			if not EXCLUDED_COLOR_FIELDS[fieldName] then
				local colorGroup = flowerZones[fieldName]:FindFirstChild("ColorGroup")
				local color = if colorGroup then colorGroup.Value else "White"
				fieldColors[fieldName] = color

				if color == "Blue" then
					table.insert(blueFields, fieldName)
				elseif color == "Red" then
					table.insert(redFields, fieldName)
				else
					table.insert(whiteFields, fieldName)
				end
			end
		end
	end

	for fieldName in fieldNames do
		local zone = flowerZones[fieldName]
		local halfExtents = zone.Size * 0.5 + (FIELD_BOUNDS_PADDING[fieldName] or DEFAULT_BOUNDS_PADDING)
		local center = zone.Position

		table.insert(fieldSearch, {
			name = fieldName,
			height = center.Y,
			min = Vector3.new(center.X - halfExtents.X, center.Y - FIELD_MIN_Y_OFFSET, center.Z - halfExtents.Z),
			max = center + halfExtents,
		})
	end
end

return {
	FieldSearch = fieldSearch,
	FieldNames = fieldNames,
	FieldColors = fieldColors,
	AllFields = allFields,

	Set = setField,
	Find = findField,
	Load = loadFields,

	List = function() return fieldNames end,
	ListBlue = function() return blueFields end,
	ListRed = function() return redFields end,
	ListWhite = function() return whiteFields end,
	OnFollow = function(callback) onFollowCallback = callback end,
}
