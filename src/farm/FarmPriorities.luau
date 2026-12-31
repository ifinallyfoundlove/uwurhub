-- @module FarmPriorities: Defines farming task display titles, default order, and CSV priority parser
local taskRegistry = Modules.TaskPriorities()

local taskTitles = {
	showers = "Showers",
	precise = "Precise",
	duped_smiley = "Digital Smiley",
	duped_bear = "Digital Bear Morphs",
	petals = "Petals",
	duped_tokens = "Digital Duped Tokens",
	coconuts = "Coconuts",
	lobs = "Lobs",
	token_link = "Token Link",
	prio_token = "Priority Tokens",
	clouds = "Clouds",
	blooms = "Blooms",
	fuzz_bombs = "Fuzz Bombs",
	bubbles = "Bubbles",
	flames = "Fires",
	token = "Other Tokens",
	leaves = "Leaves",
	flower = "Flowers",
}

local tasks = {}
local defaultOrder = {}

for _, taskName in taskRegistry.farm do
	local title = taskTitles[taskName]

	if title then
		table.insert(tasks, { Name = taskName, Title = title })
		table.insert(defaultOrder, taskName)
	end
end

local function parsePriorities(rawPriorities)
	local result = {}

	for taskName in string.gmatch(rawPriorities, "[^,]+") do
		if table.find(defaultOrder, taskName) and not table.find(result, taskName) then
			table.insert(result, taskName)
		end
	end

	for index, taskName in defaultOrder do
		if not table.find(result, taskName) then
			local prevIndex = if index > 1 then table.find(result, defaultOrder[index - 1]) else nil
			table.insert(result, (prevIndex or 0) + 1, taskName)
		end
	end

	return result
end

return {
	Tasks = tasks,
	Default = table.concat(defaultOrder, ","),
	Parse = parsePriorities,
}
