-- @module TokenRegistry: Initializes per-field token category buckets and global token lookups

local function createFieldTokenBuckets()
	return {
		Token = {},
		TokenLink = {},
		PriorityToken = {},
		BuffToken = {},

		Sticker = {},
		TreatToken = {},
		ItemToken = {},

		Petal = {},
	}
end

return function(items)
	local fieldBuckets = { None = createFieldTokenBuckets() }
	for _, flowerZone in workspace.FlowerZones:GetChildren() do
		fieldBuckets[flowerZone.Name] = createFieldTokenBuckets()
	end

	items.Field = fieldBuckets
	items.TokensIdMap = {}
	items.Rare = {}
	items.TaskPrioTokens = {}
end
