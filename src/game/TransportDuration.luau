-- @module TransportDuration: Calculates travel duration for portals, cannons, and field movement
local function calculateTravelDuration(transportType, distance, speedMultiplier)
	local baseDuration
	if transportType == "BluePortal" or transportType == "RedPortal" then
		baseDuration = 1.5
	elseif transportType == "BlueCannon" or transportType == "YellowCannon" or transportType == "Slingshot" then
		baseDuration = 2 + distance / 90
	else
		baseDuration = 0.6 + distance / 110
	end

	return baseDuration * speedMultiplier
end

return calculateTravelDuration
