-- @module LobsTask: Catches enabled bee ability lobs in the current field using normalized asset IDs and bomb color detection
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local lobs = Modules.TrackedItemsStore().Items.Lob
local lobDefinitions = Modules.LobTokens()

local config = Modules.ConfigManager()
local configState = config.State
local configValues = config.Values
local collectParticleChain = Modules.ParticleChainPlanner()
local replicatedStorage = Modules.Services().ReplicatedStorage

local function extractAssetId(icon)
	if type(icon) ~= "string" or icon == "" then
		return nil
	end
	return string.match(icon, "%d+")
end

-- Read exact PollenBomb regular and "+" icon asset IDs from game assets
local bombIconId = "1442725244"
local bombPlusIconId
do
	local ok, collectibles = pcall(function()
		return replicatedStorage:FindFirstChild("Collectibles")
	end)
	local pollenBomb = if ok and collectibles then collectibles:FindFirstChild("PollenBomb") else nil
	if pollenBomb then
		local iconObj = pollenBomb:FindFirstChild("Icon")
		local iconPlusObj = pollenBomb:FindFirstChild("IconPlus")
		local id1 = if iconObj and iconObj:IsA("Decal") then extractAssetId(iconObj.Texture) else nil
		local id2 = if iconPlusObj and iconPlusObj:IsA("Decal") then extractAssetId(iconPlusObj.Texture) else nil
		if id1 then
			bombIconId = id1
		end
		if id2 then
			bombPlusIconId = id2
		end
	end
end

local assetIdToLobKey = {}
for _, lobDef in lobDefinitions do
	local key = lobDef.Name:gsub(" ", "_"):lower()
	-- Bomb keys are resolved dynamically by Icon + IconColor below
	if not string.find(key, "bomb", 1, true) then
		local assetId = extractAssetId(lobDef.Icon)
		if assetId then
			assetIdToLobKey[assetId] = key
		end
	end
end

local function classifyBombKey(assetId, iconColor)
	local isPlus = bombPlusIconId ~= nil and assetId == bombPlusIconId
	local isRegular = assetId == bombIconId
	if not isPlus and not isRegular then
		return nil
	end

	local colorPrefix = "buzz"
	if typeof(iconColor) == "Color3" then
		local r, g, b = iconColor.R, iconColor.G, iconColor.B
		if r > b + 0.15 and r > g + 0.15 then
			colorPrefix = "red"
		elseif b > r + 0.15 and b > g + 0.15 then
			colorPrefix = "blue"
		end
	end

	return if isPlus then `{colorPrefix}_bomb+` else `{colorPrefix}_bomb`
end

local function resolveLobKey(data)
	local assetId = extractAssetId(data.Icon)
	if not assetId then
		return nil
	end
	local bombKey = classifyBombKey(assetId, data.IconColor)
	if bombKey then
		return bombKey
	end
	return assetIdToLobKey[assetId]
end

local function getTarget(id, data)
	local lobKey = resolveLobKey(data)
	if lobKey then
		if configValues[`lobs_{lobKey}`] == false then
			lobs[id] = nil
			return nil, 0, 0
		end
		local prio = configValues[`lobs_{lobKey}_prio`]
		return data.Pos, data.End, if type(prio) == "number" then prio else 1
	end

	-- Unknown lob icon: still catch with default priority instead of discarding
	return data.Pos, data.End, 1
end

tasks.Add("lobs", function(task)
	if not configState.lobs or not next(lobs) then
		tasks.EnabledTasks.lobs = nil
		return true
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	return collectParticleChain(task, lobs, fieldName, getTarget, 16, true)
end, { "NoFarm" })

config.OnChange("lobs", function(enabled)
	if not enabled then
		table.clear(lobs)
		tasks.EnabledTasks.lobs = nil
	end
end)

return nil
