-- @module InstantConverter: Handles instant pollen conversion via converters and Honey Wreath
local state = Modules.ConfigManager().State

local botState = Modules.SessionState()
local context = botState.Context

local gameData = Modules.GameBridge()
local toyManager = Modules.ToyRunner()
local equipItem = Modules.GearEquipper().Equip

local findField = Modules.Fields().Find
local gummyLeave = Modules.MovementController().GummyLeave

local utils = Modules.Services()
local localPlayer = utils.LocalPlayer
local waitWhile = utils.WaitWhile

local CONVERTER_COOLDOWN = 60
local converterCooldowns = {}

local function getBagPercentage()
	local coreStats = localPlayer.CoreStats
	return coreStats.Pollen.Value / coreStats.Capacity.Value * 100
end

local function isInTargetField()
	local fieldName = botState.FieldName
	return fieldName ~= nil and findField(botState.Root.Position) == fieldName
end

local function getToyPlatform(toyName)
	local toy = workspace.Toys:FindFirstChild(toyName)
	local platform = if toy then toy:FindFirstChild("Platform") else nil

	if toy and platform and platform:IsA("BasePart") then
		return {
			Instance = toy,
			Position = platform.Position,
		}
	end

	return nil
end

local function canUseToyConverter(toyName, toyData, cache)
	if os.clock() < (converterCooldowns[toyName] or 0) then
		return false
	end

	if state.convert_field and not isInTargetField() and (botState.Root.Position - toyData.Position).Magnitude >= 20 then
		return false
	end

	return toyManager.GetCooldown(toyName, toyData.Instance, cache) <= 0
end

local function activateToyConverter(toyName, toyData)
	if
		toyName == "Honey Wreath"
		and state.convert_honey_mask_wreath
		and not botState.Character:FindFirstChild("Honey Mask")
		and not equipItem("Honey Mask")
	then
		return
	end

	local previousTask2 = botState.Task2
	local didActivate = gummyLeave() and toyManager.DoToy(toyName, toyData)
	botState.Task2 = previousTask2

	local finished = didActivate
		and waitWhile(function()
			return not context.Cancelled and getBagPercentage() >= state.convert_honey_at
		end, 2)

	if not finished and not context.Cancelled then
		converterCooldowns[toyName] = os.clock() + CONVERTER_COOLDOWN
	end
end

local function runInstantConverters(cache, serverTime)
	local allowedInstants = state.convert_allowed_instants
	local isActiveMode = not context.Passive
	local inventory = cache.Eggs

	local honeyWreath = getToyPlatform("Honey Wreath")
	if allowedInstants["Honey Wreath"] and isActiveMode and honeyWreath and canUseToyConverter("Honey Wreath", honeyWreath, cache) then
		activateToyConverter("Honey Wreath", honeyWreath)
		return "restart"
	end

	if allowedInstants["Micro Converter"] and (inventory["Micro-Converter"] or 0) > 0 and isInTargetField() then
		gameData.Event.PlayerActivesCommand({ Name = "Micro-Converter" })
		cache.PlayerActiveTimes["Micro-Converter"] = serverTime
		return "used"
	end

	if allowedInstants["Ticket Converters"] and isActiveMode and (inventory.Ticket or 0) > 0 then
		local nearestName, nearestData
		local nearestDistance = math.huge

		for _, converterName in { "Instant Converter", "Instant Converter B", "Instant Converter C" } do
			local toyData = getToyPlatform(converterName)
			local distance = if toyData then (botState.Root.Position - toyData.Position).Magnitude else math.huge

			if toyData and distance < nearestDistance and canUseToyConverter(converterName, toyData, cache) then
				nearestName, nearestData, nearestDistance = converterName, toyData, distance
			end
		end

		if nearestName and nearestData then
			activateToyConverter(nearestName, nearestData)
			return "restart"
		end
	end

	return nil
end

return {
	Run = runInstantConverters,
	GetBagPercentage = getBagPercentage,
}
