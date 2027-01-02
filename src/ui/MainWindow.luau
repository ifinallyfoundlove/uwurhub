-- @module MainWindow: Creates the main Atlas ScreenGui window, tab sidebar, console, search overlay, and keybinds
local state = Modules.SessionState()
local connections = Modules.ConnectionManager()

local services = Modules.Services()
local coreGui = services.CoreGui
local userInputService = services.UserInputService
local waitWhile = services.WaitWhile

local theme = Modules.UiTheme()
local addCorner = theme.AddCorner
local addPadding = theme.AddPadding
local addListLayout = theme.AddListLayout

local createBarButton = Modules.BarButton()
local createNotifier = Modules.NotificationManager()
local createConsole = Modules.ConsoleWindow()
local createSearchOverlay = Modules.UiSearch()
local createMobileToggle = Modules.UiToggleButton()

local createWindowFrame = Modules.ResizableWindow()
local buildTabs = Modules.UiBuilder()

return function(defaultTitle)
	if _G.uwurhub then
		_G.uwurhub:Destroy()

		waitWhile(function()
			return _G.uwurhub ~= nil
		end, 3)
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.DisplayOrder = -1
	screenGui.ScreenInsets = Enum.ScreenInsets.None
	screenGui.Parent = if gethui then gethui() else coreGui
	_G.uwurhub = screenGui

	local isDesktop = screenGui.AbsoluteSize.X >= 850 and screenGui.AbsoluteSize.Y >= 500
	state.Desktop = isDesktop

	local initialSize = if isDesktop then Vector2.new(750, 407) else Vector2.new(450, 280)
	local tabs = {}

	local mainFrame = Instance.new("Frame")
	mainFrame.Active = true
	mainFrame.BackgroundColor3 = theme.BackgroundColor
	mainFrame.BorderSizePixel = 0
	mainFrame.ClipsDescendants = true
	addCorner(mainFrame, 5)
	mainFrame.Parent = screenGui

	local sidebarFrame = Instance.new("Frame")
	sidebarFrame.BackgroundColor3 = theme.TabsBackColor
	sidebarFrame.BorderSizePixel = 0
	sidebarFrame.Position = UDim2.fromOffset(0, 25)
	sidebarFrame.Size = UDim2.new(0, 90, 1, -25)
	addCorner(sidebarFrame, 5)
	sidebarFrame.Parent = mainFrame

	local tabButtonsFrame = Instance.new("ScrollingFrame")
	tabButtonsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tabButtonsFrame.BackgroundTransparency = 1
	tabButtonsFrame.BorderSizePixel = 0
	tabButtonsFrame.CanvasSize = UDim2.new()
	tabButtonsFrame.ScrollBarThickness = 0
	tabButtonsFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	tabButtonsFrame.Position = UDim2.fromOffset(5, 5)
	tabButtonsFrame.Size = UDim2.new(1, -5, 1, -10)
	addPadding(tabButtonsFrame, { Right = 10, Bottom = 10 })
	addListLayout(tabButtonsFrame, 4)
	tabButtonsFrame.Parent = sidebarFrame

	local function onSizeChanged(newSize)
		local isDesktopLayout = newSize.X >= 700 and newSize.Y >= 350

		if isDesktopLayout ~= state.Desktop then
			state.Desktop = isDesktopLayout

			local selectedTab = state.SelectedTab
			local activeTab = if selectedTab then tabs[selectedTab.Index] else nil

			if activeTab then
				activeTab.SetLayout(isDesktopLayout)
			end
		end
	end

	local windowFrame = createWindowFrame(mainFrame, defaultTitle, screenGui, initialSize, Vector2.new(450, 280), {
		OnSizeChanged = onSizeChanged,
	})

	local titleBar = windowFrame.Bar
	local titleLabel = titleBar.TextLabel

	local function setTitle(newTitle)
		local trimmedTitle = if newTitle and newTitle:match("%S") then newTitle else nil
		titleLabel.Text = trimmedTitle or defaultTitle
	end

	mainFrame.Position = theme.CenteredPosition(screenGui.AbsoluteSize, windowFrame.GetExpandedSize())
	local setMobileToggle = createMobileToggle(screenGui, mainFrame)

	state.Notify = createNotifier(screenGui)
	local searchOverlay

	local console = createConsole(screenGui, mainFrame)
	local consoleButton = createBarButton(titleBar, "Console", UDim2.new(1, -90, 0.1, 0))
	consoleButton.Activated:Connect(console.Toggle)
	state.Console = console

	connections.Add("keybinds", userInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Semicolon then
			if userInputService:GetFocusedTextBox() then
				return
			end

			mainFrame.Visible = not mainFrame.Visible
			return
		end

		if searchOverlay then
			if input.KeyCode == Enum.KeyCode.Escape and searchOverlay.IsOpen() then
				searchOverlay.Close()
				return
			end

			if input.KeyCode == Enum.KeyCode.F and (
				userInputService:IsKeyDown(Enum.KeyCode.LeftControl)
				or userInputService:IsKeyDown(Enum.KeyCode.RightControl)
			) then
				local focusedTextBox = userInputService:GetFocusedTextBox()
				if not focusedTextBox or focusedTextBox == searchOverlay.TextBox then
					mainFrame.Visible = true
					windowFrame.SetCollapsed(false)
					searchOverlay.Toggle()
				end
			end
		end
	end))

	local load = function(windowHandle, tabConfigs)
		searchOverlay = createSearchOverlay(windowHandle)
		local searchButton = createBarButton(titleBar, "Search", UDim2.new(1, -155, 0.1, 0))
		searchButton.Activated:Connect(searchOverlay.Toggle)

		local reexecuteButton = createBarButton(titleBar, "Re-Execute", UDim2.new(1, -236, 0.1, 0))
		reexecuteButton.Size = UDim2.new(0, 76, 0.8, 0)

		local isReexecuting = false
		reexecuteButton.Activated:Connect(function()
			if isReexecuting then
				return
			end
			isReexecuting = true

			local notify = state.Notify
			if notify then
				notify("uwurhub", "Downloading latest version...")
			end

			task.spawn(function()
				local reqFn = request or http_request
				local function fetchUrl(targetUrl)
					if reqFn then
						local ok, res = pcall(reqFn, {
							Url = targetUrl,
							Method = "GET",
							Headers = {
								["Cache-Control"] = "no-cache",
								["Accept"] = "application/vnd.github+json",
							},
						})
						if ok and type(res) == "table" and (res.Success or res.StatusCode == 200) and type(res.Body) == "string" and #res.Body > 0 then
							return res.Body
						end
					end
					local ok, body = pcall(game.HttpGet, game, targetUrl, true)
					if ok and type(body) == "string" and #body > 0 then
						return body
					end
					return nil
				end

				-- Resolve latest commit SHA so raw.githubusercontent.com never serves a 5-min cached /main/ build
				local ref = "main"
				local commitJson = fetchUrl(`https://api.github.com/repos/ifinallyfoundlove/uwurhub/commits/main?t={os.time()}`)
				if commitJson then
					local sha = string.match(commitJson, '"sha"%s*:%s*"([0-9a-f]+)"')
					if sha and #sha >= 7 then
						ref = sha
					end
				end

				local url = `https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/{ref}/dist/script_readable.luau?t={os.time()}`
				local source = fetchUrl(url)
				if not source or #source <= 1000 then
					source = nil
				end

				if not source then
					isReexecuting = false
					if notify then
						notify("uwurhub", "Failed to download latest script from GitHub.", { Type = "error" })
					end
					return
				end

				local chunk, compileErr = loadstring(source)
				if not chunk then
					isReexecuting = false
					if notify then
						notify("uwurhub", `Compile error: {tostring(compileErr)}`, { Type = "error" })
					end
					return
				end

				task.spawn(function()
					if setthreadidentity then
						pcall(setthreadidentity, 8)
					end
					chunk()
				end)
			end)
		end)

		local searchItems = buildTabs(windowHandle, tabConfigs)
		searchOverlay.SetItems(searchItems)
	end

	return {
		Screen = screenGui,
		Main = mainFrame,
		TabButtons = tabButtonsFrame,
		Tabs = tabs,

		SetTitle = setTitle,
		SetMobileToggle = setMobileToggle,
		Load = load,
	}
end
