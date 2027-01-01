-- @module SessionState: Shared runtime state, character references, and active config tracking
local localPlayer = Modules.Services().LocalPlayer
local connectionManager = Modules.ConnectionManager()

local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local rootPart = character:WaitForChild("HumanoidRootPart")

local state = {
	Context = {},
	Active = true,
	Bees = 0,

	Character = character,
	Humanoid = humanoid,
	Root = rootPart,

	ActiveConfig = "default",
	SelectedConfig = "default",
	SelectedProfile = {
		UserId = tostring(localPlayer.UserId),
		Username = localPlayer.Name,
		Autoload = "default",
	},
}

local function onDied()
	state.SprinklersField = nil
	state.SprinklersSpot = nil
	state.Context.Cancelled = true
end

local function onCharacterAdded(newCharacter)
	local newHumanoid = newCharacter:WaitForChild("Humanoid")
	local newRootPart = newCharacter:WaitForChild("HumanoidRootPart")
	connectionManager.Add("died", newHumanoid.Died:Connect(onDied))

	state.Character = newCharacter
	state.Humanoid = newHumanoid
	state.Root = newRootPart
end

connectionManager.Add("died", humanoid.Died:Connect(onDied))
connectionManager.Add("character", localPlayer.CharacterAdded:Connect(onCharacterAdded))
return state
