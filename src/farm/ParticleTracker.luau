-- @module ParticleTracker: Tracks warning disks, guiding stars, and fuzz bombs in workspace.Particles
local state = Modules.ConfigManager().State
local items = Modules.TrackedItemsStore().Items
local connections = Modules.ConnectionManager()

local runtime = Modules.SessionState()
local context = runtime.Context

local taskController = Modules.TaskQueue()
local enabledTasks = taskController.EnabledTasks
local cancelTask = taskController.Cancel
local cancelTask2 = taskController.CancelTask2

local avoidPositions = items.Avoid
local guidingStars = items.Guiding
local fuzzBombs = items.Fuzzbomb

local clock = os.clock
local delay = task.delay
local lastWarningCancel = clock() - 10

local function onParticleAdded(particle)
	if not particle:IsA("BasePart") and not particle:IsA("Folder") then
		return
	end

	local name = particle.Name
	if name == "WarningDisk" then
		if particle.Size.X == 10 then
			avoidPositions[particle.Position] = 8

			if runtime.Status == "farm" then
				local now = clock()
				if now - lastWarningCancel > 1 then
					lastWarningCancel = now
					context.Cancelled2 = true
				end
			end
		end
	elseif name == "Guiding Star" then
		guidingStars[particle] = {}
		cancelTask("guiding", state.guiding, runtime.Task1, "Cancelled", true)
	elseif name == "DustBunnyInstance" and state.fuzz_bombs and particle:IsA("BasePart") then
		local plane = particle:WaitForChild("Plane", 2)

		if plane and plane:IsA("BasePart") and particle.Parent and connections.Get("particles1") then
			fuzzBombs[particle] = {
				Plane = plane,
			}

			enabledTasks.fuzz_bombs = true
			cancelTask2("fuzz_bombs")
		end
	end
end

local function onParticleRemoved(particle)
	if not particle:IsA("BasePart") and not particle:IsA("Folder") then
		return
	end

	local name = particle.Name
	if name == "WarningDisk" then
		if particle.Size.X == 10 then
			local position = particle.Position
			delay(2, function()
				avoidPositions[position] = nil
			end)
		end
	elseif name == "Guiding Star" then
		guidingStars[particle] = nil
	elseif name == "DustBunnyInstance" then
		fuzzBombs[particle] = nil
	end
end

local particlesFolder = workspace.Particles
connections.Add("particles1", particlesFolder.ChildAdded:Connect(onParticleAdded))
connections.Add("particles2", particlesFolder.ChildRemoved:Connect(onParticleRemoved))

return nil
