-- @module VisualSettings: Binds config listeners for theme color, entity/UI hiding, and low-graphics mode
local onConfigChange = Modules.ConfigManager().OnChange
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

	onConfigChange("disable_3d_rendering", function(enabled)
		pcall(runService.Set3dRenderingEnabled, runService, not enabled)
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
