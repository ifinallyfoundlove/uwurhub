-- @module AutoPlanters: Schedules and manages automated quest and nectar/cycle/manual planters
local scheduler = Modules.TaskQueue()

local runtime = Modules.SessionState()
local context = runtime.Context

local config = Modules.ConfigManager()
local state = config.State

local getPlanters = Modules.GameBridge().GetPlanters
local retryAt = Modules.PlanterManager().RetryAt

local questTracker = Modules.QuestTracker()
local questPlanters = Modules.QuestPlanters()

local nectarTypes = Modules.NectarTypes()
local nectarPresets = Modules.HiveNectarRequirements()

local planterMethods = {
	Nectar = Modules.NectarPlanterStrategy(),
	Cycles = Modules.CyclePlanterStrategy(),
	Manual = Modules.ManualPlanterStrategy(),
}

local RUN_COOLDOWN = 1
local nextRunAt = 0

local function disableWithNotice(settingKey, title, message)
	config.Set(settingKey, false)
	local notify = runtime.Notify
	notify(title, message)
end

scheduler.Add("planters", function()
	if os.clock() < nextRunAt then
		return true
	end

	local activeMethod = if state.planters_enabled then planterMethods[state.planters_method] else nil
	local doQuestPlanters = state.quest_enabled and state.quest_planters

	local checkError = if activeMethod then activeMethod.Check() else nil
	if checkError then
		disableWithNotice("planters_enabled", "Auto Planters", checkError)
		return false
	end

	if doQuestPlanters and not next(state.quest_allowed_planters) then
		disableWithNotice("quest_planters", "Auto Quest Planters", "You must select at least one planter")
		return false
	end

	local questPlanterList = {}
	if doQuestPlanters then
		questTracker.Refresh()
		questPlanterList = questTracker.State.Planters
	end

	if questPlanters.Harvest(questPlanterList) then
		return false
	end

	if activeMethod then
		local nonQuestPlanters = {}
		for _, planter in getPlanters() do
			if not questPlanters.IsForQuests(planter, questPlanterList) then
				table.insert(nonQuestPlanters, planter)
			end
		end

		if activeMethod.Harvest(nonQuestPlanters) then
			return false
		end
	end

	if not questPlanters.Plant(questPlanterList) or activeMethod and not activeMethod.Plant() or context.Cancelled then
		return false
	end

	nextRunAt = os.clock() + RUN_COOLDOWN
	return true
end, { "Passive" })

local function resetPlanters()
	nextRunAt = 0
	table.clear(retryAt)

	local plantersEnabled = state.planters_enabled
	local methodName = state.planters_method

	local farmInField = methodName == "Nectar" and state.planters_nectar_farm_field
		or methodName == "Manual" and state.planters_manual_farm_field

	local task1 = runtime.Task1
	scheduler.Cancel("planters", plantersEnabled or state.quest_planters, task1, "Cancelled", true)
	scheduler.Cancel("planter_field", plantersEnabled and farmInField, task1, "Cancelled", true)
end

config.OnChange("quest_planters", resetPlanters)
config.OnChange("quest_allowed_planters", resetPlanters)

for settingKey in config.Defaults do
	if
		settingKey == "planters_enabled"
		or settingKey == "planters_method"
		or settingKey:find("planters_manual_")
		or settingKey:find("planters_cycles_")
		or settingKey:find("planters_nectar_")
	then
		config.OnChange(settingKey, resetPlanters)
	end
end

config.OnChange("planters_nectar_preset", function(presetName, _oldValue, isSilent)
	if not isSilent then
		local preset = if type(presetName) == "string" then nectarPresets[presetName] else nil
		if preset then
			for priority, entry in preset do
				local settingPrefix = `planters_nectar_{string.lower(entry.Name)}`
				config.Set(settingPrefix, true, true)
				config.Set(settingPrefix .. "_p", priority, true)
				config.Set(settingPrefix .. "_min", entry.Minimum, true)
			end
		end
	end

	resetPlanters()
end)

local function onNectarSettingChanged(_value, _oldValue, isSilent)
	if not isSilent then
		config.Set("planters_nectar_preset", "Custom", true)
	end

	resetPlanters()
end

for _, nectarName in nectarTypes do
	local settingPrefix = `planters_nectar_{string.lower(nectarName)}`
	config.OnChange(settingPrefix, onNectarSettingChanged)
	config.OnChange(settingPrefix .. "_p", onNectarSettingChanged)
	config.OnChange(settingPrefix .. "_min", onNectarSettingChanged)
end

resetPlanters()
return nil
