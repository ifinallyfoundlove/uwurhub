-- @module AutoQuestTask: Selects fields and task flags for active quests
local tasks = Modules.TaskQueue()
local botState = Modules.SessionState()

local config = Modules.ConfigManager()
local state = config.State

local questManager = Modules.QuestTracker()
local questState = questManager.State
local questTasks = questState.Tasks

local fields = Modules.Fields()
local fieldNames = fields.FieldNames

local isFieldAccessible = Modules.FieldSafetyCheck()
local petalColorFields = Modules.PetalColorFields()

local fallbackFields = {
	["Stump Field"] = { "Pine Tree Forest", "Bamboo Field" },
	["Coconut Field"] = { "Spider Field" },
}

local function getFirstAccessibleField(fieldList)
	if fieldList then
		for _, fieldName in fieldList do
			if isFieldAccessible(fieldName) then
				return fieldName
			end
		end
	end

	return nil
end

local function resolveColorField(color)
	local preferredField
	local colorFields

	if color == "Blue" then
		preferredField, colorFields = state.quest_best_blue_field, fields.ListBlue()
	elseif color == "Red" then
		preferredField, colorFields = state.quest_best_red_field, fields.ListRed()
	elseif color == "White" then
		preferredField, colorFields = state.quest_best_white_field, fields.ListWhite()
	else
		return nil
	end

	if not fieldNames[preferredField] then
		preferredField = colorFields[#colorFields]
	end

	if not preferredField then
		return nil
	end

	return if isFieldAccessible(preferredField) then preferredField else getFirstAccessibleField(fallbackFields[preferredField])
end

local function resolveQuestField(quest)
	local explicitField = quest.Field
	if explicitField then
		return if isFieldAccessible(explicitField) then explicitField else nil
	end

	local color = quest.Color
	if not color then
		return nil
	end

	if quest.Type ~= "Petals" then
		return resolveColorField(color)
	end

	return if color == "Any" then state.field else getFirstAccessibleField(petalColorFields[color])
end

local function formatQuestObjective(quest)
	if quest.Type == "Duped" then
		return "duped tokens"
	elseif quest.Type == "Goo" then
		return "goo"
	end

	local targetType = if quest.Type == "Petals" then "petals" else "pollen"
	return if quest.Color then `{string.lower(quest.Color)} {targetType}` else targetType
end

tasks.Add("quests", function(context)
	questManager.Refresh()
	table.clear(questTasks)

	for _, quest in questState.List do
		local targetField = resolveQuestField(quest)
		if not targetField then
			continue
		end

		if targetField ~= botState.FieldName then
			fields.Set(targetField, true, true)
		end

		if quest.Type == "Duped" then
			questTasks.DupedTokens = true
		elseif quest.Type == "Petals" then
			questTasks.Petals = true
			questTasks.Blooms = state.quest_near_blooms or nil
		elseif quest.Type == "Goo" and state.quest_goo_method == "Gumdrops" then
			context.Gumdrops = true
			tasks.EnabledTasks.materials = true
		end

		questState.Current = quest
		local console = botState.Console
		console.Status(true, `Auto Quest: Collecting {formatQuestObjective(quest)} in {targetField} ({quest.Title})`)
		return "farm"
	end

	questState.Current = nil
	return true
end)

local onAntsChanged = Modules.FlowerEffectsTracker()
config.OnChange("quest_ants", onAntsChanged)
onAntsChanged()

local onBloomsChanged = Modules.BloomTracker()
config.OnChange("quest_near_blooms", onBloomsChanged)
onBloomsChanged()

local onPuffsChanged = Modules.PuffshroomTracker()
config.OnChange("quest_puffs", onPuffsChanged)
onPuffsChanged()

local function resetQuestTask()
	questManager.Reset()
	tasks.Cancel("quests", state.quest_enabled, botState.Task1, "Cancelled", true)
end

for _, settingKey in {
	"quest_best_blue_field",
	"quest_best_red_field",
	"quest_best_white_field",
	"quest_goo_method",
	"quest_xmas",
	"quest_xmas_prio",
	"quest_pollen",
	"quest_goo",
	"quest_petals",
} do
	config.OnChange(settingKey, resetQuestTask)
end

config.OnChange("quest_enabled", function()
	resetQuestTask()
	onPuffsChanged()
end)

resetQuestTask()
return nil
