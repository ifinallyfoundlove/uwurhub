-- @module DupedTokensTask: Collects whitelisted duped tokens in the current field
local tasks = Modules.TaskQueue()

local macroTasks = Modules.QuestTracker().State.Tasks
local dupedTokens = Modules.TrackedItemsStore().Items.DupedTokens

local configState = Modules.ConfigManager().State

local collectDupedToken = Modules.DupedTokenCollector()

tasks.Add("duped_tokens", function(task)
	if not next(dupedTokens) then
		tasks.EnabledTasks.duped_tokens = nil
		return true
	end

	if not configState.duped_tokens and not macroTasks.DupedTokens then
		return true
	end

	return collectDupedToken(task, dupedTokens, function(id, item)
		if not macroTasks.DupedTokens then
			local tokenName = item.Name
			if not tokenName or not configState.duped_tokens_wl[tokenName] then
				dupedTokens[id] = nil
				return true
			end
		end

		return false
	end)
end, { "NoFarm" })
return nil
