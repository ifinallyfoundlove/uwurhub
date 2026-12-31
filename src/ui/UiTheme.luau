-- @module UiTheme: Defines UI theme colors, icons, TweenInfo presets, and layout/color-binding helpers
local indicatorIcon = "https://www.roblox.com/Thumbs/Asset.ashx?width=420&height=420&assetId=4731371541"
local settingsIcon = "rbxassetid://10734950309"
local indentIcon = "rbxassetid://10709812485"

local mainColor = Color3.fromRGB(41, 74, 122)
local originalColor = mainColor

local backgroundColor = Color3.fromRGB(21, 22, 23)
local modalBackgroundColor = Color3.fromRGB(27, 27, 29)
local tabsBackColor = Color3.fromRGB(30, 30, 30)
local modalTabsBackColor = Color3.fromRGB(33, 33, 33)
local folderColor = Color3.fromRGB(42, 42, 42)
local objectColor = Color3.fromRGB(52, 53, 56)
local objectLightColor = Color3.fromRGB(65, 67, 71)

local function addCorner(parent, radius)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
	return uiCorner
end

local function addListLayout(parent, padding)
	local uiListLayout = Instance.new("UIListLayout")
	uiListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	uiListLayout.Padding = UDim.new(0, padding)
	uiListLayout.Parent = parent
	return uiListLayout
end

local function addPadding(parent, paddingConfig)
	local uiPadding = Instance.new("UIPadding")
	if paddingConfig.Top then uiPadding.PaddingTop = UDim.new(0, paddingConfig.Top) end
	if paddingConfig.Bottom then uiPadding.PaddingBottom = UDim.new(0, paddingConfig.Bottom) end
	if paddingConfig.Left then uiPadding.PaddingLeft = UDim.new(0, paddingConfig.Left) end
	if paddingConfig.Right then uiPadding.PaddingRight = UDim.new(0, paddingConfig.Right) end
	uiPadding.Parent = parent
	return uiPadding
end

local function centeredPosition(containerSize, targetSize)
	return UDim2.fromOffset(
		math.max(8, (containerSize.X - targetSize.X) / 2),
		math.max(8, (containerSize.Y - targetSize.Y) / 2)
	)
end

local boundMainColorObjects = setmetatable({}, { __mode = "k" })

local function bindMainColor(instance)
	instance.BackgroundColor3 = mainColor
	boundMainColorObjects[instance] = true

	instance.Destroying:Once(function()
		boundMainColorObjects[instance] = nil
	end)
end

local function setMainColor(newColor)
	if newColor ~= mainColor then
		mainColor = newColor

		for instance in boundMainColorObjects do
			instance.BackgroundColor3 = newColor
		end
	end
end

return {
	Indicator = indicatorIcon,
	SettingsIcon = settingsIcon,
	IndentIcon = indentIcon,

	OriginalColor = originalColor,
	BackgroundColor = backgroundColor,
	ModalBackgroundColor = modalBackgroundColor,
	TabsBackColor = tabsBackColor,
	ModalTabsBackColor = modalTabsBackColor,
	FolderColor = folderColor,
	ObjectColor = objectColor,
	ObjectLightColor = objectLightColor,

	MainColor = function()
		return mainColor
	end,

	SetMainColor = setMainColor,
	BindMainColor = bindMainColor,

	AddCorner = addCorner,
	AddListLayout = addListLayout,
	AddPadding = addPadding,
	CenteredPosition = centeredPosition,

	Tween08 = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween10 = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween12 = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Tween16 = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	LayoutTween = TweenInfo.new(0.08, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
}
