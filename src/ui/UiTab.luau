-- @module UiTab: Creates and manages window tabs, columns, and navigation filter groups
local uiState = Modules.SessionState()
local tweenService = Modules.Services().TweenService

local uiTheme = Modules.UiTheme()
local addCorner = uiTheme.AddCorner
local addPadding = uiTheme.AddPadding
local addListLayout = uiTheme.AddListLayout

local SIDEBAR_WIDTH = 95
local HEADER_HEIGHT = 30
local NAV_BAR_HEIGHT = 23

local tabButtonTemplate
local scrollFrameTemplate

local navBarTemplate
local navButtonTemplate

local function cloneTabButton()
	if tabButtonTemplate then
		return tabButtonTemplate:Clone()
	end

	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BackgroundTransparency = 0.96
	button.BorderSizePixel = 0
	button.Text = ""
	button.Size = UDim2.new(1, 0, 0, 23)
	addCorner(button, 4)

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(6, 6)
	icon.Size = UDim2.fromOffset(12, 12)
	icon.Parent = button

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(237, 237, 237)
	label.TextSize = 11.5
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(22, 0)
	label.Size = UDim2.new(1, -24, 1, 0)
	label.Parent = button

	tabButtonTemplate = button
	return button:Clone()
end

local function cloneScrollFrame()
	if scrollFrameTemplate then
		return scrollFrameTemplate:Clone()
	end

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.CanvasSize = UDim2.new()
	scrollFrame.ScrollBarThickness = 5
	scrollFrame.ScrollBarImageTransparency = 1
	scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	scrollFrame.VerticalScrollBarInset = Enum.VerticalScrollBarInset.None
	scrollFrame.Position = UDim2.fromOffset(SIDEBAR_WIDTH, HEADER_HEIGHT)
	scrollFrame.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -HEADER_HEIGHT)
	addPadding(scrollFrame, { Bottom = 5 })

	local container = Instance.new("Frame")
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.Size = UDim2.new(1, -5, 1, 0)
	addListLayout(container, 5)
	container.Parent = scrollFrame

	scrollFrameTemplate = scrollFrame
	return scrollFrame:Clone()
end

local function cloneNavBar()
	if navBarTemplate then
		return navBarTemplate:Clone()
	end

	local navBar = Instance.new("Frame")
	navBar.BackgroundTransparency = 1
	navBar.BorderSizePixel = 0
	navBar.ClipsDescendants = true
	navBar.Position = UDim2.fromOffset(SIDEBAR_WIDTH, HEADER_HEIGHT)
	navBar.Size = UDim2.new(1, -SIDEBAR_WIDTH - 5, 0, NAV_BAR_HEIGHT)
	navBar.Visible = false
	addListLayout(navBar, 4).FillDirection = Enum.FillDirection.Horizontal

	navBarTemplate = navBar
	return navBar:Clone()
end

local function cloneNavButton()
	if navButtonTemplate then
		return navButtonTemplate:Clone()
	end

	local navButton = Instance.new("TextButton")
	navButton.AutoButtonColor = false
	navButton.AutomaticSize = Enum.AutomaticSize.X
	navButton.BackgroundColor3 = uiTheme.FolderColor
	navButton.BorderSizePixel = 0
	navButton.Font = Enum.Font.GothamBold
	navButton.TextColor3 = Color3.fromRGB(237, 237, 237)
	navButton.TextSize = 12
	navButton.Size = UDim2.fromOffset(0, NAV_BAR_HEIGHT)
	addCorner(navButton, 4)
	addPadding(navButton, { Left = 9, Right = 9 })

	navButtonTemplate = navButton
	return navButton:Clone()
end

local function tweenBackgroundTransparency(guiObject, transparency)
	if not guiObject.Parent then
		return
	end

	tweenService:Create(guiObject, uiTheme.Tween16, {
		BackgroundTransparency = transparency,
	}):Play()
end

local function setContainerVisible(container, parentFrame, isVisible)
	container.Visible = isVisible
	container.Parent = if isVisible then parentFrame else nil
end

return function(window, tabName, iconImage, hasRightColumn, hasNavBar)
	local tabButton = cloneTabButton()
	tabButton.TextLabel.Text = tabName
	tabButton.ImageLabel.Image = iconImage or ""
	tabButton.Parent = window.TabButtons

	local tabs = window.Tabs
	local tabIndex = #tabs + 1

	local navBar = if hasNavBar then cloneNavBar() else nil
	local contentTopOffset = if navBar then HEADER_HEIGHT + NAV_BAR_HEIGHT + 4 else HEADER_HEIGHT

	if navBar then
		navBar.Parent = window.Main
	end

	local folders = {}
	local folderToGroup = {}
	local navGroups = {}
	local selectedGroup

	local leftColumn = cloneScrollFrame()
	leftColumn.Position = UDim2.fromOffset(SIDEBAR_WIDTH, contentTopOffset)
	leftColumn.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -contentTopOffset)
	leftColumn.Visible = false
	local rightColumn

	if hasRightColumn then
		local column = cloneScrollFrame()
		column.Visible = false
		rightColumn = column
	end

	window.Main.Destroying:Once(function()
		leftColumn:Destroy()
		if rightColumn then
			rightColumn:Destroy()
		end
	end)

	tabButton.MouseEnter:Connect(function()
		local currentTab = uiState.SelectedTab
		if not currentTab or currentTab.Index ~= tabIndex then
			tweenBackgroundTransparency(tabButton, 0.9)
		end
	end)

	tabButton.MouseLeave:Connect(function()
		local currentTab = uiState.SelectedTab
		if not currentTab or currentTab.Index ~= tabIndex then
			tweenBackgroundTransparency(tabButton, 0.96)
		end
	end)

	local function setLayout(isDesktop)
		if not rightColumn then
			return
		end

		local desktopEnabled = isDesktop == true
		local halfSidebar = SIDEBAR_WIDTH / 2
		leftColumn.Size = if desktopEnabled
			then UDim2.new(0.5, -halfSidebar, 1, -contentTopOffset)
			else UDim2.new(1, -SIDEBAR_WIDTH, 1, -contentTopOffset)

		rightColumn.Position = UDim2.new(0.5, halfSidebar, 0, contentTopOffset)
		rightColumn.Size = UDim2.new(0.5, -halfSidebar, 1, -contentTopOffset)
		setContainerVisible(rightColumn, window.Main, leftColumn.Visible and desktopEnabled)

		for _, folder in folders do
			folder.SetLayout(desktopEnabled)
		end
	end

	local function selectGroupInternal(targetGroup)
		if selectedGroup == targetGroup then
			return
		end
		selectedGroup = targetGroup

		for _, group in navGroups do
			local isSelected = targetGroup == group
			group.Button.BackgroundColor3 = if isSelected then uiTheme.ObjectLightColor else uiTheme.FolderColor
			group.Button.BackgroundTransparency = 0

			for _, folder in group.Folders do
				folder.SetFiltered(not isSelected)
			end
		end

		leftColumn.CanvasPosition = Vector2.new()
		if rightColumn then
			rightColumn.CanvasPosition = Vector2.new()
		end
	end

	local function selectFirstVisibleGroup()
		for _, group in navGroups do
			if group.Button.Visible then
				selectGroupInternal(group)
				return
			end
		end

		selectGroupInternal(nil)
	end

	local function addNavGroup(groupName, groupFolders)
		local navButton = cloneNavButton()
		navButton.Text = groupName
		navButton.Parent = navBar

		local group = { Button = navButton, Folders = groupFolders }
		table.insert(navGroups, group)

		navButton.MouseEnter:Connect(function()
			if selectedGroup ~= group then
				tweenService:Create(navButton, uiTheme.Tween16, {
					BackgroundColor3 = uiTheme.ObjectLightColor,
					BackgroundTransparency = 0.3,
				}):Play()
			end
		end)

		navButton.MouseLeave:Connect(function()
			if selectedGroup ~= group then
				tweenService:Create(navButton, uiTheme.Tween16, {
					BackgroundColor3 = uiTheme.FolderColor,
					BackgroundTransparency = 0,
				}):Play()
			end
		end)

		local function updateGroupVisibility()
			local hasVisibleFolder = false
			for _, folder in groupFolders do
				if not folder.IsHidden() then
					hasVisibleFolder = true
					break
				end
			end

			navButton.Visible = hasVisibleFolder
			if (not hasVisibleFolder and selectedGroup == group) or (hasVisibleFolder and not selectedGroup) then
				selectFirstVisibleGroup()
			end
		end

		for _, folder in groupFolders do
			folderToGroup[folder] = group
			folder.SetFiltered(true)
			folder.OnAvailabilityChanged(updateGroupVisibility)
		end
		updateGroupVisibility()

		navButton.Activated:Connect(function()
			selectGroupInternal(group)
		end)
	end

	local function selectGroup(folder)
		local group = folderToGroup[folder]

		if group and not folder.IsHidden() then
			selectGroupInternal(group)
		end
	end

	local function setVisible(isVisible)
		if navBar then
			navBar.Visible = isVisible
		end

		if rightColumn then
			setContainerVisible(rightColumn, window.Main, isVisible and uiState.Desktop == true)
		end

		setContainerVisible(leftColumn, window.Main, isVisible)
		tweenBackgroundTransparency(tabButton, if isVisible then 0.85 else 0.96)
	end

	local function selectTab()
		local currentTab = uiState.SelectedTab
		setLayout(uiState.Desktop)

		if currentTab then
			if currentTab.Index ~= tabIndex then
				local previousTab = tabs[currentTab.Index]

				if previousTab then
					previousTab.SetVisible(false)
				end
			end

			currentTab.Name = tabName
			currentTab.Index = tabIndex
		else
			uiState.SelectedTab = {
				Name = tabName,
				Index = tabIndex,
			}
		end

		setVisible(true)
	end

	if #tabs == 1 then
		selectTab()
	end
	tabButton.Activated:Connect(selectTab)

	local tab = {
		Folders = folders,
		Button = tabButton,
		Left = leftColumn,
		Right = rightColumn,

		AddNavGroup = addNavGroup,
		SelectGroup = selectGroup,

		SetVisible = setVisible,
		SetLayout = setLayout,
		Select = selectTab,
	}

	setLayout(uiState.Desktop)
	table.insert(tabs, tab)
	return tab
end
