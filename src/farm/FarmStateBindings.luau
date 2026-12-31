-- @module FarmStateBindings: Binds configuration state changes to farm task flags and tracker hooks
local config = Modules.ConfigManager()
local onChange = config.OnChange
local state = config.State

local runtime = Modules.SessionState()
local context = runtime.Context

local tasks = Modules.TaskQueue()
local enabledTasks = tasks.EnabledTasks

local onFaceSettingChanged = Modules.AutoFace()
local onQuestDupedTokensChanged = Modules.CorruptedFieldAlert()
local syncBalloons = Modules.BalloonTracker()
local onCloudsChanged = Modules.CloudTracker()
local onLeavesChanged = Modules.FlowerEffectsTracker()
local syncFlames = Modules.PassiveAbilityTracker()
local onPuffsChanged = Modules.PuffshroomTracker()
local onSproutsChanged = Modules.SproutTracker()

local syncBlooms = Modules.BloomTracker()
local syncDupedTokens = Modules.DupedTokenTracker()
local syncMarks = Modules.MarkTracker()

do
	onChange("field", function(fieldValue)
		local currentTask = runtime.Task1

		if fieldValue and currentTask and currentTask.Name == "set_field" then
			context.Cancelled = true
		end
	end)

	do
		local function syncBalloonsAndFace(enabled)
			syncBalloons()
			onFaceSettingChanged(enabled)
		end

		for _, settingKey in { "face_balloons", "face_gballoons" } do
			onChange(settingKey, syncBalloonsAndFace)
		end

		for _, settingKey in { "face_bubbles", "face_gbubbles", "face_center", "face_direction", "face_fires" } do
			onChange(settingKey, onFaceSettingChanged)
		end

		onChange("face_blooms", function(enabled)
			syncBlooms()
			onFaceSettingChanged(enabled)
		end)
	end
end

do
	local simpleToggleTasks = {
		"fuzz_bombs",
		"combo",
		"coconuts",
		"showers",
	}

	for _, taskKey in simpleToggleTasks do
		onChange(taskKey, function(enabled)
			if not enabled then
				enabledTasks[taskKey] = nil
			end
		end)
	end

	local function syncInterruptTask()
		enabledTasks.interrupt = state.scorching or state.pop_star or state.gummy_star or nil
	end

	local function syncBubblesTask()
		if not state.bubbles and not state.pop_star then
			enabledTasks.bubbles = nil
		end
	end

	onChange("gummy_star", syncInterruptTask)
	onChange("bubbles", syncBubblesTask)

	onChange("pop_star", function()
		syncBubblesTask()
		syncInterruptTask()
	end)

	onChange("clouds", onCloudsChanged)
	onChange("leaves", onLeavesChanged)

	local function syncOverlapTask()
		enabledTasks.overlap = state.balloons or state.marks or nil
	end

	onChange("balloons", function()
		syncBalloons()
		syncOverlapTask()
	end)

	onChange("marks", function()
		syncMarks()
		syncOverlapTask()
	end)

	for _, settingKey in { "hide_marks", "smiley_marks" } do
		onChange(settingKey, syncMarks)
	end

	onChange("scorching", function()
		syncFlames()
		syncMarks()
		syncInterruptTask()
	end)

	onChange("xflame", syncFlames)

	for _, settingKey in { "smiley", "duped_tokens", "hide_duped_tokens" } do
		onChange(settingKey, syncDupedTokens)
	end

	onChange("quest_duped_tokens", function()
		syncDupedTokens()
		onQuestDupedTokensChanged(state.quest_duped_tokens)
	end)

	onChange("blooms", function(enabled)
		syncBlooms()
		if not enabled and not state.quest_near_blooms then
			enabledTasks.blooms = nil
		end
	end)

	onChange("hide_blooms", syncBlooms)
end

onChange("sprouts_enabled", onSproutsChanged)
onChange("sprouts_plant", onSproutsChanged)

for _, settingKey in
	{
		"puffs_enabled",
		"puffs_high_lvl_priority",
		"puffs_maintain",
		"puffs_min_lvl",
		"puffs_max_lvl",
		"puffs_min_time",
		"puffs_min_rarity",
		"puffs_fields_bl",
		"puffs_priority_fields",
	}
do
	onChange(settingKey, onPuffsChanged)
end

return nil
