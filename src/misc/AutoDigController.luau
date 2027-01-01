-- @module AutoDigController: Manages the automatic collector digging loop tied to autofarm state
local threadManager = Modules.ThreadManager()
local taskManager = Modules.TaskQueue()

local config = Modules.ConfigManager()
local state = config.State

local runtime = Modules.SessionState()
local context = runtime.Context

local gameBridge = Modules.GameBridge()
local secureCall = gameBridge.SecureCall

local localCollect = gameBridge.LocalCollect
local clickManager = Modules.Services().ReplicatedStorage.ClickManager

local function onAutofarmChanged(enabled)
	context.Cancelled = true
	context.Cancelled2 = true

	if not enabled and runtime.Humanoid then
		if runtime.Root then
			runtime.Humanoid:MoveTo(runtime.Root.Position)
		end
		runtime.Humanoid:Move(Vector3.zero, false)
	end

	if type(enabled) == "boolean" then
		taskManager.Cancel("sprinklers", enabled, runtime.Task2, "Cancelled2", true)
	end

	if enabled and not threadManager.Get("autodig") then
		threadManager.Add("autodig", function()
			while true do
				if runtime.StopDig then
					task.wait(0.1)
					continue
				end

				secureCall(localCollect.Run, clickManager)
				local cooldown = secureCall(localCollect.GetCollectorCooldown, clickManager)
				task.wait(cooldown)
			end
		end)
	elseif not enabled then
		threadManager.Cancel("autodig")
	end
end

config.OnChange("autofarm", onAutofarmChanged)
onAutofarmChanged(state.autofarm)
return nil
