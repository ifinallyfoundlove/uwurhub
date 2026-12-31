-- @module ConfigController: Binds UI config and profile actions to handlers
local state = Modules.SessionState()
local config = Modules.ConfigManager()
local getUpdateEvent = config.GetUpdateEvent
local onChange = config.OnChange

local profileManager = Modules.AutoloadManager()
local configManager = Modules.ConfigManager_ah()

local function refreshConfigUI()
	config.Set("config_select", state.SelectedConfig, true)
	config.Set("profile_select", state.SelectedProfile.Username, true)

	local updateConfigLoaded = getUpdateEvent("config_loaded")
	local updateProfileCurrent = getUpdateEvent("profile_current")

	if updateConfigLoaded and updateProfileCurrent then
		updateConfigLoaded(`Loaded config: {state.ActiveConfig}`)
		updateProfileCurrent(`Config to autoload: {state.SelectedProfile.Autoload}`)
	end
end

local function handleActionResult(title, ok, err, options)
	local notify = state.Notify
	if not ok then
		notify("Error", err or "Config action failed", { Type = "error" })
		return
	end

	if options then
		local dropdownId = options.CloseDropdown
		if dropdownId then
			local eventEntry = config.Events[dropdownId]
			local closeDropdown = if eventEntry then eventEntry.DropdownClose else nil

			if closeDropdown then
				closeDropdown()
			end
		end

		local message = options.Message
		if message then
			notify(title, if type(message) == "string" then message else message(), {
				Type = "success",
			})
		end
	end

	if not (options and options.SkipRefresh) then
		refreshConfigUI()
	end
end

local function bindAction(eventId, title, handler, options)
	onChange(eventId, function()
		local ok, err = handler()
		handleActionResult(title, ok, err, options)
	end)
end

local function bindStringAction(eventId, title, handler, options)
	onChange(eventId, function(value)
		if type(value) == "string" then
			local ok, err = handler(value)
			handleActionResult(title, ok, err, options)
		end
	end)
end

onChange("config_select", function(selectedName)
	if type(selectedName) == "string" then
		state.SelectedConfig = selectedName
		refreshConfigUI()
	end
end)

bindAction("config_load", "Config Loaded", function()
	return configManager.LoadConfig(state.SelectedConfig)
end, {
	Message = function()
		return `Loaded config: {state.ActiveConfig}`
	end,
})

bindAction("config_duplicate", "Config Duplicated", function()
	return configManager.DuplicateConfig(state.SelectedConfig)
end, { CloseDropdown = "config_select" })

bindAction("config_save", "Config Saved", function()
	return configManager.SaveToConfig(state.SelectedConfig)
end, {
	Message = function()
		return `Saved to config: {state.SelectedConfig}`
	end,
})

bindAction("config_delete", "Config Deleted", function()
	return configManager.DeleteConfig(state.SelectedConfig)
end, { Message = "Deleted config", CloseDropdown = "config_select" })

bindStringAction("config_create", "Config Created", configManager.CreateConfig, { CloseDropdown = "config_select" })

bindStringAction("config_rename", "Config Renamed", function(newName)
	return configManager.RenameConfig(state.SelectedConfig, newName)
end, { CloseDropdown = "config_select" })

bindAction("config_export", "Config Exported", function()
	setclipboard(config.Export())
	return true, nil
end, { Message = "Copied config to clipboard", SkipRefresh = true })

bindStringAction("config_import", "Config Imported", function(jsonString)
	return configManager.ImportJSON(jsonString)
end, {
	Message = "Imported config from JSON",
	SkipRefresh = true,
})

bindStringAction("profile_select", "Profile Selected", profileManager.Select)
bindStringAction("profile_add", "Profile Added", profileManager.Add, { CloseDropdown = "profile_select" })
bindAction("profile_set", "Profile Set", profileManager.Set, { Message = "Set config for profile" })

bindAction(
	"profile_delete",
	"Profile Deleted",
	profileManager.Delete,
	{ Message = "Deleted autoload profile", CloseDropdown = "profile_select" }
)

return refreshConfigUI
