-- @module RbcTab: UI tab definition for Robo Bear Challenge automation and equipment settings
local ui = Modules.UiSchema()
local fields = Modules.Fields()

return ui.Tab("RBC", "rbxassetid://113324128574355", {
	ui.Folder("Robo Bear Challenge", {
		ui.Switch("Auto RBC", "rbc_enabled", false),
		ui.Dropdown("Preset", "rbc_preset", {
			"Blue",
			"Red",
			"White",
		}, "Red"),
		ui.Dropdown("Drives To Buy", "rbc_buy_drives", {
			"Blue",
			"Red",
			"White",
			"Glitched",
		}, nil, { Drives = true, Multiple = true }),
		ui.Dropdown("Drives To Use", "rbc_use_drives", {
			"Blue",
			"Red",
			"White",
			"Glitched",
		}, nil, { Drives = true, Multiple = true }),
		ui.Slider("Minimum Round (Drive Use)", "rbc_use_drives_min", 1, 25, 10),
		ui.Switch("Quit When Reached Round", "rbc_quit_at_round", false),
		ui.Switch(
			"Disable RBC When Reached Round",
			"rbc_disable_at_round",
			false,
			{ Tooltip = "This is useful for when you want to do the next round manually" }
		),
		ui.Slider("Minimum Round", "rbc_disable_at_round_min", 4, 25, 15),
		ui.Switch("Auto Buy Robo Pass", "rbc_buy_pass", false),
		ui.Slider("Purchase Cooldown (mins)", "rbc_pass_cooldown", 0, 120, 0),
		ui.Switch("Maintain 10x Precision", "rbc_precise", false, { Remote = true }),
		ui.Slider("Minimum Round (Precision)", "rbc_precise_min", 1, 15, 5),
		ui.Switch("Reroll Bees For Digital", "rbc_reroll_bees", false),
		ui.Slider("Maximum Rerolls (Bees)", "rbc_reroll_bees_max", 0, 5, 2),
		ui.Switch("Kill Gold Cogmowers", "rbc_gold_cog", true),
		ui.Slider("Maximum Round (Gold Cog)", "rbc_gold_cog_max", 1, 22, 6),
		ui.Switch("Auto Use Materials", "rbc_materials", false),
		ui.Button("Configure Materials (RBC)", "rbc_materials_open"),
		ui.Button("Configure Bee Priority", "rbc_beepriority_open"),
	}, { Enabled = true }),

	ui.Folder("Toys", {
		ui.Switch("Auto Boosters", "rbc_boosters", false),
		ui.Switch("Only Use Boosters During RBC", "rbc_booster_srbc", false, { Indent = true }),
		ui.Slider("Minimum Round (Boosters)", "rbc_boosters_round", 1, 25, 20),
		ui.Switch("Auto Sticker Stacker", "rbc_stacker", false),
		ui.Switch("Only Use Stacker During RBC", "rbc_stacker_rbc", false, { Indent = true }),
		ui.Slider("Minimum Round (Stacker)", "rbc_stacker_round", 1, 25, 20),
	}, { Enabled_D = true }),

	ui.Folder("Quest Settings", {
		ui.Dropdown(
			"Best Blue Field",
			"rbc_best_blue_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = fields.ListBlue }
		),
		ui.Dropdown(
			"Best Red Field",
			"rbc_best_red_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = fields.ListRed }
		),
		ui.Dropdown(
			"Best White Field",
			"rbc_best_white_field",
			nil,
			"None",
			{ Field = true, Start = "None", Width = 250, Values = fields.ListWhite }
		),
		ui.Dropdown("Goo Method", "rbc_goo_method", { "Passive", "Gumdrops" }, "Gumdrops"),
		ui.Switch("Auto Homepage", "rbc_homepage", false),
		ui.Slider("Minimum Level (Homepage)", "rbc_homepage_min", 1, 10, 1),
		ui.Switch("Choose Highest Cog Quest", "rbc_highest_cog", false),
		ui.Switch("Allow Convert Quests", "rbc_cog_convert", false, { Indent = true }),
		ui.Slider("Maximum Round For Cog Quest", "rbc_cog_max_round", 1, 15, 9),

		ui.Switch("Reroll If Hive Color Not Met", "rbc_reroll_quests", false),
		ui.Slider("Minimum Round For Reroll", "rbc_reroll_quests_min", 4, 25, 10),
	}, { Right = true, Enabled_D = true }),

	ui.Folder("Upgrade Settings", {
		ui.Switch("Buy Cog Upgrades", "rbc_cog_upgrades", true),
		ui.Switch("Reroll After Buying", "rbc_reroll_upgrades", false),
		ui.Slider("Maximum Rerolls (Upgrades)", "rbc_reroll_upgrades_max", 0, 5, 2),
		ui.Switch("Buy Custom Upgrades", "rbc_upgrades", false),
		ui.Button("Configure Upgrades", "rbc_upgrades_open"),
	}, { Right = true }),

	ui.Folder("Equipment Settings", {
		ui.Switch("Auto Equip Mask", "rbc_mask", false),
		ui.Slider("Minimum Round (Mask)", "rbc_mask_min_round", 4, 25, 5),
		ui.Dropdown(
			"Best Blue Mask",
			"rbc_blue_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Diamond Mask",
			{ Width = 250 }
		),
		ui.Dropdown(
			"Best Red Mask",
			"rbc_red_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Demon Mask",
			{ Width = 250 }
		),
		ui.Dropdown(
			"Best White Mask",
			"rbc_white_mask",
			{ "Diamond Mask", "Bubble Mask", "Demon Mask", "Fire Mask", "Gummy Mask", "Honey Mask" },
			"Gummy Mask",
			{ Width = 250 }
		),
		ui.Switch("Auto Equip Tool", "rbc_tool", false),
		ui.Slider("Minimum Round (Tool)", "rbc_tool_min_round", 4, 25, 4),
		ui.Dropdown(
			"Best Blue Tool",
			"rbc_blue_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Tide Popper",
			{ Width = 250 }
		),
		ui.Dropdown(
			"Best Red Tool",
			"rbc_red_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Dark Scythe",
			{ Width = 250 }
		),
		ui.Dropdown(
			"Best White Tool",
			"rbc_white_tool",
			{ "Dark Scythe", "Gummyballer", "Tide Popper", "Petal Wand" },
			"Gummyballer",
			{ Width = 250 }
		),
	}, { Right = true }),

	ui.Folder("Amulet Settings", {
		ui.Switch("Auto Cog Amulet", "amulet_cog", false),
		ui.Switch("Auto Keep Old", "amulet_cog_old", false),
		ui.Button("Configure Amulet (Cog)", "amulet_cog_open"),
	}, { Right = true }),
})
