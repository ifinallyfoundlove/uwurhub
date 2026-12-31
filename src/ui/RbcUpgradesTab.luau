-- @module RbcUpgradesTab: Modal schema for configuring custom cog upgrade filters during Robo Bear Challenge
local ui = Modules.UiSchema()

local upgradeCategories = {
	{ Key = "pollen", Label = "Pollen" },
	{ Key = "red_pollen", Label = "Red Pollen" },
	{ Key = "blue_pollen", Label = "Blue Pollen" },
	{ Key = "white_pollen", Label = "White Pollen" },
	{ Key = "bee_attack", Label = "Bee Attack" },
	{ Key = "convert_rate", Label = "Convert Rate" },
	{ Key = "capacity", Label = "Capacity" },
	{ Key = "crit_chance", Label = "Critical Chance" },
	{ Key = "crit_power", Label = "Critical Power" },
	{ Key = "ability_rate", Label = "Bee Ability Rate" },
	{ Key = "instant_conv", Label = "Instant Conversion" },
}

local folders = {
	ui.Folder("General", {
		ui.Slider("Max Cog Cost", "rbc_upg_max_cost", 1, 500, 100, { Scale = true }),
		ui.Slider("Minimum Round", "rbc_upg_min_round", 1, 25, 1, { Scale = true }),
	}),
}

for _, upg in upgradeCategories do
	local id = "rbc_upg_" .. upg.Key
	table.insert(folders, ui.Folder(upg.Label, {
		ui.Switch("Buy " .. upg.Label, id, true),
		ui.Slider("Priority", id .. "_prio", 1, #upgradeCategories, 1, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = id },
		}),
	}))
end

return ui.Tab("RBC Upgrades", "", folders)
