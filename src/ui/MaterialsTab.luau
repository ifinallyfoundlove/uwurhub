-- @module MaterialsTab: Defines the Materials UI tab layout and per-material auto-use settings

local uiSchema = Modules.UiSchema()
local materialsData = Modules.AutoMaterials()

local ssaPassives = {
	{ Suffix = "pop", Name = "Pop Star" },
	{ Suffix = "scorch", Name = "Scorching Star" },
	{ Suffix = "gummy", Name = "Gummy Star" },
}

local folders = {}

for _, material in materialsData.List do
	local materialName = material.Name
	local configPrefix = materialsData.ConfigPrefix(materialName)
	local unitLabel = if material.Seconds then "secs" else "mins"

	local children = {
		uiSchema.Switch(materialName, configPrefix, false),
		uiSchema.Slider(`Interval ({unitLabel})`, configPrefix .. "_interval", material.Seconds or 1, 60, material.DefaultInterval, {
			Scale = true,
		}),
		uiSchema.Switch("Use After Interval", configPrefix .. "_after_interval", false),
	}

	if materialName == "Stinger" then
		table.insert(children, uiSchema.Switch("Auto Star Saw", configPrefix .. "_star_saw", false, {
			Tooltip = "Uses stingers when you have Star Saw and another SSA passive active.",
		}))
	else
		for _, passive in ssaPassives do
			table.insert(children, uiSchema.Switch("Use When " .. passive.Name, `{configPrefix}_{passive.Suffix}`, false))
		end
	end

	table.insert(folders, uiSchema.Folder(materialName, children))
end

return uiSchema.Tab("Materials", "", folders)
