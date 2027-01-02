-- @module CollectibleHook: Hooks CollectibleEvent to categorize field tokens and optionally hide rendered tokens
local state = Modules.ConfigManager().State

local findField = Modules.Fields().Find
local priorityTextures = Modules.BearMorphIcons()

local abilityData = Modules.TokenCatalog()
local itemCatalog = Modules.PriorityTokenLists()

local hooks = Modules.TrackedItemsStore()
local hookList = hooks.List
local trackedItems = hooks.Items

local fieldDataMap = trackedItems.Field
local tokensIdMap = trackedItems.TokensIdMap
local taskPrioTokens = trackedItems.TaskPrioTokens

local iconToTokenName = {}
for _, categoryList in { abilityData, itemCatalog.Ability, itemCatalog.Loot, itemCatalog.Treats } do
	for _, entry in categoryList do
		iconToTokenName[`rbxassetid://{entry.Icon}`] = entry.Name
		iconToTokenName[`http://www.roblox.com/asset/?id={entry.Icon}`] = entry.Name
	end
end

local priorityTextureMap = {}
for _, texture in priorityTextures do
	priorityTextureMap[texture] = true
end

local eggTextures = {}
for _, child in Modules.Services().ReplicatedStorage.EggTypes:GetChildren() do
	if child:IsA("Decal") then
		eggTextures[child.Texture] = true
	end
end

local buffIconToName = {
	["rbxassetid://1629649299"] = "Focus",
	["rbxassetid://1472256444"] = "Baby Love",
	["rbxassetid://4097473201"] = "Dark Heat",
	["http://www.roblox.com/asset/?id=253828517"] = "Melody",
	["http://www.roblox.com/asset/?id=4528208186"] = "Flame Fuel",
	["rbxassetid://8173559749"] = "Precision",
	["rbxassetid://1442859163"] = "Red Boost",
	["rbxassetid://1442863423"] = "Blue Boost",
}

local honeyTokenIcon = "rbxassetid://1472135114"
local ticketTokenIcon = "rbxassetid://2028574353"
local tokenLinkIcon = "rbxassetid://1629547638"

local events = Modules.GameBridge().Events
local collectibleCallback = getconnections(events.CollectibleEvent.OnClientEvent)[1].Function
local originalCollectible

local function onCollectibleEvent(eventType, payload)
	if eventType == "Spawn" then
		local duration, pos, tokenId, icon = payload.Dur, payload.Pos, payload.ID, payload.Icon
		local isRainbow = payload.Rainbow

		if not duration or not pos or not tokenId or not icon then
			return originalCollectible(eventType, payload)
		end

		local fieldName = findField(pos) or "None"
		local fieldData = fieldDataMap[fieldName]

		if fieldData then
			local primaryBucket = fieldData.Token
			local secondaryBucket
			local bucketValue = pos

			if icon == honeyTokenIcon or icon == ticketTokenIcon then
				primaryBucket = fieldData.TreatToken
			elseif icon == tokenLinkIcon then
				primaryBucket = fieldData.TokenLink
			elseif isRainbow then
				primaryBucket = fieldData.PriorityToken
				secondaryBucket = fieldData.Sticker
			elseif priorityTextureMap[icon] then
				primaryBucket = fieldData.PriorityToken
				if eggTextures[icon] then
					secondaryBucket = fieldData.ItemToken
				end
			else
				local buffName = buffIconToName[icon]
				local tokenName = iconToTokenName[icon]

				if tokenName and (state.priority_tokens[tokenName] or taskPrioTokens[tokenName]) then
					primaryBucket = fieldData.PriorityToken
				elseif buffName then
					primaryBucket = fieldData.BuffToken
					bucketValue = { Pos = pos, Name = buffName }
				end

				if eggTextures[icon] then
					secondaryBucket = fieldData.ItemToken
				end
			end

			primaryBucket[tokenId] = bucketValue
			if secondaryBucket then
				secondaryBucket[tokenId] = pos
			end

			tokensIdMap[tokenId] = {
				End = os.clock() + duration,
				Bucket1 = primaryBucket,
				Bucket2 = secondaryBucket,
			}
		end

		if not state.hide_tokens or state.hide_honey_tokens and icon ~= honeyTokenIcon then
			return originalCollectible(eventType, payload)
		end
	elseif eventType == "Collect" then
		local tokenId = payload.ID
		local tokenEntry = tokensIdMap[tokenId]

		if tokenEntry then
			tokensIdMap[tokenId] = nil
			tokenEntry.Bucket1[tokenId] = nil

			local secondaryBucket = tokenEntry.Bucket2
			if secondaryBucket then
				secondaryBucket[tokenId] = nil
			end
		end
	end

	if eventType ~= "Spawn" then
		return originalCollectible(eventType, payload)
	end
end

if collectibleCallback then
	originalCollectible = hookfunction(collectibleCallback, newcclosure(onCollectibleEvent))
	hookList[collectibleCallback] = true
end
return nil
