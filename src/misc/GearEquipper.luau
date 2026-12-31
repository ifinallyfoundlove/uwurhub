-- @module GearEquipper: Travels to gear shops and equips owned masks or collectors
local _state = Modules.ConfigManager().State

local botState = Modules.SessionState()
local context = botState.Context

local gameData = Modules.GameBridge()
local locations = Modules.ShopLocations()
local moveTo = Modules.MovementController().Move

local itemShopLocations = {
	["Gummy Mask"] = locations.GummyBearShop,
	Gummyballer = locations.GummyBearShop,
	["Bubble Mask"] = locations.BlueHQ,
	["Tide Popper"] = locations.BlueHQ,
	["Fire Mask"] = locations.RedHQ,
	["Dark Scythe"] = locations.RedHQ,
	["Diamond Mask"] = locations.DiamondMaskShop,
	["Demon Mask"] = locations.LavaShop,
	["Honey Mask"] = locations.MasterRoomShop,
	["Petal Wand"] = locations["Petal Shop"],
}

local equipCooldowns = {}

local function equipItem(itemName, silent)
	local cooldownUntil = equipCooldowns[itemName]
	if cooldownUntil then
		if os.clock() < cooldownUntil then
			return true
		end

		equipCooldowns[itemName] = nil
	end

	local shopPosition = itemShopLocations[itemName]
	local isOwned

	if not shopPosition then
		return true
	end

	local cache = gameData.Cache()
	local isMask = string.find(itemName, "Mask") ~= nil
	local ownedList = if isMask then cache.Accessories else cache.Collectors

	for _, ownedName in ownedList do
		if ownedName == itemName then
			isOwned = true
			break
		end
	end

	if not isOwned then
		return true
	end

	if not silent then
		local console = botState.Console
		console.Status(nil, "Equiping", itemName)
	end

	for attempt = 1, 4 do
		if moveTo(itemShopLocations[itemName], itemName) then
			task.wait(0.25)
			break
		end

		if context.Cancelled or context.Cancelled2 then
			return false
		end

		if attempt == 4 then
			equipCooldowns[itemName] = os.clock() + 60
			return true
		end
	end

	local payload = {
		Type = itemName,
		Category = if isMask then "Accessory" else "Collector",
	}

	if gameData.Event.ItemPackageEvent("Equip", payload) then
		task.wait(0.25)
		return true
	else
		local console = botState.Console
		console.Error("Failed to equip", itemName)

		equipCooldowns[itemName] = os.clock() + 60
		return true
	end
end

return {
	Equip = equipItem,
}
