-- @module TrackedItemsStore: Aggregates all world item registries and holds a weak-key instance list

local trackedList = setmetatable({}, { __mode = "k" })

local items = {}

local initializers = {
	Modules.EmptyStub(),
	Modules.ResetBalloon(),
	Modules.ResetBloom(),
	Modules.ResetCloud(),
	Modules.DupedRegistry(),
	Modules.FieldEffectsRegistry(),
	Modules.MarkRegistry(),
	Modules.MobRegistry(),
	Modules.AbilityObjectRegistry(),
	Modules.PuffshroomRegistry(),
	Modules.RoboChallengeMobRegistry(),
	Modules.SproutRegistry(),
	Modules.TokenRegistry(),
}

for _, initRegistry in initializers do
	initRegistry(items)
end

return {
	Items = items,
	List = trackedList,
}
