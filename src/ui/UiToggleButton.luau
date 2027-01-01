-- @module UiToggleButton: Creates a draggable top-bar button using the uwurhub mascot icon to toggle menu visibility
local uiTheme = Modules.UiTheme()
local FALLBACK_ICON = "rbxassetid://120901539385431"
local MASCOT_URL = "https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/icon.png"
local MASCOT_DIR = "uwurhub"
local MASCOT_PATH = "uwurhub/icon.png"
local PNG_MAGIC = "\137PNG\r\n\26\n"

local function isValidPng(data)
	return type(data) == "string" and #data > 64 and data:sub(1, 8) == PNG_MAGIC
end

local function loadMascotAsset()
	local customAsset = getcustomasset or getsynasset
	if not customAsset then
		return nil, "no getcustomasset"
	end

	local hasValidFile = false
	if isfile and isfile(MASCOT_PATH) then
		if readfile then
			local okRead, existing = pcall(readfile, MASCOT_PATH)
			hasValidFile = okRead and isValidPng(existing)
		else
			hasValidFile = true
		end
	end

	if not hasValidFile and writefile then
		local httpRequest = request or http_request
		local body
		if httpRequest then
			local ok, res = pcall(httpRequest, { Url = MASCOT_URL, Method = "GET" })
			if ok and res and (res.Success or res.StatusCode == 200) and isValidPng(res.Body) then
				body = res.Body
			end
		end
		if not body then
			local ok, data = pcall(game.HttpGet, game, MASCOT_URL, true)
			if ok and isValidPng(data) then
				body = data
			end
		end
		if body then
			local okWrite = pcall(function()
				if isfolder and makefolder and not isfolder(MASCOT_DIR) then
					makefolder(MASCOT_DIR)
				end
				writefile(MASCOT_PATH, body)
			end)
			hasValidFile = okWrite and (not isfile or isfile(MASCOT_PATH))
		else
			return nil, "download failed or invalid PNG"
		end
	end

	if hasValidFile then
		local okAsset, asset = pcall(customAsset, MASCOT_PATH)
		if okAsset and type(asset) == "string" and asset ~= "" then
			return asset, nil
		end
		return nil, `getcustomasset failed: {tostring(asset)}`
	end

	return nil, "no valid icon file"
end

return function(screenGui, mainFrame)
	local toggleButton = Instance.new("ImageButton")
	toggleButton.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
	toggleButton.BackgroundTransparency = 0.2
	toggleButton.Image = ""
	toggleButton.Position = UDim2.new(0.5, -22, 0, 12)
	toggleButton.Size = UDim2.fromOffset(44, 44)
	toggleButton.ZIndex = 10
	toggleButton.Visible = false
	uiTheme.AddCorner(toggleButton, 22)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.75
	stroke.Thickness = 1
	stroke.Parent = toggleButton

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = FALLBACK_ICON
	icon.ScaleType = Enum.ScaleType.Crop
	icon.Position = UDim2.fromOffset(3, 3)
	icon.Size = UDim2.fromOffset(38, 38)
	icon.ZIndex = toggleButton.ZIndex + 1
	uiTheme.AddCorner(icon, 19)
	icon.Parent = toggleButton

	task.spawn(function()
		local mascotAsset, err = loadMascotAsset()
		if not icon.Parent then
			return
		end
		if not mascotAsset then
			warn("[uwurhub] mascot icon unavailable:", err)
			return
		end

		icon.Image = mascotAsset
		local deadline = os.clock() + 3
		while icon.Parent and not icon.IsLoaded and os.clock() < deadline do
			task.wait(0.1)
		end

		if icon.Parent and not icon.IsLoaded then
			warn("[uwurhub] mascot asset did not load, reverting to fallback:", mascotAsset)
			icon.Image = FALLBACK_ICON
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
