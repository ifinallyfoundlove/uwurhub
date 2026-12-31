-- @module ConfigManager: Manages JSON configuration files in the atlas folder
local state = Modules.SessionState()
local config = Modules.ConfigManager()

local profileManager = Modules.AutoloadManager()
local fieldNames = Modules.Fields().FieldNames
local httpService = Modules.Services().HttpService

local values = config.Values
local defaults = config.Defaults
local sliders = config.Sliders

local writeConfig = config.WriteConfig
local defaultConfigName = "default"

local function listConfigs()
	if not isfolder("uwurhub") then
		return { defaultConfigName }
	end

	local ok, files = pcall(listfiles, "uwurhub")
	if not ok or type(files) ~= "table" then
		return { defaultConfigName }
	end

	local configs = {}
	for _, filePath in files do
		local configName = filePath:match("([^/\\]+)%.json$")
		if configName and configName:sub(1, 1) ~= "_" then
			table.insert(configs, configName)
		end
	end

	if #configs == 0 then
		table.insert(configs, defaultConfigName)
	end

	return configs
end

local function validateConfigName(configName)
	if configName:sub(1, 1) == "_" then
		return false, "Config name cannot start with an underscore"
	elseif configName:match("[/\\]") then
		return false, "Config name cannot contain slashes"
	elseif configName:match("%.json$") then
		return false, "Config name cannot end with .json"
	elseif configName == "" then
		return false, "Config name cannot be empty"
	end

	return true, nil
end

local function createConfig(configName)
	if isfile(`uwurhub/{configName}.json`) then
		return false, "Config already exists"
	end

	local isValid, err = validateConfigName(configName)
	if not isValid then
		return false, err
	end

	local ok, writeErr = writeConfig(configName, "{}")
	if not ok then
		return false, writeErr
	end

	state.SelectedConfig = configName
	return true, nil
end

local function deleteConfig(configName)
	if configName == state.ActiveConfig then
		return false, "Cannot delete the active config"
	end

	local filePath = `uwurhub/{configName}.json`
	if not isfile(filePath) then
		return false, "Config file not found"
	end

	local ok, err = profileManager.Redirect(configName, state.ActiveConfig)
	if not ok then
		return false, err
	end

	state.SelectedConfig = state.ActiveConfig
	return true, nil
end

local function readConfigFile(configName, saveFirst)
	local filePath = `uwurhub/{configName}.json`
	if not isfile(filePath) then
		return nil, "Config file not found"
	end

	if saveFirst then
		local ok, err = config.SaveConfig(true)
		if not ok then
			return nil, err
		end
	end

	local ok, content = pcall(readfile, filePath)
	if not ok then
		return nil, `Failed to read config file: {content}`
	end

	return content, nil
end

local function copyConfigFile(sourceName, targetName)
	local content, err = readConfigFile(sourceName, sourceName == state.ActiveConfig)
	if not content then
		return false, err
	end

	return writeConfig(targetName, content)
end

local function duplicateConfig(configName)
	local copyName = `{configName}_copy`
	while isfile(`uwurhub/{copyName}.json`) do
		copyName = `{copyName}_copy`
	end

	local ok, err = copyConfigFile(configName, copyName)
	if not ok then
		return false, err
	end

	state.SelectedConfig = copyName
	return true, nil
end

local function renameConfig(oldName, newName)
	if isfile(`uwurhub/{newName}.json`) then
		return false, "Config already exists"
	end

	local isValid, err = validateConfigName(newName)
	if not isValid then
		return false, err
	end

	local copyOk, copyErr = copyConfigFile(oldName, newName)
	if not copyOk then
		return false, copyErr
	end

	local redirectOk, redirectErr = profileManager.Redirect(oldName, newName)
	if not redirectOk then
		return false, redirectErr
	end

	if state.ActiveConfig == oldName then
		state.ActiveConfig = newName
	end

	state.SelectedConfig = newName
	return true, nil
end

local function saveToConfig(configName)
	if not isfile(`uwurhub/{configName}.json`) then
		return false, "Config file not found"
	end

	return writeConfig(configName)
end

local function importJSON(jsonString, targetConfigName)
	local ok, decoded = pcall(httpService.JSONDecode, httpService, jsonString)
	if not ok or type(decoded) ~= "table" then
		return false, `Failed to decode JSON: {decoded}`
	end

	if targetConfigName then
		state.ActiveConfig = targetConfigName
	end

	local loadedChanges = {}

	for key, defaultValue in defaults do
		if not targetConfigName and config.IsPrivate(key) then
			continue
		end

		local oldValue = values[key]
		local rawValue = decoded[key]
		local nextValue = defaultValue

		if type(rawValue) == "table" and type(defaultValue) == "table" then
			local setMap = {}

			for entryKey, entryVal in rawValue do
				if type(entryKey) == "string" and entryVal == true then
					setMap[entryKey] = true
				end
			end

			nextValue = setMap
		elseif type(rawValue) == "number" and type(defaultValue) == "number" and rawValue == rawValue then
			local sliderInfo = sliders[key]
			if sliderInfo then
				local step = if sliderInfo.Options then sliderInfo.Options.Step else nil
				nextValue = config.GetSliderValue(rawValue, sliderInfo.Min, sliderInfo.Max, step)
			else
				nextValue = rawValue
			end
		elseif type(rawValue) == "string" and type(defaultValue) == "string" then
			if key == "field" then
				if fieldNames[rawValue] then
					nextValue = rawValue
				end
			elseif key ~= "color" or pcall(Color3.fromHex, rawValue) then
				nextValue = rawValue
			end
		elseif type(rawValue) == "boolean" and type(defaultValue) == "boolean" then
			nextValue = rawValue
		end

		if config.Set(key, nextValue, true) then
			table.insert(loadedChanges, {
				Id = key,
				Value = nextValue,
				Old = oldValue,
			})
		end
	end

	for _, change in loadedChanges do
		task.spawn(config.RunLoadedAction, change.Id, change.Value, change.Old)
	end

	if not targetConfigName then
		return config.SaveConfig(true, true)
	end

	return true, nil
end

local function loadConfig(configName)
	local content, err = readConfigFile(configName, true)
	if content == nil then
		return false, err
	end

	return importJSON(content, configName)
end

return {
	ListConfigs = listConfigs,
	CreateConfig = createConfig,
	DeleteConfig = deleteConfig,

	DuplicateConfig = duplicateConfig,
	RenameConfig = renameConfig,

	SaveToConfig = saveToConfig,
	ImportJSON = importJSON,
	LoadConfig = loadConfig,
}
