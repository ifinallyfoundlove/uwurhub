-- @module HiveClaimer: Finds and claims an available honeycomb hive for the local player

local playerState = Modules.SessionState()
local services = Modules.Services()

local runService = services.RunService
local localPlayer = services.LocalPlayer

local waitWhile = services.WaitWhile
local pressButton = Modules.GameBridge().Button
local moveTo = Modules.MovementController().Move

local function tryClaimHive(hiveIndex)
	local hive = workspace.Honeycombs:FindFirstChild(`Hive{hiveIndex}`)

	if hive and not hive.Owner.Value then
		for attempt = 1, 4 do
			if localPlayer:FindFirstChild("Honeycomb") then
				return true
			end
			if hive.Owner.Value then
				break
			end

			while playerState.Active and playerState.Humanoid.Health == 0 do
				task.wait(1)
			end

			if not playerState.Active then
				return false
			end

			table.clear(playerState.Context)
			local platform = hive.Platform.Value

			if platform and moveTo(hive.patharrow.Base.Position, `Hive{hiveIndex}`) then
				local buttonText, buttonColor = pressButton("Hives", true, localPlayer, platform)

				if buttonText == "Claim Hive" and buttonColor ~= "Red" then
					pressButton("Hives", nil, localPlayer, platform)

					waitWhile(function()
						return not localPlayer:FindFirstChild("Honeycomb")
					end, 4)

					if localPlayer:FindFirstChild("Honeycomb") then
						return true
					end
				end
			end
		end
	end
	return false
end

return function()
	if _G.disable_hive then
		return
	end

	local preferredHive = _G.hive
	local startIndex, endIndex, step = 6, 1, -1

	if preferredHive then
		startIndex, endIndex, step = 1, 6, 1
	end

	while playerState.Active and not localPlayer:FindFirstChild("Honeycomb") and runService.Heartbeat:Wait() do
		if preferredHive and tryClaimHive(preferredHive) then
			break
		end

		for hiveIndex = startIndex, endIndex, step do
			if localPlayer:FindFirstChild("Honeycomb") or tryClaimHive(hiveIndex) then
				break
			end
		end

		if localPlayer:FindFirstChild("Honeycomb") then
			break
		end
	end

	waitWhile(function()
		return localPlayer.SpawnPos.Value.Position.Y < 0
	end, 4)
end
