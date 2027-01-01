-- @module SettingsTab: UI tab definition for movement, general settings, auto rejoin, UI customization, and anti-lag
local ui = Modules.UiSchema()
local theme = Modules.UiTheme()

return ui.Tab("Settings", theme.SettingsIcon, {
	ui.Folder("Movement", {
		ui.Switch("Use Red Cannon", "cannon", false),
		ui.Switch("Use Jump Shortcuts", "jump_shortcuts", false),
		ui.Switch("Use Glider", "glider", false),
		ui.Dropdown("Pathfinding Mode", "pathfind_mode", {
			"Default (Node-by-Node)",
			"Direct Shortcut (Experimental)",
		}, "Default (Node-by-Node)", {
			Width = 250,
			Tooltip = "Direct Shortcut skips intermediate flat waypoints when there is a clear, obstacle-free, grounded line of sight.",
		}),
	}, { Enabled = true }),

	ui.Folder("Settings", {
		ui.Switch("Anonymous Mode", "anonymous", false, {
			Tooltip = "This hides names at hives and alerts (client side)",
		}),
		ui.Switch("Enable Websocket", "enable_websocket", false, {
			Confirm = "This will disable graphs and live field updates when following other uwurhub players.",
			ConfirmOn = "Disable",
		}),
		ui.Button("Open Changelogs", "changelogs_open"),
	}, { Enabled_D = true }),

	ui.Folder("Auto Rejoin", {
		ui.Switch("Auto Rejoin", "auto_rejoin", false),
		ui.Switch("Public Server Fallback", "auto_rejoin_public_fallback", true, {
			Tooltip = "Join a public server if the private server is unavailable or the original server cannot be rejoined.",
		}),
		ui.TextBox("Private Server Link", "private_server_link", ""),
		ui.Button("Join Private Server", "private_server_join"),
	}, { Enabled_D = true }),

	ui.Folder("User Interface", {
		ui.Switch("Slider Text Boxes", "slider_text_boxes", false),
		ui.Switch("Mobile Toggle Button", "mobile_toggle", false),
		ui.Switch("Start Minimized", "start_minimized", false, { Indent = true, ShowIf = { Id = "mobile_toggle" } }),

		ui.TextBox("Window Title", "window_title", ""),
		ui.TextBox("Window Background", "window_background", ""),
		ui.TextBox("Window Scale", "window_scale", nil, { Number = true }),
		ui.ColorPicker("Configure Color", "color", `#{theme.OriginalColor:ToHex()}`),
	}, { Enabled_D = true }),

	ui.Folder("Anti Lag", {
		ui.Switch("Hide Tokens", "hide_tokens", false),
		ui.Switch("Only Hide Honey Tokens", "hide_honey_tokens", false, {
			Indent = true,
			ShowIf = { Id = "hide_tokens" },
		}),

		ui.Switch("Hide Particles", "hide_particles", false),
		ui.Dropdown("Hidden Particles", "hide_particles_bl", {
			"Precise Targets",
			"Flames",
			"Combo Coconuts",
			"Coconuts",
			"Lobs",
			"Bubbles",
			"Showers",
			"Star Saw",
			"Petals",
			"Triangulate",
		}, nil, { Multiple = true, Blacklist = true, Width = 250 }),

		ui.Switch("Hide Duped Tokens", "hide_duped_tokens", false),
		ui.Switch("Hide Blooms", "hide_blooms", false),
		ui.Switch("Hide Marks", "hide_marks", false),
		ui.Switch("Destroy Bees", "hide_bees", false),
		ui.Switch("Destroy Flowers", "hide_flowers", false),
		ui.Switch("Destroy Balloons", "hide_balloons", false),
		ui.Switch("Destroy Textures", "hide_textures", false, {
			Confirm = "Turn this off and rejoin to restore textures. Press again within 4 seconds to confirm.",
			ConfirmOn = "Enable",
		}),
		ui.Switch("Destroy Decorations", "hide_decorations", false, {
			Confirm = "Turn this off and rejoin to restore decorations. Press again within 4 seconds to confirm.",
			ConfirmOn = "Enable",
		}),
		ui.Switch("Hide Other Players", "hide_other_players", false),
		ui.Switch("Hide BSS UI", "hide_bss_ui", false),
		ui.Switch("Anti Lag", "hide_main", false),
		ui.Switch("Disable 3D Rendering", "disable_3d_rendering", false, {
			Tooltip = "Disables 3D world rendering to reduce CPU/GPU usage.",
		}),
		ui.Switch("AFK Status Overlay", "afk_overlay", true, {
			Indent = true,
			ShowIf = { Id = "disable_3d_rendering" },
		}),
		ui.Slider("FPS Cap (0 = Unlimited)", "fps_cap", 0, 240, 0),
	}, { Right = true, Enabled_D = true }),
})
