-- @module QuestTracker: Scans, categorizes, and prioritizes active player quest tasks
local state = Modules.ConfigManager().State
local fieldNames = Modules.Fields().FieldNames
local items = Modules.TrackedItemsStore().Items

local safeCall = Modules.SecureCall()
local replicatedStorage = Modules.Services().ReplicatedStorage

local gameData = Modules.GameBridge()
local getCache = gameData.Cache

local refreshCooldown = 0.25
local lastRefreshTime = 0

local questState = {
	List = {},
	Priority = {},
	Planters = {},
	Puffshrooms = {},
	Tasks = {},
}

local function isNpcEnabled(npcName, isRepeatable)
	return npcName == "Black Bear" and not isRepeatable and state.quest_blackbear
		or npcName == "Mother Bear" and state.quest_motherbear
		or npcName == "Panda Bear" and state.quest_pandabear
		or npcName == "Science Bear" and state.quest_sciencebear
		or npcName == "Dapper Bear" and state.quest_dapperbear
		or npcName == "Onett" and state.quest_onett
		or npcName == "Spirit Bear" and state.quest_spiritbear
		or npcName == "Black Bear" and isRepeatable and state.quest_blackbear2
		or npcName == "Brown Bear" and state.quest_brownbear
		or npcName == "Bucko Bee" and state.quest_buckobee
		or npcName == "Riley Bee" and state.quest_rileybee
		or npcName == "Honey Bee" and state.quest_honeybee
		or npcName == "Polar Bear" and state.quest_polarbear
		or string.find(npcName, "Gummy Bear", 1, true) and state.quest_gummybear
		or string.find(npcName, "Bee Bear", 1, true) and state.quest_beebear
end

local function getTaskCategory(taskData)
	if taskData.Type == "Collect Pollen" then
		if taskData.Zone == "Ant Field" then
			return state.quest_ants and "Ant" or nil
		else
			return if state.quest_pollen then "Farm" else nil
		end
	elseif taskData.Type == "Collect Goo" then
		if taskData.Zone == "Ant Field" then
			return state.quest_ants and "Ant" or nil
		else
			return if state.quest_goo then "Goo" else nil
		end
	elseif taskData.Type == "Defeat Monsters" then
		if string.find(taskData.MonsterType, "Ant", 1, true) then
			return state.quest_ants and "Ant" or nil
		else
			return if state.quest_mobs then "Mob" else nil
		end
	elseif taskData.Type == "Collect Tokens" then
		if state.quest_duped_tokens and taskData.Tag == "Duped Ability" then
			return "Duped"
		elseif state.quest_rage_tokens and taskData.Tag == "Rage" then
			return "Rage"
		elseif state.quest_planters and taskData.Tag and string.find(taskData.Tag, "Planter", 1, true) then
			return "Planter Tokens"
		end
	elseif taskData.Type == "Use Toy" then
		return if state.quest_toys then "Toy" else nil
	elseif taskData.Type == "Match Pairs" then
		return if state.quest_memory_match then "Match" else nil
	elseif taskData.Type == "Donate To Wind Shrine" then
		return if state.quest_windshrine then "Donate" else nil
	elseif taskData.Type == "Craft Ingredients" then
		return if state.quest_craft then "Craft" else nil
	elseif taskData.Type == "Share Jelly Beans" then
		return if state.quest_share_beans then "Share" else nil
	elseif taskData.Type == "Defeat Puffshrooms" then
		return if state.quest_puffs then "Puffshrooms" else nil
	elseif taskData.Type == "Have Total" then
		local tag = taskData.Tag
		if state.quest_petals and type(tag) == "table" and tag[1] == "Petals" then
			return "Petals"
		end
	elseif taskData.Type == "Use Items" then
		if taskData.Item == "RoyalJelly" then
			return if state.quest_rj then "RJ" else nil
		else
			return if state.quest_items then "Items" else nil
		end
	elseif taskData.Type == "Have Bees" then
		return if state.quest_level_bees and taskData.Level then "Level" else nil
	elseif taskData.Type == "Collect Items" then
		return if state.quest_planters and taskData.Source == "Planter" then "Planter Items" else nil
	elseif taskData.Type == "Collect Nectar" then
		return if state.quest_planters and taskData.NectarType then "Planter Nectar" else nil
	end

	return nil
end

local function isCurrentTask(taskEntry)
	local currentTask = questState.Current
	return currentTask ~= nil and taskEntry.Title == currentTask.Title and taskEntry.Description == currentTask.Description
end

local function getTaskScore(taskEntry)
	local score = 0

	if taskEntry.Type == "Duped" then
		score += 20
	elseif taskEntry.Type2 == "Field" then
		score += 2
	elseif taskEntry.Type2 == "Color" then
		score += 1
	end

	if taskEntry.Type == "Goo" then
		score += 5
	end

	if state.quest_xmas_prio and taskEntry.Theme == "Xmas" then
		score += 10
	end

	return score
end

local function compareTasks(taskA, taskB)
	local isCurrentA, isCurrentB = isCurrentTask(taskA), isCurrentTask(taskB)
	if isCurrentA ~= isCurrentB then
		return isCurrentA
	end

	local scoreA, scoreB = getTaskScore(taskA), getTaskScore(taskB)
	if scoreA ~= scoreB then
		return scoreA > scoreB
	end

	return (taskA.Amount or math.huge) < (taskB.Amount or math.huge)
end

local function refresh()
	if os.clock() - lastRefreshTime < refreshCooldown then
		return
	end

	local playerCache = getCache()
	local taskList, priorityList = questState.List, questState.Priority
	local planterList, puffshroomList = questState.Planters, questState.Puffshrooms

	table.clear(taskList)
	table.clear(priorityList)
	table.clear(planterList)
	table.clear(puffshroomList)

	for _, activeQuest in playerCache.Quests.Active do
		local questData = gameData.QuestData[activeQuest.Name]

		if
			questData
			and questData.NPC
			and not questData.Hidden
			and (state.quest_xmas and questData.Theme == "Xmas" or questData.Theme ~= "Xmas")
			and isNpcEnabled(questData.NPC, questData.Repeatable)
		then
			local tasks = questData.Tasks
			local progressList = gameData.QuestProgress(tasks, playerCache, activeQuest.StartValues, questData.Name)

			if type(tasks) == "function" then
				tasks = safeCall(tasks, replicatedStorage.Quests, playerCache)
			end

			if type(tasks) == "table" then
				for taskIndex, progress in progressList do
					if progress[1] >= 1 then
						continue
					end

					local taskDef = tasks[taskIndex]
					local category = getTaskCategory(taskDef)

					if not category then
						continue
					end

					local description = taskDef.Description
					if type(description) == "function" then
						description = safeCall(description, replicatedStorage.Gui.QuestMenu.QuestMenuData, playerCache)
					end
					if type(description) ~= "string" then
						continue
					end

					local displayName = questData.DisplayName
					if displayName then
						if type(displayName) == "function" then
							displayName = safeCall(displayName, replicatedStorage.Gui.QuestMenu.QuestMenuData, playerCache)
						end
						if type(displayName) ~= "string" then
							continue
						end
					end

					local entry = {
						Type = category,
						Title = displayName or questData.Name,
						Description = description,
						Theme = questData.Theme,
					}

					if category == "Farm" or category == "Goo" then
						if state.quest_tools and taskDef.Tag then
							local collector = gameData.Collectors[taskDef.Tag]
							if not collector or collector.Restricted then
								continue
							end

							entry.Type = "Tool"
							entry.Tool = taskDef.Tag
							table.insert(priorityList, entry)
							continue
						end

						local hasField = taskDef.Zone and fieldNames[taskDef.Zone] ~= nil
						local color = taskDef.Color

						if not hasField and not color then
							continue
						end

						local amount = taskDef.Amount
						if type(amount) == "function" then
							amount = safeCall(amount, replicatedStorage.Quests, playerCache)
						end
						if type(amount) ~= "number" then
							continue
						end

						entry.Amount = amount
						entry.NPC = questData.NPC

						if hasField then
							entry.Type2 = "Field"
							entry.Field = taskDef.Zone
						elseif color then
							entry.Type2 = "Color"
							entry.Color = color
						end

						table.insert(taskList, entry)
					elseif category == "Duped" then
						local corruptedField = items.CorruptedField
						if not corruptedField then
							continue
						end

						entry.NPC = questData.NPC
						entry.Field = corruptedField
						table.insert(taskList, entry)
					elseif category == "Petals" then
						local field = if (taskDef.Tag[3] == "InByColor" or taskDef.Tag[3] == "In")
							then taskDef.Tag[4]
							else nil

						local color = if field then taskDef.Tag[5] else taskDef.Tag[3]

						if field and fieldNames[field] then
							entry.Field = field
							entry.NPC = questData.NPC
							table.insert(taskList, entry)
						elseif not field and color then
							entry.Color = color
							entry.NPC = questData.NPC
							table.insert(taskList, entry)
						end
					elseif category == "Items" and string.find(entry.Description, "Feed", 1, true) then
						entry.Type = "Feed"
						entry.Progress = progress
						table.insert(priorityList, entry)
					elseif
						category == "Craft"
						or category == "Share"
						or category == "RJ"
						or category == "Donate"
					then
						entry.Progress = progress
						table.insert(priorityList, entry)
					elseif category == "Puffshrooms" then
						entry.Field = taskDef.Zone
						table.insert(puffshroomList, entry)
					elseif category == "Ant" or category == "Rage" or category == "Match" then
						table.insert(priorityList, entry)
					elseif category == "Mob" then
						entry.MonsterType = taskDef.MonsterType
						table.insert(priorityList, entry)
					elseif category == "Toy" then
						entry.Toy = taskDef.Toy
						table.insert(priorityList, entry)
					elseif category == "Planter Tokens" then
						local fieldOrPlanter, replacements = string.gsub(taskDef.Tag, "Planter In ", "")
						if fieldNames[fieldOrPlanter] then
							entry.Field = fieldOrPlanter
						elseif replacements == 0 then
							entry.Planter = taskDef.Tag
						end

						if entry.Field or entry.Planter then
							table.insert(planterList, entry)
						end
					elseif category == "Planter Items" then
						entry.Item = taskDef.Item
						table.insert(planterList, entry)
					elseif category == "Planter Nectar" then
						entry.NectarType = taskDef.NectarType
						entry.Progress = progress
						table.insert(planterList, entry)
					end
				end
			end
		end
	end

	lastRefreshTime = os.clock()
	table.sort(taskList, compareTasks)

	table.sort(planterList, function(taskA, taskB)
		return taskA.Type ~= "Planter Nectar" and taskB.Type == "Planter Nectar"
	end)
end

local function reset()
	lastRefreshTime = 0
	questState.Current = nil
	table.clear(questState.Tasks)
end

return {
	State = questState,
	Refresh = refresh,
	Reset = reset,
}
