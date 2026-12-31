-- @module SettingsPopup: Creates toggleable popup modals containing child switch and slider settings groups
local config = Modules.ConfigManager()

local createPopup = Modules.SearchModal()
local createSlider = Modules.UiSlider()
local createSwitch = Modules.UiSwitch()
local createLabel = Modules.UiLabel()

local visibilityController = Modules.VisibilityController()
local theme = Modules.UiTheme()
local addListLayout = theme.AddListLayout

local GROUP_PADDING = 4

local function onSettingChanged(settingId, value, extra)
	config.Set(settingId, value, extra)
end

return function(sectionData, description)
	local activePopup

	return function(context)
		if activePopup then
			activePopup:Destroy()
			activePopup = nil
			return
		end

		local popup = createPopup(context.Screen, context.Main, sectionData.Title)
		activePopup = popup.Instance

		local contentBox = popup.Box
		contentBox.TextBox:Destroy()

		for groupIndex, group in sectionData.Children do
			local items = group.Children

			if not items or #items == 0 then
				continue
			end

			local groupFrame = Instance.new("Frame")
			groupFrame.AutomaticSize = Enum.AutomaticSize.Y
			groupFrame.BackgroundTransparency = 1
			groupFrame.Size = UDim2.new(1, -20, 0, 0)
			addListLayout(groupFrame, GROUP_PADDING)
			groupFrame.Parent = contentBox

			if groupIndex == 1 then
				local headerLabel = createLabel(groupFrame, description or "Higher priority is farmed first.")
				if description then
					headerLabel.AutomaticSize = Enum.AutomaticSize.Y
					headerLabel.TextWrapped = true
				end
			end

			for _, item in items do
				local kind = item.Kind

				if kind == "switch" or kind == "slider" then
					local settingId = item.ID
					local currentValue = config.Values[settingId]
					local control

					if kind == "switch" then
						control = createSwitch(groupFrame, item.Title, settingId, currentValue == true, onSettingChanged, item.Options)
					elseif kind == "slider" then
						local defaultValue = if type(currentValue) == "number" then currentValue else item.Default or item.Min
						control = createSlider(groupFrame, item.Title, settingId, item.Min, item.Max, defaultValue, onSettingChanged, item.Options)
					end

					control.Size = UDim2.new(1, 0, 0, 20)
				end
			end

			local applyPending
			local layoutScheduled = false

			local function scheduleLayout()
				if layoutScheduled then
					return
				end

				layoutScheduled = true
				task.defer(function()
					layoutScheduled = false

					if groupFrame.Parent then
						applyPending(true)
					end
				end)
			end

			applyPending = visibilityController.Track(groupFrame, scheduleLayout).ApplyPending
		end

		popup.Instance.Destroying:Once(function()
			activePopup = nil
		end)
	end
end
