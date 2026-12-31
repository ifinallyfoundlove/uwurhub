-- @module AutoloadManager: Manages per-player autoload configuration profiles in atlas/_autoload.json
local hubState = Modules.SessionState()
local configModule = Modules.ConfigManager()

local services = Modules.Services()
local localPlayer = services.LocalPlayer
local httpService = services.HttpService

local defaultConfigName = "default"
local autoloadFilePath = "uwurhub/_autoload.json"
local autoloadBackupPath = "uwurhub/_autoload_backup.json"
local localUserId = tostring(localPlayer.UserId)

-- One-time migration from legacy atlas/ folder if uwurhub/ does not exist yet
if isfolder and makefolder and listfiles and readfile and writefile and isfolder("atlas") and not isfolder("uwurhub") then
	pcall(function()
		makefolder("uwurhub")
		for _, legacyPath in listfiles("atlas") do
			local fileName = legacyPath:match("([^/\\]+%.json)$")
			if fileName then
				local content = readfile(legacyPath)
				writefile(`uwurhub/{fileName}`, content)
			end
		end
	end)
end

if not isfile(`uwurhub/{defaultConfigName}.json`) then
	local created, createErr = configModule.WriteConfig(defaultConfigName, "{}")
	if not created then warn(`Failed to create default config: {createErr}`) end
end

local autoloadMap = {}
local loadError

if isfile(autoloadFilePath) then
	local readOk, rawContent = pcall(readfile, autoloadFilePath)
	local decodeOk, decodedMap = pcall(httpService.JSONDecode, httpService, rawContent)

	if decodeOk and type(decodedMap) == "table" then
		for profileKey, entry in decodedMap do
			if type(profileKey) == "string" and profileKey ~= "" and type(entry) == "table" then
				local configName, username = entry[1], entry[2]
				if type(configName) == "string" and configName ~= "" and type(username) == "string" and username ~= "" then
					autoloadMap[profileKey] = { configName, username }
				end
			end
		end
	else
		loadError = "Autoload profiles could not be read"
		if readOk and pcall(writefile, autoloadBackupPath, rawContent) then
			loadError = `Autoload profiles are corrupted, copy saved to {autoloadBackupPath}`
		end
	end
end

local existingUserEntry = autoloadMap[localUserId]
local legacyNameEntry = autoloadMap[localPlayer.Name]

local function writeAutoloadFile(mapData)
	local success, err = pcall(function()
		writefile(autoloadFilePath, httpService:JSONEncode(mapData))
	end)

	return success, if success then nil else tostring(err)
end

if not existingUserEntry or existingUserEntry[2] ~= localPlayer.Name or legacyNameEntry then
	local sourceEntry = existingUserEntry or legacyNameEntry

	autoloadMap[localUserId] = {
		if sourceEntry then sourceEntry[1] else defaultConfigName,
		localPlayer.Name,
	}

	if legacyNameEntry then
		autoloadMap[localPlayer.Name] = nil
	end

	if not loadError then
		local saveOk, saveErr = writeAutoloadFile(autoloadMap)
		if not saveOk then warn(`Failed to save autoload map: {saveErr}`) end
	end
end

local function getMap()
	local usernames = {}
	for _, entry in autoloadMap do
		table.insert(usernames, entry[2])
	end
	return usernames
end

local function commitAutoloadMap(newMap)
	local success, err = writeAutoloadFile(newMap)
	if success then
		autoloadMap = newMap
	end
	return success, err
end

local function updateAutoloadEntry(profileKey, entryValue)
	local clonedMap = table.clone(autoloadMap)
	clonedMap[profileKey] = entryValue
	return commitAutoloadMap(clonedMap)
end

local function addProfile(username)
	if username == "" then
		return false, "Username cannot be empty"
	elseif username == localPlayer.Name then
		return false, "Cannot add your own username"
	elseif autoloadMap[username] then
		return false, "Username already added"
	else
		for _, entry in autoloadMap do
			if entry[2] == username then
				return false, "Username already added"
			end
		end
	end

	local selectedConfig = hubState.SelectedConfig
	local success, err = updateAutoloadEntry(username, { selectedConfig, username })
	if not success then return false, err end

	hubState.SelectedProfile = {
		UserId = nil,
		Username = username,
		Autoload = selectedConfig,
	}

	return true, nil
end

local function deleteProfile()
	local selectedProfile = hubState.SelectedProfile
	local profileKey = selectedProfile.UserId or selectedProfile.Username

	if profileKey == localUserId then
		return false, "Cannot delete your own autoload profile"
	end

	local success, err = updateAutoloadEntry(profileKey, nil)
	if not success then return false, err end

	local localEntry = autoloadMap[localUserId]
	hubState.SelectedProfile = {
		UserId = localUserId,
		Username = localPlayer.Name,
		Autoload = if localEntry then localEntry[1] else hubState.ActiveConfig,
	}

	return true, nil
end

local function selectProfile(username)
	for profileKey, entry in autoloadMap do
		if entry[2] == username then
			hubState.SelectedProfile = {
				UserId = profileKey,
				Username = username,
				Autoload = entry[1],
			}
			return true, nil
		end
	end

	return false, `Autoload not found for {username}`
end

local function setProfileConfig()
	local selectedConfig = hubState.SelectedConfig
	local selectedProfile = hubState.SelectedProfile
	local profileKey = selectedProfile.UserId or selectedProfile.Username

	local success, err = updateAutoloadEntry(profileKey, { selectedConfig, selectedProfile.Username })
	if not success then return false, err end

	selectedProfile.Autoload = selectedConfig
	return true, nil
end

local function loadPlayerConfig(loadConfigFn)
	local localEntry = autoloadMap[localUserId]
	if not localEntry then return nil end

	local configName = localEntry[1]
	local loadOk, loadErr = loadConfigFn(configName)
	if loadOk then
		hubState.SelectedProfile.Autoload = configName
		hubState.SelectedConfig = configName
	else
		loadError = loadError or `Failed to load autoload config "{configName}": {loadErr}`
		local defaultOk, defaultErr = loadConfigFn(defaultConfigName)

		if not defaultOk then
			warn(`Failed to load default config: {defaultErr}`)
		end
	end

	if loadError then
		configModule.Set("autofarm", false, true)
	end

	return loadError
end

local function redirectConfig(oldConfigName, newConfigName)
	local previousMap = autoloadMap
	local updatedMap

	for profileKey, entry in previousMap do
		if entry and entry[1] == oldConfigName then
			local clonedMap = updatedMap or table.clone(previousMap)
			clonedMap[profileKey] = { newConfigName, entry[2] }
			updatedMap = clonedMap
		end
	end

	if updatedMap then
		if not isfile(`uwurhub/{newConfigName}.json`) then
			return false, "Cannot redirect to a missing config"
		end

		local commitOk, commitErr = commitAutoloadMap(updatedMap)
		if not commitOk then return false, commitErr end
	end

	local selectedProfile = hubState.SelectedProfile
	local deleteOk, deleteErr = pcall(delfile, `uwurhub/{oldConfigName}.json`)

	if not deleteOk and updatedMap then
		local rollbackOk, rollbackErr = commitAutoloadMap(previousMap)
		if not rollbackOk then
			if selectedProfile.Autoload == oldConfigName then
				selectedProfile.Autoload = newConfigName
			end

			return false, `{deleteErr}\n{rollbackErr}`
		end
	elseif deleteOk and updatedMap and selectedProfile.Autoload == oldConfigName then
		selectedProfile.Autoload = newConfigName
	end

	return deleteOk, if deleteOk then nil else `Failed to delete config file: {deleteErr}`
end

return {
	GetMap = getMap,
	Add = addProfile,
	Delete = deleteProfile,

	Select = selectProfile,
	Set = setProfileConfig,

	LoadPlayerConfig = loadPlayerConfig,
	Redirect = redirectConfig,
}
