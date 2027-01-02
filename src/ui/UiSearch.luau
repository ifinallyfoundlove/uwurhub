-- @module UiSearch: Implements the menu search tab, keyboard navigation, and live result filtering
local uiState = Modules.SessionState()

local configStore = Modules.ConfigManager()
local configValues = configStore.Values

local userInputService = Modules.Services().UserInputService
local connectionManager = Modules.ConnectionManager()

local createTab = Modules.UiTab()
local createSection = Modules.Folder()

local uiTheme = Modules.UiTheme()
local uiVisibility = Modules.VisibilityController()
local searchComponents = Modules.SearchComponents()

local MAX_RESULTS = 50

local function isSearchOpen()
	local currentTab = uiState.SelectedTab
	return currentTab ~= nil and currentTab.Name == "Search"
end

return function(window)
	local searchTab = createTab(window, "Search")
	searchTab.Button:Destroy()

	local scrollFrame = searchTab.Left
	local searchSection = createSection(searchTab, "Search Results", scrollFrame.Frame, nil, { Enabled = true })

	local resultsBox = searchSection.Box
	local contents = searchComponents.CreateContents(resultsBox)
	local statusLabel = contents.TextLabel
	local searchBox = contents.TextBox

	local resultButtons = {}
	local displayedItems = {}
	local allItems = {}

	local previousTab
	local currentQuery, selectedIndex = "", 0
	local visibleCount = 0

	local function setSelectedIndex(index)
		local previousIndex = selectedIndex
		selectedIndex = index

		if previousIndex ~= 0 then
			resultButtons[previousIndex].SelectionOutline.Enabled = false
		end

		if index ~= 0 then
			local selectedButton = resultButtons[index]
			selectedButton.SelectionOutline.Color = uiTheme.MainColor()
			selectedButton.SelectionOutline.Enabled = true

			local windowHeight = scrollFrame.AbsoluteWindowSize.Y
			local topOffset = selectedButton.AbsolutePosition.Y - scrollFrame.AbsolutePosition.Y
			local bottomOffset = topOffset + selectedButton.AbsoluteSize.Y

			if topOffset < 0 or bottomOffset > windowHeight then
				local scrollDelta = if topOffset < 0 or selectedButton.AbsoluteSize.Y >= windowHeight
					then topOffset
					else bottomOffset - windowHeight
				local maxScroll = math.max(0, scrollFrame.AbsoluteCanvasSize.Y - windowHeight)

				local canvasPos = scrollFrame.CanvasPosition
				scrollFrame.CanvasPosition = Vector2.new(canvasPos.X, math.clamp(canvasPos.Y + scrollDelta, 0, maxScroll))
			end
		end
	end

	local function activateResult(index)
		local item = displayedItems[index]
		if item and item.IsAvailable() then
			searchBox:ReleaseFocus()
			item.NavigateTo()
		end
	end

	local function updateResults()
		setSelectedIndex(0)
		scrollFrame.CanvasPosition = Vector2.new()

		local previousVisibleCount = visibleCount
		visibleCount = 0

		if currentQuery == "" then
			statusLabel.Text = "Search settings by name or section"
		else
			local totalMatches = 0
			local enabledKeys
			for _, item in allItems do
				if not item.IsAvailable() or not item.SearchText:find(currentQuery, 1, true) then
					continue
				end

				totalMatches += 1
				if totalMatches > MAX_RESULTS then
					continue
				end

				visibleCount = totalMatches
				local slotIndex = visibleCount
				local resultButton = resultButtons[slotIndex]

				if not resultButton then
					local newButton = searchComponents.CloneResult()
					resultButton = newButton

					newButton.LayoutOrder = slotIndex + 2
					newButton.Parent = resultsBox
					resultButtons[slotIndex] = newButton

					local function onActivated()
						activateResult(slotIndex)
					end

					newButton.Activated:Connect(onActivated)
					newButton.Back.Activated:Connect(onActivated)

					newButton.MouseEnter:Connect(function()
						newButton.BackgroundTransparency = 0.4
					end)
					newButton.MouseLeave:Connect(function()
						newButton.BackgroundTransparency = 0
					end)
				end

				if displayedItems[slotIndex] ~= item then
					displayedItems[slotIndex] = item
					resultButton.Path.Text = item.Path
					resultButton.Title.Text = item.Title
				end
				uiVisibility.SetVisible(resultButton, true, false)

				local settingId = item.ID
				local settingValue = if settingId then configValues[settingId] else nil

				if settingId and configStore.IsPrivate(settingId) then
					resultButton.Value.Text = "Hidden"
				elseif settingValue == nil then
					resultButton.Value.Text = item.Kind
				elseif type(settingValue) == "boolean" then
					resultButton.Value.Text = if settingValue then "On" else "Off"
				elseif type(settingValue) == "table" then
					enabledKeys = enabledKeys or {}
					for key, isEnabled in settingValue do
						if isEnabled then
							table.insert(enabledKeys, key)
						end
					end

					table.sort(enabledKeys)
					local joinedKeys = table.concat(enabledKeys, ", ")
					table.clear(enabledKeys)

					if item.Blacklist then
						resultButton.Value.Text = if joinedKeys == "" then "All" else `All except {joinedKeys}`
					else
						resultButton.Value.Text = if joinedKeys == "" then "None" else joinedKeys
					end
				else
					resultButton.Value.Text = tostring(settingValue)
				end
			end

			statusLabel.Text = if visibleCount == 0
				then "No matching pages or settings"
				elseif totalMatches > visibleCount then `{visibleCount} of {totalMatches} result(s)`
				else `{totalMatches} result(s) across the menu`
		end

		for slotIndex = visibleCount + 1, previousVisibleCount do
			uiVisibility.SetVisible(resultButtons[slotIndex], false, false)
			displayedItems[slotIndex] = nil
		end

		searchSection.RefreshHeight()
	end

	local function closeSearch()
		searchBox:ReleaseFocus()
		if isSearchOpen() and previousTab then
			local targetTab = previousTab
			previousTab = nil
			targetTab.Select()
		end
	end

	searchBox.FocusLost:Connect(function(enterPressed)
		local targetIndex = if selectedIndex == 0 then 1 else selectedIndex
		setSelectedIndex(0)

		if enterPressed and isSearchOpen() then
			activateResult(targetIndex)
		end
	end)

	connectionManager.Add("search_navigation", userInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Tab and isSearchOpen() and searchBox:IsFocused() then
			local count = visibleCount

			if count > 0 then
				local shiftHeld = userInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or userInputService:IsKeyDown(Enum.KeyCode.RightShift)

				if shiftHeld then
					setSelectedIndex(if selectedIndex <= 1 then count else selectedIndex - 1)
				else
					setSelectedIndex(selectedIndex % count + 1)
				end
			end
		end
	end))

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local rawText = searchBox.Text
		local cleanedText, tabCount = rawText:gsub("\t", "")

		if tabCount > 0 then
			local cursorPosition = searchBox.CursorPosition
			searchBox.Text = cleanedText

			if cursorPosition > 0 then
				local _, removedBeforeCursor = rawText:sub(1, cursorPosition - 1):gsub("\t", "")
				searchBox.CursorPosition = cursorPosition - removedBeforeCursor
			end
		end

		local normalizedQuery = string.lower(cleanedText:match("^%s*(.-)%s*$") or "")
		if normalizedQuery ~= currentQuery then
			currentQuery = normalizedQuery
			updateResults()
		end
	end)

	local function toggleSearch()
		if isSearchOpen() then
			closeSearch()
		else
			local currentTab = uiState.SelectedTab
			previousTab = if currentTab then window.Tabs[currentTab.Index] else nil
			searchTab.Select()

			searchBox.Text = ""
			searchBox:CaptureFocus()
		end
	end

	local function setItems(items)
		allItems = items
		updateResults()
	end

	return {
		TextBox = searchBox,
		IsOpen = isSearchOpen,
		Close = closeSearch,

		Toggle = toggleSearch,
		SetItems = setItems,
	}
end
