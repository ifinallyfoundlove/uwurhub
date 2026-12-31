-- @module UiToggleButton: Creates a draggable top-bar button that toggles menu GUI visibility
local uiTheme = Modules.UiTheme()

return function(screenGui, mainFrame)
	local toggleButton = Instance.new("ImageButton")
	toggleButton.BackgroundTransparency = 1
	toggleButton.Image = "rbxasset://textures/ui/TopBar/iconBase.png"
	toggleButton.Position = UDim2.new(0.5, -22, 0, 12)
	toggleButton.Size = UDim2.fromOffset(44, 44)
	toggleButton.Visible = false
	uiTheme.AddCorner(toggleButton, 6)

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = "rbxassetid://120901539385431"
	icon.Position = UDim2.fromOffset(8, 8)
	icon.Size = UDim2.fromOffset(28, 28)
	icon.Parent = toggleButton

	local dragDetector = Instance.new("UIDragDetector")
	dragDetector.Parent = toggleButton

	local dragStartPos
	local hiddenObjects = {}

	local function showMenu()
		for _, guiObject in hiddenObjects do
			guiObject.Visible = true
		end

		table.clear(hiddenObjects)
		mainFrame.Visible = true
	end

	local function hideMenu()
		for _, child in screenGui:GetChildren() do
			if child:IsA("GuiObject") and child ~= toggleButton and child.Visible then
				child.Visible = false
				table.insert(hiddenObjects, child)
			end
		end
	end

	dragDetector.DragStart:Connect(function(startPos)
		dragStartPos = startPos
	end)

	dragDetector.DragEnd:Connect(function(endPos)
		if dragStartPos and (endPos - dragStartPos).Magnitude < 4 then
			if mainFrame.Visible then
				hideMenu()
			else
				showMenu()
			end
		end

		dragStartPos = nil
	end)

	toggleButton.Parent = screenGui

	return function(isVisible)
		if toggleButton.Visible and not isVisible then
			showMenu()
		end

		toggleButton.Visible = isVisible
	end
end
