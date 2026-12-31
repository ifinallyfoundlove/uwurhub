-- @module DupedTokenTracker: Hooks DupedToken remote handlers to track, categorize, and optionally hide duped tokens
local tasks = Modules.TaskQueue()
local state = Modules.ConfigManager().State

local tokenCatalog = Modules.TokenCatalog()
local bearMorphIcons = Modules.BearMorphIcons()

local hookRegistry = Modules.TrackedItemsStore()
local hookedFunctions = hookRegistry.List
local trackedItems = hookRegistry.Items

local events = Modules.GameBridge().Events
local onDupedCreateFn = getconnections(events.DupedTokenCreate.OnClientEvent)[1].Function
local onDupedDestroyFn = getconnections(events.DupedTokenDestroy.OnClientEvent)[1].Function
local onDupedChargeFn = getconnections(events.DupedTokenCharge.OnClientEvent)[1].Function
local onDupedUnchargeFn = getconnections(events.DupedTokenUncharge.OnClientEvent)[1].Function

local origCreateFn
local origDestroyFn
local origChargeFn
local origUnchargeFn

local dupedIdMap = trackedItems.DupedIdMap
local dupedTokens = trackedItems.DupedTokens
local dupedBear = trackedItems.DupedBear
local dupedSmiley = trackedItems.DupedSmiley

local bearTokenConfig = {
	Bucket = dupedBear,
	Task = "duped_bear",
}

local smileyTokenConfig = {
	Bucket = dupedSmiley,
	Task = "duped_smiley",
}

local genericTokenConfig = {
	Bucket = dupedTokens,
	Task = "duped_tokens",
}

local iconToConfig = {
	["rbxassetid://5877939956"] = smileyTokenConfig,
}

for _, iconUrl in bearMorphIcons do
	iconToConfig[iconUrl] = bearTokenConfig
end

local iconToName = {}
for _, tokenInfo in tokenCatalog do
	iconToName[`rbxassetid://{tokenInfo.Icon}`] = tokenInfo.Name
	iconToName[`http://www.roblox.com/asset/?id={tokenInfo.Icon}`] = tokenInfo.Name
end

local function handleDupedCreate(tokenData, ...)
	if state.duped_tokens or state.quest_duped_tokens or state.smiley then
		local config = iconToConfig[tokenData.Icon] or genericTokenConfig
		local bucket = config.Bucket

		local taskName = config.Task
		local tokenId = tokenData.ID

		local startTime = os.clock()
		local endTime = startTime + (tokenData.EndTime - workspace.ServerTime.Value)

		local entry = {
			Position = tokenData.Pos,
			Icon = tokenData.Icon,
			Name = iconToName[tokenData.Icon],
			Start = startTime,
			End = endTime,
			Bucket = bucket,
		}

		bucket[tokenId] = entry
		dupedIdMap[tokenId] = entry

		local shouldEnable = if config == smileyTokenConfig
			then state.smiley
			else state.duped_tokens or state.quest_duped_tokens

		if shouldEnable then
			tasks.EnabledTasks[taskName] = true

			if config ~= genericTokenConfig then
				task.delay(endTime - startTime - 4, function()
					tasks.CancelTask2(taskName)
				end)
			else
				tasks.CancelTask2(taskName)
			end
		end
	end

	if not state.hide_duped_tokens then
		return origCreateFn(tokenData, ...)
	end
end

local function handleDupedDestroy(tokenId, arg2, ...)
	local entry = dupedIdMap[tokenId]

	if entry then
		dupedIdMap[tokenId] = nil
		local bucket = entry.Bucket
		bucket[tokenId] = nil
	end

	return origDestroyFn(tokenId, arg2, ...)
end

local function handleDupedCharge(tokenId, ...)
	local entry = dupedIdMap[tokenId]

	if entry and not entry.ChargeStart then
		entry.ChargeStart = os.clock()
	end

	if not state.hide_duped_tokens then
		return origChargeFn(tokenId, ...)
	end
end

local function handleDupedUncharge(tokenId, ...)
	local entry = dupedIdMap[tokenId]

	if entry then
		entry.ChargeStart = nil
	end

	if not state.hide_duped_tokens then
		return origUnchargeFn(tokenId, ...)
	end
end

return function()
	if onDupedCreateFn and onDupedDestroyFn and onDupedChargeFn and onDupedUnchargeFn then
		local isHooked = isfunctionhooked(onDupedCreateFn)

		local trackDuped = state.duped_tokens or state.quest_duped_tokens

		if not trackDuped then
			tasks.EnabledTasks.duped_bear = nil
			tasks.EnabledTasks.duped_tokens = nil
		end

		if not state.smiley then
			tasks.EnabledTasks.duped_smiley = nil
		end

		if not trackDuped and not state.smiley and not state.hide_duped_tokens then
			if isHooked then
				for _, fn in { onDupedCreateFn, onDupedDestroyFn, onDupedChargeFn, onDupedUnchargeFn } do
					restorefunction(fn)
					hookedFunctions[fn] = nil
				end
			end

			table.clear(dupedIdMap)
			table.clear(dupedTokens)
			table.clear(dupedBear)
			table.clear(dupedSmiley)
		elseif not isHooked then
			origCreateFn = hookfunction(onDupedCreateFn, newcclosure(handleDupedCreate))
			hookedFunctions[onDupedCreateFn] = true

			origDestroyFn = hookfunction(onDupedDestroyFn, newcclosure(handleDupedDestroy))
			hookedFunctions[onDupedDestroyFn] = true

			origChargeFn = hookfunction(onDupedChargeFn, newcclosure(handleDupedCharge))
			hookedFunctions[onDupedChargeFn] = true

			origUnchargeFn = hookfunction(onDupedUnchargeFn, newcclosure(handleDupedUncharge))
			hookedFunctions[onDupedUnchargeFn] = true
		end
	end
end
