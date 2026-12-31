-- @module MenuTaskHandler: Registers the background task that handles visible NPC dialogs and Memory Match minigames
local taskScheduler = Modules.TaskQueue()
local movement = Modules.QuestTracker()

local runner = Modules.SessionState()
local context = runner.Context

local services = Modules.Services()
local localPlayer = services.LocalPlayer

local solveMemoryMatch = Modules.MemoryMatchSolver()
local minigameLayer = localPlayer.PlayerGui.ScreenGui.MinigameLayer

local npcGui = localPlayer.PlayerGui.ScreenGui.NPC
local runNpcDialog = Modules.NpcDialog().Run

local RETRY_COOLDOWN = 15
local nextNpcAttemptAt, nextMinigameAttemptAt = 0, 0

taskScheduler.Add("menus", function(_)
	if npcGui.Visible then
		if os.clock() >= nextNpcAttemptAt then
			movement.Reset()
			local handled = runNpcDialog()

			if context.Cancelled then
				return false
			end

			task.wait(0.25)
			if not handled then
				nextNpcAttemptAt = os.clock() + RETRY_COOLDOWN
			end
		end
	else
		nextNpcAttemptAt = 0
	end

	if minigameLayer.Visible then
		local hasMemoryMatch = false

		for _, child in minigameLayer:GetChildren() do
			if not child:IsA("ImageLabel") then
				continue
			end

			local guiGrid = child:FindFirstChild("GuiGrid")
			local chancesFrame = child:FindFirstChild("ChancesFrame")
			local countLabel = if chancesFrame then chancesFrame:FindFirstChild("CountLabel") else nil

			if
				guiGrid
				and countLabel
				and child.Position.Y.Scale ~= 1
				and countLabel:IsA("TextLabel")
				and countLabel.Text ~= "0"
			then
				for _, gridItem in guiGrid:GetChildren() do
					if gridItem:FindFirstChild("MemoryMatchGuiSlot") then
						hasMemoryMatch = true

						if os.clock() >= nextMinigameAttemptAt then
							local solved = solveMemoryMatch()

							if not solved then
								if not context.Cancelled then
									nextMinigameAttemptAt = os.clock() + RETRY_COOLDOWN
								end
								break
							end

							return false
						end
					end
				end
			end
		end

		if not hasMemoryMatch then
			nextMinigameAttemptAt = 0
		end
	else
		nextMinigameAttemptAt = 0
	end

	return true
end)

taskScheduler.EnabledTasks.menus = true
return nil
