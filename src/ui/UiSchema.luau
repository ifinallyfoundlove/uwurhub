-- @module UiSchema: Builder helpers for declarative UI element descriptor tables

local function createTab(title, icon, children)
	return {
		Kind = "tab",
		Title = title,
		Icon = icon,
		Children = children,
	}
end

local function createNavBar(title, children)
	return {
		Kind = "navbar",
		Title = title,
		Children = children,
	}
end

local function createFolder(title, children, options)
	return {
		Kind = "folder",
		Title = title,
		Children = children,
		Options = options,
	}
end

local function createSpace(height)
	return {
		Kind = "space",
		Height = height,
	}
end

local function createLabel(text, id, options)
	return {
		Kind = "label",
		Text = text,
		ID = id,
		Options = options,
	}
end

local function createButton(title, id, options)
	return {
		Kind = "button",
		Title = title,
		ID = id,
		Options = options,
	}
end

local function createSwitch(title, id, defaultValue, options)
	return {
		Kind = "switch",
		Title = title,
		ID = id,
		Default = defaultValue,
		Options = options,
	}
end

local function createDropdown(title, id, values, defaultValue, options)
	return {
		Kind = "dropdown",
		Title = title,
		ID = id,
		Values = values,
		Default = defaultValue,
		Options = options,
	}
end

local function createSlider(title, id, minValue, maxValue, defaultValue, options)
	return {
		Kind = "slider",
		Title = title,
		ID = id,
		Min = minValue,
		Max = maxValue,
		Default = defaultValue,
		Options = options,
	}
end

local function createTextBox(title, id, defaultValue, options)
	return {
		Kind = "textbox",
		Title = title,
		ID = id,
		Default = defaultValue,
		Options = options,
	}
end

local function createColorPicker(title, id, defaultValue, options)
	return {
		Kind = "colorpicker",
		Title = title,
		ID = id,
		Default = defaultValue,
		Options = options,
	}
end

return {
	Tab = createTab,
	NavBar = createNavBar,
	Folder = createFolder,
	Space = createSpace,
	Label = createLabel,
	Button = createButton,
	Switch = createSwitch,
	Dropdown = createDropdown,
	Slider = createSlider,
	TextBox = createTextBox,
	ColorPicker = createColorPicker,
}
