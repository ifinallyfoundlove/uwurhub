-- @module ResizableWindow: Adds draggable title bar, collapse toggle, and resize handle to a frame
local tweenService = Modules.Services().TweenService
local createTitleBar = Modules.TitleBar()
local uiTheme = Modules.UiTheme()

local function clampWindowSize(containerSize, minSize, requestedSize)
	local maxWidth = math.max(120, containerSize.X - 16)
	local maxHeight = math.max(120, containerSize.Y - 16)
	local minWidth = math.min(minSize.X, maxWidth)
	local minHeight = math.min(minSize.Y, maxHeight)

	return Vector2.new(
		math.clamp(requestedSize.X, minWidth, maxWidth),
		math.clamp(requestedSize.Y, minHeight, maxHeight)
	)
end

return function(
	windowFrame,
	titleText,
	container,
	initialSize,
	minSize,
	options
)
	local expandedSize = clampWindowSize(container.AbsoluteSize, minSize, initialSize)
	local isCollapsed = false

	local function getCurrentUDimSize()
		return UDim2.fromOffset(expandedSize.X, if isCollapsed then 25 else expandedSize.Y)
	end

	local onSizeChanged = if options then options.OnSizeChanged else nil
	windowFrame.Size = getCurrentUDimSize()

	local resizeHandle = Instance.new("Frame")
	resizeHandle.AnchorPoint = Vector2.new(1, 1)
	resizeHandle.BackgroundTransparency = 1
	resizeHandle.Position = UDim2.fromScale(1, 1)
	resizeHandle.Size = UDim2.fromOffset(20, 20)
	resizeHandle.Parent = windowFrame

	local bar, setCollapsed = createTitleBar(windowFrame, titleText, function(collapsed)
		isCollapsed = collapsed
		resizeHandle.Visible = not isCollapsed

		local tween = tweenService:Create(windowFrame, uiTheme.Tween10, {
			Size = getCurrentUDimSize(),
		})

		tween:Play()
		return tween
	end)

	local function setSize(width, height)
		expandedSize = clampWindowSize(container.AbsoluteSize, minSize, Vector2.new(width, height))
		windowFrame.Size = getCurrentUDimSize()

		if onSizeChanged then
			onSizeChanged(expandedSize)
		end
		return expandedSize
	end

	local resizeDetector = Instance.new("UIDragDetector")
	resizeDetector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
	resizeDetector.Parent = resizeHandle

	local dragStartInputPos
	local dragStartSize

	resizeDetector.DragStart:Connect(function(inputPos)
		dragStartInputPos = inputPos
		dragStartSize = windowFrame.AbsoluteSize
	end)

	resizeDetector.DragContinue:Connect(function(inputPos)
		local newSize = dragStartSize + (inputPos - dragStartInputPos)
		setSize(newSize.X, newSize.Y)
	end)

	local function getExpandedSize()
		return expandedSize
	end

	return {
		Bar = bar,
		SetCollapsed = setCollapsed,

		SetSize = setSize,
		GetExpandedSize = getExpandedSize,
	}
end
