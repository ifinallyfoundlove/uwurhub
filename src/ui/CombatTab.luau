-- @module CombatTab: Builds the Combat UI tab for bosses, monsters, amulets, and Beesmas combat settings

local isBeesmas = Modules.GameBridge().IsBeesmas

return ab.Tab("Combat", "rbxassetid://10734975692", {
	ab.Folder("Combat", {
		ab.Switch("Auto Stingers", "stingers", false),
		ab.Dropdown("Stingers Whitelist", "stingers_wl", {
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

		ab.Switch("Auto Star Saw", "starsaw", false),
		ab.Dropdown("Star Saw Whitelist", "starsaw_wl", {
			"Ant Challenge",
			"Commando Chick",
			"Mondo Chick",
			"Robo Party",
			"Snowbear",
			"Stick Bug",
			"Stump Snail",
		}, nil, { Multiple = true, Indent = true, ShowIf = { Id = "starsaw" } }),
	}, { Enabled = true }),

	ab.Folder("Boss Timers", {
		ab.Label"Commando Chick: 0?",
		ab.Label"Coconut Crab: 0?",
		ab.Label"Tunnel Bear: 0?",
		ab.Label"King Beetle: 0?",
		ab.Label"Stump Snail: 0?",
	}, { Right = true, Enabled_D = true }),

	ab.Folder("Bosses", {
		ab.Switch("Wait For Baby Love", "baby_love", false),
		ab.Switch("Farm Baby Love", "baby_love_farm", false, { Indent = true }),
		ab.Switch("Auto Kill Tunnel Bear", "tunnel_bear", false),
		ab.Switch("Auto Kill King Beetle", "king_beetle", false),
		ab.Switch("Auto King Beetle Amulet", "amulet_kb", false),
		ab.Switch("Auto Keep Old", "amulet_kb_old", false),
		ab.Button("Configure Amulet", "amulet_kb_open"),
	}),

	ab.Folder("Monsters", {
		ab.Switch("Auto Avoid Mobs", "avoid_mobs", true),
		ab.Switch("Auto Kill Aphid", "aphid", true),
		ab.Switch("Auto Kill Ladybug", "ladybug", false),
		ab.Switch("Auto Kill Rhino Beetle", "beetle", false),
		ab.Switch("Auto Kill Spider", "spider", false),
		ab.Switch("Auto Kill Mantis", "mantis", false),
		ab.Switch("Auto Kill Scorpion", "scorpion", false),
		ab.Switch("Auto Kill Werewolf", "werewolf", false),
	}),

	ab.Folder("Vicious Bee", {
		ab.Switch("Auto Kill Vicious Bee", "vicious", false),
		ab.Switch("Daily Reward Only", "vicious_daily", false, { Indent = true }),
		ab.Switch("Gifted Vicious Only", "vicious_gifted", false, { Indent = true }),
		ab.Switch("Ignore Daily If Gifted", "vicious_ignore", false, { Indent = true }),
		ab.Slider("Min Level", "vicious_min", 1, 12, 1),
		ab.Slider("Max Level", "vicious_max", 1, 12, 12),
	}),

	ab.Folder("Windy Bee", {
		ab.Label"This is not done yet",
		ab.Switch("Auto Kill Windy Bee", "windy", false),
		ab.Slider("Min Level", "windy_min", 1, 25, 1),
		ab.Slider("Max Level", "windy_max", 1, 25, 25),
		ab.Switch("Stop Farming Degraded Loot", "windy_degrade", false),
		ab.Slider("Max Daily Kills", "windy_max_kills", 1, 20, 5),
		ab.Switch("Auto Donate Cloud Vials", "vials_donate", false, { Tooltip = "Auto toys also needs to be enabled" }),
		ab.Slider("Min Amount To Donate", "vials_min", 1, 10, 5),
	}, { Right = true }),

	ab.Folder("Coconut Crab", {
		ab.Switch("Auto Kill Coconut Crab", "crab", false),
		ab.Switch("Auto Oil", "crab_oil", false),
	}),

	ab.Folder("Mondo Chick", {
		ab.Switch("Auto Kill Mondo Chick", "mondo", false),
		ab.Switch("Collect Mondo Chick Loot", "mondo_loot", false),
		ab.Slider("Time To Kill Mondo Chick At (minutes)", "mondo_time", 1, 15, 15),
		ab.Switch("Prepare To Kill Mondo Chick", "mondo_prep", false),
		ab.Slider("Time Before Spawning (seconds)", "mondo_prep_time", 1, 60, 20),
	}),

	ab.Folder("Stump Snail", {
		ab.Switch("Train Stump Snail", "snail", false),
		ab.Switch("Auto Shell Amulet", "amulet_snail", false),
		ab.Switch("Auto Keep Old", "amulet_snail_old", false),
		ab.Button("Configure Amulet", "amulet_snail_open"),
	}, { Right = true }),

	ab.Folder("Ant Challenge", {
		ab.Switch("Auto Ant Challenge", "ant", false),
		ab.Switch("Auto Buy Ant Pass", "ant_buy_pass", false),
		ab.Switch("Auto Ant Amulet", "amulet_ant", false),
		ab.Switch("Auto Keep Old", "amulet_ant_old", false),
		ab.Button("Configure Amulet", "amulet_ant_open"),
	}, { Right = true }),

	ab.Folder("Beesmas", {
		ab.Switch("Auto Snowbear", "snowbear", false),
		ab.Switch("Auto Robo Party", "roboparty", false),
		ab.Switch("Auto Spawn Robo Party", "roboparty_spawn", false),
		ab.Dropdown("Mobs To Kill", "roboparty_mobs_bl", {
			"Party Cogmower",
			"Party Cogturret",
			"Party Mechsquito",
			"Party Mega Mechsquito",
		}, nil, { Multiple = true, Blacklist = true }),
	}, { Right = true, ShowIf = { Id = isBeesmas } }),
})
