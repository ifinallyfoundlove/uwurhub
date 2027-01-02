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
	RbcMaterials = wrapSchemaModal(Modules.RbcMaterialsTab()),
	RbcBeePriority = wrapSchemaModal(Modules.RbcBeePriorityTab()),
	RbcUpgrades = wrapSchemaModal(Modules.RbcUpgradesTab()),
	CogAmulet = wrapSchemaModal(Modules.CogAmuletTab()),
	HiveCombos = Modules.HiveComboModal(),

	Schemas = {
		Modules.BloomPrioritiesTab(),
		Modules.CogAmuletTab(),
		Modules.DupedTokensTab(),
		Modules.FarmingPrioritiesTab(),
		Modules.LobPrioritiesTab(),
		Modules.MaterialsTab(),
		Modules.MemoryMatchBlacklistTab(),
		Modules.PetalPrioritiesTab(),
		Modules.PriorityTokensTab(),
		Modules.RbcBeePriorityTab(),
		Modules.RbcMaterialsTab(),
		Modules.RbcUpgradesTab(),
		Modules.SmileyConditionsTab(),
		Modules.StickersTab(),
	},
}
