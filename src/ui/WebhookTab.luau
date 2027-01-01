-- @module WebhookTab: UI tab definition for Discord webhook notifications, tracked stickers, and dashboard settings
local ui = Modules.UiSchema()
local stickerTypes = Modules.GameBridge().StickerTypes

local stickerNames = {}
for stickerName, stickerInfo in stickerTypes do
	if not (stickerInfo.Test or stickerInfo.System or stickerInfo.HiddenFromIndex) then
		table.insert(stickerNames, stickerName)
	end
end

table.sort(stickerNames, function(leftName, rightName)
	local leftSort = stickerTypes[leftName].SortID or math.huge
	local rightSort = stickerTypes[rightName].SortID or math.huge
	return if leftSort == rightSort then leftName < rightName else leftSort < rightSort
end)

return ui.Tab("Webhook", "rbxassetid://10723426722", {
	ui.Folder("Webhook", {
		ui.Switch("Enable Webhook", "webhook", false),
		ui.TextBox("Webhook URL", "webhook_url", ""),
		ui.Slider("Webhook Interval (minutes)", "webhook_interval", 1, 60, 5),
		ui.Switch("Hourly Summary", "webhook_hourly", false),
		ui.TextBox("Session Honey Target Ping", "webhook_honey_target", "", { Number = true }),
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
		ui.Dropdown("Tracked Stickers", "webhook_tracked_stickers", stickerNames, nil, {
			Multiple = true,
			Indent = true,
			Width = 250,
		}),
		ui.Switch("Instant Sticker Alert", "webhook_sticker_instant", true, { Indent = true }),
		ui.TextBox("Sticker Alert Ping ID", "webhook_sticker_ping_id", "", { Indent = true }),
		ui.Switch("Send Beequips", "webhook_beequips", false),
		ui.Switch("Send Digital Bee Drives", "webhook_drives", true),
		ui.Switch("Send Stump Snail", "webhook_snail", true),
		ui.Switch("Send Commando Chick", "webhook_commando", true),
		ui.Switch("Send Dapper Bear Shop", "webhook_dappershop", true),
		ui.Switch("Send Disconnect", "webhook_disconnect", false),
		ui.TextBox("Disconnect Ping ID", "webhook_disconnect_id", "", {
			Indent = true,
			ShowIf = { Id = "webhook_disconnect" },
		}),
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
