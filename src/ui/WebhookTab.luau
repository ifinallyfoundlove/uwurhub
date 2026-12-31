-- @module WebhookTab: UI tab definition for Discord webhook notifications, graphs, and dashboard settings
local ui = Modules.UiSchema()

return ui.Tab("Webhook", "rbxassetid://10723426722", {
	ui.Folder("Webhook", {
		ui.Switch("Enable Webhook", "webhook", false),
		ui.TextBox("Webhook URL", "webhook_url", ""),
		ui.Slider("Webhook Interval (minutes)", "webhook_interval", 1, 60, 5),
		ui.Button("Send Test", "webhook_test"),
	}, { Enabled = true }),

	ui.Folder("Webhook Settings", {
		ui.Switch("Send Balloon Pollen", "webhook_balloon", true),
		ui.Switch("Send Nectars", "webhook_nectars", true),
		ui.Switch("Send Planters", "webhook_planters", true),
		ui.Switch("Send Items", "webhook_items", true),
		ui.Switch("Send Console", "webhook_console", false),
		ui.Switch("Send Quest Done", "webhook_quest_done", false),
		ui.Switch("Send Stickers", "webhook_stickers", false),
		ui.Switch("Send Beequips", "webhook_beequips", false),
		ui.Switch("Send Digital Bee Drives", "webhook_drives", true),
		ui.Switch("Send Dapper Bear Shop", "webhook_dappershop", true),
		ui.Switch("Send Disconnect", "webhook_disconnect", false),
		ui.TextBox("Disconnect Ping ID", "webhook_disconnect_id", ""),
	}, { Right = true, Enabled_D = true }),

	ui.Folder("Graph Settings", {
		ui.Switch("Enabled", "webhook_graph", false),
		ui.TextBox("Webhook URL", "webhook_graph_url", ""),
		ui.Button("Send Test (Graph)", "webhook_graph_test"),
	}),

	ui.Folder("Dashboard", {
		ui.Switch("Enable Dashboard", "dashboard", false),
		ui.TextBox("API Key", "dashboard_key", ""),
		ui.Button("Copy Link", "dashboard_copy"),
	}),
})
