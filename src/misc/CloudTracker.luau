-- @module CloudTracker: Tracks active clouds in workspace for cloud farming tasks
local taskManager = Modules.TaskQueue()
local connections = Modules.ConnectionManager()
local state = Modules.ConfigManager().State

local items = Modules.TrackedItemsStore().Items
local clouds = items.Cloud

local function onCloudAdded(cloudModel)
	local plane = cloudModel:WaitForChild("Plane", 2)
	if not plane or not plane:IsA("Part") or not cloudModel.Parent or not connections.Get("clouds1") then
		return
	end

	clouds[cloudModel] = {
		Plane = plane,
	}

	taskManager.EnabledTasks.clouds = true
	taskManager.CancelTask2("clouds")
end

local function onCloudRemoved(cloudModel)
	clouds[cloudModel] = nil
end

return function()
	local isEnabled = state.clouds

	if isEnabled and not connections.Get("clouds1") then
		local cloudsFolder = workspace:FindFirstChild("Clouds")

		if cloudsFolder then
			connections.Add("clouds1", cloudsFolder.ChildAdded:Connect(onCloudAdded))
			connections.Add("clouds2", cloudsFolder.ChildRemoved:Connect(onCloudRemoved))

			for _, child in cloudsFolder:GetChildren() do
				task.spawn(onCloudAdded, child)
			end
		end
	elseif not isEnabled then
		connections.Disconnect("clouds1")
		connections.Disconnect("clouds2")

		table.clear(clouds)
		taskManager.EnabledTasks.clouds = nil
	end
end
