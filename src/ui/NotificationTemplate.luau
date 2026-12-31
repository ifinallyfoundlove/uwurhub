-- @module NotificationTemplate: Builds and clones notification frames and action buttons
local uiTheme = Modules.UiTheme()

local secondaryColor = Color3.fromRGB(44, 47, 61)
local actionPadding = 8

local function createTextLabel(parent, name, font, textSize)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	label.Parent = parent
	return label
end

local function createFrame(parent, name, height)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.Parent = parent
	return frame
end

local notificationTemplate
local function cloneNotification()
	if not notificationTemplate then
		local root = Instance.new("Frame")
		notificationTemplate = root

		root.Active = true
		root.AutomaticSize = Enum.AutomaticSize.Y
		root.BackgroundColor3 = uiTheme.BackgroundColor
		root.BackgroundTransparency = 0.05
		root.BorderSizePixel = 0
		root.Size = UDim2.fromScale(1, 0)
		uiTheme.AddCorner(root, 10)
		uiTheme.AddPadding(root, { Top = 14, Bottom = 14, Left = 14, Right = 14 })
		uiTheme.AddListLayout(root, 8)

		local messageFrame = createFrame(root, "Message", 0)
		messageFrame.AutomaticSize = Enum.AutomaticSize.Y
		uiTheme.AddListLayout(messageFrame, 3)

		local headerFrame = createFrame(messageFrame, "Header", 18)
		headerFrame.AutomaticSize = Enum.AutomaticSize.Y

		local titleLabel = createTextLabel(headerFrame, "Title", Enum.Font.GothamBold, 14)
		titleLabel.AutomaticSize = Enum.AutomaticSize.Y
		titleLabel.Size = UDim2.fromScale(1, 0)
		titleLabel.TextWrapped = true

		local countdownLabel = createTextLabel(headerFrame, "Countdown", Enum.Font.GothamMedium, 11)
		countdownLabel.AnchorPoint = Vector2.new(1, 0)
		countdownLabel.TextXAlignment = Enum.TextXAlignment.Right
		countdownLabel.TextYAlignment = Enum.TextYAlignment.Center
		countdownLabel.Position = UDim2.new(1, -20, 0, -3)
		countdownLabel.Size = UDim2.fromOffset(56, 18)

		local closeButton = Instance.new("ImageButton")
		closeButton.AnchorPoint = Vector2.new(1, 0)
		closeButton.BackgroundTransparency = 1
		closeButton.Image = uiTheme.Indicator
		closeButton.Rotation = 90
		closeButton.Position = UDim2.fromScale(1, 0)
		closeButton.Size = UDim2.fromOffset(16, 16)
		closeButton.Parent = headerFrame

		local descriptionLabel = createTextLabel(messageFrame, "Description", Enum.Font.Gotham, 12)
		descriptionLabel.AutomaticSize = Enum.AutomaticSize.Y
		descriptionLabel.Size = UDim2.fromScale(1, 0)
		descriptionLabel.TextWrapped = true

		local actionsFrame = createFrame(root, "Actions", 30)
		uiTheme.AddListLayout(actionsFrame, actionPadding).FillDirection = Enum.FillDirection.Horizontal

		local progressFrame = createFrame(root, "Progress", 3)
		progressFrame.BackgroundColor3 = secondaryColor
		progressFrame.BackgroundTransparency = 0
		uiTheme.AddCorner(progressFrame, 2)

		local progressFill = createFrame(progressFrame, "Fill", 3)
		progressFill.BackgroundTransparency = 0
		uiTheme.AddCorner(progressFill, 2)
	end

	return notificationTemplate:Clone()
end

local function createAction(text, index, totalActions)
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = if index == 1 then uiTheme.OriginalColor else secondaryColor
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamMedium
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 12
	button.Text = text
	button.TextTruncate = Enum.TextTruncate.AtEnd

	local totalGap = actionPadding * (totalActions - 1)
	button.Size = UDim2.new(1 / totalActions, -totalGap / totalActions, 1, 0)
	uiTheme.AddCorner(button, 6)
	return button
end

return {
	CloneNotification = cloneNotification,
	CreateAction = createAction,
}
