-- @module TextBox: Reusable text input UI control with config binding and optional indentation
local config = Modules.ConfigManager()

local visibilityBinder = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addCorner = theme.AddCorner
local textBoxTemplate

local function createTextBoxFrame()
	if not textBoxTemplate then
		local template = Instance.new("Frame")
		textBoxTemplate = template

		template.BackgroundColor3 = theme.ObjectColor
		template.BorderSizePixel = 0
		template.Size = UDim2.new(1, -15, 0, 20)
		addCorner(template, 4)

		local textBox = Instance.new("TextBox")
		textBox.BackgroundTransparency = 1
		textBox.ClearTextOnFocus = false
		textBox.Font = Enum.Font.GothamBold
		textBox.MultiLine = false
		textBox.PlaceholderColor3 = Color3.fromRGB(200, 200, 200)
		textBox.TextColor3 = Color3.fromRGB(200, 200, 200)
		textBox.TextSize = 13
		textBox.TextXAlignment = Enum.TextXAlignment.Left
		textBox.Text = ""
		textBox.Position = UDim2.fromOffset(10, 0)
		textBox.Size = UDim2.new(1, -10, 1, 0)
		textBox.Parent = template
	end

	return textBoxTemplate:Clone()
end

return function(
	parent,
	title,
	id,
	initialValue,
	onChanged,
	options
)
	local frame = createTextBoxFrame()
	local textBox = frame.TextBox

	local width = if options then options.Width else nil
	local isNumber = if options then options.Number else nil
	local clearOnSubmit = if options then options.Clear else nil

	if width then
		frame.Size = UDim2.fromOffset(width, 20)
	end

	local currentValue = if initialValue == nil then "" else tostring(initialValue)

	local function updateDisplay(isFocused)
		textBox.Text = if isFocused
			then currentValue
			elseif currentValue == "" then title
			elseif config.IsPrivate(id) then `{title}: [hidden]`
			else `{title}: {currentValue}`
	end

	updateDisplay(false)
	textBox.Focused:Connect(function()
		updateDisplay(true)
	end)

	textBox.FocusLost:Connect(function()
		local parsedValue = if isNumber then tonumber(textBox.Text) else textBox.Text
		if parsedValue then
			currentValue = tostring(parsedValue)
			if onChanged then
				onChanged(id, parsedValue)
			end
		end

		if clearOnSubmit then
			currentValue = ""
		end
		updateDisplay(false)
	end)

	config.BindUpdate(frame, id, function(newValue)
		if clearOnSubmit then
			return
		end

		if newValue == nil then
			currentValue = ""
		elseif isNumber then
			local numericValue = tonumber(newValue)
			currentValue = if numericValue then tostring(numericValue) else ""
		else
			currentValue = tostring(newValue)
		end

		updateDisplay(textBox:IsFocused())
	end)

	local container = frame
	if options and options.Indent then
		container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.Size = if width then UDim2.fromOffset(width + 22, 20) else frame.Size

		local indentIcon = Instance.new("ImageLabel")
		indentIcon.BackgroundTransparency = 1
		indentIcon.Image = theme.IndentIcon
		indentIcon.Position = UDim2.fromOffset(5, 4)
		indentIcon.Size = UDim2.fromOffset(12, 12)
		indentIcon.Parent = container

		frame.Position = UDim2.fromOffset(22, 0)
		frame.Size = UDim2.new(1, -22, 1, 0)
		frame.Parent = container
	end

	visibilityBinder.Bind(container, options and options.ShowIf)
	container.Parent = parent
	return container
end
