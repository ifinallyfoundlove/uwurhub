-- @module PopupModals: Registry of UI popup modal openers and tab schemas

local wrapSchemaModal = Modules.SettingsPopup()

return {
	Changelogs = Modules.ChangelogsPopup(),

	DupedTokens = Modules.AllowedDupedTokensModal(),
	PriorityTokens = Modules.PriorityTokensModal(),
	FarmPriorities = Modules.FarmingPrioritiesModal(),

	Materials = Modules.MaterialsModal(),
	MemoryMatch = Modules.MemoryMatchBlacklistModal(),
	Stickers = Modules.StickerModal(),

	Blooms = wrapSchemaModal(Modules.BloomPrioritiesTab()),
	Lobs = wrapSchemaModal(Modules.LobPrioritiesTab()),
	Petals = wrapSchemaModal(Modules.PetalPrioritiesTab()),
	Smiley = wrapSchemaModal(
		Modules.SmileyConditionsTab(),
		"Will always collect if smiley expires in less than 6 seconds"
	),

	Schemas = {
		Modules.BloomPrioritiesTab(),
		Modules.DupedTokensTab(),
		Modules.FarmingPrioritiesTab(),
		Modules.LobPrioritiesTab(),
		Modules.MaterialsTab(),
		Modules.MemoryMatchBlacklistTab(),
		Modules.PetalPrioritiesTab(),
		Modules.PriorityTokensTab(),
		Modules.SmileyConditionsTab(),
		Modules.StickersTab(),
	},
}
