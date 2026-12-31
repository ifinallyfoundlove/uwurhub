-- @module FarmingPrioritiesTab: Builds the Farming Priorities UI tab with a priority configuration text box

local ui = Modules.UiSchema()
local defaultPriorities = Modules.FarmPriorities().Default

return ui.Tab("Farming Priorities", "", {
	ui.Folder("Farming Priorities", {
		ui.TextBox("Farming Priorities", "farm_priorities", defaultPriorities),
	}),
})
