-- @module AllowedDupedTokensModal: Modal UI for whitelisting allowed duped ability tokens
local config = Modules.ConfigManager()
local createModal = Modules.SearchModal()
local createToggle = Modules.UiSwitch()

local abilityTokens = Modules.TokenCatalog()
local activeModal

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local whitelist = config.State.duped_tokens_wl
	local modal = createModal(uiContext.Screen, uiContext.Main, "Allowed Duped Tokens")
	activeModal = modal.Instance

	local box = modal.Box
	local searchBox = box.TextBox

	local toggleSearchMap = {}
	local updateCallbacks = {}

	for _, tokenInfo in abilityTokens do
		local tokenName = tokenInfo.Name
		local settingKey = `duped_tokens_wl_{tokenName}`
		local isEnabled = type(whitelist) == "table" and whitelist[tokenName] == true

		local toggle = createToggle(box, tokenName, settingKey, isEnabled, function(_, enabled)
			local updatedWhitelist = table.clone(config.State.duped_tokens_wl)
			updatedWhitelist[tokenName] = if enabled then true else nil
			config.Set("duped_tokens_wl", updatedWhitelist)
		end)

		updateCallbacks[tokenName] = config.GetUpdateEvent(settingKey)
		toggleSearchMap[toggle] = string.lower(tokenName)
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = string.lower(searchBox.Text)

		for toggleGui, lowerName in toggleSearchMap do
			toggleGui.Visible = string.find(lowerName, query, 1, true) ~= nil
		end
	end)

	local unsubscribe = config.Subscribe("duped_tokens_wl", function(newWhitelist)
		if type(newWhitelist) == "table" then
			for tokenName, updateFn in updateCallbacks do
				updateFn(newWhitelist[tokenName] == true)
			end
		end
	end)

	modal.Instance.Destroying:Once(function()
		activeModal = nil
		unsubscribe()
	end)
end
