-- @module UiToggleButton: Creates a draggable top-bar button using the uwurhub mascot icon to toggle menu visibility
local uiTheme = Modules.UiTheme()
local FALLBACK_ICON = "rbxassetid://120901539385431"
local MASCOT_URL = "https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/icon.png"
local MASCOT_DIR = "uwurhub"
local MASCOT_PATH = "uwurhub/icon.png"

local function loadMascotAsset()
	local customAsset = getcustomasset or getsynasset
	if not customAsset then
		return nil
	end

	local hasFile = isfile and isfile(MASCOT_PATH)
	if not hasFile and writefile then
		local httpRequest = request or http_request
		local body
		if httpRequest then
			local ok, res = pcall(httpRequest, { Url = MASCOT_URL, Method = "GET" })
			if ok and res and (res.Success or res.StatusCode == 200) and type(res.Body) == "string" and #res.Body > 0 then
				body = res.Body
			end
		end
		if not body then
			local ok, data = pcall(game.HttpGet, game, MASCOT_URL, true)
			if ok and type(data) == "string" and #data > 0 then
				body = data
			end
		end
		if body then
			pcall(function()
				if isfolder and makefolder and not isfolder(MASCOT_DIR) then
					makefolder(MASCOT_DIR)
				end
				writefile(MASCOT_PATH, body)
			end)
			hasFile = isfile and isfile(MASCOT_PATH)
		end
	end

	if hasFile then
		local okAsset, asset = pcall(customAsset, MASCOT_PATH)
		if okAsset and type(asset) == "string" and asset ~= "" then
			return asset
		end
	end

	return nil
end

return function(screenGui, mainFrame)
	local toggleButton = Instance.new("ImageButton")
	toggleButton.BackgroundTransparency = 1
	toggleButton.Image = "rbxasset://textures/ui/TopBar/iconBase.png"
	toggleButton.Position = UDim2.new(0.5, -22, 0, 12)
	toggleButton.Size = UDim2.fromOffset(44, 44)
	toggleButton.Visible = false
	uiTheme.AddCorner(toggleButton, 22)

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = FALLBACK_ICON
	icon.ScaleType = Enum.ScaleType.Crop
	icon.Position = UDim2.fromOffset(3, 3)
	icon.Size = UDim2.fromOffset(38, 38)
	uiTheme.AddCorner(icon, 19)
	icon.Parent = toggleButton

	task.spawn(function()
		local mascotAsset = loadMascotAsset()
		if mascotAsset and icon.Parent then
			icon.Image = mascotAsset
		end
	end)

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
