-- @module HomeTab: Builds the Home UI tab displaying session statistics and credits
local ui = Modules.UiSchema()

return ui.Tab("Home", "rbxassetid://10723415903", {
	ui.Folder("Home", {
		ui.Label("Uptime: 00:00:00", "uptime"),
		ui.Label("Server Uptime: 00:00:00", "server_uptime"),
		ui.Label("Total Honey: 0?", "total_honey"),
		ui.Label("Session Honey: 0?", "session_honey"),
		ui.Label("Honey Per Hour: 0?", "honey_per_hour"),
		ui.Label("Honey Last Hour: 0?", "honey_last_hour"),
		ui.Button("Reset stats", "reset_stats"),
		ui.Button("Re-Execute Latest", "reexecute_latest"),
	}, { Enabled = true }),

	ui.Folder("Credits", {
		ui.Label"Script by umur (originally chris)",
		ui.Label"Dashboard by rosegoldisntgay (much love to him)",
		ui.Label"Thanks to everyone who donated!",
		ui.Button("Copy Discord", "discord_copy"),
	}, { Right = true, Enabled = true }),
})
