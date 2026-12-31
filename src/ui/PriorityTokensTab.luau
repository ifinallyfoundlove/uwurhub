-- @module PriorityTokensTab: Builds the Priority Tokens UI tab aggregating base, ability, loot, and treat tokens
local ui = Modules.UiSchema()

local baseTokens = Modules.TokenCatalog()
local tokenCategories = Modules.PriorityTokenLists()

local tokenNames = {}
local defaultTokens = {}

for _, categoryTokens in { baseTokens, tokenCategories.Ability, tokenCategories.Loot, tokenCategories.Treats } do
	for _, token in categoryTokens do
		table.insert(tokenNames, token.Name)

		if token.Default then
			defaultTokens[token.Name] = true
		end
	end
end

return ui.Tab("Priority Tokens", "", {
	ui.Folder("Priority Tokens", {
		ui.Dropdown("Priority Tokens", "priority_tokens", tokenNames, defaultTokens, {
			Multiple = true,
		}),
	}),
})
