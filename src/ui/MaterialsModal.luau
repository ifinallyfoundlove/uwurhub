-- @module MaterialsModal: Renders and manages the searchable Materials configuration modal

local config = Modules.ConfigManager()
local materialsData = Modules.AutoMaterials()
local materialFolders = Modules.MaterialsTab().Children
local eggTypesFolder = Modules.Services().ReplicatedStorage.EggTypes

local createModal = Modules.SearchModal()
local createSlider = Modules.UiSlider()
local createSwitch = Modules.UiSwitch()

local uiTheme = Modules.UiTheme()
local addListLayout = uiTheme.AddListLayout

local ITEM_PADDING = 4
local activeModal

local function onSettingChanged(configId, value, arg3)
	config.Set(configId, value, arg3)
end

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local modal = createModal(uiContext.Screen, uiContext.Main, "Materials")
	activeModal = modal.Instance

	local scrollBox = modal.Box
	local searchBox = scrollBox.TextBox

	local sections = {}

	for index, folder in materialFolders do
		local materialInfo = materialsData.List[index]
		local children = folder.Children

		if not children or #children == 0 then
			continue
		end

		local divider = Instance.new("Frame")
		divider.BackgroundColor3 = uiTheme.ObjectColor
		divider.BorderSizePixel = 0
		divider.Size = UDim2.new(1, -20, 0, 2)
		divider.Visible = index ~= 1
		divider.Parent = scrollBox

		local sectionFrame = Instance.new("Frame")
		sectionFrame.BackgroundTransparency = 1
		sectionFrame.Size = UDim2.new(1, -20, 0, #children * (20 + ITEM_PADDING) - ITEM_PADDING)
		addListLayout(sectionFrame, ITEM_PADDING)
		sectionFrame.Parent = scrollBox

		table.insert(sections, {
			Name = string.lower(folder.Title),
			Divider = divider,
			Frame = sectionFrame,
		})

		for childIndex, element in children do
			local kind = element.Kind

			if kind == "switch" or kind == "slider" then
				local elementId = element.ID
				local savedValue = config.Values[elementId]
				local control

				if kind == "switch" then
					local switchControl = createSwitch(sectionFrame, element.Title, elementId, savedValue == true, onSettingChanged, element.Options)
					control = switchControl

					if childIndex == 1 then
						local eggTypeName = materialsData.EggType(materialInfo.Name)
						local iconDecal = eggTypesFolder:FindFirstChild(eggTypeName .. "Icon")

						if iconDecal and iconDecal:IsA("Decal") then
							local iconImage = Instance.new("ImageLabel")
							iconImage.BackgroundTransparency = 1
							iconImage.Image = iconDecal.Texture
							iconImage.Position = UDim2.fromOffset(25, 0)
							iconImage.Size = UDim2.fromOffset(20, 20)
							iconImage.Parent = switchControl

							local titleLabel = switchControl.TextButton.TextLabel
							titleLabel.Position = UDim2.fromOffset(50, 0)
						end
					end
				elseif kind == "slider" then
					local numericValue = if type(savedValue) == "number" then savedValue else element.Default or element.Min
					control = createSlider(sectionFrame, element.Title, elementId, element.Min, element.Max, numericValue, onSettingChanged, element.Options)
				end

				control.Size = UDim2.new(1, 0, 0, 20)
			end
		end
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(searchBox.Text)
		local isFirstVisible = true

		for _, section in sections do
			local matches = string.find(section.Name, query, 1, true) ~= nil
			section.Frame.Visible = matches
			section.Divider.Visible = matches and not isFirstVisible

			if matches then
				isFirstVisible = false
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		activeModal = nil
	end)
end
