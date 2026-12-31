-- @module ShiftLock: Toggles Roblox ShiftLock mouse lock state via PlayerGui
local State = Modules.SessionState()
local isStopped = Modules.Movement().Stopped

local Services = Modules.Services()
local UserInputService = Services.UserInputService
local Heartbeat = Services.RunService.Heartbeat
local LocalPlayer = Services.LocalPlayer

local function isShiftLocked()
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

local function getMouseLockButton()
	local shiftLockButton = LocalPlayer.PlayerGui:FindFirstChild("ShiftLockButton")
	local mouseLockLabel = shiftLockButton and shiftLockButton:FindFirstChild("MouseLockLabel")

	if mouseLockLabel and mouseLockLabel:IsA("GuiObject") and mouseLockLabel.Visible then
		return mouseLockLabel
	else
		local controlGui = LocalPlayer.PlayerGui:FindFirstChild("ControlGui")
		local bottomLeftControl = controlGui and controlGui:FindFirstChild("BottomLeftControl")
		local button = bottomLeftControl and bottomLeftControl:FindFirstChild("MouseLockLabel")

		if button and button:IsA("ImageButton") then
			return button
		end
	end

	return nil
end

local function setShiftLock(enabled)
	if enabled == isShiftLocked() then
		return true
	end

	local humanoid = State.Humanoid
	local button = getMouseLockButton()

	if not button then
		UserSettings().GameSettings.ControlMode = Enum.ControlMode.MouseLockSwitch
		local deadline = os.clock() + 1

		while not button and os.clock() < deadline and Heartbeat:Wait() do
			if isStopped(humanoid) then
				return false
			end

			button = getMouseLockButton()
		end
	end

	if button then
		firesignal(button.MouseButton1Click)
		return true
	end

	return false
end

return {
	ShiftLock = setShiftLock,
}
