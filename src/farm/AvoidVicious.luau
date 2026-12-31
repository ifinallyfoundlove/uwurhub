-- @module AvoidVicious: Registers the avoid_vicious farm task for Vicious Bee and WaitingThorn positioning
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()

local FieldItems = Modules.TrackedItemsStore().Items
local getAvoidMap = Modules.MinimalContextHelper()

Tasks.Add("avoid_vicious", function(taskCtx)
	local viciousData = FieldItems.Vicious

	if not viciousData then
		Tasks.EnabledTasks.avoid_vicious = nil
		return true
	end

	if viciousData.Field ~= CharacterState.FieldName then
		return true
	end

	local avoidMap = getAvoidMap(taskCtx)
	for avoidTarget, avoidRadius in FieldItems.Avoid do
		avoidMap[avoidTarget] = avoidRadius
	end

	taskCtx.Origin = viciousData.Root.Position
	taskCtx.Range = 30

	local waitingThorn = workspace.Particles.WTs:FindFirstChild("WaitingThorn")
	if waitingThorn and waitingThorn:IsA("BasePart") then
		taskCtx.NoFarm = true
		taskCtx.Origin = waitingThorn.Position + Vector3.new(0, 0, 5)
		taskCtx.Range = 6
	end

	return true
end, { "NoField" })
return nil
