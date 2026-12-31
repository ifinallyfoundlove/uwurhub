-- @module WindowController: Binds window title, mobile toggle, visibility, and popup modal triggers to config state changes

local popupModals = Modules.PopupModals()

local config = Modules.ConfigManager()
local state = config.State
local onChange = config.OnChange

return function(window)
	local function updateTitle(title)
		window.SetTitle(if type(title) == "string" then title else nil)
	end

	onChange("window_title", updateTitle)
	updateTitle(state.window_title)

	local function updateMobileToggle(enabled)
		window.SetMobileToggle(enabled == true)
	end

	onChange("mobile_toggle", updateMobileToggle)
	updateMobileToggle(state.mobile_toggle)

	if state.mobile_toggle and state.start_minimized then
		window.Main.Visible = false
	end

	onChange("duped_tokens_open", function()
		popupModals.DupedTokens(window)
	end)

	onChange("smiley_open", function()
		popupModals.Smiley(window)
	end)

	onChange("priority_tokens_open", function()
		popupModals.PriorityTokens(window)
	end)

	onChange("farm_priorities_open", function()
		popupModals.FarmPriorities(window)
	end)

	onChange("blooms_open", function()
		popupModals.Blooms(window)
	end)

	onChange("petals_open", function()
		popupModals.Petals(window)
	end)

	onChange("lobs_open", function()
		popupModals.Lobs(window)
	end)

	onChange("memorymatch_bl_open", function()
		popupModals.MemoryMatch(window)
	end)

	onChange("materials_open", function()
		popupModals.Materials(window)
	end)

	onChange("sticker_stacker_open", function()
		popupModals.Stickers(window, "stacker")
	end)

	onChange("sticker_discard_open", function()
		popupModals.Stickers(window, "discard")
	end)

	onChange("changelogs_open", function()
		popupModals.Changelogs(window)
	end)

	onChange("rbc_materials_open", function()
		popupModals.RbcMaterials(window)
	end)

	onChange("rbc_beepriority_open", function()
		popupModals.RbcBeePriority(window)
	end)

	onChange("rbc_upgrades_open", function()
		popupModals.RbcUpgrades(window)
	end)

	onChange("amulet_cog_open", function()
		popupModals.CogAmulet(window)
	end)
end
