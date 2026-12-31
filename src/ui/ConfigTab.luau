-- @module ConfigTab: UI tab definition for config management, autoload profiles, and import/export
local ui = Modules.UiSchema()
local state = Modules.SessionState()

local profileManager = Modules.AutoloadManager()
local configManager = Modules.ConfigManager_ah()

return ui.Tab("Config", "rbxassetid://10747372167", {
	ui.Folder("Config", {
		ui.Label("Loaded config: ?", "config_loaded"),
		ui.Dropdown("Select config", "config_select", nil, nil, { Values = configManager.ListConfigs }),
		ui.Button("Load config", "config_load"),
		ui.Button("Duplicate config", "config_duplicate"),
		ui.Button("Save to config", "config_save", {
			Confirm = function()
				return `Press again to save to {state.SelectedConfig}`
			end,
		}),
		ui.Button("Delete config", "config_delete", {
			Confirm = function()
				return `Press again to delete {state.SelectedConfig}`
			end,
		}),
	}, { Enabled = true }),

	ui.Folder("Create & Rename", {
		ui.TextBox("Create new config", "config_create", nil, { Clear = true }),
		ui.TextBox("Rename selected config", "config_rename", nil, { Clear = true }),
	}, { Enabled = true }),

	ui.Folder("Autoload", {
		ui.Label("Autoload profile: ?", "profile_current"),
		ui.Dropdown("Select profile", "profile_select", nil, nil, { Values = profileManager.GetMap }),
		ui.TextBox("Add profile (username)", "profile_add", nil, { Clear = true }),
		ui.Button("Set config for profile", "profile_set"),
		ui.Button("Delete profile", "profile_delete", {
			Confirm = function()
				return `Press again to delete {state.SelectedProfile.Username}`
			end,
		}),
	}, { Right = true, Enabled_D = true }),

	ui.Folder("Import & Export", {
		ui.Label("Not saved/imported:"),
		ui.Label("- Webhook URL, Dashboard API key"),
		ui.Label("- Sticker discard and bq discard"),
		ui.Button("Export config to clipboard", "config_export"),
		ui.Label("This will replace your loaded config"),
		ui.TextBox("Import config", "config_import", nil, { Clear = true }),
	}, { Right = true, Enabled_D = true }),
})
