-- @module SproutTracker: Tracks active sprouts in fields and cancels lower-priority tasks
local runtime = Modules.SessionState()
local context = runtime.Context

local state = Modules.ConfigManager().State
local connections = Modules.ConnectionManager()
local findField = Modules.Fields().Find

local tasks = Modules.TaskQueue()
local enabledTasks = tasks.EnabledTasks

local trackedItems = Modules.TrackedItemsStore().Items
local sprouts = trackedItems.Sprout

local rarityByColor = {
	["Sage green"] = 1,
	["Light grey metallic"] = 2,
	["Medium blue"] = 3,
	Alder = 4,
}

local rarityNames = {
	"Basic",
	"Rare",
	"Moon",
	"Gummy",
	"Epic+",
}

local function onSproutAdded(child)
	if child.Name ~= "Sprout" or not child:IsA("MeshPart") then
		return
	end

	local position = child.Position
	local field = findField(position)

	if not field then
		return
	end

	enabledTasks.sprouts = true
	local rarity = rarityByColor[child.BrickColor.Name] or 5

	sprouts[child] = {
		Rarity = rarity,
		RarityName = rarityNames[rarity],
		Pos = position,
		Field = field,
	}

	local currentTask = runtime.Task1
	if trackedItems.SproutLooting or not currentTask then
		return
	end

	local activeSprout = trackedItems.SproutCurrent
	local activeEntry = if activeSprout then sprouts[activeSprout] else nil
	local sproutPriority = tasks.Priorities.sprouts

	if
		currentTask.Name ~= "sprouts" and sproutPriority and sproutPriority < currentTask.Priority
		or currentTask.Name == "sprouts" and activeEntry and rarity > activeEntry.Rarity
	then
		trackedItems.SproutCurrent = nil
		context.Cancelled = true
	end
end

local function onSproutRemoved(child)
	if child.Name == "Sprout" then
		sprouts[child] = nil
	end
end

return function()
	local enabled = state.sprouts_enabled or state.sprouts_plant

	if enabled and not connections.Get("sprouts1") then
		local sproutsFolder = workspace:FindFirstChild("Sprouts")

		if sproutsFolder then
			connections.Add("sprouts1", sproutsFolder.ChildAdded:Connect(onSproutAdded))
			connections.Add("sprouts2", sproutsFolder.ChildRemoved:Connect(onSproutRemoved))

			for _, child in sproutsFolder:GetChildren() do
				onSproutAdded(child)
			end
		end
	elseif not enabled then
		table.clear(sprouts)
		enabledTasks.sprouts = nil

		connections.Disconnect("sprouts1")
		connections.Disconnect("sprouts2")
	end

	trackedItems.SproutCurrent = nil
	trackedItems.SproutLooting = nil

	if state.sprouts_plant then
		enabledTasks.sprouts = true
	end

	local currentTask = runtime.Task1
	tasks.Cancel("sprouts", enabledTasks.sprouts, currentTask, "Cancelled")

	if not enabled and currentTask and currentTask.Name == "sprouts" then
		context.Cancelled = true
	end
end
