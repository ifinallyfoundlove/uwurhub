-- @module UiBuilder: Builds tabs, sections, navbar groups, and controls from config definitions and returns searchable entries
local config = Modules.ConfigManager()
local theme = Modules.UiTheme()

local highlightControl = Modules.SearchHighlight()
local createTab = Modules.UiTab()
local createSection = Modules.Folder()
local createSpacer = Modules.UiSpacer()
local createLabel = Modules.UiLabel()
local createSwitch = Modules.UiSwitch()
local createDropdown = Modules.Dropdown()
local createSlider = Modules.UiSlider()
local createTextBox = Modules.TextBox()
local createButton = Modules.Button()
local createColorPicker = Modules.ColorPicker()

local function setConfigValue(id, value, extra)
	config.Set(id, value, extra)
end

local function createSearchEntry(
	title,
	path,
	kind,
	id,
	isBlacklist,
	control,
	tab,
	section
)
	local function isAvailable()
		return control.Visible and not section.IsHidden()
	end

	local function navigateTo()
		tab.Select()
		tab.SelectGroup(section)
		section.SetOpen(true)

		task.delay(0.12, function()
			local scrollFrame = control.Parent
			while scrollFrame and not scrollFrame:IsA("ScrollingFrame") do
				scrollFrame = scrollFrame.Parent
			end

			if not scrollFrame or not scrollFrame:IsA("ScrollingFrame") then
				return
			end

			local targetY = control.AbsolutePosition.Y - scrollFrame.AbsolutePosition.Y + scrollFrame.CanvasPosition.Y - 12
			local maxScrollY = math.max(0, scrollFrame.AbsoluteCanvasSize.Y - scrollFrame.AbsoluteWindowSize.Y)
			scrollFrame.CanvasPosition = Vector2.new(0, math.clamp(targetY, 0, maxScrollY))
			highlightControl(control)
		end)
	end

	return {
		Title = title,
		Path = path,
		Kind = kind,
		ID = id,
		Blacklist = isBlacklist,
		SearchText = string.lower(`{title}{id or ""}`),
		IsAvailable = isAvailable,
		NavigateTo = navigateTo,
	}
end

return function(window, tabConfigs)
	local searchItems = {}

	for _, tabConfig in tabConfigs do
		local hasNavbar = false
		local hasRightColumn = false

		local sectionEntries = {}
		local navGroupSections = {}

		for _, childConfig in tabConfig.Children do
			if childConfig.Kind == "navbar" then
				hasNavbar = true
				navGroupSections[childConfig] = {}

				for _, groupSection in childConfig.Children do
					table.insert(sectionEntries, {
						Data = groupSection,
						Group = childConfig,
					})
				end
			else
				table.insert(sectionEntries, {
					Data = childConfig,
				})
			end
		end

		for _, entry in sectionEntries do
			local options = entry.Data.Options
			if options and options.Right then
				hasRightColumn = true
				break
			end
		end

		local tab = createTab(window, tabConfig.Title, tabConfig.Icon, hasRightColumn, hasNavbar)

		for _, entry in sectionEntries do
			local sectionData = entry.Data
			local navGroup = entry.Group

			local section = createSection(
				tab,
				sectionData.Title,
				tab.Left.Frame,
				if tab.Right then tab.Right.Frame else nil,
				sectionData.Options
			)

			if navGroup then
				table.insert(navGroupSections[navGroup], section)
			end

			if not sectionData.Children then
				continue
			end

			local path = if navGroup and navGroup.Title ~= sectionData.Title
				then `{tabConfig.Title} / {navGroup.Title} / {sectionData.Title}`
				else `{tabConfig.Title} / {sectionData.Title}`

			for _, item in sectionData.Children do
				local control
				local kindName
				local isBlacklist = false

				if item.Kind == "label" then
					createLabel(section.Box, item.Text, item.ID, item.Options)
					continue
				elseif item.Kind == "space" then
					createSpacer(section.Box, item.Height)
					continue
				elseif item.Kind == "button" then
					control = createButton(section.Box, item.Title, item.ID, item.Options)
					kindName = "Button"
				elseif item.Kind == "switch" then
					local savedValue = config.Values[item.ID]
					local initialValue = if type(savedValue) == "boolean" then savedValue else item.Default

					control = createSwitch(section.Box, item.Title, item.ID, initialValue, setConfigValue, item.Options)
					kindName = "Switch"
				elseif item.Kind == "dropdown" then
					local savedValue = config.Values[item.ID]
					local initialValue = if savedValue ~= nil then savedValue else item.Default

					local options = item.Options
					local callback = if options and options.Clear then config.RunAction else setConfigValue
					isBlacklist = options ~= nil and options.Blacklist == true

					local dropdown
					dropdown = createDropdown(
						section.Box,
						item.Title,
						item.ID,
						item.Values,
						initialValue,
						callback,
						options,
						function(height)
							section.SetChildHeight(dropdown, height)
						end
					)

					control = dropdown
					kindName = "Dropdown"
				elseif item.Kind == "slider" then
					kindName = "Slider"
					local savedValue = config.Values[item.ID]

					local initialValue = if type(savedValue) == "number"
						and savedValue <= item.Max
						and savedValue >= item.Min
						then savedValue
						else (item.Default or item.Min)

					control = createSlider(
						section.Box,
						item.Title,
						item.ID,
						item.Min,
						item.Max,
						initialValue,
						setConfigValue,
						item.Options
					)
				elseif item.Kind == "textbox" then
					local savedValue = config.Values[item.ID]
					local initialValue = if savedValue ~= nil then savedValue else item.Default
					local options = item.Options

					local callback = if options and options.Clear
						then config.RunAction
						else setConfigValue

					control = createTextBox(section.Box, item.Title, item.ID, initialValue, callback, options)
					kindName = "TextBox"
				elseif item.Kind == "colorpicker" then
					local savedValue = config.Values[item.ID]

					local initialValue = if type(savedValue) ~= "string"
						then (item.Default or `#{theme.OriginalColor:ToHex()}`)
						else savedValue

					control = createColorPicker(window, section.Box, item.Title, item.ID, initialValue, setConfigValue, item.Options)
					kindName = "ColorPicker"
				else
					warn(`Unknown item kind: {item.Kind}`)
					continue
				end

				table.insert(
					searchItems,
					createSearchEntry(item.Title, path, kindName, item.ID, isBlacklist, control, tab, section)
				)
			end
		end

		for _, childConfig in tabConfig.Children do
			if childConfig.Kind == "navbar" then
				tab.AddNavGroup(childConfig.Title, navGroupSections[childConfig])
			end
		end
	end

	return searchItems
end
