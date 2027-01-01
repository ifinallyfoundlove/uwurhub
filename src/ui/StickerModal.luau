-- @module StickerModal: Searchable and filterable modal grid for selecting stacker or discard stickers
local Config = Modules.ConfigManager()
local GameBridge = Modules.GameBridge()
local StickerTypes = GameBridge.StickerTypes

local Theme = Modules.UiTheme()
local createModal = Modules.SearchModal()
local createDropdown = Modules.Dropdown()

local Services = Modules.Services()
local TextService = Services.TextService
local TweenService = Services.TweenService
local GuiService = Services.GuiService

local TOOLTIP_OFFSET = 4
local DEFAULT_ICON_SIZE = UDim2.fromScale(1, 1)
local HOVER_ICON_SIZE = UDim2.fromScale(1.3, 1.3)
local modalCounter = 0
local openModals = {}

return function(uiContext, mode)
	local existingModal = openModals[mode]
	if existingModal then
		existingModal:Destroy()
		openModals[mode] = nil
		return
	end

	local isStacker = mode == "stacker"
	local configKey = if isStacker then "stacker_stickers" else "discard_stickers"

	local screen = uiContext.Screen
	local modal = createModal(screen, uiContext.Main, if isStacker then "Stacker Stickers" else "Discard Stickers")
	openModals[mode] = modal.Instance

	local box = modal.Box
	local searchBox = box.TextBox

	local stickerNames = {}
	for stickerName, stickerInfo in StickerTypes do
		if
			stickerInfo.CosmeticType == "Sticker"
			and not (stickerInfo.Test or stickerInfo.System or stickerInfo.HiddenFromIndex)
			and not string.find(stickerName, "Star Sign", 1, true)
			and (not isStacker or stickerInfo.StackBuffDesc)
		then
			table.insert(stickerNames, stickerName)
		end
	end

	table.sort(stickerNames, function(leftName, rightName)
		local leftSort = StickerTypes[leftName].SortID or math.huge
		local rightSort = StickerTypes[rightName].SortID or math.huge
		return if leftSort == rightSort then leftName < rightName else leftSort < rightSort
	end)

	local gridContainer = Instance.new("Frame")
	gridContainer.AutomaticSize = Enum.AutomaticSize.XY
	gridContainer.BackgroundTransparency = 1
	gridContainer.LayoutOrder = 2
	gridContainer.Parent = box

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(52, 52)
	gridLayout.CellPadding = UDim2.fromOffset(4, 4)
	gridLayout.FillDirectionMaxCells = 20
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridContainer

	local tooltipLabel = Instance.new("TextLabel")
	tooltipLabel.BackgroundColor3 = Color3.fromRGB(1, 1, 1)
	tooltipLabel.BackgroundTransparency = 0.3
	tooltipLabel.BorderSizePixel = 0
	tooltipLabel.Font = Enum.Font.Highway
	tooltipLabel.TextColor3 = Color3.new(1, 1, 1)
	tooltipLabel.TextSize = 20
	tooltipLabel.TextWrapped = true
	tooltipLabel.Visible = false
	tooltipLabel.ZIndex = 10
	Theme.AddCorner(tooltipLabel, 4)
	Theme.AddPadding(tooltipLabel, { Left = 5, Right = 5, Top = 3, Bottom = 3 })
	tooltipLabel.Parent = screen

	local function hideTooltip(entry)
		TweenService:Create(entry.Icon, Theme.Tween10, { Size = DEFAULT_ICON_SIZE }):Play()
		tooltipLabel.Visible = false
	end

	local function showTooltip(entry)
		TweenService:Create(entry.Icon, Theme.Tween16, {
			Size = HOVER_ICON_SIZE,
		}):Play()

		local tooltipText = if entry.Buff then `{entry.Name}\n{entry.Buff}` else entry.Name
		local textSize = TextService:GetTextSize(tooltipText, tooltipLabel.TextSize, tooltipLabel.Font, Vector2.new(500, 200))
		tooltipLabel.Size = UDim2.fromOffset(textSize.X + 10, textSize.Y + 6)

		local button = entry.Button
		local guiInset = GuiService:GetGuiInset()
		local absPos = button.AbsolutePosition + guiInset

		tooltipLabel.Position = UDim2.fromOffset(
			absPos.X + button.AbsoluteSize.X / 2 - tooltipLabel.Size.X.Offset / 2,
			absPos.Y - tooltipLabel.Size.Y.Offset - TOOLTIP_OFFSET
		)

		tooltipLabel.Text = tooltipText
		tooltipLabel.Visible = true
	end

	local stickerEntries = {}
	local selectedFilter = "All"

	local function refreshGrid()
		local selectedMap = Config.Values[configKey]
		if type(selectedMap) ~= "table" then
			return
		end

		local query = string.lower(searchBox.Text)
		local okCache, cache = pcall(GameBridge.Cache)
		local stack = if okCache and type(cache) == "table" and type(cache.Stickers) == "table" then cache.Stickers.Stack else nil
		local stacked = if type(stack) == "table" and type(stack.IDs) == "table" then stack.IDs else {}

		for _, entry in stickerEntries do
			local isEnabled = selectedMap[entry.Name] == true
			local matchesSearch = string.find(entry.SearchName, query, 1, true) ~= nil

			local isVisible = matchesSearch
				and (
					selectedFilter == "All"
					or selectedFilter == "Enabled" and isEnabled
					or selectedFilter == "Disabled" and not isEnabled
					or selectedFilter == "Not Stacked" and entry.Buff ~= nil and not table.find(stacked, entry.ID)
				)

			entry.Check.Visible = isEnabled
			entry.Button.Visible = isVisible
		end
	end

	modalCounter += 1
	local filterId = `sticker_modal_filter_{modalCounter}`

	local filters = { "All", "Enabled", "Disabled" }
	if isStacker then
		table.insert(filters, "Not Stacked")
	end

	createDropdown(box, "Filter", filterId, filters, selectedFilter, function(_, value)
		if type(value) == "string" then
			selectedFilter = value
			box.CanvasPosition = Vector2.zero
			refreshGrid()
		end
	end, { Width = 150 })

	for stickerName, stickerInfo in StickerTypes do
		if
			stickerInfo.CosmeticType ~= "Sticker"
			or stickerInfo.Test
			or stickerInfo.System
			or stickerInfo.HiddenFromIndex
			or string.find(stickerName, "Star Sign", 1, true)
			or (isStacker and not stickerInfo.StackBuffDesc)
		then
			continue
		end

		local button = Instance.new("ImageButton")
		button.BackgroundTransparency = 1
		button.LayoutOrder = stickerInfo.SortID

		local icon = Instance.new("ImageLabel")
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Image = stickerInfo.Image
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = DEFAULT_ICON_SIZE
		icon.Parent = button

		local checkLabel = Instance.new("TextLabel")
		checkLabel.AnchorPoint = Vector2.new(1, 1)
		checkLabel.BackgroundTransparency = 1
		checkLabel.TextScaled = true
		checkLabel.Text = "✅"
		checkLabel.Position = UDim2.fromScale(1, 1)
		checkLabel.Size = UDim2.fromScale(0.3, 0.3)
		checkLabel.Parent = button
		checkLabel.ZIndex = 2

		local entry = {
			Button = button,
			Icon = icon,
			Check = checkLabel,

			Name = stickerName,
			SearchName = string.lower(stickerName),
			Buff = stickerInfo.StackBuffDesc,
			ID = stickerInfo.ID,
		}

		stickerEntries[stickerName] = entry
		button.Parent = gridContainer

		button.MouseEnter:Connect(function()
			showTooltip(entry)
		end)

		button.MouseLeave:Connect(function()
			hideTooltip(entry)
		end)

		button.Activated:Connect(function()
			local currentMap = Config.Values[configKey]
			local nextMap = if type(currentMap) == "table" then table.clone(currentMap) else {}
			nextMap[stickerName] = not nextMap[stickerName] or nil
			Config.Set(configKey, nextMap)
		end)
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		box.CanvasPosition = Vector2.zero
		refreshGrid()
	end)

	local unsubscribe = Config.Subscribe(configKey, refreshGrid)
	refreshGrid()

	modal.Instance.Destroying:Once(function()
		openModals[mode] = nil
		unsubscribe()
		tooltipLabel:Destroy()
	end)
end
