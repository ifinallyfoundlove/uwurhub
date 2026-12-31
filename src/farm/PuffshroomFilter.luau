-- @module PuffshroomFilter: Evaluates puffshroom eligibility based on settings, quests, and blessing
local state = Modules.ConfigManager().State
local questState = Modules.QuestTracker().State

local isFieldSafe = Modules.FieldSafetyCheck()
local getBuffInfo = Modules.GameBridge().GetBuffInfo

local rarities = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}

local blessingRefreshWindow = 7500

local function hasPuffshroomQuestForField(fieldName)
	if not (state.quest_enabled and state.quest_puffs) then
		return false
	end

	for _, questTask in questState.Puffshrooms do
		if not questTask.Field or questTask.Field == fieldName then
			return true
		end
	end

	return false
end

local function hasMaxPuffshroomBlessing()
	if not state.puffs_maintain then
		return false
	end

	local timestamp, stacks = getBuffInfo("Puffshroom Blessing")
	return timestamp ~= nil and stacks == 100 and workspace:GetServerTimeNow() - timestamp < blessingRefreshWindow
end

local function parseRemainingSeconds(timeText)
	local minutes, seconds = string.match(timeText, "(%d+):(%d+)")
	if minutes and seconds then
		return (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0)
	end

	return tonumber(string.match(timeText, "(%d+)s")) or 0
end

local function isPriorityField(fieldName)
	if state.puffs_priority_fields[fieldName] then
		return true
	end

	if state.quest_enabled and state.quest_puffs then
		for _, questTask in questState.Puffshrooms do
			if questTask.Field == fieldName then
				return true
			end
		end
	end

	return false
end

local function isFieldAllowed(fieldName)
	if state.puffs_fields_bl[fieldName] or not isFieldSafe(fieldName) then
		return false
	end

	return state.puffs_enabled and not hasMaxPuffshroomBlessing() or hasPuffshroomQuestForField(fieldName)
end

local function isAllowed(puffshroom)
	return puffshroom.Level >= state.puffs_min_lvl
		and puffshroom.Level <= state.puffs_max_lvl
		and puffshroom.Rarity >= (rarities[state.puffs_min_rarity] or 1)
		and parseRemainingSeconds(puffshroom.TimeLabel.Text) >= state.puffs_min_time
		and isFieldAllowed(puffshroom.Field)
end

return {
	Rarities = rarities,
	IsPriorityField = isPriorityField,
	IsFieldAllowed = isFieldAllowed,
	IsAllowed = isAllowed,
}
