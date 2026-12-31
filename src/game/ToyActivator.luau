-- @module ToyActivator: Walks to a world toy platform and activates its button if available.
local playerState = Modules.SessionState()
local localPlayer = Modules.Services().LocalPlayer

local pressButton = Modules.GameBridge().Button
local walkTo = Modules.Movement().WalkTo

return function(toyName)
	local humanoid = playerState.Humanoid
	local root = playerState.Root

	local toyModel = workspace.Toys:FindFirstChild(toyName)
	local platform = if toyModel then toyModel:FindFirstChild("Platform") else nil

	if not toyModel or not platform or not platform:IsA("BasePart") then
		return false
	end

	local platformPos = platform.Position
	local offset = root.Position - platformPos

	if offset:Dot(offset) > 144 and not walkTo(humanoid, root, platformPos, 8, true) then
		return false
	end

	local _, buttonColor = pressButton("Toys", true, localPlayer, toyModel)
	if buttonColor == "Red" then
		return false
	end

	pressButton("Toys", nil, localPlayer, toyModel)
	task.wait(if toyName == "Red Cannon" then 0.1 else 1)
	return true
end
