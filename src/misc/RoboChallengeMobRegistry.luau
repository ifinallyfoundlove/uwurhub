-- @module RoboChallengeMobRegistry: Initializes weak-value tracking tables for Robo Bear Challenge mobs

local function createWeakValueTable()
	return setmetatable({}, { __mode = "v" })
end

return function(items)
	items.RbcMobsIdToBucket = createWeakValueTable()
	items.GoldCog = createWeakValueTable()

	items.Cog = createWeakValueTable()
	items.CogTurret = createWeakValueTable()
	items.Mech = createWeakValueTable()
	items.MegaMech = createWeakValueTable()

	items.PartyCog = createWeakValueTable()
	items.PartyCogTurret = createWeakValueTable()
	items.PartyMech = createWeakValueTable()
	items.PartyMegaMech = createWeakValueTable()
end
