-- @module UiLabel: Builds reactive text label controls with optional indentation and visibility binding
local config = Modules.ConfigManager()
local visibilityController = Modules.VisibilityController()
local theme = Modules.UiTheme()

local labelTemplate

return function(parent, text, settingId, options)
	if not labelTemplate then
		local label = Instance.new("TextLabel")
		labelTemplate = label

		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamMedium
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextSize = 13
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Size = UDim2.new(1, 0, 0, 17)
	end

	local label = labelTemplate:Clone()
	label.Text = text

	if settingId then
		config.GetEvents(settingId).Update = function(newText)
			if type(newText) == "string" then
				label.Text = newText
			end
		end
	end

	local container = label
	if options and options.Indent then
		container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.Size = label.Size

		local indentIcon = Instance.new("ImageLabel")
		indentIcon.BackgroundTransparency = 1
		indentIcon.Image = theme.IndentIcon
		indentIcon.Position = UDim2.fromOffset(5, 2.5)
		indentIcon.Size = UDim2.fromOffset(12, 12)
		indentIcon.Parent = container

		label.Position = UDim2.fromOffset(22, 0)
		label.Size = UDim2.new(1, -22, 1, 0)
		label.Parent = container
	end

	visibilityController.Bind(container, options and options.ShowIf)
	container.Parent = parent
	return label
end
