-- @module QuestsTab: UI tab definition for quest automation, settings, and bee feeding
local ui = Modules.UiSchema()
local fields = Modules.Fields()
local standardPlanters = Modules.StandardPlanters()
local isBeesmas = Modules.GameBridge().IsBeesmas

return ui.Tab("Quests", "rbxassetid://10709781824", {
	ui.Folder("Quests", {
		ui.Switch("Auto Complete Quests", "quest_enabled", false),
		ui.Dropdown("Auto Claim Quests", "quest_claim", {
			"Bee Bear",
			"Black Bear",
			"Brown Bear",
			"Bucko Bee",
			"Dapper Bear",
			"Honey Bee",
			"Mother Bear",
			"Onett",
			"Panda Bear",
			"Polar Bear",
			"Riley Bee",
			"Science Bear",
			"Spirit Bear",
		}, nil, { Multiple = true }),
	}, { Enabled = true }),

	ui.Folder("Quest Settings", {
		ui.Dropdown("Best Blue Field", "quest_best_blue_field", nil, "Auto", {
			Field = true,
			Start = "Auto",
			Width = 250,
			Values = fields.ListBlue,
		}),
		ui.Dropdown("Best Red Field", "quest_best_red_field", nil, "Auto", {
			Field = true,
			Start = "Auto",
			Width = 250,
			Values = fields.ListRed,
		}),
		ui.Dropdown("Best White Field", "quest_best_white_field", nil, "Auto", {
			Field = true,
			Start = "Auto",
			Width = 250,
			Values = fields.ListWhite,
		}),

		ui.Dropdown("Goo Method", "quest_goo_method", {
			"Passive",
			"Gumdrops",
		}, "Gumdrops"),

		ui.Switch("Do Xmas Quests", "quest_xmas", false, { ShowIf = { Id = isBeesmas } }),
		ui.Switch("Prioritise Xmas Quests", "quest_xmas_prio", false, { ShowIf = { Id = isBeesmas } }),
		ui.Switch("Farm Pollen", "quest_pollen", true),
		ui.Switch("Farm Goo", "quest_goo", true),
		ui.Switch("Farm Mobs", "quest_mobs", true),
		ui.Switch("Farm Ants", "quest_ants", false, { Tooltip = "This uses the settings in Combat > Ant Challenge" }),
		ui.Switch("Farm Rage Tokens", "quest_rage_tokens", true),
		ui.Switch("Farm Puffshrooms", "quest_puffs", true),

		ui.Switch("Farm Petals", "quest_petals", false),
		ui.Switch("Farm Near Blooms", "quest_near_blooms", false, { Indent = true, ShowIf = { Id = "quest_petals" } }),

		ui.Switch("Do Duped Tokens", "quest_duped_tokens", false),
		ui.Switch("Do Wind Shrine", "quest_windshrine", false),
		ui.Switch("Do Memory Match", "quest_memory_match", true),
		ui.Switch("Share Jelly Beans", "quest_share_beans", false),
		ui.Switch("Craft Items", "quest_craft", false),
		ui.Switch("Use Items", "quest_items", false),
		ui.Switch("Use Toys", "quest_toys", false),
		ui.Switch("Use Tools", "quest_tools", false),

		ui.Switch("Plant Planters", "quest_planters", false),
		ui.Dropdown("Allowed Planters", "quest_allowed_planters", standardPlanters, nil, {
			ShowIf = { Id = "quest_planters" },
			Planter = true,
			Multiple = true,
			Width = 250,
		}),
		ui.Switch("Don't Harvest Smoking", "quest_planters_ignore_smoking", false, {
			ShowIf = { Id = "quest_planters" },
		}),

		ui.Switch("Prioritise Bears", "quest_bear_priority", false),
		ui.Button("Configure Bear Priority", "quest_bear_priority_open"),
	}, { Right = true, Enabled_D = true }),

	ui.Folder("Main Quest Toggles", {
		ui.Switch("Auto Bee Bear", "quest_beebear", false, { ShowIf = { Id = isBeesmas } }),
		ui.Switch("Auto Gummy Bear", "quest_gummybear", false, { ShowIf = { Id = isBeesmas } }),

		ui.Switch("Auto Black Bear", "quest_blackbear", false),
		ui.Switch("Auto Mother Bear", "quest_motherbear", false),
		ui.Switch("Auto Panda Bear", "quest_pandabear", false),
		ui.Switch("Auto Science Bear", "quest_sciencebear", false),
		ui.Switch("Auto Dapper Bear", "quest_dapperbear", false),
		ui.Switch("Auto Onett", "quest_onett", false),
		ui.Switch("Auto Spirit Bear", "quest_spiritbear", false),
	}),

	ui.Folder("Repeatable Quest Toggles", {
		ui.Switch("Auto Black Bear", "quest_blackbear2", false),
		ui.Switch("Auto Brown Bear", "quest_brownbear", false),
		ui.Switch("Auto Bucko Bee", "quest_buckobee", false),
		ui.Switch("Auto Riley Bee", "quest_rileybee", false),
		ui.Switch("Auto Honey Bee", "quest_honeybee", false),
		ui.Switch("Auto Polar Bear", "quest_polarbear", false),
	}),

	ui.Folder("Feed Settings", {
		ui.Switch("Feed Bees", "quest_feed_bees", false),
		ui.Switch("Level Up Bees", "quest_level_bees", false),
		ui.Switch("Purchase Treats To Level Up", "quest_treats", false),
		ui.Switch("Use Royal Jelly", "quest_rj", false),

		ui.Dropdown("Allowed Bees To RJ", "quest_rj_bee_bl", {
			"BasicBee",
			"BomberBee",
			"BraveBee",
			"BumbleBee",
			"CoolBee",
			"HastyBee",
			"LookerBee",
			"RadBee",
			"RascalBee",
			"StubbornBee",
		}, nil, { Multiple = true, Blacklist = true }),
	}, { Right = true }),
})
