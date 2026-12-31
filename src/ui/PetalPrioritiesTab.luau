-- @module PetalPrioritiesTab: UI tab for configuring petal color toggles and priorities
local Components = Modules.UiSchema()

local bloomColors = Modules.BloomColors()
local colorCount = #bloomColors

local folders = {}
local keyPrefix = "petals_"

for _, colorName in bloomColors do
	local colorKey = string.lower(colorName)

	local controls = {
		Components.Switch(colorName, keyPrefix .. colorKey, true),

		Components.Slider("Priority", keyPrefix .. colorKey .. "_prio", 1, colorCount, 1, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = keyPrefix .. colorKey },
		}),
	}

	table.insert(folders, Components.Folder(colorName, controls))
end

return Components.Tab("Petal Priorities", "", folders)
