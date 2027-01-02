-- @module ToysTab: UI tab definition for toys, dispensers, field boosts, items, and crafting
local ui = Modules.UiSchema()
local fields = Modules.Fields()
local nectarTypes = Modules.NectarTypes()
local isBeesmas = Modules.GameBridge().IsBeesmas

return ui.Tab("Toys", "rbxassetid://10747361919", {
	ui.NavBar("Toys", {
		ui.Folder("Toys", {
			ui.Switch("Auto Toys", "toys_enabled", false),
			ui.Switch("Auto Honeystorm", "honeystorm", false),
			ui.Switch("Auto Wealth Clock", "wealth_clock", false),
			ui.Switch("Auto Sprout Summoner", "sprout_summoner", false),
			ui.Switch("Auto Meteor Shower", "meteor", false, { Cannon = true }),
		}, { Enabled = true }),

		ui.Folder("Dispensers", {
			ui.Switch("Auto Blueberry Dispenser", "dispenser_blueberry", false, { Group = true }),
			ui.Switch("Auto Honey Dispenser", "dispenser_honey", false, { Group = true }),
			ui.Switch("Auto Strawberry Dispenser", "dispenser_strawberry", false, { Group = true }),
			ui.Switch("Auto Treat Dispenser", "dispenser_treat", false, { Group = true }),
			ui.Switch("Auto Coconut Dispenser", "dispenser_coconut", false),
			ui.Switch("Auto Ant Pass Dispenser", "dispenser_antpass", false),
			ui.Switch("Auto Robo Pass Dispenser", "dispenser_robopass", false),
			ui.Switch("Auto Royal Jelly Dispenser", "dispenser_royaljelly", false, { Cannon = true }),
			ui.Switch("Auto Glue Dispenser", "dispenser_glue", false),
		}, { Right = true, Enabled_D = true }),

		ui.Folder("Beesmas", {
			ui.Switch("Auto Beesmas Feast", "beesmas_feast", false, { ShowIf = { Id = isBeesmas } }),
			ui.Switch("Auto Candles", "candles", false),
			ui.Switch("Auto Gingerbread House", "gingerbread_house", false),
			ui.Switch("Auto Onett's Lid Art", "onett_lid_art", false),
			ui.Switch("Auto Samovar", "samovar", false),
			ui.Switch("Auto Stockings", "stockings", false),
			ui.Switch("Auto Snow Machine", "snow_machine", false),
			ui.Button("Check Gingerbread House", "check_gingerbread_house"),
		}, { Right = true }),

		ui.Folder("Memory Match", {
			ui.Switch("Auto Memory Match", "memorymatch_basic", false),
			ui.Switch("Auto Mega Memory Match", "memorymatch_mega", false),
			ui.Switch("Auto Night Memory Match", "memorymatch_night", false),
			ui.Switch("Auto Extreme Memory Match", "memorymatch_extreme", false),
			ui.Switch("Auto Winter Memory Match", "memorymatch_winter", false, { ShowIf = { Id = isBeesmas } }),
			ui.Button("Configure Item Blacklist", "memorymatch_bl_open"),
		}),

		ui.Folder("Gummy Beacon", {
			ui.Switch("Auto Gummy Beacon", "gummy_beacon", false),
			ui.Switch("Auto Activate", "gummy_beacon_activate", false),
			ui.Dropdown("Allowed Fields", "gummy_beacon_fields_bl", nil, {}, {
				Field = true,
				Multiple = true,
				Blacklist = true,
				Values = fields.List,
			}),
		}, { Right = true }),
	}),
	ui.NavBar("Field Boosts", {
		ui.Folder("Boosters", {
			ui.Switch("Auto Boosters", "boosters_enabled", false),
			ui.Switch(
				"Require Field Booster",
				"boosters_required",
				false,
				{ Tooltip = "Requires a field booster before using any other boosters" }
			),
			ui.Dropdown(
				"Allowed Fields",
				"boosters_fields_bl",
				nil,
				{},
				{ Field = true, Multiple = true, Blacklist = true, Values = fields.List }
			),
			ui.Dropdown("Allowed Boosters", "boosters_allowed", {
				"Field Booster",
				"Blue Field Booster",
				"Red Field Booster",
				"Loaded Dice",
				"Smooth Dice",
				"Field Dice",
				"Glitter",
			}, nil, { Multiple = true }),

			ui.Slider("Minimum Field Boost To Farm", "boosters_min", 1, 4, 1),
			ui.Slider("Wanted Field Boost", "boosters_wanted", 1, 4, 1),
			ui.Slider("Min Time Left To Roll Dice", "boosters_dice_time", 0, 120, 90),
		}, { Enabled = true }),

		ui.Folder("Wind Shrine", {
			ui.Switch("Auto Wind Shrine", "windshrine", false),
			ui.Switch("Farm Winds", "winds_farm", false),
			ui.Dropdown("Allowed Fields", "winds_fields_bl", nil, {}, {
				Field = true,
				Multiple = true,
				Blacklist = true,
				Values = fields.List,
			}),
			ui.TextBox("Item Name", "windshrine_item", "Gumdrops", { Width = 200 }),
			ui.TextBox("Amount", "windshrine_amount", 1, { Width = 200, Number = true }),
			ui.Button("Check Favour", "windshrine_check_favour"),
		}, { Right = true, Enabled_D = true }),
	}),
	ui.NavBar("Items", {
		ui.Folder("Stickers", {
			ui.Switch("Auto Sticker Stacker", "stacker", false),
			ui.Switch("Use Tickets If No Sticker", "stacker_tickets", true, {
				Indent = true,
				ShowIf = { Id = "stacker" },
			}),
			ui.Button("Configure Stickers", "sticker_stacker_open"),

			ui.Switch("Auto Discard Stickers", "stacker_discard", false, {
				Confirm = "Permanently discard unplaced stickers selected in Configure Stickers (Discard)?",
			}),
			ui.Button("Configure Stickers (Discard)", "sticker_discard_open"),

			ui.Switch("Collect Hidden Stickers", "hidden_stickers", false),

			ui.Switch("Auto Sticker Printer", "printer", false),
			ui.Dropdown("Egg Types", "printer_eggs", {
				"Basic Egg",
				"Silver Egg",
				"Gold Egg",
				"Diamond Egg",
				"Mythic Egg",
				"Star Egg",
				"Gifted Silver Egg",
				"Gifted Gold Egg",
				"Gifted Diamond Egg",
				"Gifted Mythic Egg",
			}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "printer" } }),
		}, { Enabled = true }),

		ui.Folder("Dapper Bear Shop", {
			ui.Switch("Auto Buy Beequips", "dapper", false),
			ui.Slider("Allowed Slots", "dapper_slots", 1, 5, 5),
			ui.Button("Beequips To Buy", "bqs_buy_open"),

			ui.Switch("Auto Delete Beequips", "bq_del", false),
			ui.Button("Configure Delete", "bqs_del_open"),

			ui.Switch("Show Real Potential", "bq_real_pot", false),
			ui.Switch("Show Wax Predictor", "bq_wax_predictor", false),
		}, { Right = true, Enabled_D = true }),
	}),

	ui.NavBar("Crafting", {
		ui.Folder("Materials", {
			ui.Switch("Auto Materials", "materials", false),
			ui.Button("Configure Materials", "materials_open"),
		}, { Enabled = true }),

		ui.Folder("Nectar Condenser", {
			ui.Switch("Auto Nectar Condenser", "condenser", false),
			ui.Dropdown("Nectars", "condenser_nectars", nectarTypes, nil, { Multiple = true }),
		}, { Right = true, Enabled_D = true }),
	}),

	ui.NavBar("Hive", {
		ui.Folder("Hive Combos", {
			ui.Switch("Auto Unlock Hive Combos", "hive_combos", false, {
				Tooltip = "Walks to your hive and unlocks undiscovered Hive Combos around the chosen anchor cell",
			}),
			ui.Label("Rolling for: Idle", "hive_combos_status"),
			ui.Button("Choose Place (5x10 Hive Grid)", "hive_combos_grid_open"),
			ui.Slider("Anchor Column (X)", "hive_combos_col", 1, 5, 1),
			ui.Slider("Anchor Row (Y)", "hive_combos_row", 1, 10, 1),
		}, { Enabled = true }),

		ui.Folder("Hive Combo Methods", {
			ui.Switch("Use Slot-Swappers (Borrow & Return)", "hive_combos_swapper", true, {
				Tooltip = "Temporarily swaps existing bees into place with Slot-Swappers and swaps them right back",
			}),
			ui.Switch("Use Royal Jelly", "hive_combos_rj", true, {
				Tooltip = "Rolls safe working cells with Royal Jelly to discover combos (turn off for Slot-Swapper only mode)",
			}),
			ui.Switch("Allow Legendary Rolls (High RJ)", "hive_combos_legendary", false, {
				Indent = true,
				ShowIf = { Id = "hive_combos_rj" },
			}),
			ui.Switch("Buy Royal Jelly When Out", "hive_combos_buy_rj", false, {
				Indent = true,
				ShowIf = { Id = "hive_combos_rj" },
			}),
			ui.Switch("Restore Rolled Bees After", "hive_combos_restore", true, {
				Indent = true,
				ShowIf = { Id = "hive_combos_rj" },
			}),
			ui.Switch("Allow Rolling Gifted Bees", "hive_combos_roll_gifted", false, {
				Indent = true,
				ShowIf = { Id = "hive_combos_rj" },
				Confirm = "Allow rolling over Gifted bees in the working area? Press again within 4s to confirm.",
				ConfirmOn = "Enable",
			}),
		}, { Right = true, Enabled_D = true }),
	}),

	ui.NavBar("SSA", {
		ui.Folder("Supreme Star Amulet", {
			ui.Switch("Auto Roll SSA", "ssa_roll", false, {
				Tooltip = "Rolls Supreme Star Amulets and stops with the offer popup open when your desired passives & stats match",
			}),
			ui.Label("SSA Status: Idle", "ssa_status"),
			ui.Switch("Guarantee Double Passive (500B)", "ssa_double", false, {
				Tooltip = "Spends 500B Honey per roll for guaranteed 2 passives (off = 10B single roll)",
			}),
			ui.Dropdown("Required Passive 1", "ssa_passive_1", {
				"Any",
				"Pop Star",
				"Scorching Star",
				"Gummy Star",
				"Star Saw",
				"Star Shower",
				"Guiding Star",
			}, "Any"),
			ui.Dropdown("Required Passive 2", "ssa_passive_2", {
				"None (Any)",
				"Pop Star",
				"Scorching Star",
				"Gummy Star",
				"Star Saw",
				"Star Shower",
				"Guiding Star",
			}, "None (Any)"),
		}, { Enabled = true }),

		ui.Folder("SSA Stat Filter", {
			ui.Dropdown("Desired Stats", "ssa_stats", {
				"Blue Pollen",
				"Red Pollen",
				"White Pollen",
				"Pollen",
				"Convert Rate",
				"Critical Chance",
				"Bee Ability Rate",
				"Instant Conversion",
				"Bee Gather Pollen",
			}, nil, { Multiple = true }),
			ui.Slider("Min Matching Stats", "ssa_min_stats", 0, 5, 4, {
				Tooltip = "Minimum number of your selected stats required to stop (e.g. 4 = 4/5, 5 = 5/5)",
			}),
		}, { Right = true, Enabled_D = true }),
	}),
})
