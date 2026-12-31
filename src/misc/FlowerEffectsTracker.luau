-- @module FlowerEffectsTracker: Tracks leaf bursts, sparkles, and ant fire particles on flowers
local state = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items
local connections = Modules.ConnectionManager()
local taskManager = Modules.TaskQueue()

local leaves = items.Leaves
local sparkles = items.Sparkles
local antFire = items.AntFire

local function onDescendantAdded(descendant)
	local name = descendant.Name
	local parent = descendant.Parent

	if not parent then
		return
	end

	if name == "FireParticles" then
		antFire[parent] = true
	elseif parent:IsA("BasePart") then
		if name == "LeafBurst" then
			leaves[parent] = {}

			if state.leaves then
				taskManager.EnabledTasks.leaves = true
				taskManager.CancelTask2("leaves")
			end
		elseif name == "Sparkles" then
			sparkles[parent] = {}
		end
	end
end

local function onDescendantRemoving(descendant)
	local name = descendant.Name
	local parent = descendant.Parent

	if not parent then
		return
	end

	if name == "FireParticles" then
		antFire[parent] = nil
	elseif parent:IsA("BasePart") then
		if name == "LeafBurst" then
			leaves[parent] = nil
		elseif name == "Sparkles" then
			sparkles[parent] = nil
		end
	end
end

return function()
	if not state.leaves then
		table.clear(leaves)
		table.clear(sparkles)
		taskManager.EnabledTasks.leaves = nil
	end

	if not state.ant and not state.quest_ants then
		table.clear(antFire)
	end

	local isEnabled = state.leaves or state.ant or state.quest_ants

	if isEnabled and not connections.Get("flowers1") then
		local flowersFolder = workspace:FindFirstChild("Flowers")

		if flowersFolder then
			connections.Add("flowers1", flowersFolder.DescendantAdded:Connect(onDescendantAdded))
			connections.Add("flowers2", flowersFolder.DescendantRemoving:Connect(onDescendantRemoving))

			for _, descendant in flowersFolder:GetDescendants() do
				onDescendantAdded(descendant)
			end
		end
	elseif not isEnabled then
		connections.Disconnect("flowers1")
		connections.Disconnect("flowers2")
	end
end
