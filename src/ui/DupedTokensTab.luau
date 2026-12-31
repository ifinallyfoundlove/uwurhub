-- @module DupedTokensTab: Builds the Duped Tokens UI tab with an allowed duped tokens multi-select dropdown

local ui = Modules.UiSchema()
local tokenList = Modules.TokenCatalog()

local tokenNames = {}
local defaultTokens = {}

for _, token in tokenList do
	table.insert(tokenNames, token.Name)

	if token.Default then
		defaultTokens[token.Name] = true
	end
end

return ui.Tab("Duped Tokens", "", {
	ui.Folder("Duped Tokens", {
		ui.Dropdown("Allowed Duped Tokens", "duped_tokens_wl", tokenNames, defaultTokens, {
			Multiple = true,
		}),
	}),
})
