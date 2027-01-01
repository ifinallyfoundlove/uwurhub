-- @module PriorityTokensModal: Modal UI for selecting and searching priority collection tokens
local config = Modules.ConfigManager()

local uiVisibility = Modules.VisibilityController()
local theme = Modules.UiTheme()

local createButton = Modules.Button()
local createModal = Modules.SearchModal()
local createFolder = Modules.Folder()
local createToggle = Modules.UiSwitch()

local abilityTokens = Modules.TokenCatalog()
local priorityTokenLists = Modules.PriorityTokenLists()

local tokenSections = {
	{ Title = "Ability Tokens", Lists = { abilityTokens, priorityTokenLists.Ability } },
	{ Title = "Loot", Lists = { priorityTokenLists.Loot } },
	{ Title = "Treats", Lists = { priorityTokenLists.Treats } },
}

local activeModal

local function addBulkButtons(parent, tokenLists)
	local buttonRow = Instance.new("Frame")
	buttonRow.BackgroundTransparency = 1
	buttonRow.Size = UDim2.new(1, 0, 0, 20)
	theme.AddListLayout(buttonRow, 4).FillDirection = Enum.FillDirection.Horizontal
	buttonRow.Parent = parent

	local function addBulkButton(label, getValue)
		createButton(buttonRow, label).Activated:Connect(function()
			local updatedTokens = table.clone(config.State.priority_tokens)

			for _, tokenList in tokenLists do
				for _, tokenInfo in tokenList do
					updatedTokens[tokenInfo.Name] = getValue(tokenInfo.Default)
				end
			end

			config.Set("priority_tokens", updatedTokens)
		end)
	end

	addBulkButton("Enable All", function()
		return true
	end)
	addBulkButton("Disable All", function()
		return nil
	end)
	addBulkButton("Reset", function(defaultValue)
		return defaultValue
	end)
end

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local priorityTokens = config.State.priority_tokens
	local modal = createModal(uiContext.Screen, uiContext.Main, "Priority Tokens", Vector2.new(270, 200))
	activeModal = modal.Instance

	local box = modal.Box
	local searchBox = box.TextBox

	local toggleSearchMap = {}
	local updateCallbacks = {}

	for sectionIndex, section in tokenSections do
		local folder = createFolder(nil, section.Title, box, nil, { Enabled = true })
		folder.Instance.BackgroundColor3 = theme.ModalTabsBackColor
		addBulkButtons(folder.Box, section.Lists)

		for _, tokenList in section.Lists do
			for _, tokenInfo in tokenList do
				local tokenName = tokenInfo.Name
				local settingKey = `priority_tokens_{tokenName}`
				local isEnabled = type(priorityTokens) == "table" and priorityTokens[tokenName] == true

				local toggle = createToggle(folder.Box, tokenName, settingKey, isEnabled, function(_, enabled)
					local updatedTokens = table.clone(config.State.priority_tokens)
					updatedTokens[tokenName] = if enabled then true else nil
					config.Set("priority_tokens", updatedTokens)
				end)

				local iconLabel = Instance.new("ImageLabel")
				iconLabel.BackgroundTransparency = 1
				iconLabel.Image = `rbxassetid://{tokenInfo.DisplayIcon or tokenInfo.Icon}`
				iconLabel.Position = UDim2.fromOffset(25, 0)
				iconLabel.Size = UDim2.fromOffset(20, 20)
				iconLabel.Parent = toggle

				if sectionIndex == 1 then
					if tokenInfo.Color then
						iconLabel.BackgroundTransparency = 0
						iconLabel.BackgroundColor3 = tokenInfo.Color
					end

					if tokenInfo.IconColor then
						iconLabel.ImageColor3 = tokenInfo.IconColor
					end

					local corner = Instance.new("UICorner")
					corner.CornerRadius = UDim.new(0.5, 0)
					corner.Parent = iconLabel
				end

				local textLabel = toggle.TextButton.TextLabel
				textLabel.Position = UDim2.fromOffset(50, 0)

				updateCallbacks[tokenName] = config.GetUpdateEvent(settingKey)
				toggleSearchMap[toggle] = string.lower(tokenName)
			end
		end
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(searchBox.Text)

		for toggleGui, lowerName in toggleSearchMap do
			uiVisibility.SetVisible(toggleGui, string.find(lowerName, query, 1, true) ~= nil, false)
		end
	end)

	local unsubscribe = config.Subscribe("priority_tokens", function(newTokens)
		if type(newTokens) == "table" then
			for tokenName, updateFn in updateCallbacks do
				updateFn(newTokens[tokenName] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		activeModal = nil
		unsubscribe()
	end)
end
