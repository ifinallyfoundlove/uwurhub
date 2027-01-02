-- @module FarmingTab: Builds the Farming UI tab with Features, Tokens, Convert, and Sprouts & Puffs sections
local ui = Modules.UiSchema()

local fieldsData = Modules.Fields()
local isBeesmas = Modules.GameBridge().IsBeesmas

local services = Modules.Services()
local playersService = services.Players
local localPlayer = services.LocalPlayer

local function getOtherPlayerNames()
	local playerNames = {}
	for _, player in playersService:GetPlayers() do
		if player ~= localPlayer then
			table.insert(playerNames, player.Name)
		end
	end
	return playerNames
end

return ui.Tab("Farming", "rbxassetid://10723407389", {
	ui.NavBar("Features", {
		ui.Folder("Farming", {
			ui.Dropdown("Field", "field", nil, "Dandelion Field", {
				Field = true,
				Values = fieldsData.List,
			}),
			ui.Switch("Autofarm", "autofarm", false),
		}, { Enabled = true }),

		ui.Folder("Anomalies", {
			ui.Switch("Auto Bamboo Anomaly", "anomaly_bamboo", false, {
				Tooltip = "Grows Bamboo Shoots in Bamboo Field, spring-jumps up solid shoots to collect the floating token, and loots rewards",
			}),
			ui.Switch("Collect Bamboo Loot", "anomaly_bamboo_loot", true, {
				Indent = true,
				ShowIf = { Id = "anomaly_bamboo" },
			}),
			ui.Switch("Auto Sunflower Anomaly", "anomaly_sunflower", false, {
				Tooltip = "Dodges red beams and farms inside the safe white beam during Sunflower Beams Anomaly",
			}),
			ui.Switch("Collect Sunflower Loot", "anomaly_sunflower_loot", true, {
				Indent = true,
				ShowIf = { Id = "anomaly_sunflower" },
			}),
			ui.Switch("Auto Rose Bramble Anomaly", "anomaly_rose", false, {
				Tooltip = "Prioritizes Writhing/Tenacious/nearly-broken brambles in Rose Field, dodges thorn pulses and glowing AoE, and loots rewards",
			}),
			ui.Switch("Dodge Bramble Thorns & Pulses", "anomaly_rose_dodge", true, {
				Indent = true,
				ShowIf = { Id = "anomaly_rose" },
			}),
			ui.Switch("Collect Rose Loot", "anomaly_rose_loot", true, {
				Indent = true,
				ShowIf = { Id = "anomaly_rose" },
			}),
		}, { Enabled_D = true }),

		ui.Folder("Fireflies", {
			ui.Switch("Chase Fireflies", "fireflies", false, {
				Tooltip = "Automatically chases Fireflies at night for Moon Charms, Sparkles, and stickers",
			}),
			ui.Switch("Collect Firefly Loot", "fireflies_loot", true, {
				Indent = true,
				ShowIf = { Id = "fireflies" },
			}),
			ui.Dropdown(
				"Allowed Fields",
				"fireflies_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true, Indent = true, ShowIf = { Id = "fireflies" } }
			),
		}, { Enabled_D = true }),

		ui.Folder("Face Settings", {
			ui.Switch("Face Balloons During Tidal Surge", "face_balloons", false),
			ui.Switch("Face Golden Balloons During Tidal Surge", "face_gballoons", false),

			ui.Switch("Face Bubbles", "face_bubbles", false),
			ui.Switch("Face Golden Bubbles", "face_gbubbles", false),

			ui.Switch("Face Blooms", "face_blooms", false),
			ui.Switch("Face Center", "face_center", false),

			ui.Switch("Face Direction", "face_direction", false),
			ui.Dropdown("Direction To Face", "face_direction_dir", { "North", "West", "South", "East" }, "North", {
				ShowIf = { Id = "face_direction" },
			}),

			ui.Switch("Face Fires", "face_fires", false),
			ui.Switch("Refresh Flames", "face_refresh", false, { Indent = true }),
			ui.Dropdown("Face Method", "face_method", { "Shift Lock", "BodyGyro" }, "Shift Lock"),
		}, { Right = true, Enabled_D = true }),

		ui.Folder("Guiding Star Settings", {
			ui.Switch("Farm Guiding Star", "guiding", false),
			ui.Dropdown(
				"Allowed Fields",
				"guidingfieldsbl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true, Width = 250 }
			),
		}, { Enabled_D = true }),

		ui.Folder("Follow Player", {
			ui.Label"This will not work if Hide other players is enabled",

			ui.Dropdown("Follow Player", "follow", nil, "None", { Start = "None", Values = getOtherPlayerNames }),
			ui.Dropdown(
				"Allowed Fields",
				"follow_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ui.Switch("Place Sprinkler Only", "follow_sprinkler_only", false),
		}),

		ui.Folder("Badges", {
			ui.Switch("Farm Badges", "badges", false),
			ui.Dropdown(
				"Allowed Badges",
				"badges_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ui.Dropdown("Priority", "badges_prio", {
				"Highest Level",
				"Lowest Level",
				"Lowest Pollen Needed",
			}, "Lowest Pollen Needed"),
			ui.Switch("Auto Claim Badges", "badges_claim", false),
		}),
	}),
	ui.NavBar("Tokens", {
		ui.Folder("Tokens", {
			ui.Switch("Farm Digital Smiley", "smiley", true, { Settings = "smiley_open" }),
			ui.Switch("Farm Digital Duped Tokens", "duped_tokens", false, { Settings = "duped_tokens_open" }),

			ui.Switch("Farm Honey Tokens", "honey_tokens", false),
			ui.Button("Priority Tokens", "priority_tokens_open"),
		}, { Enabled = true }),

		ui.Folder("Farm Settings", {
			ui.Button("Farming Priorities", "farm_priorities_open"),
			ui.Switch("No Farming Priority", "no_farm_priority", false, {
				Tooltip = "Disables farming priority order and mid-task interrupts; cycles enabled farm tasks freely for simpler farming or testing",
			}),
			ui.Switch("Auto Gummy Star", "gummy_star", true),

			ui.Switch("Farm Blooms", "blooms", false, { Settings = "blooms_open" }),
			ui.Switch("Farm Petals", "petals", true, { Settings = "petals_open" }),
			ui.Switch("Farm Lobs", "lobs", true, { Settings = "lobs_open" }),

			ui.Switch("Farm Fuzz Bombs", "fuzz_bombs", false),
			ui.Switch("Farm Leaves", "leaves", false),
			ui.Switch("Farm Marks", "marks", false),

			ui.Switch("Farm Under Clouds", "clouds", true),
			ui.Switch("Farm Under Balloons", "balloons", false),
		}, { Right = true, Enabled_D = true }),

		ui.Folder("Red", {
			ui.Switch("Auto Scorching Star (0 = no limit)", "scorching", true),
			ui.Slider("Maximum Scorching Score", "scorching_score", 0, 250, 250, {
				Indent = true,
				ShowIf = { Id = "scorching" },
			}),

			ui.Switch("Auto Line Up X-Flame (When >= 18)", "xflame", false),
			ui.Slider("Minimum Scorching Tokens To Line Up", "xflame_tokens", 0, 29, 25, {
				Indent = true,
				ShowIf = { Id = "xflame" },
			}),

			ui.Switch("Farm Fires", "flames", false),
			ui.Switch("Refresh Flames", "flames_refresh", false, {
				Indent = true,
				ShowIf = { Id = "flames" },
				Tooltip = "Waits before stepping into normal flames so Dark Scythe refreshes them later for more Scorching Star",
			}),
			ui.Slider("Refresh Delay (seconds)", "flames_refresh_delay", 1, 8, 3.5, {
				Indent = true,
				Step = 0.5,
				ShowIf = { Id = "flames_refresh" },
			}),
			ui.Switch("Farm Precise", "precise", true),

			ui.Switch("Farm Precise Mark", "precise_mark", true, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
			ui.Switch("Stand In Mark To Build Scorching Boost Tokens", "precise_mark_stand", false, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
		}, { Enabled_D = true }),

		ui.Folder("Blue", {
			ui.Switch("Auto Pop Star", "pop_star", true),
			ui.Switch("Farm Bubbles", "bubbles", false),
		}, { Enabled_D = true }),

		ui.Folder("Coconuts & Showers", {
			ui.Switch("Farm Combo Coconuts", "combo", true),
			ui.Switch("Change Field (Alt)", "combo_field", false, { Indent = true }),
			ui.Slider("Maximum Combo Amount", "combo_amount", 1, 100, 100),
			ui.Label"Set this to 100 to always farm",

			ui.Switch("Farm Coconuts", "coconuts", true),
			ui.Switch("Farm Showers", "showers", true),
		}, { Right = true, Enabled_D = true }),
	}),

	ui.NavBar("Convert", {
		ui.Folder("Convert Settings", {
			ui.Switch("Convert Honey", "convert_honey", true),
			ui.Slider("Convert Honey At", "convert_honey_at", 1, 100, 100, {
				Indent = true,
				ShowIf = { Id = "convert_honey" },
			}),

			ui.Switch("Wait Before Converting", "convert_wait", false),
			ui.Slider("Time To Wait (seconds)", "convert_wait_time", 1, 60, 15, {
				Indent = true,
				ShowIf = { Id = "convert_wait" },
			}),

			ui.Switch("Stand In Precise Crosshair", "convert_precise_stand", true),
			ui.Slider("Stand In Precise Crosshair At", "convert_precise_stand_at", 1, 100, 75, {
				Indent = true,
				ShowIf = { Id = "convert_precise_stand" },
			}),

			ui.Switch("Stand In Coconut To Convert", "convert_coconut_stand", false),
			ui.Slider("Stand In Coconut At", "convert_coconut_stand_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			ui.Switch("Use Coconuts", "convert_coconut_use", false, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			ui.Slider("Use Coconut At", "convert_coconut_use_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),

			ui.Switch("Instant Convert", "convert_instant", false),
			ui.Dropdown("Instant Convert Type", "convert_allowed_instants", {
				"Honey Wreath",
				"Micro Converter",
				"Ticket Converters",
				"Whirligig",
			}, nil, { Multiple = true, Width = 250, Indent = true, ShowIf = { Id = "convert_instant" } }),

			ui.Switch("Collect Festive Blessing", "convert_festive_gift", false),
			ui.Switch("Convert Only When In Field", "convert_field", false),
			ui.Switch("Reset When Converting", "convert_reset", false),
		}, { Enabled = true }),

		ui.Folder("Balloon Settings", {
			ui.Switch("Convert Hive Balloon", "convert_balloon", false),
			ui.Slider("Convert Balloon At (blessing minutes)", "convert_balloon_at", 5, 55, 30, { Indent = true, ShowIf = { Id = "convert_balloon" } }),
			ui.Switch("Use Enzymes For Converting Balloon", "convert_enzymes", false),

			ui.Switch("Convert Balloon When Bag Full", "convert_balloon_bag", false),
			ui.Switch("Require Max Bubble Bloat", "convert_balloon_bloat", false, {
				Indent = true,
				ShowIf = { Id = "convert_balloon_bag" },
			}),

			ui.Switch("Auto Honey Mask For Balloon", "convert_honey_mask", false),
			ui.Switch("Auto Honey Mask For Honey Wreath", "convert_honey_mask_wreath", false, {
				Tooltip = "Instant Convert also needs to be enabled with Honey Wreath selected",
				ShowIf = { Id = isBeesmas },
			}),

			ui.Dropdown("Default Mask", "convert_default_mask", {
				"Demon Mask",
				"Diamond Mask",
				"Gummy Mask",
				"Bubble Mask",
				"Fire Mask",
			}, "Diamond Mask", { Width = 250 }),
		}, { Right = true, Enabled_D = true }),

		ui.Folder("Beesmas Settings", {
			ui.Switch("Maintain Cool Breeze When Converting", "convert_cool_breeze", false),
			ui.Switch("Use Snowflake To Convert", "convert_snowflake", false),
			ui.Slider("Use Snowflake At", "convert_snowflake_at", 1, 100, 95, {
				Indent = true,
				ShowIf = { Id = "convert_snowflake" },
			}),
		}, { Right = true, Enabled_D = true, ShowIf = { Id = isBeesmas } }),
	}),

	ui.NavBar("Sprouts & Puffs", {
		ui.Folder("Sprout Settings", {
			ui.Switch("Farm Sprouts", "sprouts_enabled", false),
			ui.Dropdown(
				"Allowed Fields",
				"sprouts_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ui.Dropdown("Sprout Rarity", "sprouts_rarity_bl", {
				"Basic",
				"Rare",
				"Moon",
				"Gummy",
				"Epic+",
			}, nil, { Multiple = true, Blacklist = true }),

			ui.Switch("Auto Plant Sprouts", "sprouts_plant", false),
			ui.Switch("Day Only", "sprouts_plant_day", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ui.Switch("Night Only", "sprouts_plant_night", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ui.Switch("Collect Tokens", "sprouts_collect", true, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ui.TextBox("Amount To Plant", "sprouts_amount", nil, {
				Number = true,
				Clear = true,
				Width = 178,
				Indent = true,
				ShowIf = { Id = "sprouts_plant" },
			}),
			ui.Label("Amount Left: 0?", "sprouts_left", { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
		}, { Enabled = true }),

		ui.Folder("Puffshrooms", {
			ui.Switch("Farm Puffshrooms", "puffs_enabled", false),
			ui.Switch("High Level Priority", "puffs_high_lvl_priority", false),
			ui.Switch("Maintain 100x Blessing", "puffs_maintain", false),
			ui.Slider("Minimum Level", "puffs_min_lvl", 1, 30, 1),
			ui.Slider("Maximum Level", "puffs_max_lvl", 1, 30, 15),
			ui.Slider("Minimum Time (seconds)", "puffs_min_time", 1, 60, 30),

			ui.Dropdown("Minimum Rarity", "puffs_min_rarity", {
				"Common",
				"Rare",
				"Epic",
			}, "Common"),

			ui.Dropdown(
				"Allowed Fields",
				"puffs_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ui.Dropdown(
				"Priority Fields",
				"puffs_priority_fields",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true }
			),
		}, { Right = true, Enabled_D = true }),
	}),
})
