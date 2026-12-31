-- @module StickersTab: Builds the Stickers UI tab for stacker and discard sticker selection

local ui = Modules.UiSchema()

return ui.Tab("Stickers", "", {
	ui.Folder("Stickers", {
		ui.Dropdown("Stacker Stickers", "stacker_stickers", {}, nil, { Multiple = true }),
		ui.Dropdown("Discard Stickers", "discard_stickers", {}, nil, { Multiple = true }),
	}),
})
