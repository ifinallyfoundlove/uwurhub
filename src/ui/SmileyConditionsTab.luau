-- @module SmileyConditionsTab: Builds the Smiley Conditions UI tab schema for configuring smiley token thresholds

local ui = Modules.UiSchema()
local smileyConditions = Modules.BuffConditions()

local folders = {}
local keyPrefix = "smiley_"

for _, condition in smileyConditions do
	local title = condition.title
	local value = condition.value

	local elements = {
		ui.Switch(title, keyPrefix .. value, false),
	}

	if value ~= "love" and value ~= "morph" then
		local minValue = if value == "scorching" then 1 else 0
		local maxValue = if value == "scorching" then 250 else 10
		local defaultValue = if value == "scorching" then 100 else 2

		table.insert(elements, ui.Slider("Minimum", keyPrefix .. value .. "_min", minValue, maxValue, defaultValue, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = keyPrefix .. value },
		}))
	end

	table.insert(folders, ui.Folder(title, elements))
end

return ui.Tab("Smiley Conditions", "", folders)
