-- @module Folder: Collapsible UI folder container with dynamic height tracking and filtering
local app = Modules.SessionState()

local services = Modules.Services()
local tweenService = services.TweenService

local uiVisibility = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addCorner = theme.AddCorner
local addPadding = theme.AddPadding
local addListLayout = theme.AddListLayout

local folderTemplate
local function createFolderTemplate()
	if not folderTemplate then
		local rootFrame = Instance.new("Frame")
		folderTemplate = rootFrame

		rootFrame.BackgroundColor3 = theme.TabsBackColor
		rootFrame.BackgroundTransparency = 1
		rootFrame.BorderSizePixel = 0
		rootFrame.ClipsDescendants = true
		rootFrame.Size = UDim2.new(1, 0, 0, 23)
		addCorner(rootFrame, 4)

		local headerButton = Instance.new("TextButton")
		headerButton.AutoButtonColor = false
		headerButton.BackgroundColor3 = theme.FolderColor
		headerButton.BorderSizePixel = 0
		headerButton.ClipsDescendants = true
		headerButton.Text = ""
		headerButton.Size = UDim2.new(1, 0, 0, 23)
		addCorner(headerButton, 4)
		headerButton.Parent = rootFrame

		local titleLabel = Instance.new("TextLabel")
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = Enum.Font.GothamBold
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.TextSize = 13
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		titleLabel.Position = UDim2.fromOffset(9, 0)
		titleLabel.Size = UDim2.new(1, -38, 1, 0)
		titleLabel.Parent = headerButton

		local arrowIcon = Instance.new("ImageLabel")
		arrowIcon.BackgroundTransparency = 1
		arrowIcon.Image = theme.Indicator
		arrowIcon.Rotation = 180
		arrowIcon.Position = UDim2.new(1, -25, 0, 1)
		arrowIcon.Size = UDim2.fromOffset(20, 20)
		arrowIcon.Parent = headerButton

		local boxFrame = Instance.new("Frame")
		boxFrame.Name = "Box"
		boxFrame.BackgroundTransparency = 1
		boxFrame.ClipsDescendants = true
		boxFrame.Position = UDim2.fromOffset(0, 21)
		boxFrame.Size = UDim2.new(1, 0, 1, -21)
		boxFrame.Visible = false
		addCorner(boxFrame, 4)
		addListLayout(boxFrame, 4)
		addPadding(boxFrame, { Top = 12, Left = 12 })
		boxFrame.Parent = rootFrame
	end

	return folderTemplate:Clone()
end

return function(
	tab,
	title,
	leftParent,
	rightParent,
	options
)
	local folderFrame = createFolderTemplate()
	local box = folderFrame.Box
	local padding = box.UIPadding
	local listLayout = box.UIListLayout

	local headerButton = folderFrame.TextButton
	local headerCorner = headerButton.UICorner
	local arrowIcon = headerButton.ImageLabel

	local useRightColumn = if options then options.Right else nil
	local defaultOpen = if options then options.Enabled else nil
	local defaultOpenDesktop = if options then options.Enabled_D else nil

	headerButton.TextLabel.Text = title
	folderFrame.Parent = if app.Desktop and useRightColumn then rightParent else leftParent

	local isOpen = false
	local childHeightOverrides = {}
	setmetatable(childHeightOverrides, { __mode = "k" })

	local function tweenHeight(targetHeight, isClosing)
		local tween = tweenService:Create(folderFrame, theme.LayoutTween, {
			Size = UDim2.new(1, 0, 0, targetHeight),
			BackgroundTransparency = if isClosing then 1 else 0,
		})

		if isClosing then
			tween.Completed:Once(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and not isOpen then
					box.Visible = false
					headerCorner.BottomLeftRadius = UDim.new(0, 4)
					headerCorner.BottomRightRadius = UDim.new(0, 4)
				end
			end)
		end

		tween:Play()
	end

	local scheduleResize

	local tracker = uiVisibility.Track(box, function()
		scheduleResize()
	end)

	local function computeContentHeight()
		local totalHeight = 31 + padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		local visibleCount = 0

		for _, child in box:GetChildren() do
			if child:IsA("GuiObject") then
				local targetHeight = tracker.GetTargetHeight(child)
				if targetHeight ~= nil then
					totalHeight += childHeightOverrides[child] or targetHeight
					visibleCount += 1
				end
			end
		end

		if visibleCount > 1 then
			totalHeight += (visibleCount - 1) * listLayout.Padding.Offset
		end

		return totalHeight
	end

	local resizeScheduled = false

	scheduleResize = function()
		if resizeScheduled then
			return
		end
		resizeScheduled = true

		task.defer(function()
			resizeScheduled = false

			if isOpen and folderFrame.Parent then
				local targetHeight = computeContentHeight()
				tracker.ApplyPending(true)
				tweenHeight(targetHeight)
			else
				tracker.ApplyPending(false)
			end
		end)
	end

	local function setChildHeight(child, height)
		tracker.FinishTransition(child)
		childHeightOverrides[child] = height
		scheduleResize()
	end

	local function setLayout(_)
		folderFrame.Parent = if app.Desktop and useRightColumn then rightParent else leftParent
	end

	local function setOpen(open)
		if isOpen == open then
			return
		end
		isOpen = open

		if open then
			box.Visible = true
			headerCorner.BottomLeftRadius = UDim.new(0, 0)
			headerCorner.BottomRightRadius = UDim.new(0, 0)
		end

		tweenHeight(if open then computeContentHeight() else 23, not open)

		tweenService:Create(arrowIcon, theme.Tween08, {
			Rotation = if open then 90 else 180,
		}):Play()
	end

	headerButton.Activated:Connect(function()
		setOpen(not isOpen)
	end)

	if defaultOpen or defaultOpenDesktop and app.Desktop then
		setOpen(true)
	end

	local isUnavailable = false
	local isFiltered = false
	local availabilityCallback

	local function onAvailabilityChanged(callback)
		availabilityCallback = callback
	end

	local function isHidden()
		return isUnavailable
	end

	local function setFiltered(filtered)
		isFiltered = filtered
		folderFrame.Visible = not isUnavailable and not isFiltered
	end

	uiVisibility.Bind(folderFrame, options and options.ShowIf, function(isAvailable)
		local changed = isUnavailable == isAvailable
		isUnavailable = not isAvailable
		folderFrame.Visible = not isUnavailable and not isFiltered

		if changed and availabilityCallback then
			availabilityCallback()
		end
	end)

	local folderController = {
		Instance = folderFrame,
		Box = box,
		IsHidden = isHidden,
		OnAvailabilityChanged = onAvailabilityChanged,
		SetFiltered = setFiltered,
		SetLayout = setLayout,
		SetOpen = setOpen,
		SetChildHeight = setChildHeight,
		RefreshHeight = scheduleResize,
	}

	if tab then
		table.insert(tab.Folders, folderController)
	end
	return folderController
end
