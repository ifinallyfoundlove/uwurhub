-- @module VisualSettings: Binds config listeners for theme color, entity/UI hiding, and low-graphics mode
local config = Modules.ConfigManager()
local onConfigChange = config.OnChange
local configState = config.State
local sessionState = Modules.SessionState()
local formatUtils = Modules.FormatUtils()
local hookedList = Modules.TrackedItemsStore().List
local connections = Modules.ConnectionManager()
local uiTheme = Modules.UiTheme()

local services = Modules.Services()
local playersService = services.Players
local localPlayer = services.LocalPlayer
local runService = services.RunService
local lightingService = services.Lighting

local gameClient = Modules.GameBridge()
local secureCall = gameClient.SecureCall
local localBeesScript = Modules.Services().ReplicatedStorage.LocalBees

local webSocket = Modules.WebSocketStub()
local setFlyingEntityHooks = Modules.FlyingEntityHooks()

onConfigChange("enable_websocket", webSocket.Connect)

onConfigChange("color", function(hexColor)
	if type(hexColor) == "string" then
		uiTheme.SetMainColor(Color3.fromHex(hexColor))
	end
end)

do
	onConfigChange("hide_bees", function(enabled)
		setFlyingEntityHooks(enabled)
		local localBeesModule = gameClient.LocalBees
		local updateAppearanceFn = localBeesModule.UpdateAppearance

		if enabled and not connections.Get("hide_bees") then
			local childAddedConn = workspace.Bees.ChildAdded:Connect(function(child)
				runService.Heartbeat:Wait()
				child:Destroy()
			end)

			workspace.Bees:ClearAllChildren()
			connections.Add("hide_bees", childAddedConn)

			if not isfunctionhooked(updateAppearanceFn) then
				hookfunction(updateAppearanceFn, function() end)
				hookedList[updateAppearanceFn] = true
			end
		elseif not enabled then
			connections.Disconnect("hide_bees")
			if isfunctionhooked(updateAppearanceFn) then
				restorefunction(updateAppearanceFn)
				hookedList[updateAppearanceFn] = nil

				for _, beeArray in secureCall(localBeesModule.GetOwnerBeeArrays, localBeesScript) do
					for _, bee in beeArray do
						if bee.Body and not bee.Body.Parent then
							secureCall(localBeesModule.CreateBody, localBeesScript, bee)
						end
					end
				end
			end
		end
	end)

	onConfigChange("hide_flowers", function(enabled)
		if enabled then
			local flowersFolder = workspace:FindFirstChild("Flowers")
			if flowersFolder then
				flowersFolder:Destroy()
			end

			local updateFieldBoostFn = gameClient.UpdateFieldBoostParticles
			if not isfunctionhooked(updateFieldBoostFn) then
				hookfunction(updateFieldBoostFn, function() end)
				hookedList[updateFieldBoostFn] = true
			end
		end
	end)

	onConfigChange("hide_balloons", function(enabled)
		if enabled then
			local fieldBalloons = workspace.Balloons:FindFirstChild("FieldBalloons")
			if fieldBalloons then
				fieldBalloons:Destroy()
			end
		end
	end)

	onConfigChange("hide_other_players", function(enabled)
		if enabled and not connections.Get("hide_other_players") then
			local function hidePlayer(player)
				if player ~= localPlayer then
					local character = player.Character
					if character then
						character:Destroy()
					end

					connections.Add(player.Name, player.CharacterAdded:Connect(function(newCharacter)
						newCharacter:Destroy()
					end))
				end
			end

			for _, player in playersService:GetPlayers() do
				hidePlayer(player)
			end

			connections.Add("hide_other_players", playersService.PlayerAdded:Connect(hidePlayer))
		elseif not enabled then
			connections.Disconnect("hide_other_players")

			for _, player in playersService:GetPlayers() do
				connections.Disconnect(player.Name)
			end
		end
	end)

	onConfigChange("hide_bss_ui", function(enabled)
		localPlayer.PlayerGui.ScreenGui.Enabled = not enabled
	end)

	local savedAnonTexts = {}
	onConfigChange("anonymous", function(enabled)
		if enabled then
			local hivePlatforms = workspace:FindFirstChild("HivePlatforms")
			if hivePlatforms then
				for _, desc in hivePlatforms:GetDescendants() do
					if desc:IsA("TextLabel") and string.find(desc.Text, localPlayer.Name, 1, true) then
						savedAnonTexts[desc] = desc.Text
						desc.Text = desc.Text:gsub(localPlayer.Name, "uwurhub")
					end
				end
			end
		else
			for label, original in savedAnonTexts do
				if label and label.Parent then
					label.Text = original
				end
			end
			table.clear(savedAnonTexts)
		end
	end)

	local afkOverlayGui
	local afkOverlayThread
	local overlayStartTime = os.clock()
	local overlayStartHoney = localPlayer.CoreStats.Honey.Value
	local overlayFps = 0
	local overlayFrameCount = 0
	local overlayFpsTimer = os.clock()

	local function destroyAfkOverlay()
		connections.Disconnect("afk_overlay_fps")
		if afkOverlayThread then
			pcall(task.cancel, afkOverlayThread)
			afkOverlayThread = nil
		end
		if afkOverlayGui then
			pcall(afkOverlayGui.Destroy, afkOverlayGui)
			afkOverlayGui = nil
		end
	end

	local function updateAfkOverlay()
		local shouldShow = configState.disable_3d_rendering == true and configState.afk_overlay ~= false
		if not shouldShow then
			destroyAfkOverlay()
			return
		end
		if afkOverlayGui then
			return
		end

		local parentGui = if gethui then gethui() else services.CoreGui
		local gui = Instance.new("ScreenGui")
		gui.Name = "uwurhubAfkOverlay"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 1
		gui.Parent = parentGui
		afkOverlayGui = gui

		local bg = Instance.new("Frame")
		bg.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
		bg.BorderSizePixel = 0
		bg.Size = UDim2.fromScale(1, 1)
		bg.Active = false
		bg.Parent = gui

		local titleLabel = Instance.new("TextLabel")
		titleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLabel.Position = UDim2.fromScale(0.5, 0.42)
		titleLabel.Size = UDim2.fromOffset(420, 44)
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = Enum.Font.GothamBold
		titleLabel.TextSize = 28
		titleLabel.TextColor3 = uiTheme.MainColor
		titleLabel.Text = "uwurhub — AFK Mode"
		titleLabel.Parent = bg

		local statsLabel = Instance.new("TextLabel")
		statsLabel.AnchorPoint = Vector2.new(0.5, 0)
		statsLabel.Position = UDim2.fromScale(0.5, 0.48)
		statsLabel.Size = UDim2.fromOffset(420, 140)
		statsLabel.BackgroundTransparency = 1
		statsLabel.Font = Enum.Font.GothamMedium
		statsLabel.TextSize = 18
		statsLabel.TextColor3 = Color3.fromRGB(220, 220, 230)
		statsLabel.TextYAlignment = Enum.TextYAlignment.Top
		statsLabel.Text = ""
		statsLabel.Parent = bg

		overlayFrameCount = 0
		overlayFpsTimer = os.clock()
		connections.Add("afk_overlay_fps", runService.RenderStepped:Connect(function()
			overlayFrameCount += 1
			local now = os.clock()
			if now - overlayFpsTimer >= 1 then
				overlayFps = math.floor(overlayFrameCount / (now - overlayFpsTimer) + 0.5)
				overlayFrameCount = 0
				overlayFpsTimer = now
			end
		end))

		afkOverlayThread = task.spawn(function()
			while afkOverlayGui == gui and sessionState.Active do
				local coreStats = localPlayer:FindFirstChild("CoreStats")
				local honey = if coreStats and coreStats:FindFirstChild("Honey") then coreStats.Honey.Value else 0
				local pollen = if coreStats and coreStats:FindFirstChild("Pollen") then coreStats.Pollen.Value else 0
				local capacity = if coreStats and coreStats:FindFirstChild("Capacity") then coreStats.Capacity.Value else 0
				local elapsed = math.max(os.clock() - overlayStartTime, 1)
				local gained = math.max(0, honey - overlayStartHoney)
				local pct = if capacity > 0 then math.floor(pollen / capacity * 100) else 0

				titleLabel.TextColor3 = uiTheme.MainColor
				statsLabel.Text = table.concat({
					`Uptime: {formatUtils.FormatTime(elapsed)}`,
					`Honey: {formatUtils.FormatNum(gained)} ({formatUtils.FormatNum(gained / elapsed * 3600)}/hr)`,
					`Pollen: {formatUtils.FormatNum(pollen)} / {formatUtils.FormatNum(capacity)} ({pct}%)`,
					`Field: {sessionState.FieldName or "None"}`,
					`FPS: {overlayFps}`,
				}, "\n")
				task.wait(1)
			end
		end)
	end

	onConfigChange("disable_3d_rendering", function(enabled)
		pcall(runService.Set3dRenderingEnabled, runService, not enabled)
		updateAfkOverlay()
	end)

	onConfigChange("afk_overlay", function()
		updateAfkOverlay()
	end)

	onConfigChange("fps_cap", function(cap)
		if setfpscap then
			local num = tonumber(cap) or 0
			pcall(setfpscap, if num > 0 then num else 999)
		end
	end)

	local savedProperties
	local savedQualityLevel
	local savedPollenPopUps

	onConfigChange("hide_main", function(enabled)
		if enabled and not connections.Get("hide_main") then
			local clientCache = gameClient.Cache()
			local terrain = workspace.Terrain

			savedQualityLevel = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01

			savedPollenPopUps = clientCache.Settings.PollenPopUps ~= false
			if savedPollenPopUps then
				clientCache.Settings.PollenPopUps = false
				gameClient.Event.PlayerSettingsEvent("PollenPopUps", false)
			end

			savedProperties = {
				[terrain] = {
					WaterWaveSize = terrain.WaterWaveSize,
					WaterWaveSpeed = terrain.WaterWaveSpeed,
					WaterReflectance = terrain.WaterReflectance,
					WaterTransparency = terrain.WaterTransparency,
				},
				[lightingService] = {
					GlobalShadows = lightingService.GlobalShadows,
					FogEnd = lightingService.FogEnd,
					FogStart = lightingService.FogStart,
					Brightness = lightingService.Brightness,
				},
			}

			terrain.WaterWaveSize = 0
			terrain.WaterWaveSpeed = 0
			terrain.WaterReflectance = 0
			terrain.WaterTransparency = 0

			lightingService.GlobalShadows = false
			lightingService.FogEnd = math.huge
			lightingService.FogStart = math.huge
			lightingService.Brightness = 0

			connections.Add("hide_main", lightingService.Changed:Connect(function()
				lightingService.GlobalShadows = false
				lightingService.FogEnd = math.huge
				lightingService.FogStart = math.huge
				lightingService.Brightness = 0
			end))
		elseif not enabled and savedProperties and savedQualityLevel and savedPollenPopUps ~= nil then
			connections.Disconnect("hide_main")

			for targetInstance, props in savedProperties do
				for propName, propValue in props do
					targetInstance[propName] = propValue
				end
			end

			savedProperties = nil
			settings().Rendering.QualityLevel = savedQualityLevel

			local clientCache = gameClient.Cache()
			if clientCache.Settings.PollenPopUps ~= savedPollenPopUps then
				clientCache.Settings.PollenPopUps = savedPollenPopUps
				gameClient.Event.PlayerSettingsEvent("PollenPopUps", savedPollenPopUps)
			end
		end
	end)
end

return nil
