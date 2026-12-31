-- @module DupedBearTask: Collects duped Bear Bee morph tokens in the current field
local tasks = Modules.TaskQueue()

local configState = Modules.ConfigManager().State
local macroTasks = Modules.QuestTracker().State.Tasks

local dupedBear = Modules.TrackedItemsStore().Items.DupedBear
local morphBuffs = Modules.BearMorphIcons()

local getBuffInfo = Modules.GameBridge().GetBuffInfo

local collectDupedToken = Modules.DupedTokenCollector()

local iconToBuffName = {}
for buffName, icon in morphBuffs do
	iconToBuffName[icon] = buffName
end

tasks.Add("duped_bear", function(task)
	if not next(dupedBear) then
		tasks.EnabledTasks.duped_bear = nil
		return false
	end

	if not configState.duped_tokens and not macroTasks.DupedTokens then
		return true
	end

	return collectDupedToken(task, dupedBear, function(_, item)
		return item.End - os.clock() > 6 and getBuffInfo(iconToBuffName[item.Icon]) ~= nil
	end)
end, { "NoFarm" })
return nil
