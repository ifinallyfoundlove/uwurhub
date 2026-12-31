-- @module Dropdown: Searchable single- and multi-select dropdown UI component with optional item icons
local Config = Modules.ConfigManager()

local Services = Modules.Services()
local TweenService = Services.TweenService

local VisibilityBinder = Modules.VisibilityController()
local Theme = Modules.UiTheme()
local addCorner = Theme.AddCorner
local addPadding = Theme.AddPadding
local addListLayout = Theme.AddListLayout

local dropdownTemplate
local optionTemplate

local CHECKMARK_PREFIX = `  {utf8.char(10003)}  `

local FIELD_ICONS = {
	["Dandelion Field"] = "rbxassetid://2908769047",
	["Sunflower Field"] = "rbxassetid://2908769405",
	["Mushroom Field"] = "rbxassetid://2908769124",
	["Clover Field"] = "rbxassetid://2908768973",
	["Blue Flower Field"] = "rbxassetid://2908768899",
	["Bamboo Field"] = "rbxassetid://2908768829",
	["Spider Field"] = "rbxassetid://2908769301",
	["Strawberry Field"] = "rbxassetid://2908769330",
	["Pineapple Patch"] = "rbxassetid://2908769153",
	["Stump Field"] = "rbxassetid://2908769372",
	["Cactus Field"] = "rbxassetid://2908768937",
	["Pumpkin Patch"] = "rbxassetid://2908769220",
	["Pine Tree Forest"] = "rbxassetid://2908769190",
	["Rose Field"] = "rbxassetid://2908818982",
	["Mountain Top Field"] = "rbxassetid://2908769086",
	["Coconut Field"] = "rbxassetid://2908769010",
	["Pepper Patch"] = "http://www.roblox.com/asset/?id=3835712489",
	None = "rbxassetid://10747384394",
}

local PLANTER_ICONS = {
	["Paper Planter"] = "rbxassetid://8310368347",
	["Ticket Planter"] = "rbxassetid://8346910600",
	["Sticker Planter"] = "rbxassetid://15742519363",
	["Festive Planter"] = "rbxassetid://8310370747",
	["Plastic Planter"] = "rbxassetid://8284642158",
	["Candy Planter"] = "rbxassetid://8284643507",
	["Red Clay Planter"] = "rbxassetid://8284644329",
	["Blue Clay Planter"] = "rbxassetid://8284645953",
	["Tacky Planter"] = "rbxassetid://8284648621",
	["Pesticide Planter"] = "rbxassetid://8284650236",
	["Petal Planter"] = "rbxassetid://8284657454",
	["Heat-Treated Planter"] = "rbxassetid://8284652694",
	["Hydroponic Planter"] = "rbxassetid://8284655951",
	["The Planter Of Plenty"] = "rbxassetid://8310373847",
	None = "rbxassetid://10747384394",
}

local DRIVE_ICONS = {
	Blue = "rbxassetid://11782096305",
	Red = "rbxassetid://11782094454",
	White = "rbxassetid://11782092199",
	Glitched = "rbxassetid://11782097887",
}

local function cloneDropdownFrame()
	if not dropdownTemplate then
		local rootFrame = Instance.new("Frame")
		dropdownTemplate = rootFrame

		rootFrame.BackgroundTransparency = 1
		rootFrame.ClipsDescendants = false
		rootFrame.Size = UDim2.fromOffset(200, 20)

		local headerButton = Instance.new("TextButton")
		headerButton.AutoButtonColor = false
		headerButton.BackgroundColor3 = Theme.ObjectColor
		headerButton.BorderSizePixel = 0
		headerButton.Font = Enum.Font.GothamBold
		headerButton.TextColor3 = Color3.fromRGB(200, 200, 200)
		headerButton.TextSize = 13
		headerButton.TextXAlignment = Enum.TextXAlignment.Left
		headerButton.Size = UDim2.new(1, 0, 0, 20)
		addCorner(headerButton, 4)
		headerButton.Parent = rootFrame

		local indicator = Instance.new("ImageLabel")
		indicator.BackgroundTransparency = 1
		indicator.Image = Theme.Indicator
		indicator.Rotation = 180
		indicator.Position = UDim2.new(1, -20, 0, 3)
		indicator.Size = UDim2.fromOffset(15, 15)
		indicator.Parent = headerButton

		local countBadge = Instance.new("Frame")
		countBadge.AnchorPoint = Vector2.new(1, 0.5)
		countBadge.AutomaticSize = Enum.AutomaticSize.X
		countBadge.BackgroundColor3 = Theme.ObjectLightColor
		countBadge.BorderSizePixel = 0
		countBadge.Position = UDim2.new(1, -25, 0.5, 0)
		countBadge.Size = UDim2.fromOffset(0, 14)
		countBadge.Visible = false
		addCorner(countBadge, 4)
		addPadding(countBadge, { Left = 5, Right = 5 })
		countBadge.Parent = headerButton

		local countLabel = Instance.new("TextLabel")
		countLabel.AutomaticSize = Enum.AutomaticSize.X
		countLabel.BackgroundTransparency = 1
		countLabel.Font = Enum.Font.GothamBold
		countLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		countLabel.TextSize = 11
		countLabel.Text = "0/0"
		countLabel.Size = UDim2.new(1, 0, 1, 0)
		countLabel.Parent = countBadge

		local menuFrame = Instance.new("Frame")
		menuFrame.BackgroundColor3 = Theme.ObjectColor
		menuFrame.BorderSizePixel = 0
		menuFrame.Position = UDim2.fromOffset(0, 24)
		menuFrame.Size = UDim2.new(1, 0, 1, -20)
		addCorner(menuFrame, 4)
		menuFrame.Parent = rootFrame

		local searchBox = Instance.new("TextBox")
		searchBox.BackgroundColor3 = Theme.ObjectLightColor
		searchBox.BorderSizePixel = 0
		searchBox.Font = Enum.Font.GothamMedium
		searchBox.PlaceholderColor3 = Color3.fromRGB(165, 165, 165)
		searchBox.PlaceholderText = "Search..."
		searchBox.TextColor3 = Color3.fromRGB(200, 200, 200)
		searchBox.TextSize = 13
		searchBox.TextXAlignment = Enum.TextXAlignment.Left
		searchBox.Text = ""
		searchBox.Position = UDim2.fromOffset(4, 4)
		searchBox.Size = UDim2.new(1, -8, 0, 20)
		searchBox.Visible = false
		addCorner(searchBox, 4)
		addPadding(searchBox, { Left = 7 })
		searchBox.Parent = menuFrame

		local optionsScroll = Instance.new("ScrollingFrame")
		optionsScroll.BackgroundTransparency = 1
		optionsScroll.BorderSizePixel = 0
		optionsScroll.CanvasSize = UDim2.new()
		optionsScroll.ScrollBarThickness = 6
		optionsScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		optionsScroll.ScrollingEnabled = false
		optionsScroll.Size = UDim2.fromScale(1, 1)
		optionsScroll.Visible = false
		addCorner(optionsScroll, 4)
		addListLayout(optionsScroll, 0)
		optionsScroll.Parent = menuFrame
	end

	return dropdownTemplate:Clone()
end

local function cloneOptionButton()
	if optionTemplate then
		return optionTemplate:Clone()
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(200, 200, 200)
	button.TextSize = 14
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.Size = UDim2.new(1, 0, 0, 20)
	addCorner(button, 4)

	optionTemplate = button
	return button:Clone()
end

local function normalizeOptions(rawOptions, startOption)
	local seen = {}
	local normalized = {}

	if type(rawOptions) == "table" then
		local isArray = #rawOptions > 0

		for key, value in rawOptions do
			local optionName = if isArray then value else key
			if type(optionName) == "string" and not seen[optionName] then
				seen[optionName] = true
				table.insert(normalized, optionName)
			end
		end

		if not isArray then
			table.sort(normalized)
		end
	end

	if startOption and not seen[startOption] then
		table.insert(normalized, 1, startOption)
	end

	return normalized
end

return function(
	parent,
	label,
	id,
	rawOptions,
	defaultValue,
	onChanged,
	options,
	onResize
)
	local opts = options or {}
	local items = normalizeOptions(rawOptions, opts.Start)

	if #items == (opts.Start and 1 or 0) and opts.Values then
		items = normalizeOptions(opts.Values(), opts.Start)
	end

	local isIndented = opts.Indent == true
	local isMulti = opts.Multiple == true or opts.Blacklist == true
	local isBlacklist = opts.Blacklist == true
	local isClear = opts.Clear == true

	local root = cloneDropdownFrame()
	VisibilityBinder.Bind(root, opts.ShowIf)

	local headerButton = root.TextButton
	local indicator = headerButton.ImageLabel
	local countBadge = headerButton.Frame
	local countLabel = countBadge.TextLabel

	local menuFrame = root.Frame
	local optionsScroll = menuFrame.ScrollingFrame

	local searchBox = menuFrame.TextBox

	if opts.Full then
		root.Size = UDim2.new(1, -20, 0, 20)
	elseif opts.Width then
		root.Size = UDim2.fromOffset(opts.Width, 20)
	end

	if isIndented then
		local indentIcon = Instance.new("ImageLabel")
		indentIcon.BackgroundTransparency = 1
		indentIcon.Image = Theme.IndentIcon
		indentIcon.Position = UDim2.fromOffset(5, 4)
		indentIcon.Size = UDim2.fromOffset(12, 12)
		indentIcon.Parent = root

		menuFrame.Position = UDim2.fromOffset(22, 24)
		headerButton.Position = UDim2.fromOffset(22, 0)
	end

	local isOpen = false
	local searchQuery = ""
	local selectedValue = if isClear then nil else defaultValue

	local optionButtons = {}
	local lowerNames = {}

	local function isSelected(optionName)
		if isMulti then
			local stored = type(selectedValue) == "table" and selectedValue[optionName] == true
			return if isBlacklist then not stored else stored
		end

		return selectedValue == optionName
	end

	local function refreshDisplay()
		if isMulti then
			local selectedCount = 0
			for _, optionName in items do
				if isSelected(optionName) then
					selectedCount += 1
				end
			end

			countBadge.Visible = true
			countLabel.Text = `{selectedCount}/{#items}`
			headerButton.Text = `   {label}`
		else
			local displayValue = if type(selectedValue) == "string" then selectedValue else nil
			headerButton.Text = if displayValue then `   {label}: {displayValue}` else `   {label}`
		end

		for _, button in optionButtons do
			local optionName = button.Name
			local selected = isSelected(optionName)
			local icon = button:FindFirstChildOfClass("ImageLabel")

			local prefix = if selected then CHECKMARK_PREFIX else "      "
			local iconPad = if icon and selected then "     " else ""
			button.Text = prefix .. iconPad .. optionName

			if icon then
				icon.Position = UDim2.new(0, if selected then 20 else 5, 0.5, -7.5)
			end
		end
	end

	local visibleCount = 0
	local function applyFilter()
		visibleCount = 0

		for index, button in optionButtons do
			local matches = searchQuery == "" or string.find(lowerNames[index], searchQuery, 1, true) ~= nil
			button.Visible = matches

			if matches then
				visibleCount += 1
			end
		end
	end

	local function updateScrollCanvas(contentHeight, viewportHeight)
		local maxScroll = math.max(0, contentHeight - viewportHeight)
		optionsScroll.CanvasSize = UDim2.fromOffset(0, contentHeight)
		optionsScroll.ScrollingEnabled = maxScroll > 0
		optionsScroll.CanvasPosition = Vector2.new(0, math.clamp(optionsScroll.CanvasPosition.Y, 0, maxScroll))
	end

	local function setOpen(open)
		if isOpen == open then
			return
		end
		isOpen = open

		if not open then
			searchQuery = ""
			searchBox.Text = ""

			if searchBox:IsFocused() then
				searchBox:ReleaseFocus()
			end
		end

		TweenService:Create(indicator, Theme.Tween08, {
			Rotation = if open then 90 else 180,
		}):Play()

		local hasSearch = #items > 8
		local listHeight = if open then visibleCount * 20 else 0
		local clampedHeight = math.min(listHeight, 160)
		optionsScroll.Size = UDim2.new(1, 0, 0, clampedHeight)
		updateScrollCanvas(listHeight, clampedHeight)

		optionsScroll.Position = UDim2.fromOffset(0, if hasSearch then 28 else 0)
		searchBox.Visible = open and hasSearch
		optionsScroll.Visible = open

		local menuHeight = (if hasSearch then 28 else 0) + clampedHeight
		menuFrame.Size = UDim2.new(1, 0, 0, if open then menuHeight else 0)

		local totalHeight = if open then 24 + menuHeight else 20
		if onResize then
			onResize(totalHeight)
		end

		local tween = TweenService:Create(root, Theme.LayoutTween, {
			Size = UDim2.new(root.Size.X.Scale, root.Size.X.Offset, 0, totalHeight),
		})
		tween:Play()
	end

	local function setSelection(newValue, notify)
		if selectedValue ~= newValue then
			selectedValue = newValue
			refreshDisplay()
		end

		if notify and onChanged then
			onChanged(id, newValue)
		end
	end

	local function selectOption(optionName)
		local currentlySelected = isSelected(optionName)

		if isMulti then
			local nextSelection = if type(selectedValue) == "table" then table.clone(selectedValue) else {}
			nextSelection[optionName] = if isBlacklist == currentlySelected then true else nil
			setSelection(nextSelection, true)
		else
			setOpen(false)

			if isClear then
				if onChanged then
					onChanged(id, optionName)
				end
			elseif not currentlySelected then
				setSelection(optionName, true)
			end
		end
	end

	if opts.Values or #items > 8 then
		searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			if isOpen then
				searchQuery = string.lower(searchBox.Text)
				applyFilter()
				updateScrollCanvas(visibleCount * 20, optionsScroll.Size.Y.Offset)
			end
		end)

		searchBox.FocusLost:Connect(function(enterPressed)
			if enterPressed and isOpen and not isMulti then
				for index, button in optionButtons do
					if button.Visible then
						selectOption(items[index])
						break
					end
				end
			end
		end)
	end

	refreshDisplay()
	local needsRebuild = true

	headerButton.Activated:Connect(function()
		if isOpen then
			setOpen(false)
			return
		end

		if opts.Values then
			local freshRaw = opts.Values()
			local freshItems = normalizeOptions(freshRaw, opts.Start)

			local changed = #freshItems ~= #items
			if not changed then
				for index, value in freshItems do
					if items[index] ~= value then
						changed = true
						break
					end
				end
			end

			if changed then
				items = freshItems
				needsRebuild = true
			end
		end

		if needsRebuild then
			local hasSearch = #items > 8
			local existingButtons = {}

			for _, button in optionButtons do
				existingButtons[button.Name] = button
			end

			table.clear(optionButtons)
			table.clear(lowerNames)

			for index, optionName in items do
				if hasSearch then
					lowerNames[index] = string.lower(optionName)
				end

				local reused = existingButtons[optionName]
				if reused then
					reused.LayoutOrder = index
					optionButtons[index] = reused
					existingButtons[optionName] = nil
				else
					local button = cloneOptionButton()
					optionButtons[index] = button

					button.Name = optionName
					Theme.BindMainColor(button)
					button.LayoutOrder = index
					button.Parent = optionsScroll

					if opts.Field or opts.Planter or opts.Drives then
						local iconAsset = if opts.Field
							then FIELD_ICONS[optionName]
							elseif opts.Planter then PLANTER_ICONS[optionName]
							else DRIVE_ICONS[optionName]

						if iconAsset then
							local iconLabel = Instance.new("ImageLabel")
							iconLabel.BackgroundTransparency = 1
							iconLabel.Image = iconAsset
							iconLabel.Position = UDim2.new(0, if isSelected(optionName) then 20 else 5, 0.5, -7.5)
							iconLabel.Size = UDim2.fromOffset(15, 15)
							iconLabel.ZIndex = 2
							iconLabel.Parent = button
						end
					end

					button.MouseEnter:Connect(function()
						button.BackgroundTransparency = 0
					end)
					button.MouseLeave:Connect(function()
						button.BackgroundTransparency = 1
					end)

					button.Activated:Connect(function()
						selectOption(optionName)
					end)
				end
			end

			for _, unusedButton in existingButtons do
				unusedButton:Destroy()
			end
			needsRebuild = false
			refreshDisplay()
		end

		if #items > 0 then
			applyFilter()
			setOpen(true)
		end
	end)

	local events = Config.GetEvents(id)

	events.Update = function(newValue)
		if not isClear then
			setSelection(newValue)
		end
	end
	events.DropdownClose = function()
		setOpen(false)
	end

	root.Parent = parent
	return root
end
