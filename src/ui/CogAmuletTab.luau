-- @module CogAmuletTab: Modal schema for configuring minimum stat thresholds for Cog Amulet replacement
local ui = Modules.UiSchema()

local stats = {
	{ Key = "pollen", Label = "Pollen %", Max = 25, Default = 10 },
	{ Key = "red_pollen", Label = "Red Pollen %", Max = 40, Default = 15 },
	{ Key = "blue_pollen", Label = "Blue Pollen %", Max = 40, Default = 15 },
	{ Key = "white_pollen", Label = "White Pollen %", Max = 40, Default = 15 },
	{ Key = "bee_attack", Label = "Bee Attack", Max = 10, Default = 2 },
	{ Key = "red_attack", Label = "Red Bee Attack", Max = 15, Default = 3 },
	{ Key = "blue_attack", Label = "Blue Bee Attack", Max = 15, Default = 3 },
	{ Key = "convert_rate", Label = "Convert Rate %", Max = 40, Default = 15 },
	{ Key = "capacity", Label = "Capacity %", Max = 30, Default = 10 },
	{ Key = "crit_chance", Label = "Critical Chance %", Max = 10, Default = 2 },
	{ Key = "crit_power", Label = "Critical Power %", Max = 50, Default = 15 },
	{ Key = "ability_rate", Label = "Bee Ability Rate %", Max = 10, Default = 3 },
	{ Key = "instant_conv", Label = "Instant Conversion %", Max = 15, Default = 5 },
}

local folders = {}

for _, stat in stats do
	local id = "cog_amulet_" .. stat.Key
	table.insert(folders, ui.Folder(stat.Label, {
		ui.Switch("Require " .. stat.Label, id, false),
		ui.Slider("Minimum", id .. "_min", 0, stat.Max, stat.Default, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = id },
		}),
	}))
end

return ui.Tab("Cog Amulet", "", folders)
