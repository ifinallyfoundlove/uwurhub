-- @module BalloonTracker: Tracks the local player's field balloons in workspace
local connections = Modules.ConnectionManager()
local state = Modules.ConfigManager().State
local localPlayerName = Modules.Services().LocalPlayer.Name

local items = Modules.TrackedItemsStore().Items
local balloons = items.Balloon

local function onBalloonAdded(balloonModel)
	local playerNameValue = balloonModel:WaitForChild("PlayerName", 2)
	if not playerNameValue or not playerNameValue:IsA("StringValue") or playerNameValue.Value ~= localPlayerName or not balloonModel.Parent or not connections.Get("balloons1") then
		return
	end

	local balloonBody = balloonModel:WaitForChild("BalloonBody", 2)
	if not balloonBody or not balloonBody:IsA("Part") or not balloonModel.Parent or not connections.Get("balloons1") then
		return
	end

	balloons[balloonModel] = {
		Body = balloonBody,
	}
end

local function onBalloonRemoved(balloonModel)
	balloons[balloonModel] = nil
end

return function()
	local isEnabled = state.balloons
		or state.face_balloons
		or state.face_gballoons
		or state.hide_balloons

	if isEnabled and not connections.Get("balloons1") then
		local fieldBalloons = workspace.Balloons:FindFirstChild("FieldBalloons")
		if fieldBalloons then
			connections.Add("balloons1", fieldBalloons.ChildAdded:Connect(onBalloonAdded))
			connections.Add("balloons2", fieldBalloons.ChildRemoved:Connect(onBalloonRemoved))

			for _, child in fieldBalloons:GetChildren() do
				task.spawn(onBalloonAdded, child)
			end
		end
	elseif not isEnabled then
		connections.Disconnect("balloons1")
		connections.Disconnect("balloons2")
		table.clear(balloons)
	end
end
