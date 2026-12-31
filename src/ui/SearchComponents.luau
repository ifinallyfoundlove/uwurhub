-- @module SearchComponents: Builds search input controls and clones search result row templates
local uiTheme = Modules.UiTheme()
local addCorner = uiTheme.AddCorner
local addPadding = uiTheme.AddPadding
local resultTemplate

local function createContents(parentContainer)
	local searchBox = Instance.new("TextBox")
	searchBox.BackgroundColor3 = uiTheme.ObjectColor
	searchBox.BorderSizePixel = 0
	searchBox.ClearTextOnFocus = false
	searchBox.Font = Enum.Font.GothamMedium
	searchBox.PlaceholderColor3 = Color3.fromRGB(200, 200, 200)
	searchBox.PlaceholderText = "Search"
	searchBox.TextColor3 = Color3.fromRGB(200, 200, 200)
	searchBox.TextSize = 13
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.Size = UDim2.new(1, -15, 0, 30)
	addCorner(searchBox, 4)
	addPadding(searchBox, { Left = 7 })
	searchBox.Parent = parentContainer

	local statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	statusLabel.TextSize = 13
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = "Search settings by name or section."
	statusLabel.Size = UDim2.new(1, -15, 0, 16)
	statusLabel.Parent = parentContainer

	return {
		TextBox = searchBox,
		TextLabel = statusLabel,
	}
end

local function cloneResult()
	if not resultTemplate then
		local rowButton = Instance.new("TextButton")
		rowButton.AutoButtonColor = false
		rowButton.BackgroundColor3 = uiTheme.FolderColor
		rowButton.BackgroundTransparency = 0
		rowButton.BorderSizePixel = 0
		rowButton.Text = ""
		rowButton.Size = UDim2.new(1, -15, 0, 48)
		addCorner(rowButton, 4)

		local selectionOutline = Instance.new("UIStroke")
		selectionOutline.Name = "SelectionOutline"
		selectionOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		selectionOutline.Thickness = 2
		selectionOutline.Enabled = false
		selectionOutline.Parent = rowButton

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "Title"
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = Enum.Font.GothamMedium
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.TextSize = 15
		titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Position = UDim2.fromOffset(10, 5)
		titleLabel.Size = UDim2.new(1, -190, 0, 18)
		titleLabel.Parent = rowButton

		local pathLabel = Instance.new("TextLabel")
		pathLabel.Name = "Path"
		pathLabel.BackgroundTransparency = 1
		pathLabel.Font = Enum.Font.Gotham
		pathLabel.TextColor3 = Color3.fromRGB(165, 165, 165)
		pathLabel.TextTransparency = 0.1
		pathLabel.TextSize = 13
		pathLabel.TextTruncate = Enum.TextTruncate.AtEnd
		pathLabel.TextXAlignment = Enum.TextXAlignment.Left
		pathLabel.Position = UDim2.fromOffset(10, 25)
		pathLabel.Size = UDim2.new(1, -190, 0, 16)
		pathLabel.Parent = rowButton

		local valueLabel = Instance.new("TextLabel")
		valueLabel.Name = "Value"
		valueLabel.BackgroundColor3 = uiTheme.ObjectLightColor
		valueLabel.BorderSizePixel = 0
		valueLabel.Font = Enum.Font.GothamMedium
		valueLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		valueLabel.TextSize = 14
		valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
		valueLabel.Position = UDim2.new(1, -182, 0.25, 0)
		valueLabel.Size = UDim2.new(0, 146, 0.5, 0)
		addCorner(valueLabel, 4)
		valueLabel.Parent = rowButton

		local backButton = Instance.new("TextButton")
		backButton.Name = "Back"
		backButton.AutoButtonColor = false
		backButton.BackgroundTransparency = 1
		backButton.Text = ""
		backButton.Position = UDim2.new(1, -26, 0.5, -8)
		backButton.Size = UDim2.fromOffset(16, 16)
		backButton.Parent = rowButton

		for strokeIndex = 1, 2 do
			local stroke = Instance.new("Frame")
			stroke.Name = "Stroke"
			stroke.AnchorPoint = Vector2.new(0.5, 0.5)
			stroke.BackgroundColor3 = Color3.fromRGB(165, 170, 178)
			stroke.BorderSizePixel = 0
			stroke.Rotation = if strokeIndex == 1 then 231 else 129
			stroke.Position = UDim2.fromOffset(8, if strokeIndex == 1 then 6 else 10)
			stroke.Size = UDim2.fromOffset(6, 1)
			stroke.Parent = backButton
		end

		resultTemplate = rowButton
	end

	return resultTemplate:Clone()
end

return {
	CreateContents = createContents,
	CloneResult = cloneResult,
}
