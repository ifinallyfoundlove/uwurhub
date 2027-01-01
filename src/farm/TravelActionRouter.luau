-- @module TravelActionRouter: Dispatches named path actions to glider, drop, jump, cannon, or portal handlers.

local timedLaunch = Modules.RedCannonTravel()
local activateTransport = Modules.ToyActivator()

local actionHandlers = {
	KingBeetle = Modules.BlueFlowerJump(),
	Glide = Modules.GliderNavigation().Glide,
}

local handlerModules = {
	Modules.DiamondGliderRoutes(),
	Modules.DropActions(),
	Modules.JumpActions(),
}

for _, moduleTable in handlerModules do
	for actionName, handler in moduleTable do
		actionHandlers[actionName] = handler
	end
end

local TRANSPORT_NAMES = {
	BluePortal = "Blue Portal",
	RedPortal = "Red Portal",
	BlueCannon = "Blue Cannon",
	YellowCannon = "Yellow Cannon",
	Slingshot = "Slingshot",
}

local CANNON_ROUTES = {
	["20BeeGate"] = { Delay = 0.6, Duration = 5 },
	["Badge Guild"] = { Delay = 0.95, Duration = 4.7 },
	["Bamboo Field"] = { Delay = 1.25, Duration = 2 },
	["Blue Flower Field"] = { Delay = 0.7, Duration = 3.3 },
	["Blue HQ"] = { Delay = 0.4, Duration = 4.4 },
	["Brown Bear"] = { Delay = 1.4, Duration = 6 },
	["Cactus Field"] = { Delay = 0.95, Duration = 2.7 },
	["Clover Field"] = { Delay = 0.5, Duration = 4 },
	["Honey Bee"] = { Delay = 1.15, Duration = 6 },
	["Mountain Top Field"] = { Delay = 2.25, Duration = 0 },
	["Mythic Meteor Shower"] = { Delay = 0.95, Duration = 6 },
	["Pine Tree Forest"] = { Delay = 0.925, Duration = 5 },
	["Pineapple Patch"] = { Delay = 1.85, Duration = 3 },
	["Polar Bear"] = { Delay = 1.35, Duration = 4.0 },
	["Pumpkin Patch"] = { Delay = 0.95, Duration = 3.5 },
	["Rose Field"] = { Delay = 0.55, Duration = 3 },
	["Spider Field"] = { Delay = 0.9, Duration = 0.3 },
	["Star Hall"] = { Delay = 0.75, Duration = 4.15 },
	["Strawberry Field"] = { Delay = 0.7, Duration = 1.8 },
	["Stump Field"] = { Delay = 1.85, Duration = 5.4 },
	["Treat Dispenser"] = { Delay = 1.6, Duration = 2.3 },
}

return function(actionName, targetPos)
	local handler = actionHandlers[actionName]
	if handler then
		return handler(targetPos)
	end

	local cannonConfig = CANNON_ROUTES[actionName]
	if cannonConfig then
		return timedLaunch(targetPos, cannonConfig.Delay, cannonConfig.Duration)
	end

	local transportName = TRANSPORT_NAMES[actionName]
	if transportName then
		return activateTransport(transportName)
	end

	return nil
end
