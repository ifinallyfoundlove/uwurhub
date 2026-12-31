-- @module ConsoleUI: Builds console window UI elements and clones log label templates
local uiTheme = Modules.UiTheme()
local createButton = Modules.BarButton()

local logLabelTemplate

local function createControlButton(parent, label, xOffset)
	local button = createButton(parent, label, UDim2.fromOffset(xOffset, 2))
	button.Name = label .. "Button"
	button.BackgroundTransparency = 0
	button.Size = UDim2.fromOffset(60, 20)
	return button
end

local function createConsole()
	local mainFrame = Instance.new("Frame")
	mainFrame.Active = true
	mainFrame.BackgroundColor3 = uiTheme.BackgroundColor
	mainFrame.BackgroundTransparency = 0.05
	mainFrame.BorderSizePixel = 0
	mainFrame.ClipsDescendants = true
	mainFrame.Visible = false
	uiTheme.AddCorner(mainFrame, 5)

	local controlsFrame = Instance.new("Frame")
	controlsFrame.Name = "Controls"
	controlsFrame.BackgroundTransparency = 1
	controlsFrame.Position = UDim2.fromOffset(5, 29)
	controlsFrame.Size = UDim2.new(1, -10, 0, 24)
	controlsFrame.Parent = mainFrame

	local scrollingBox = Instance.new("ScrollingFrame")
	scrollingBox.AutomaticCanvasSize = Enum.AutomaticSize.XY
	scrollingBox.BackgroundTransparency = 1
	scrollingBox.BorderSizePixel = 0
	scrollingBox.CanvasSize = UDim2.new()
	scrollingBox.ElasticBehavior = Enum.ElasticBehavior.Never
	scrollingBox.ScrollBarThickness = 6
	scrollingBox.ScrollingDirection = Enum.ScrollingDirection.XY
	scrollingBox.Position = UDim2.fromOffset(5, 58)
	scrollingBox.Size = UDim2.new(1, -10, 1, -63)
	local layout = uiTheme.AddListLayout(scrollingBox, 4)
	scrollingBox.Parent = mainFrame

	return {
		Main = mainFrame,
		Box = scrollingBox,
		Layout = layout,
		CopyButton = createControlButton(controlsFrame, "Copy", 0),
		ClearButton = createControlButton(controlsFrame, "Clear", 64),
	}
end

local function cloneLogLabel()
	local cached = logLabelTemplate
	if cached then
		return cached:Clone()
	end

	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Ubuntu
	label.RichText = true
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Size = UDim2.fromOffset(0, 15)

	logLabelTemplate = label
	return label:Clone()
end

return {
	CreateConsole = createConsole,
	CloneLogLabel = cloneLogLabel,
}
