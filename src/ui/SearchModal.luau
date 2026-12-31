-- @module SearchModal: Creates a resizable modal window with a search bar and scrolling list
local services = Modules.Services()
local guiService = services.GuiService

local uiTheme = Modules.UiTheme()
local addCorner = uiTheme.AddCorner
local addPadding = uiTheme.AddPadding
local addListLayout = uiTheme.AddListLayout

local makeResizableWindow = Modules.ResizableWindow()
local createBarButton = Modules.BarButton()

local modalMargin = 8
local modalTemplate

local function createModalInstance()
	if not modalTemplate then
		local modalFrame = Instance.new("Frame")
		modalFrame.Name = "Modal"
		modalFrame.Active = true
		modalFrame.BackgroundColor3 = uiTheme.ModalBackgroundColor
		modalFrame.BorderSizePixel = 0
		modalFrame.ClipsDescendants = true
		addCorner(modalFrame, 4)

		local scrollingFrame = Instance.new("ScrollingFrame")
		scrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scrollingFrame.BackgroundTransparency = 1
		scrollingFrame.BorderSizePixel = 0
		scrollingFrame.CanvasSize = UDim2.new()
		scrollingFrame.ScrollBarThickness = 6
		scrollingFrame.ScrollingDirection = Enum.ScrollingDirection.Y
		scrollingFrame.Size = UDim2.fromScale(1, 1)

		local listLayout = addListLayout(scrollingFrame, 4)
		listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

		addPadding(scrollingFrame, { Left = 10, Right = 10, Top = 35, Bottom = 10 })
		scrollingFrame.Parent = modalFrame

		local searchBox = Instance.new("TextBox")
		searchBox.BackgroundColor3 = uiTheme.ObjectColor
		searchBox.BorderSizePixel = 0
		searchBox.ClearTextOnFocus = true
		searchBox.Font = Enum.Font.GothamBold
		searchBox.TextColor3 = Color3.new(1, 1, 1)
		searchBox.TextSize = 13
		searchBox.PlaceholderText = "Search"
		searchBox.Text = ""
		searchBox.Size = UDim2.fromOffset(150, 20)
		addCorner(searchBox, 4)
		addPadding(searchBox, { Bottom = 4 })
		searchBox.Parent = scrollingFrame

		modalTemplate = modalFrame
	end

	return modalTemplate:Clone()
end

return function(container, anchorElement, titleText, minSize)
	local modalFrame = createModalInstance()
	local scrollingFrame = modalFrame.ScrollingFrame
	minSize = minSize or Vector2.new(300, 200)

	local initialSize = Vector2.new(minSize.X, if anchorElement then anchorElement.AbsoluteSize.Y else 520)
	local window = makeResizableWindow(modalFrame, titleText, container, initialSize, minSize)
	local windowWidth = window.GetExpandedSize().X

	local containerSize = container.AbsoluteSize
	local posX = if anchorElement then anchorElement.AbsolutePosition.X + anchorElement.AbsoluteSize.X + modalMargin else modalMargin

	if posX + windowWidth > containerSize.X then
		posX = math.max(8, containerSize.X - windowWidth - modalMargin)
	end

	local posY = if anchorElement then anchorElement.AbsolutePosition.Y + guiService:GetGuiInset().Y else modalMargin
	modalFrame.Position = UDim2.fromOffset(posX, posY)
	modalFrame.Parent = container

	local closeButton = createBarButton(window.Bar, "Close", UDim2.new(1, -90, 0, 3.5))
	closeButton.Activated:Once(function()
		modalFrame:Destroy()
	end)

	return {
		Instance = modalFrame,
		Box = scrollingFrame,
		Bar = window.Bar,
	}
end
