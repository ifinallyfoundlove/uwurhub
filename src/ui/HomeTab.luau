-- @module HomeTab: Builds the Home UI tab displaying session statistics and credits

return ab.Tab("Home", "rbxassetid://10723415903", {
	ab.Folder("Home", {
		ab.Label("Uptime: 00:00:00", "uptime"),
		ab.Label("Server Uptime: 00:00:00", "server_uptime"),
		ab.Label("Session Honey: 0?", "session_honey"),
		ab.Label("Honey Per Hour: 0?", "honey_per_hour"),
		ab.Label("Honey Last Hour: 0?", "honey_last_hour"),
		ab.Button("Reset stats", "reset_stats"),
	}, { Enabled = true }),

	ab.Folder("Credits", {
		ab.Label"Script by chris12089",
		ab.Label"Dashboard by rosegoldisntgay",
		ab.Label"Thanks to everyone who donated!",
		ab.Button("Copy Discord", "discord_copy"),
	}, { Right = true, Enabled = true }),
})
