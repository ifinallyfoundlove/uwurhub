-- @module TitleBar: Draggable and collapsible window title bar component
local uiTheme = Modules.UiTheme()
local addCorner = uiTheme.AddCorner

local services = Modules.Services()
local tweenService = services.TweenService
local preRender = services.RunService.PreRender

local barTemplate

local function createBarInstance()
	if barTemplate then
		return barTemplate:Clone()
	end

	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.Active = true
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	local corner = addCorner(frame, 4)
	corner.BottomLeftRadius = UDim.new(0, 0)
	corner.BottomRightRadius = UDim.new(0, 0)
	frame.Size = UDim2.new(1, 0, 0, 25)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextSize = 14
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Position = UDim2.fromOffset(10, -1.5)
	titleLabel.Size = UDim2.new(1, -45, 1, 0)
	titleLabel.Parent = frame

	local collapseButton = Instance.new("ImageButton")
	collapseButton.BackgroundTransparency = 1
	collapseButton.Image = uiTheme.Indicator
	collapseButton.Rotation = 90
	collapseButton.Position = UDim2.new(1, -25, 0, 2.5)
	collapseButton.Size = UDim2.fromOffset(20, 20)
	collapseButton.Parent = frame

	barTemplate = frame
	return frame:Clone()
end

return function(targetFrame, titleText, onToggleCollapse)
	local bar = createBarInstance()
	uiTheme.BindMainColor(bar)

	local titleLabel = bar.TextLabel
	titleLabel.Text = titleText

	do
		local dragDetector = Instance.new("UIDragDetector")
		dragDetector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		dragDetector.Parent = bar

		local dragStartInputPos
		local dragStartFramePos
		local pendingPosition

		local function computeDraggedPosition(inputPos)
			if dragStartInputPos and dragStartFramePos then
				local delta = inputPos - dragStartInputPos
				return dragStartFramePos + UDim2.fromOffset(delta.X, delta.Y)
			end
			return nil
		end

		local function applyPendingPosition()
			if pendingPosition then
				targetFrame.Position = pendingPosition
				pendingPosition = nil
			end
		end

		dragDetector.DragStart:Connect(function(inputPos)
			dragStartInputPos = inputPos
			dragStartFramePos = targetFrame.Position
			pendingPosition = nil
		end)

		dragDetector.DragContinue:Connect(function(inputPos)
			local alreadyQueued = pendingPosition ~= nil
			pendingPosition = computeDraggedPosition(inputPos)

			if pendingPosition and not alreadyQueued then
				preRender:Once(applyPendingPosition)
			end
		end)

		dragDetector.DragEnd:Connect(function(inputPos)
			pendingPosition = computeDraggedPosition(inputPos)
			applyPendingPosition()

			dragStartInputPos = nil
			dragStartFramePos = nil
		end)
	end

	local isCollapsed = false
	local corner = bar.UICorner
	local collapseButton = bar.ImageButton

	local function setCollapsed(collapsed)
		if isCollapsed == collapsed then
			return
		end
		isCollapsed = collapsed

		tweenService:Create(collapseButton, uiTheme.Tween12, {
			Rotation = if isCollapsed then 180 else 90,
		}):Play()

		corner.BottomLeftRadius = UDim.new(0, if isCollapsed then 4 else 0)
		corner.BottomRightRadius = UDim.new(0, if isCollapsed then 4 else 0)
		onToggleCollapse(isCollapsed)
	end

	collapseButton.Activated:Connect(function()
		setCollapsed(not isCollapsed)
	end)

	bar.Parent = targetFrame
	return bar, setCollapsed
end
