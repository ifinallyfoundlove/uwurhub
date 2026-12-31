-- @module PuffshroomTracker: Tracks active puffshrooms in workspace and interrupts lower-priority tasks
local runner = Modules.SessionState()
local context = runner.Context

local state = Modules.ConfigManager().State
local connections = Modules.ConnectionManager()
local findField = Modules.Fields().Find

local taskManager = Modules.TaskQueue()
local enabledTasks = taskManager.EnabledTasks

local puffshroomFilter = Modules.PuffshroomFilter()
local rarities = puffshroomFilter.Rarities

local items = Modules.TrackedItemsStore().Items
local puffshrooms = items.Puffshroom

local function findTimerLabel(gui)
	for _, child in gui:GetChildren() do
		if child.Name ~= "BarRow" then
			continue
		end

		local bar = child:WaitForChild("Bar", 2)
		local fillBar = if bar then bar:WaitForChild("FillBar", 2) else nil
		local numberLabel = if bar then bar:WaitForChild("NumberLabel", 2) else nil

		if
			fillBar
			and numberLabel
			and fillBar:IsA("Frame")
			and numberLabel:IsA("TextLabel")
			and fillBar.BackgroundColor3 == Color3.fromRGB(157, 114, 73)
		then
			return numberLabel
		end
	end

	return nil
end

local function onPuffshroomAdded(puffModel)
	local stem = puffModel:WaitForChild("Puffball Stem", 2)
	if not stem or not stem:IsA("BasePart") then
		return
	end

	local top = puffModel:WaitForChild("Puffball Top", 2)
	local attachment = if top then top:WaitForChild("Attachment", 2) else nil
	local gui = if attachment then attachment:WaitForChild("Gui", 2) else nil
	local nameRow = if gui then gui:WaitForChild("NameRow", 2) else nil
	local nameLabel = if nameRow then nameRow:WaitForChild("TextLabel", 2) else nil

	if not gui or not nameLabel or not nameLabel:IsA("TextLabel") then
		return
	end

	local timeLabel = findTimerLabel(gui)
	if not timeLabel then
		return
	end

	local position = stem.Position
	local field = findField(position)

	if not field or not puffModel.Parent or not connections.Get("puffshrooms1") then
		return
	end

	local rarityName = string.match(puffModel.Name, "Model(%a+)") or "Common"
	local rarity = rarities[rarityName] or 1

	local puffData = {
		Rarity = rarity,
		RarityName = rarityName,
		Level = tonumber(string.match(nameLabel.Text, "Lvl (%d+)")) or 1,
		TimeLabel = timeLabel,

		Pos = position,
		Field = field,
	}

	puffshrooms[puffModel] = puffData
	enabledTasks.puffshrooms = true

	local currentTask = runner.Task1
	if items.PuffshroomLooting or not currentTask then
		return
	end

	local currentPuffModel = items.PuffshroomCurrent
	local currentPuffData = if currentPuffModel then puffshrooms[currentPuffModel] else nil
	local puffPriority = taskManager.Priorities.puffshrooms

	if
		(
			currentTask.Name ~= "puffshrooms" and puffPriority and puffPriority < currentTask.Priority
			or currentTask.Name == "puffshrooms" and currentPuffData and rarity > currentPuffData.Rarity
		) and puffshroomFilter.IsAllowed(puffData)
	then
		items.PuffshroomCurrent = nil
		context.Cancelled = true
	end
end

local function onPuffshroomRemoved(puffModel)
	puffshrooms[puffModel] = nil
end

return function()
	local isEnabled = state.puffs_enabled or state.quest_enabled and state.quest_puffs

	if isEnabled and not connections.Get("puffshrooms1") then
		local happenings = workspace:FindFirstChild("Happenings")
		local puffshroomsFolder = if happenings then happenings:FindFirstChild("Puffshrooms") else nil

		if puffshroomsFolder then
			connections.Add("puffshrooms1", puffshroomsFolder.ChildAdded:Connect(onPuffshroomAdded))
			connections.Add("puffshrooms2", puffshroomsFolder.ChildRemoved:Connect(onPuffshroomRemoved))

			for _, child in puffshroomsFolder:GetChildren() do
				task.spawn(onPuffshroomAdded, child)
			end
		end
	elseif not isEnabled then
		connections.Disconnect("puffshrooms1")
		connections.Disconnect("puffshrooms2")

		table.clear(puffshrooms)
		table.clear(items.PuffshroomSpore)
	end

	items.PuffshroomCurrent = nil
	items.PuffshroomLooting = nil
	taskManager.Cancel("puffshrooms", isEnabled, runner.Task1, "Cancelled", true)
end
