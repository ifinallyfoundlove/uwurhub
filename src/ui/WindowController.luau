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

	local function updateScale(scaleVal)
		local main = window.Main
		if not main then
			return
		end
		local num = tonumber(scaleVal)
		local existing = main:FindFirstChildOfClass("UIScale")
		if not num or num <= 0 then
			if existing then
				existing:Destroy()
			end
			return
		end
		local uiScale = existing or Instance.new("UIScale")
		uiScale.Scale = math.clamp(num, 0.5, 2.0)
		uiScale.Parent = main
	end

	onChange("window_scale", updateScale)
	updateScale(state.window_scale)

	local function updateBackground(bgVal)
		local main = window.Main
		if not main then
			return
		end
		local existing = main:FindFirstChild("uwurhubBackground")
		local trimmed = if type(bgVal) == "string" then (bgVal:match("^%s*(.-)%s*$") or "") else ""
		if trimmed == "" then
			if existing then
				existing:Destroy()
			end
			return
		end
		local assetId = if tonumber(trimmed) then `rbxassetid://{trimmed}` else trimmed
		local img = existing or Instance.new("ImageLabel")
		img.Name = "uwurhubBackground"
		img.BackgroundTransparency = 1
		img.Image = assetId
		img.ImageTransparency = 0.7
		img.ScaleType = Enum.ScaleType.Crop
		img.Size = UDim2.fromScale(1, 1)
		img.ZIndex = 0
		img.Parent = main
	end

	onChange("window_background", updateBackground)
	updateBackground(state.window_background)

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

	onChange("hive_combos_grid_open", function()
		popupModals.HiveCombos(window)
	end)
end
