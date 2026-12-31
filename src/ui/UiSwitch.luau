-- @module UiSwitch: Builds toggle switch controls with optional confirmation, tooltips, settings button, and preconditions
local notifications = Modules.SessionState()
local getCache = Modules.GameBridge().Cache
local TweenService = Modules.Services().TweenService

local config = Modules.ConfigManager()
local state = config.State

local confirmPrompt = Modules.ConfirmPrompt()
local visibilityController = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addCorner = theme.AddCorner

local BSS_GROUP_ID = 3982592
local switchTemplate

local function createSwitchTemplate()
	if not switchTemplate then
		local root = Instance.new("Frame")
		switchTemplate = root

		root.BackgroundTransparency = 1
		root.Size = UDim2.new(1, -20, 0, 20)

		local toggleButton = Instance.new("TextButton")
		toggleButton.AutoButtonColor = false
		toggleButton.BackgroundTransparency = 0.4
		toggleButton.BorderSizePixel = 0
		toggleButton.Font = Enum.Font.SourceSans
		toggleButton.TextColor3 = Color3.new(1, 1, 1)
		toggleButton.TextSize = 18
		toggleButton.Size = UDim2.fromOffset(20, 20)
		addCorner(toggleButton, 4)
		toggleButton.Parent = root

		local titleLabel = Instance.new("TextLabel")
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = Enum.Font.GothamMedium
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.TextSize = 13
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Position = UDim2.fromOffset(25, 0)
		titleLabel.Size = UDim2.fromOffset(0, 20)
		titleLabel.Parent = toggleButton
	end

	return switchTemplate:Clone()
end

return function(
	parent,
	title,
	settingId,
	initialValue,
	onChanged,
	options
)
	local switchFrame = createSwitchTemplate()
	local isEnabled = initialValue == true

	local confirmMessage = if options then options.Confirm else nil
	local confirmOn = if options then options.ConfirmOn else nil
	local checkConfirm = if confirmMessage then confirmPrompt(title, confirmMessage, confirmOn) else nil

	local toggleButton = switchFrame.TextButton
	theme.BindMainColor(toggleButton)

	local titleLabel = toggleButton.TextLabel
	titleLabel.Text = title

	local indent = if options then options.Indent else nil
	local tooltip = if options then options.Tooltip else nil
	local settingsAction = if options then options.Settings else nil

	if indent then
		local indentIcon = Instance.new("ImageLabel")
		indentIcon.BackgroundTransparency = 1
		indentIcon.Image = theme.IndentIcon
		indentIcon.Position = UDim2.fromOffset(5, 4)
		indentIcon.Size = UDim2.fromOffset(12, 12)
		indentIcon.Parent = switchFrame
		toggleButton.Position = UDim2.fromOffset(22, 0)
	end

	if tooltip then
		local tooltipButton = Instance.new("ImageButton")
		tooltipButton.AutoButtonColor = false
		tooltipButton.BackgroundTransparency = 1
		tooltipButton.Image = "rbxassetid://10723415903"
		tooltipButton.ImageTransparency = 0.5
		tooltipButton.Position = UDim2.new(1, if settingsAction then -39 else -15, 0, 2.5)
		tooltipButton.Size = UDim2.fromOffset(15, 15)
		tooltipButton.Parent = switchFrame

		tooltipButton.Activated:Connect(function()
			local notify = notifications.Notify
			notify(title, tooltip)
		end)
	end

	if settingsAction then
		local leftOffset = if indent then 47 else 25
		local rightPadding = if tooltip then 43 else 24
		titleLabel.Position = UDim2.fromOffset(leftOffset, 0)
		titleLabel.Size = UDim2.new(1, -leftOffset - rightPadding, 0, 20)
		titleLabel.Parent = switchFrame

		local settingsButton = Instance.new("TextButton")
		settingsButton.AutoButtonColor = false
		settingsButton.BackgroundColor3 = theme.ObjectColor
		settingsButton.BackgroundTransparency = 0.35
		settingsButton.BorderSizePixel = 0
		settingsButton.Text = ""
		settingsButton.Position = UDim2.new(1, -13, 0, 0)
		settingsButton.Size = UDim2.fromOffset(20, 20)
		addCorner(settingsButton, 4)
		settingsButton.Parent = switchFrame

		local settingsIcon = Instance.new("ImageLabel")
		settingsIcon.BackgroundTransparency = 1
		settingsIcon.Image = theme.SettingsIcon
		settingsIcon.ImageColor3 = Color3.fromRGB(200, 200, 200)
		settingsIcon.Position = UDim2.fromOffset(3, 3)
		settingsIcon.Size = UDim2.fromOffset(14, 14)
		settingsIcon.Parent = settingsButton

		settingsButton.Activated:Connect(function()
			config.RunAction(settingsAction)
		end)

		settingsButton.MouseEnter:Connect(function()
			TweenService:Create(settingsButton, theme.Tween16, {
				BackgroundColor3 = theme.ObjectLightColor,
				BackgroundTransparency = 0,
			}):Play()
		end)

		settingsButton.MouseLeave:Connect(function()
			TweenService:Create(settingsButton, theme.Tween16, {
				BackgroundColor3 = theme.ObjectColor,
				BackgroundTransparency = 0.35,
			}):Play()
		end)
	end

	local function updateVisual()
		toggleButton.Text = if isEnabled then utf8.char(10003) else ""
	end
	updateVisual()

	local function validateEnable()
		if not options then
			return true
		end

		local errorMessage

		if options.Cannon and not state.cannon then
			errorMessage = "You must enable the red cannon"
		elseif options.Bee then

		elseif options.Group then
			local inGroup

			for _, groupId in getCache().Groups do
				if groupId == BSS_GROUP_ID then
					inGroup = true
					break
				end
			end

			if not inGroup then
				errorMessage = "You must join the bss group"
			end
		end

		if errorMessage then
			local notify = notifications.Notify
			notify(title, errorMessage, { Type = "warning" })
			return false
		end

		return true
	end

	local function setState(newValue, notifyChange)
		if isEnabled == newValue or newValue and notifyChange and not validateEnable() then
			return
		end

		isEnabled = newValue
		updateVisual()

		if notifyChange and onChanged then
			onChanged(settingId, isEnabled)
		end
	end

	toggleButton.Activated:Connect(function()
		local nextValue = not isEnabled
		if not checkConfirm or checkConfirm(nextValue) then
			setState(nextValue, true)
		end
	end)

	config.BindUpdate(switchFrame, settingId, function(value)
		if type(value) == "boolean" then
			setState(value)
		end
	end)

	visibilityController.Bind(switchFrame, options and options.ShowIf)
	switchFrame.Parent = parent
	return switchFrame
end
