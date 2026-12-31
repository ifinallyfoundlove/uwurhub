-- @module MaterialsTask: Registers the materials task and handles cancellation on config changes
local Tasks = Modules.TaskQueue()
local runMaterials = Modules.AutoMaterials().Run

local CharacterState = Modules.SessionState()
local Config = Modules.ConfigManager()
local ConfigState = Config.State

Tasks.Add("materials", function(taskCtx)
	if not ConfigState.materials and not taskCtx.Gumdrops then
		Tasks.EnabledTasks.materials = nil
		return true
	end

	return runMaterials(taskCtx, {
		Gumdrops = taskCtx.Gumdrops,
	})
end, { "SkipMats" })

local function onMaterialsChanged()
	Tasks.Cancel("materials", ConfigState.materials, CharacterState.Task2, "Cancelled2", true)
end

onMaterialsChanged()
Config.OnChange("materials", onMaterialsChanged)
return nil
