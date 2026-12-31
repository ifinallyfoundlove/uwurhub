-- @module MemoryMatchBlacklistTab: Builds the Memory Match Items Blacklist UI tab grouped by game type

local ui = Modules.UiSchema()
local gameTypes = Modules.GameBridge().MemoryMatchGameTypes

local folders = {}

for gameType, _ in gameTypes do
	local folder = ui.Folder(gameType, {
		ui.Dropdown("Blacklisted Items", `memorymatch_bl_{gameType}`, {}, nil, {
			Multiple = true,
			Width = 250,
		}),
	})

	table.insert(folders, folder)
end

return ui.Tab("Memory Match Items Blacklist", "", folders)
