-- @module CombatTab: Builds the Combat UI tab for bosses, monsters, amulets, and Beesmas combat settings
local ui = Modules.UiSchema()

local isBeesmas = Modules.GameBridge().IsBeesmas

return ui.Tab("Combat", "rbxassetid://10734975692", {
	ui.Folder("Combat", {
		ui.Switch("Auto Stingers", "stingers", false),
		ui.Dropdown("Stingers Whitelist", "stingers_wl", {
			"Ant Challenge",
			"Coconut Crab",
			"Commando Chick",
			"King Beetle",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
			"Tunnel Bear",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "stingers" } }),

		ui.Switch("Auto Star Saw", "starsaw", false),
		ui.Dropdown("Star Saw Whitelist", "starsaw_wl", {
			"Ant Challenge",
			"Commando Chick",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "starsaw" } }),
	}, { Enabled = true }),

	ui.Folder("Boss Timers", {
		ui.Label("Commando Chick: 0?", "boss_timer_commando"),
		ui.Label("Coconut Crab: 0?", "boss_timer_crab"),
		ui.Label("Tunnel Bear: 0?", "boss_timer_tunnel"),
		ui.Label("King Beetle: 0?", "boss_timer_kb"),
		ui.Label("Stump Snail: 0?", "boss_timer_snail"),
	}, { Right = true, Enabled_D = true }),

	ui.Folder("Bosses", {
		ui.Switch("Farm Baby Love", "baby_love_farm", false, {
			Tooltip = "Prioritizes Baby Love tokens while any boss is waiting for Baby Love",
		}),
		ui.Switch("Auto Kill Tunnel Bear", "tunnel_bear", false),
		ui.Switch("Collect Loot", "tunnel_bear_loot", true, { Indent = true, ShowIf = { Id = "tunnel_bear" } }),
		ui.Switch("Wait For Baby Love", "tunnel_bear_baby_love", false, { Indent = true, ShowIf = { Id = "tunnel_bear" } }),
		ui.Switch("Auto Kill King Beetle", "king_beetle", false),
		ui.Switch("Collect Loot", "king_beetle_loot", true, { Indent = true, ShowIf = { Id = "king_beetle" } }),
		ui.Switch("Wait For Baby Love", "king_beetle_baby_love", false, { Indent = true, ShowIf = { Id = "king_beetle" } }),
		ui.Switch("Auto King Beetle Amulet", "amulet_kb", false),
		ui.Switch("Auto Keep Old", "amulet_kb_old", false),
		ui.Button("Configure Amulet", "amulet_kb_open"),
	}),

	ui.Folder("Monsters", {
		ui.Switch("Auto Avoid Mobs", "avoid_mobs", true),
		ui.Switch("Auto Kill Aphid", "aphid", true),
		ui.Switch("Auto Kill Ladybug", "ladybug", false),
		ui.Switch("Auto Kill Rhino Beetle", "beetle", false),
		ui.Switch("Auto Kill Spider", "spider", false),
		ui.Switch("Auto Kill Mantis", "mantis", false),
		ui.Switch("Auto Kill Scorpion", "scorpion", false),
		ui.Switch("Auto Kill Werewolf", "werewolf", false),
	}),

	ui.Folder("Vicious Bee", {
		ui.Switch("Auto Kill Vicious Bee", "vicious", false),
		ui.Switch("Search & Wake Vicious Bee", "vicious_search", true, {
			Indent = true,
			ShowIf = { Id = "vicious" },
			Tooltip = "Finds WaitingThorn at night (and patrols Vicious fields) to wake Vicious Bee automatically",
		}),
		ui.Switch("Collect Loot", "vicious_loot", true, { Indent = true, ShowIf = { Id = "vicious" } }),
		ui.Switch("Wait For Baby Love", "vicious_baby_love", false, { Indent = true, ShowIf = { Id = "vicious" } }),
		ui.Switch("Daily Reward Only", "vicious_daily", false, { Indent = true }),
		ui.Switch("Gifted Vicious Only", "vicious_gifted", false, { Indent = true }),
		ui.Switch("Ignore Daily If Gifted", "vicious_ignore", false, { Indent = true }),
		ui.Slider("Min Level", "vicious_min", 1, 12, 1, { Indent = true }),
		ui.Slider("Max Level", "vicious_max", 1, 12, 12, { Indent = true }),
	}),

	ui.Folder("Windy Bee", {
		ui.Label"This is not done yet",
		ui.Switch("Auto Kill Windy Bee", "windy", false),
		ui.Slider("Min Level", "windy_min", 1, 25, 1, { Indent = true }),
		ui.Slider("Max Level", "windy_max", 1, 25, 25, { Indent = true }),
		ui.Switch("Stop Farming Degraded Loot", "windy_degrade", false, { Indent = true }),
		ui.Slider("Max Daily Kills", "windy_max_kills", 1, 20, 5, { Indent = true, ShowIf = { Id = "windy_degrade" } }),
		ui.Switch("Auto Donate Cloud Vials", "vials_donate", false, {
			Indent = true,
			Tooltip = "Auto toys also needs to be enabled",
		}),
		ui.Slider("Min Amount To Donate", "vials_min", 1, 10, 5, { Indent = true, ShowIf = { Id = "vials_donate" } }),
	}, { Right = true }),

	ui.Folder("Coconut Crab", {
		ui.Switch("Auto Kill Coconut Crab", "crab", false),
		ui.Switch("Collect Loot", "crab_loot", true, { Indent = true, ShowIf = { Id = "crab" } }),
		ui.Switch("Auto Oil", "crab_oil", false, { Indent = true }),
	}),

	ui.Folder("Stick Bug", {
		ui.Switch("Auto Kill Stick Bug", "stick_bug", false),
		ui.Switch("Collect Stick Bug Loot", "stick_bug_loot", true, { Indent = true, ShowIf = { Id = "stick_bug" } }),
		ui.Switch("Collect Stick Nymph Loot", "stick_bug_nymph_loot", true, { Indent = true, ShowIf = { Id = "stick_bug" } }),
		ui.Switch("Collect Defense Totem Loot", "stick_bug_totem_loot", true, { Indent = true, ShowIf = { Id = "stick_bug" } }),
		ui.Switch("Kill Defense Totems", "stick_bug_totems", true, { Indent = true, ShowIf = { Id = "stick_bug" } }),
		ui.Switch("Kill Stick Nymphs", "stick_bug_nymphs", true, { Indent = true, ShowIf = { Id = "stick_bug" } }),
		ui.Switch("Auto Start Free Challenge", "stick_bug_spawn", false, {
			Indent = true,
			ShowIf = { Id = "stick_bug" },
			Tooltip = "Talks to Stick Bug NPC when free entry cooldown (36h) is ready",
		}),
		ui.Switch("Auto Start With Tickets (50)", "stick_bug_tickets", false, {
			Indent = true,
			ShowIf = { Id = "stick_bug" },
			Tooltip = "Spends 50 Tickets at Stick Bug NPC when free entry is on cooldown",
		}),
	}, { Right = true }),

	ui.Folder("Mondo Chick", {
		ui.Switch("Auto Kill Mondo Chick", "mondo", false),
		ui.Switch("Collect Mondo Chick Loot", "mondo_loot", false, { Indent = true, ShowIf = { Id = "mondo" } }),
		ui.Slider("Time To Kill Mondo Chick At (minutes)", "mondo_time", 1, 15, 15),
		ui.Switch("Prepare To Kill Mondo Chick", "mondo_prep", false),
		ui.Slider("Time Before Spawning (seconds)", "mondo_prep_time", 1, 60, 20, {
			Indent = true,
			ShowIf = { Id = "mondo_prep" },
		}),
	}),

	ui.Folder("Stump Snail", {
		ui.Switch("Train Stump Snail", "snail", false),
		ui.Switch("Collect Loot", "snail_loot", true, { Indent = true, ShowIf = { Id = "snail" } }),
		ui.Switch("Auto Shell Amulet", "amulet_snail", false),
		ui.Switch("Auto Keep Old", "amulet_snail_old", false),
		ui.Button("Configure Amulet", "amulet_snail_open"),
	}, { Right = true }),

	ui.Folder("Ant Challenge", {
		ui.Switch("Auto Ant Challenge", "ant", false),
		ui.Switch("Auto Buy Ant Pass", "ant_buy_pass", false),
		ui.Switch("Auto Ant Amulet", "amulet_ant", false),
		ui.Switch("Auto Keep Old", "amulet_ant_old", false),
		ui.Button("Configure Amulet", "amulet_ant_open"),
	}, { Right = true }),

	ui.Folder("Beesmas", {
		ui.Switch("Auto Snowbear", "snowbear", false),
		ui.Switch("Auto Robo Party", "roboparty", false),
		ui.Switch("Auto Spawn Robo Party", "roboparty_spawn", false, {
			Indent = true,
			ShowIf = { Id = "roboparty" },
		}),
		ui.Dropdown("Mobs To Kill", "roboparty_mobs_bl", {
			"Party Cogmower",
			"Party Cogturret",
			"Party Mechsquito",
			"Party Mega Mechsquito",
		}, nil, { Multiple = true, Blacklist = true, Indent = true, ShowIf = { Id = "roboparty" } }),
	}, { Right = true, ShowIf = { Id = isBeesmas } }),
})
