-- @module BarButton: Creates styled header action buttons for window title bars
local uiTheme = Modules.UiTheme()
local buttonTemplate

return function(parent, text, position)
	if not buttonTemplate then
		local button = Instance.new("TextButton")
		buttonTemplate = button

		button.AutoButtonColor = true
		button.BackgroundColor3 = uiTheme.ObjectColor
		button.BackgroundTransparency = 0.35
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextColor3 = Color3.new(1, 1, 1)
		button.TextSize = 12
		button.Size = UDim2.new(0, 60, 0.8, 0)
		uiTheme.AddCorner(button, 4)
	end

	local button = buttonTemplate:Clone()
	button.Text = text
	button.Position = position
	button.Parent = parent
	return button
end
