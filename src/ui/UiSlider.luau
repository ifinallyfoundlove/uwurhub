-- @module UiSlider: Builds draggable slider controls with optional numeric input boxes and visibility binding
local config = Modules.ConfigManager()
local getSliderValue = config.GetSliderValue

local visibilityController = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addCorner = theme.AddCorner

local TEXT_BOX_WIDTH = 56
local sliderTemplate

local function createSliderTemplate()
	if not sliderTemplate then
		local root = Instance.new("Frame")
		sliderTemplate = root

		root.BackgroundColor3 = theme.ObjectColor
		root.BorderSizePixel = 0
		root.Size = UDim2.new(1, -15, 0, 20)
		addCorner(root, 4)

		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = theme.ObjectLightColor
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromOffset(0, 20)
		addCorner(fill, 4)
		fill.Parent = root

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "Title"
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = Enum.Font.GothamBold
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.TextSize = 13
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Position = UDim2.new(0, 0, 0.5, -10)
		titleLabel.Size = UDim2.fromOffset(0, 20)
		titleLabel.Parent = root

		local valueLabel = titleLabel:Clone()
		valueLabel.Name = "Value"
		valueLabel.TextXAlignment = Enum.TextXAlignment.Right
		valueLabel.Text = "0"
		valueLabel.Position = UDim2.new(1, -50, 0.5, -10)
		valueLabel.Size = UDim2.fromOffset(45, 20)
		valueLabel.Parent = root

		local dragArea = Instance.new("Frame")
		dragArea.Name = "Drag"
		dragArea.BackgroundTransparency = 1
		dragArea.Size = UDim2.fromScale(1, 1)
		dragArea.Parent = root

		local dragDetector = Instance.new("UIDragDetector")
		dragDetector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		dragDetector.DragStyle = Enum.UIDragDetectorDragStyle.TranslateLine
		dragDetector.Parent = dragArea

		local textBox = Instance.new("TextBox")
		textBox.BackgroundColor3 = theme.ObjectLightColor
		textBox.BorderSizePixel = 0
		textBox.ClearTextOnFocus = false
		textBox.Font = titleLabel.Font
		textBox.TextColor3 = titleLabel.TextColor3
		textBox.TextSize = titleLabel.TextSize
		textBox.Size = UDim2.fromOffset(TEXT_BOX_WIDTH - 4, 16)
		textBox.Position = UDim2.new(1, -TEXT_BOX_WIDTH + 2, 0, 2)
		addCorner(textBox, 4)
		textBox.Parent = root
	end

	return sliderTemplate:Clone()
end

return function(
	parent,
	title,
	settingId,
	minValue,
	maxValue,
	initialValue,
	onChanged,
	options
)
	local sliderFrame = createSliderTemplate()
	local fillFrame = sliderFrame.Frame
	local valueLabel = sliderFrame.Value

	local dragArea = sliderFrame.Drag
	local textBox = sliderFrame.TextBox

	local titleLabel = sliderFrame.Title
	titleLabel.Text = `   {title}`

	local indent = if options then options.Indent else nil
	local useScale = if options then options.Scale else nil
	local step = if options then options.Step else nil
	local fireOnRelease = if options then options.Release else nil

	local currentValue
	local fillRatio = 0

	local function updateFillSize()
		if useScale then
			fillFrame.Size = UDim2.new(fillRatio, dragArea.Size.X.Offset * fillRatio, 0, 20)
		else
			fillFrame.Size = UDim2.fromOffset(fillRatio * dragArea.AbsoluteSize.X, 20)
		end
	end

	local function setValue(rawValue, notifyChange)
		local snappedValue = getSliderValue(rawValue, minValue, maxValue, step)
		if snappedValue == currentValue then
			return
		end

		currentValue = snappedValue
		valueLabel.Text = tostring(snappedValue)
		textBox.Text = valueLabel.Text

		local ratio = if snappedValue == maxValue then 1 else math.clamp((snappedValue - minValue) / (maxValue - minValue), 0, 1)
		fillRatio = ratio
		updateFillSize()

		if notifyChange and onChanged then
			onChanged(settingId, snappedValue)
		end
	end

	local dragDetector = dragArea.UIDragDetector
	local dragStartX, dragWidth

	dragDetector.DragStart:Connect(function()
		dragStartX = dragArea.AbsolutePosition.X
		dragWidth = dragArea.AbsoluteSize.X
	end)

	dragDetector.DragContinue:Connect(function(inputPos)
		if dragStartX and dragWidth and dragWidth > 0 then
			local ratio = math.clamp((inputPos.X - dragStartX) / dragWidth, 0, 1)
			setValue(minValue + ratio * (maxValue - minValue), not fireOnRelease)
		end
	end)

	if fireOnRelease and onChanged then
		dragDetector.DragEnd:Connect(function()
			onChanged(settingId, currentValue or minValue)
		end)
	end

	textBox.FocusLost:Connect(function()
		local parsed = tonumber(textBox.Text)
		if parsed and math.abs(parsed) < math.huge then
			setValue(parsed, true)
		end
		textBox.Text = valueLabel.Text
	end)

	if not useScale then
		dragArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateFillSize)
	end
	setValue(initialValue)

	if not (options and options.NoTextBox) then
		local function updateTextBoxMode(enabled)
			local showBox = enabled == true
			dragArea.Size = UDim2.new(1, if showBox then -TEXT_BOX_WIDTH - 2 else 0, 1, 0)

			valueLabel.Visible = not showBox
			textBox.Visible = showBox
			updateFillSize()
		end

		updateTextBoxMode(config.State.slider_text_boxes)
		sliderFrame.Destroying:Once(config.Subscribe("slider_text_boxes", updateTextBoxMode))
	end

	config.BindUpdate(sliderFrame, settingId, function(value)
		if type(value) == "number" then
			setValue(value)
		end
	end)

	local container = sliderFrame
	if indent then
		container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.Size = sliderFrame.Size

		local indentIcon = Instance.new("ImageLabel")
		indentIcon.BackgroundTransparency = 1
		indentIcon.Image = theme.IndentIcon
		indentIcon.Position = UDim2.fromOffset(5, 4)
		indentIcon.Size = UDim2.fromOffset(12, 12)
		indentIcon.Parent = container

		sliderFrame.Position = UDim2.fromOffset(22, 0)
		sliderFrame.Size = UDim2.new(1, -22, 1, 0)
		sliderFrame.Parent = container
	end

	visibilityController.Bind(container, options and options.ShowIf)
	container.Parent = parent
	return container
end
