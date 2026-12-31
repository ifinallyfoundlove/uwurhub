-- @module FarmingTab: Builds the Farming UI tab with Features, Tokens, Convert, and Sprouts & Puffs sections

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

return ab.Tab("Farming", "rbxassetid://10723407389", {
	ab.NavBar("Features", {
		ab.Folder("Farming", {
			ab.Dropdown("Field", "field", nil, "Dandelion Field", {
				Field = true,
				Values = fieldsData.List,
			}),
			ab.Switch("Autofarm", "autofarm", false),
		}, { Enabled = true }),

		ab.Folder("Face Settings", {
			ab.Switch("Face Balloons During Tidal Surge", "face_balloons", false),
			ab.Switch("Face Golden Balloons During Tidal Surge", "face_gballoons", false),

			ab.Switch("Face Bubbles", "face_bubbles", false),
			ab.Switch("Face Golden Bubbles", "face_gbubbles", false),

			ab.Switch("Face Blooms", "face_blooms", false),
			ab.Switch("Face Center", "face_center", false),

			ab.Switch("Face Direction", "face_direction", false),
			ab.Dropdown("Direction To Face", "face_direction_dir", { "North", "West", "South", "East" }, "North", {
				ShowIf = { Id = "face_direction" },
			}),

			ab.Switch("Face Fires", "face_fires", false),
			ab.Switch("Refresh Flames", "face_refresh", false, { Indent = true }),
			ab.Dropdown("Face Method", "face_method", { "Shift Lock", "BodyGyro" }, "Shift Lock"),
		}, { Right = true, Enabled_D = true }),

		ab.Folder("Guiding Star Settings", {
			ab.Switch("Farm Guiding Star", "guiding", false),
			ab.Dropdown(
				"Allowed Fields",
				"guidingfieldsbl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true, Width = 250 }
			),
		}, { Enabled_D = true }),

		ab.Folder("Follow Player", {
			ab.Label"This will not work if both are true:",
			ab.Label"- Hide other players is enabled",
			ab.Label"- Websocket is disabled",

			ab.Dropdown("Follow Player", "follow", nil, "None", { Start = "None", Values = getOtherPlayerNames }),
			ab.Dropdown(
				"Allowed Fields",
				"follow_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ab.Switch("Place Sprinkler Only", "follow_sprinkler_only", false),
		}),

		ab.Folder("Badges", {
			ab.Switch("Farm Badges", "badges", false),
			ab.Dropdown(
				"Allowed Badges",
				"badges_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ab.Dropdown("Priority", "badges_prio", {
				"Highest Level",
				"Lowest Level",
				"Lowest Pollen Needed",
			}, "Lowest Pollen Needed"),
			ab.Switch("Auto Claim Badges", "badges_claim", false),
		}),
	}),
	ab.NavBar("Tokens", {
		ab.Folder("Tokens", {
			ab.Switch("Farm Digital Smiley", "smiley", true, { Settings = "smiley_open" }),
			ab.Switch("Farm Digital Duped Tokens", "duped_tokens", false, { Settings = "duped_tokens_open" }),

			ab.Switch("Farm Honey Tokens", "honey_tokens", false),
			ab.Button("Priority Tokens", "priority_tokens_open"),
		}, { Enabled = true }),

		ab.Folder("Farm Settings", {
			ab.Button("Farming Priorities", "farm_priorities_open"),
			ab.Switch("Auto Gummy Star", "gummy_star", true),

			ab.Switch("Farm Blooms", "blooms", false, { Settings = "blooms_open" }),
			ab.Switch("Farm Petals", "petals", true, { Settings = "petals_open" }),
			ab.Switch("Farm Lobs", "lobs", true, { Settings = "lobs_open" }),

			ab.Switch("Farm Fuzz Bombs", "fuzz_bombs", false),
			ab.Switch("Farm Leaves", "leaves", false),
			ab.Switch("Farm Marks", "marks", false),

			ab.Switch("Farm Under Clouds", "clouds", true),
			ab.Switch("Farm Under Balloons", "balloons", false),
		}, { Right = true, Enabled_D = true }),

		ab.Folder("Red", {
			ab.Switch("Auto Scorching Star (0 = no limit)", "scorching", true),
			ab.Slider("Maximum Scorching Score", "scorching_score", 0, 250, 250, {
				Indent = true,
				ShowIf = { Id = "scorching" },
			}),

			ab.Switch("Auto Line Up X-Flame (When >= 18)", "xflame", false),
			ab.Slider("Minimum Scorching Tokens To Line Up", "xflame_tokens", 0, 29, 25, {
				Indent = true,
				ShowIf = { Id = "xflame" },
			}),

			ab.Switch("Farm Fires", "flames", false),
			ab.Switch("Farm Precise", "precise", true),

			ab.Switch("Farm Precise Mark", "precise_mark", true, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
			ab.Switch("Stand In Mark To Build Scorching Boost Tokens", "precise_mark_stand", false, {
				Indent = true,
				ShowIf = { Id = "precise" },
			}),
		}, { Enabled_D = true }),

		ab.Folder("Blue", {
			ab.Switch("Auto Pop Star", "pop_star", true),
			ab.Switch("Farm Bubbles", "bubbles", false),
		}, { Enabled_D = true }),

		ab.Folder("Coconuts & Showers", {
			ab.Switch("Farm Combo Coconuts", "combo", true),
			ab.Switch("Change Field (Alt)", "combo_field", false, { Indent = true }),
			ab.Slider("Maximum Combo Amount", "combo_amount", 1, 100, 100),
			ab.Label"Set this to 100 to always farm",

			ab.Switch("Farm Coconuts", "coconuts", true),
			ab.Switch("Farm Showers", "showers", true),
		}, { Right = true, Enabled_D = true }),
	}),

	ab.NavBar("Convert", {
		ab.Folder("Convert Settings", {
			ab.Switch("Convert Honey", "convert_honey", true),
			ab.Slider("Convert Honey At", "convert_honey_at", 1, 100, 100, {
				Indent = true,
				ShowIf = { Id = "convert_honey" },
			}),

			ab.Switch("Wait Before Converting", "convert_wait", false),
			ab.Slider("Time To Wait (seconds)", "convert_wait_time", 1, 60, 15, {
				Indent = true,
				ShowIf = { Id = "convert_wait" },
			}),

			ab.Switch("Stand In Precise Crosshair", "convert_precise_stand", true),
			ab.Slider("Stand In Precise Crosshair At", "convert_precise_stand_at", 1, 100, 75, {
				Indent = true,
				ShowIf = { Id = "convert_precise_stand" },
			}),

			ab.Switch("Stand In Coconut To Convert", "convert_coconut_stand", false),
			ab.Slider("Stand In Coconut At", "convert_coconut_stand_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			ab.Switch("Use Coconuts", "convert_coconut_use", false, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),
			ab.Slider("Use Coconut At", "convert_coconut_use_at", 1, 100, 85, {
				Indent = true,
				ShowIf = { Id = "convert_coconut_stand" },
			}),

			ab.Switch("Instant Convert", "convert_instant", false),
			ab.Dropdown("Instant Convert Type", "convert_allowed_instants", {
				"Honey Wreath",
				"Micro Converter",
				"Ticket Converters",
				"Whirligig",
			}, nil, { Multiple = true, Width = 250, Indent = true, ShowIf = { Id = "convert_instant" } }),

			ab.Switch("Collect Festive Blessing", "convert_festive_gift", false),
			ab.Switch("Convert Only When In Field", "convert_field", false),
			ab.Switch("Reset When Converting", "convert_reset", false),
		}, { Enabled = true }),

		ab.Folder("Balloon Settings", {
			ab.Switch("Convert Hive Balloon", "convert_balloon", false),
			ab.Slider("Convert Balloon At (blessing minutes)", "convert_balloon_at", 5, 55, 30),
			ab.Switch("Use Enzymes For Converting Balloon", "convert_enzymes", false),

			ab.Switch("Convert Balloon When Bag Full", "convert_balloon_bag", false),
			ab.Switch("Require Max Bubble Bloat", "convert_balloon_bloat", false, {
				Indent = true,
				ShowIf = { Id = "convert_balloon_bag" },
			}),

			ab.Switch("Auto Honey Mask For Balloon", "convert_honey_mask", false),
			ab.Switch("Auto Honey Mask For Honey Wreath", "convert_honey_mask_wreath", false, {
				Tooltip = "Instant Convert also needs to be enabled with Honey Wreath selected",
				ShowIf = { Id = isBeesmas },
			}),

			ab.Dropdown("Default Mask", "convert_default_mask", {
				"Demon Mask",
				"Diamond Mask",
				"Gummy Mask",
				"Bubble Mask",
				"Fire Mask",
			}, "Diamond Mask", { Width = 250 }),
		}, { Right = true, Enabled_D = true }),

		ab.Folder("Beesmas Settings", {
			ab.Switch("Maintain Cool Breeze When Converting", "convert_cool_breeze", false),
			ab.Switch("Use Snowflake To Convert", "convert_snowflake", false),
			ab.Slider("Use Snowflake At", "convert_snowflake_at", 1, 100, 95, {
				Indent = true,
				ShowIf = { Id = "convert_snowflake" },
			}),
		}, { Right = true, Enabled_D = true, ShowIf = { Id = isBeesmas } }),
	}),

	ab.NavBar("Sprouts & Puffs", {
		ab.Folder("Sprout Settings", {
			ab.Switch("Farm Sprouts", "sprouts_enabled", false),
			ab.Dropdown(
				"Allowed Fields",
				"sprouts_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ab.Dropdown("Sprout Rarity", "sprouts_rarity_bl", {
				"Basic",
				"Rare",
				"Moon",
				"Gummy",
				"Epic+",
			}, nil, { Multiple = true, Blacklist = true }),

			ab.Switch("Auto Plant Sprouts", "sprouts_plant", false),
			ab.Switch("Day Only", "sprouts_plant_day", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ab.Switch("Night Only", "sprouts_plant_night", false, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ab.Switch("Collect Tokens", "sprouts_collect", true, { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
			ab.TextBox("Amount To Plant", "sprouts_amount", nil, {
				Number = true,
				Clear = true,
				Width = 178,
				Indent = true,
				ShowIf = { Id = "sprouts_plant" },
			}),
			ab.Label("Amount Left: 0?", "sprouts_left", { Indent = true, ShowIf = { Id = "sprouts_plant" } }),
		}, { Enabled = true }),

		ab.Folder("Puffshrooms", {
			ab.Switch("Farm Puffshrooms", "puffs_enabled", false),
			ab.Switch("High Level Priority", "puffs_high_lvl_priority", false),
			ab.Switch("Maintain 100x Blessing", "puffs_maintain", false),
			ab.Slider("Minimum Level", "puffs_min_lvl", 1, 30, 1),
			ab.Slider("Maximum Level", "puffs_max_lvl", 1, 30, 15),
			ab.Slider("Minimum Time (seconds)", "puffs_min_time", 1, 60, 30),

			ab.Dropdown("Minimum Rarity", "puffs_min_rarity", {
				"Common",
				"Rare",
				"Epic",
			}, "Common"),

			ab.Dropdown(
				"Allowed Fields",
				"puffs_fields_bl",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true, Blacklist = true }
			),
			ab.Dropdown(
				"Priority Fields",
				"puffs_priority_fields",
				fieldsData.AllFields,
				nil,
				{ Field = true, Multiple = true }
			),
		}, { Right = true, Enabled_D = true }),
	}),
})
