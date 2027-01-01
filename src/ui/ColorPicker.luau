-- @module ColorPicker: Interactive HSV color wheel, brightness slider, and Hex/RGB picker UI control
local config = Modules.ConfigManager()

local services = Modules.Services()
local guiService = services.GuiService

local createBarButton = Modules.BarButton()
local createButton = Modules.Button()
local createPopup = Modules.SearchModal()
local createSlider = Modules.UiSlider()
local createSpacer = Modules.UiSpacer()
local createTextBox = Modules.TextBox()

local visibilityBinder = Modules.VisibilityController()
local theme = Modules.UiTheme()
local originalColor = theme.OriginalColor
local wheelTemplate

local function formatRgb(color)
	return string.format(
		"%d, %d, %d",
		math.round(color.R * 255),
		math.round(color.G * 255),
		math.round(color.B * 255)
	)
end

local function createWheelFrame()
	if not wheelTemplate then
		local template = Instance.new("Frame")
		wheelTemplate = template

		template.BackgroundTransparency = 1
		template.BorderSizePixel = 0
		template.Size = UDim2.fromOffset(180, 180)

		local dragDetector = Instance.new("UIDragDetector")
		dragDetector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
		dragDetector.Parent = template

		local wheelImage = Instance.new("ImageLabel")
		wheelImage.BackgroundTransparency = 1
		wheelImage.Image = "rbxassetid://102199950536953"
		wheelImage.Size = UDim2.fromScale(1, 1)
		wheelImage.Parent = template

		local cursorImage = Instance.new("ImageLabel")
		cursorImage.AnchorPoint = Vector2.new(0.5, 0.5)
		cursorImage.BackgroundTransparency = 1
		cursorImage.Image = "rbxassetid://93079291196574"
		cursorImage.Size = UDim2.fromOffset(20, 20)
		cursorImage.Parent = wheelImage
	end

	return wheelTemplate:Clone()
end

return function(
	window,
	parent,
	title,
	id,
	initialHex,
	onChanged,
	options
)
	local ok, parsedColor = pcall(Color3.fromHex, initialHex)
	local initialColor = if ok then parsedColor else theme.MainColor()

	local button = createButton(parent, title)
	visibilityBinder.Bind(button, options and options.ShowIf)

	local applyHsv
	local popupInstance

	local currentColor = initialColor
	local hue, saturation, brightness = initialColor:ToHSV()

	local brightnessId = `colorpicker:{id}:brightness`
	local hexId = `colorpicker:{id}:hex`
	local rgbId = `colorpicker:{id}:rgb`

	button.Activated:Connect(function()
		if popupInstance then
			popupInstance:Destroy()
			popupInstance = nil

			applyHsv = nil
			return
		end

		local popup = createPopup(window.Screen, window.Main, "Color Picker")
		popupInstance = popup.Instance

		popup.Box.TextBox:Destroy()
		createSpacer(popup.Box, 10)

		popup.Instance.Destroying:Once(function()
			popupInstance = nil
			applyHsv = nil
		end)

		local guiInset = guiService:GetGuiInset()
		local updateHexInput
		local updateRgbInput

		local wheelFrame = createWheelFrame()
		local wheelCursor = wheelFrame.ImageLabel.ImageLabel
		wheelFrame.Parent = popup.Box

		local brightnessSlider = createSlider(popup.Box, "", brightnessId, 0, 1, brightness, function(_, newBrightness)
			if applyHsv then
				applyHsv(hue, saturation, newBrightness, true)
			end
		end, { Step = 0.01, NoTextBox = true })

		local updateBrightnessSlider = config.GetUpdateEvent(brightnessId)
		brightnessSlider.BackgroundColor3 = Color3.new(1, 1, 1)

		for _, child in brightnessSlider:GetChildren() do
			if child:IsA("GuiObject") and child.Name ~= "Drag" then
				child.Visible = false
			end
		end

		createTextBox(popup.Box, "Hex", hexId, "", function(_, hexText)
			if applyHsv and type(hexText) == "string" then
				local parsedOk, color = pcall(Color3.fromHex, hexText)

				if parsedOk then
					local newHue, newSat, newVal = color:ToHSV()
					applyHsv(newHue, newSat, newVal, true)
				else
					updateHexInput(`#{currentColor:ToHex()}`)
				end
			end
		end)

		createTextBox(popup.Box, "RGB", rgbId, "", function(_, rgbText)
			if applyHsv and type(rgbText) == "string" then
				local rStr, gStr, bStr = rgbText:match("^(%d+),%s*(%d+),%s*(%d+)$")
				local r, g, b = tonumber(rStr), tonumber(gStr), tonumber(bStr)

				if r and g and b and r <= 255 and g <= 255 and b <= 255 then
					local color = Color3.fromRGB(r, g, b)
					local newHue, newSat, newVal = color:ToHSV()
					applyHsv(newHue, newSat, newVal, true)
				else
					updateRgbInput(formatRgb(currentColor))
				end
			end
		end)

		updateHexInput = config.GetUpdateEvent(hexId)
		updateRgbInput = config.GetUpdateEvent(rgbId)

		config.Events[brightnessId] = nil
		config.Events[hexId] = nil
		config.Events[rgbId] = nil

		local sliderKnob = Instance.new("ImageLabel")
		sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
		sliderKnob.BackgroundTransparency = 1
		sliderKnob.Image = "rbxassetid://15702060640"
		sliderKnob.Size = UDim2.fromOffset(20, 20)
		sliderKnob.Parent = brightnessSlider

		local brightnessGradient = Instance.new("UIGradient")
		brightnessGradient.Parent = brightnessSlider

		local renderedHue
		local renderedSat
		applyHsv = function(newHue, newSat, newVal, notifyCallback)
			hue, saturation, brightness = newHue, newSat, newVal
			local color = Color3.fromHSV(newHue, newSat, newVal)
			currentColor = color

			if newHue ~= renderedHue or newSat ~= renderedSat then
				renderedHue, renderedSat = newHue, newSat
				brightnessGradient.Color = ColorSequence.new(Color3.new(), Color3.fromHSV(newHue, newSat, 1))

				local radius = newSat / 2
				local angle = newHue * 2 * math.pi - math.pi
				wheelCursor.Position = UDim2.fromScale(0.5 + math.cos(angle) * radius, 0.5 - math.sin(angle) * radius)
			end
			sliderKnob.Position = UDim2.fromScale(newVal, 0.5)

			if updateBrightnessSlider then
				updateBrightnessSlider(newVal)
			end

			local hexString = `#{color:ToHex()}`
			updateHexInput(hexString)
			updateRgbInput(formatRgb(color))

			if notifyCallback and onChanged then
				onChanged(id, hexString)
			end
		end

		wheelFrame.UIDragDetector.DragContinue:Connect(function(inputPosition)
			if applyHsv then
				local normalizedOffset = (inputPosition - guiInset - wheelFrame.AbsolutePosition) / wheelFrame.AbsoluteSize - Vector2.new(0.5, 0.5)
				local cartesianOffset = normalizedOffset * Vector2.new(1, -1)

				local newHue = (math.atan2(cartesianOffset.Y, cartesianOffset.X) + math.pi) / (2 * math.pi)
				local newSat = math.min(cartesianOffset.Magnitude * 2, 1)
				applyHsv(newHue, newSat, brightness, true)
			end
		end)

		applyHsv(hue, saturation, brightness)
		local resetButton = createBarButton(popup.Bar, "Reset", UDim2.new(1, -155, 0, 3.5))

		resetButton.Activated:Connect(function()
			if applyHsv then
				local resetHue, resetSat, resetVal = originalColor:ToHSV()
				applyHsv(resetHue, resetSat, resetVal, true)
			end
		end)
	end)

	config.GetEvents(id).Update = function(newHex)
		if type(newHex) == "string" then
			local parsedOk, newColor = pcall(Color3.fromHex, newHex)

			if parsedOk and newColor:ToHex() ~= currentColor:ToHex() then
				currentColor = newColor
				hue, saturation, brightness = newColor:ToHSV()

				if applyHsv then
					applyHsv(hue, saturation, brightness)
				end
			end
		end
	end

	return button
end
