-- @module AvoidMondo: Registers the avoid_mondo farm task for Mondo Chick avoidance and combat actives
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()

local ConfigState = Modules.ConfigManager().State
local FieldItems = Modules.TrackedItemsStore().Items

local runMaterials = Modules.AutoMaterials().Run
local getAvoidMap = Modules.MinimalContextHelper()

local mondoRoot
Tasks.Add("avoid_mondo", function(taskCtx)
	if CharacterState.FieldName ~= "Mountain Top Field" then
		mondoRoot = nil
		return true
	end

	local mondoModel = FieldItems.Mondo
	if not mondoModel then
		Tasks.EnabledTasks.avoid_mondo = nil
		mondoRoot = nil
		return true
	end

	if not mondoRoot or not mondoRoot.Parent then
		local rootPart = mondoModel:FindFirstChild("HumanoidRootPart")
		mondoRoot = if rootPart and rootPart:IsA("BasePart") then rootPart else nil
	end

	if not mondoRoot then
		return true
	end

	local useStingers = if ConfigState.stingers then ConfigState.stingers_wl["Mondo Chick"] else nil
	local useStarSaw = if ConfigState.starsaw then ConfigState.starsaw_wl["Mondo Chick"] else nil

	if useStingers or useStarSaw then
		runMaterials(taskCtx, {
			Skip = true,
			Stingers = useStingers,
			StarSaw = useStarSaw,
		})
	end

	local avoidMap = getAvoidMap(taskCtx)
	avoidMap[mondoRoot] = 40

	taskCtx.Range = nil
	return true
end, { "NoField" })
return nil
