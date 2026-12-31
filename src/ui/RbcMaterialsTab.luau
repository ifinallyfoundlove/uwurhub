-- @module RbcMaterialsTab: Modal schema for configuring per-material auto-use settings during Robo Bear Challenge
local ui = Modules.UiSchema()
local materialsData = Modules.AutoMaterials()

local folders = {}

for _, material in materialsData.List do
	local materialName = material.Name
	local prefix = "rbc_mat_" .. materialsData.ConfigPrefix(materialName)
	local unitLabel = if material.Seconds then "secs" else "mins"

	table.insert(folders, ui.Folder(materialName, {
		ui.Switch(materialName, prefix, false),
		ui.Slider("Minimum Round", prefix .. "_min_round", 1, 25, 15, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = prefix },
		}),
		ui.Slider(`Interval ({unitLabel})`, prefix .. "_interval", material.Seconds or 1, 60, material.DefaultInterval, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = prefix },
		}),
	}))
end

return ui.Tab("RBC Materials", "", folders)
