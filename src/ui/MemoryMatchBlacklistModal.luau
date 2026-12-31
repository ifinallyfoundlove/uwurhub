-- @module MemoryMatchBlacklistModal: Renders and manages the Memory Match prize blacklist modal

local config = Modules.ConfigManager()
local eggTypesFolder = Modules.Services().ReplicatedStorage.EggTypes

local gameData = Modules.GameBridge()
local memoryMatchGameTypes = gameData.MemoryMatchGameTypes
local stickerTypes = gameData.StickerTypes

local uiVisibility = Modules.VisibilityController()
local uiTheme = Modules.UiTheme()
local createModal = Modules.SearchModal()
local createFolder = Modules.Folder()
local createSwitch = Modules.UiSwitch()

local GAME_DISPLAY_NAMES = {
	Basic = "Memory Match",
	BadgeGuild = "Mega Memory Match",
	Night = "Night Memory Match",
	["35Zone"] = "Extreme Memory Match",
	Winter = "Winter Memory Match",
}

local GAME_ORDER = {
	"Basic",
	"BadgeGuild",
	"Night",
	"35Zone",
	"Winter",
}

local activeModal

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local modal = createModal(uiContext.Screen, uiContext.Main, "Memory Match Items Blacklist")
	activeModal = modal.Instance

	local scrollBox = modal.Box
	local searchBox = scrollBox.TextBox

	local searchableItems = {}
	local unsubscribers = {}

	for gameKey, matchInfo in memoryMatchGameTypes do
		local displayName = GAME_DISPLAY_NAMES[gameKey]
		if not displayName then
			continue
		end

		local folder = createFolder(
			nil,
			displayName,
			scrollBox,
			nil,
			if gameKey == "Basic"
				then {
					Enabled = true,
				}
				else nil
		)

		local folderBox = folder.Box
		folder.Instance.BackgroundColor3 = uiTheme.ModalTabsBackColor
		folder.Instance.LayoutOrder = table.find(GAME_ORDER, gameKey) or 10

		local configKey = `memorymatch_bl_{gameKey}`
		local savedBlacklist = config.Values[configKey]
		local itemUpdaters = {}

		for _, poolEntry in matchInfo.Pool do
			local itemName = poolEntry.Name
			local switchId = `memorymatch_bl_{gameKey}_{itemName}`
			local isBlacklisted = type(savedBlacklist) == "table" and savedBlacklist[itemName] == true

			local switchControl = createSwitch(folderBox, itemName, switchId, isBlacklisted, function(_, enabled)
				local currentList = config.Values[configKey]
				local _ = type(currentList) == "table"

				local updatedList = table.clone(currentList)
				updatedList[itemName] = if enabled then true else nil
				config.Set(configKey, updatedList)
			end)

			local prizeCategory = poolEntry.Prize.Category
			local stickerInfo = if prizeCategory == "Sticker" then stickerTypes[poolEntry.Prize.Type] else nil
			local eggIcon = if prizeCategory == "Eggs" then eggTypesFolder:FindFirstChild(poolEntry.Prize.Type .. "Icon") else nil

			local iconAsset = if stickerInfo
				then stickerInfo.Image
				elseif eggIcon and eggIcon:IsA("Decal") then eggIcon.Texture
				else nil

			if iconAsset then
				local iconImage = Instance.new("ImageLabel")
				iconImage.BackgroundTransparency = 1
				iconImage.Image = iconAsset
				iconImage.Position = UDim2.fromOffset(25, 0)
				iconImage.Size = UDim2.fromOffset(20, 20)
				iconImage.Parent = switchControl

				local titleLabel = switchControl.TextButton.TextLabel
				titleLabel.Position = UDim2.fromOffset(50, 0)
			end

			searchableItems[switchControl] = string.lower(poolEntry.Prize.Type) .. string.lower(gameKey)
			itemUpdaters[itemName] = config.GetUpdateEvent(switchId)
		end

		local unsubscribe = config.Subscribe(configKey, function(newValue)
			if type(newValue) == "table" then
				for itemName, updateSwitch in itemUpdaters do
					updateSwitch(newValue[itemName] == true)
				end
			end
		end)

		table.insert(unsubscribers, unsubscribe)
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(searchBox.Text)

		for control, searchKey in searchableItems do
			uiVisibility.SetVisible(control, string.find(searchKey, query, 1, true) ~= nil, false)
		end
	end)

	modal.Instance.Destroying:Once(function()
		activeModal = nil
		for _, unsubscribe in unsubscribers do
			unsubscribe()
		end
	end)
end
