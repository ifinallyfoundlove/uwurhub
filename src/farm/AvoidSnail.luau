-- @module AvoidSnail: Registers the avoid_snail farm task for Stump Snail avoidance and combat actives
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()
local ConfigState = Modules.ConfigManager().State
local FieldItems = Modules.TrackedItemsStore().Items
local localPlayer = Modules.Services().LocalPlayer

local runMaterials = Modules.AutoMaterials().Run
local getAvoidMap = Modules.MinimalContextHelper()

local snailRoot
Tasks.Add("avoid_snail", function(taskCtx)
	local snailModel = FieldItems.StumpSnail

	if not snailModel then
		Tasks.EnabledTasks.avoid_snail = nil
		snailRoot = nil
		return true
	end

	if CharacterState.FieldName ~= "Stump Field" then
		snailRoot = nil
		return true
	end

	if snailRoot and not snailRoot.Parent then
		snailRoot = nil
	end

	if not snailRoot then
		local targetValue = snailModel:FindFirstChild("Target")
		local rootPart = snailModel:FindFirstChild("HumanoidRootPart")

		if rootPart and rootPart:IsA("BasePart") and targetValue and targetValue:IsA("ObjectValue") then
			local targetPlayer = targetValue.Value

			if targetPlayer and targetPlayer.Name == localPlayer.Name then
				snailRoot = rootPart
			end
		end
	end

	if not snailRoot then
		return true
	end

	local useStingers = if ConfigState.stingers then ConfigState.stingers_wl["Stump Snail"] else nil
	local useStarSaw = if ConfigState.starsaw then ConfigState.starsaw_wl["Stump Snail"] else nil

	if useStingers or useStarSaw then
		runMaterials(taskCtx, {
			Skip = true,
			Stingers = useStingers,
			StarSaw = useStarSaw,
		})
	end

	local avoidMap = getAvoidMap(taskCtx)
	avoidMap[snailRoot] = 25

	taskCtx.Range = nil
	return true
end, { "NoField" })
return nil
