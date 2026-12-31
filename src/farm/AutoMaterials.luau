-- @module AutoMaterials: Automated consumable material usage based on intervals and star passive auras
local app = Modules.SessionState()
local configValues = Modules.ConfigManager().Values

local gameBridge = Modules.GameBridge()
local getBuffInfo = gameBridge.GetBuffInfo

local materialList = {
	{ Name = "Gumdrops", DefaultInterval = 2, Seconds = 2 },
	{ Name = "Stinger", DefaultInterval = 30, Seconds = 10 },
	{ Name = "Enzymes", DefaultInterval = 10 },
	{ Name = "Glue", DefaultInterval = 10 },
	{ Name = "Oil", DefaultInterval = 10 },
	{ Name = "Snowflake", DefaultInterval = 3, Seconds = 3 },
	{ Name = "Blue Extract", DefaultInterval = 10 },
	{ Name = "Red Extract", DefaultInterval = 10 },
	{ Name = "Jelly Beans", DefaultInterval = 1 },
	{ Name = "Cloud Vial", DefaultInterval = 3 },
	{ Name = "Tropical Drink", DefaultInterval = 10 },
	{ Name = "Purple Potion", DefaultInterval = 15 },
	{ Name = "Super Smoothie", DefaultInterval = 20 },
}

local function getEggType(materialName)
	return (string.gsub(materialName, " ", ""))
end

local function getConfigPrefix(materialName)
	return "materials_" .. string.lower(getEggType(materialName))
end

local materialConfigs = {}
for index, entry in materialList do
	local prefix = getConfigPrefix(entry.Name)

	materialConfigs[index] = {
		Name = entry.Name,
		EggType = getEggType(entry.Name),
		Seconds = if entry.Seconds then 1 else 60,
		DefaultInterval = entry.DefaultInterval,

		Enabled = prefix,
		Interval = prefix .. "_interval",
		UseAfterInterval = prefix .. "_after_interval",

		StarSaw = prefix .. "_star_saw",
		Pop = prefix .. "_pop",
		Scorch = prefix .. "_scorch",
		Gummy = prefix .. "_gummy",
	}
end

local function hasMaterialBuff(materialName)
	if materialName == "Cloud Vial" then
		return getBuffInfo("Cloud Boost") ~= nil or getBuffInfo("Cloud Boost+") ~= nil
	elseif materialName == "Snowflake" then
		return getBuffInfo("Cool Breeze") ~= nil
	end

	return getBuffInfo(materialName) ~= nil
end

local function run(
	_self,
	options,
	cachedData,
	_unused
)
	local cache = cachedData or gameBridge.Cache()
	local activeTimes = cache.PlayerActiveTimes

	local autoMaterialsEnabled = configValues.materials and not (options and options.Skip)
	local hasStarSaw = cache.Abilities and cache.Abilities["Star Saw"] ~= nil

	local now = workspace:GetServerTimeNow()
	local hasPopStar, hasScorchStar, hasGummyStar

	for _, material in materialConfigs do
		if (cache.Eggs[material.EggType] or 0) <= 0 then
			continue
		end

		local materialName = material.Name
		local lastUsed = activeTimes[materialName]

		local elapsed = if lastUsed then now - lastUsed else math.huge
		local shouldUse = false

		if materialName == "Gumdrops" and elapsed > 2.5 then
			shouldUse = (options and options.Gumdrops) or getBuffInfo("Unlimited Gumdrops") ~= nil
		elseif materialName == "Stinger" and options then
			shouldUse = (options.Stingers and elapsed > 29) or (options.StarSaw and hasStarSaw and elapsed > 10)
		elseif materialName == "Enzymes" and options then
			shouldUse = options.Enzymes and elapsed > 600
		elseif materialName == "Oil" and options then
			shouldUse = options.Oil and elapsed > 600
		end

		if not shouldUse and autoMaterialsEnabled and configValues[material.Enabled] then
			local rawInterval = configValues[material.Interval]
			local interval = if type(rawInterval) == "number" then rawInterval else material.DefaultInterval

			local cooldownSeconds = interval * material.Seconds
			shouldUse = if configValues[material.UseAfterInterval] then elapsed >= cooldownSeconds else nil

			local useForStarSaw = materialName == "Stinger" and hasStarSaw
				and configValues[material.StarSaw] == true

			local useOnPopStar = configValues[material.Pop] == true
			local useOnScorchStar = configValues[material.Scorch] == true
			local useOnGummyStar = configValues[material.Gummy] == true

			if
				not shouldUse
				and elapsed >= (if useForStarSaw then 10 else cooldownSeconds)
				and (useForStarSaw or useOnPopStar or useOnScorchStar or useOnGummyStar)
			then
				if hasPopStar == nil then
					hasPopStar = getBuffInfo("Pop Star Aura") ~= nil
					hasScorchStar = getBuffInfo("Scorching Star Aura") ~= nil
					hasGummyStar = getBuffInfo("Gummy Star Aura") ~= nil
				end

				if useForStarSaw then
					shouldUse = hasPopStar or hasScorchStar or hasGummyStar
				elseif (useOnPopStar and hasPopStar) or (useOnScorchStar and hasScorchStar) or (useOnGummyStar and hasGummyStar) then
					shouldUse = not hasMaterialBuff(materialName)
				end
			end
		end

		if shouldUse then
			local console = app.Console
			console.Log("Using material:", materialName)

			gameBridge.Event.PlayerActivesCommand({ Name = materialName })
			activeTimes[materialName] = now
		end
	end

	return true
end

return {
	List = materialList,
	EggType = getEggType,
	ConfigPrefix = getConfigPrefix,
	Run = run,
}
