-- @module Button: Styled action button with ripple effect, confirmation, and visibility binding
local config = Modules.ConfigManager()

local services = Modules.Services()
local textService = services.TextService
local tweenService = services.TweenService

local createConfirmation = Modules.ConfirmPrompt()
local uiVisibility = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addCorner = theme.AddCorner

local RIPPLE_IMAGE = "rbxassetid://266543268"
local buttonTemplate

return function(parent, text, actionName, options)
	if not buttonTemplate then
		local template = Instance.new("TextButton")
		buttonTemplate = template

		template.AutoButtonColor = false
		template.BorderSizePixel = 0
		template.ClipsDescendants = true
		template.Font = Enum.Font.GothamBold
		template.TextColor3 = Color3.new(1, 1, 1)
		template.TextSize = 13
		template.Size = UDim2.fromOffset(91, 20)
		addCorner(template, 4)
	end

	local button = buttonTemplate:Clone()
	theme.BindMainColor(button)
	button.Text = text

	local confirmPrompt = if options then options.Confirm else nil
	local confirmCallback = if confirmPrompt then createConfirmation(text, confirmPrompt) else nil

	local textWidth = textService:GetTextSize(text, 13, Enum.Font.GothamBold, Vector2.new(300, 0)).X + 20
	button.Size = UDim2.fromOffset(textWidth, 20)

	button.Activated:Connect(function()
		local ripple = Instance.new("ImageLabel")
		ripple.BackgroundTransparency = 1
		ripple.ImageTransparency = 0.5
		ripple.Image = RIPPLE_IMAGE
		ripple.Parent = button

		local mousePos = services.UserInputService:GetMouseLocation()
		ripple.Position = UDim2.fromOffset(mousePos.X - ripple.AbsolutePosition.X, mousePos.Y - ripple.AbsolutePosition.Y)

		local targetSize = button.AbsoluteSize.X * 1.5
		local tween = tweenService:Create(ripple, theme.Tween16, {
			Size = UDim2.fromOffset(targetSize, targetSize),
			Position = UDim2.new(0.5, -targetSize / 2, 0.5, -targetSize / 2),
			ImageTransparency = 1,
		})

		tween.Completed:Once(function()
			ripple:Destroy()
		end)
		tween:Play()

		if actionName and (not confirmCallback or confirmCallback()) then
			config.RunAction(actionName)
		end
	end)

	uiVisibility.Bind(button, options and options.ShowIf)
	button.Parent = parent
	return button
end
