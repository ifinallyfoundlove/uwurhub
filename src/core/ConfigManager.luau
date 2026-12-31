-- @module ConfigManager: Configuration state store, defaults, change events, and disk persistence
local state = Modules.SessionState()
local httpService = Modules.Services().HttpService

local values = {}
local defaults = {}
local sliders = {}
local actions = {}
local events = {}

local privateKeys = {
	private_server_link = true,
	webhook_url = true,
	webhook_graph_url = true,
	dashboard_key = true,
	stacker_discard = true,
	discard_stickers = true,
}

local function isPrivate(key)
	return privateKeys[key] == true
end

local function shallowEqual(valueA, valueB)
	if valueA == valueB then
		return true
	end

	if type(valueA) ~= "table" or type(valueB) ~= "table" then
		return false
	end

	for key, valA in valueA do
		if valueB[key] ~= valA then
			return false
		end
	end

	for key in valueB do
		if valueA[key] == nil then
			return false
		end
	end
	return true
end

local function getSliderValue(value, minValue, maxValue, step)
	local clamped = math.clamp(value, minValue, maxValue)
	local snapped = if step then math.floor(clamped / step + 0.5) * step else math.floor(clamped)
	return math.clamp(snapped, minValue, maxValue)
end

local function generateDefaults(tabs)
	for _, tab in tabs do
		local sections = {}

		for _, child in tab.Children do
			if child.Kind == "navbar" then
				for _, navChild in child.Children do
					table.insert(sections, navChild)
				end
			else
				table.insert(sections, child)
			end
		end

		for _, section in sections do
			if not section.Children then
				continue
			end

			for _, item in section.Children do
				local id
				local defaultValue

				if item.Kind == "slider" then
					id = item.ID
					sliders[id] = item

					local rawDefault = item.Default or item.Min
					local step = if item.Options then item.Options.Step else nil
					defaultValue = getSliderValue(rawDefault, item.Min, item.Max, step)
				elseif item.Kind == "dropdown" then
					id = item.ID
					defaultValue = item.Default

					if defaultValue == nil and item.Options and (item.Options.Multiple or item.Options.Blacklist) then
						defaultValue = {}
					end
				elseif item.Kind == "switch" or item.Kind == "textbox" or item.Kind == "colorpicker" then
					id = item.ID
					defaultValue = item.Default
				else
					continue
				end

				if defaultValue ~= nil then
					local _ = defaults[id] == nil
					values[id] = defaultValue
					defaults[id] = defaultValue
				end
			end
		end
	end
end

local function exportConfig(includePrivate)
	local exported = {}

	for key, defaultVal in defaults do
		local currentVal = values[key]

		if (includePrivate or not isPrivate(key)) and not shallowEqual(currentVal, defaultVal) then
			exported[key] = currentVal
		end
	end

	return httpService:JSONEncode(exported)
end

local function writeConfig(configName, serializedJson)
	local ok, err = pcall(function()
		if not isfolder("uwurhub") then
			makefolder("uwurhub")
		end
		writefile(`uwurhub/{configName}.json`, serializedJson or exportConfig(true))
	end)

	return ok, if ok then nil else tostring(err)
end

local saveDelayThread
local hasPendingSave = false

local function saveConfig(immediate, force)
	if saveDelayThread then
		task.cancel(saveDelayThread)
		saveDelayThread = nil
	end

	if immediate then
		hasPendingSave = hasPendingSave or force == true
		if not hasPendingSave then
			return true, nil
		end

		local ok, err = writeConfig(state.ActiveConfig)
		if not ok then
			return false, err
		end
		hasPendingSave = false
	else
		hasPendingSave = true
		saveDelayThread = task.delay(1, function()
			saveDelayThread = nil
			local ok, err = saveConfig(true)

			if not ok and err then
				local notify = state.Notify
				if notify then
					notify("Failed to save config", err, { Type = "error" })
				else
					warn(`Failed to save config: {err}`)
				end
			end
		end)
	end

	return true, nil
end

local function executeAction(key, newValue, oldValue, isLoaded)
	local action = actions[key]
	if not action then
		return
	end

	local ok, err = pcall(action, newValue, oldValue, isLoaded)

	if not ok then
		local notify = state.Notify
		if notify then
			notify(`Action Failed: {key}`, tostring(err), { Type = "error" })
		else
			warn(`Config action failed for {key}: {err}`)
		end
	end
end

local function runAction(key, newValue, oldValue)
	executeAction(key, newValue, oldValue)
end

local function runLoadedAction(key, newValue, oldValue)
	executeAction(key, newValue, oldValue, true)
end

local function setValue(key, value, silent)
	local previousValue = values[key]
	if shallowEqual(previousValue, value) then
		return false
	end

	values[key] = value
	local eventEntry = events[key]

	if eventEntry then
		local updateFn = eventEntry.Update
		if updateFn then
			updateFn(value)
		end

		for _, listener in eventEntry.Listeners do
			listener(value)
		end
	end

	if not silent then
		runAction(key, value, previousValue)

		if defaults[key] ~= nil then
			saveConfig()
		end
	end
	return true
end

local function getUpdateEvent(key)
	local eventEntry = events[key]
	return eventEntry and eventEntry.Update
end

local function getEvents(key)
	local eventEntry = events[key]
	if eventEntry then
		return eventEntry
	else
		local newEntry = { Listeners = {} }
		events[key] = newEntry
		return newEntry
	end
end

local function bindUpdate(instance, key, updateFn)
	local eventEntry = getEvents(key)
	eventEntry.Update = updateFn

	instance.Destroying:Once(function()
		eventEntry.Update = nil
	end)
end

local function onChange(key, action)
	actions[key] = action
end

local function subscribe(key, listener)
	local listeners = getEvents(key).Listeners
	table.insert(listeners, listener)

	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

return {
	State = values,
	Values = values,
	Defaults = defaults,
	Sliders = sliders,
	Events = events,

	IsPrivate = isPrivate,
	GenerateDefaults = generateDefaults,
	GetSliderValue = getSliderValue,
	SaveConfig = saveConfig,
	WriteConfig = writeConfig,
	Export = exportConfig,

	RunAction = runAction,
	RunLoadedAction = runLoadedAction,
	Set = setValue,

	GetUpdateEvent = getUpdateEvent,
	GetEvents = getEvents,
	BindUpdate = bindUpdate,
	OnChange = onChange,
	Subscribe = subscribe,
}
