-- @module LobPrioritiesTab: UI tab for configuring token lob toggles and priorities
local Components = Modules.UiSchema()

local lobTokens = Modules.LobTokens()
local tokenCount = #lobTokens

local folders = {}
local keyPrefix = "lobs_"

for _, token in lobTokens do
	local tokenName = token.Name
	local tokenKey = tokenName:gsub(" ", "_"):lower()

	local controls = {
		Components.Switch(tokenName, keyPrefix .. tokenKey, true),

		Components.Slider("Priority", keyPrefix .. tokenKey .. "_prio", 1, tokenCount, 1, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = keyPrefix .. tokenKey },
		}),
	}

	table.insert(folders, Components.Folder(tokenName, controls))
end

return Components.Tab("Lob Priorities", "", folders)
