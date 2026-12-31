-- @module NpcDialog: Automated NPC dialog traversal and stall detection
local state = Modules.SessionState()
local context = state.Context

local services = Modules.Services()
local runService = services.RunService
local localPlayer = services.LocalPlayer

local npcGui = localPlayer.PlayerGui.ScreenGui.NPC
local optionFrame = npcGui.OptionFrame

local secureCall = Modules.SecureCall()
local npcController = localPlayer.PlayerGui.Camera.Controllers.NPC

local STALL_TIMEOUT = 10

local function runDialog()
	local acceptDialog = false
	local preferCancel = not acceptDialog
	local allowPresent = acceptDialog

	local lastText = npcGui.TextBox.Text
	local lastOptionVisible = optionFrame.Visible
	local lastChangeTime = os.clock()

	while npcGui.Visible and runService.Heartbeat:Wait() do
		if context.Cancelled then
			return false
		end

		local currentText = npcGui.TextBox.Text
		local currentOptionVisible = optionFrame.Visible

		if currentText ~= lastText or currentOptionVisible ~= lastOptionVisible then
			lastText = currentText
			lastOptionVisible = currentOptionVisible
			lastChangeTime = os.clock()
		elseif os.clock() - lastChangeTime >= STALL_TIMEOUT then
			local console = state.Console
			console.Warn("NPC dialog stalled")
			return false
		end

		if optionFrame.Visible then
			local selectedButton = optionFrame.Option1
			local foundCancel = false

			if preferCancel then
				for _, child in optionFrame:GetChildren() do
					if child:IsA("TextButton") and child.Visible and string.find(child.Text, "Cancel", 1, true) then
						foundCancel = true
						selectedButton = child
						break
					end
				end
			elseif allowPresent and string.find(selectedButton.Text, "Present", 1, true) and optionFrame.Option2.Visible then
				selectedButton = optionFrame.Option2
			end

			if not allowPresent and not foundCancel then
				local fallbackOption = if optionFrame.Option3.Visible
					then optionFrame.Option3
					elseif optionFrame.Option2.Visible then optionFrame.Option2
					else nil

				if fallbackOption then
					selectedButton = fallbackOption
				end
			end

			local connections = getconnections(selectedButton.MouseButton1Click)
			for _, connection in connections do
				local callback = connection.Function
				if callback then
					secureCall(callback, npcController)
				end
			end
		else
			local overlayConnections = getconnections(npcGui.ButtonOverlay.MouseButton1Click)
			for _, connection in overlayConnections do
				local callback = connection.Function
				if callback then
					secureCall(callback, npcController)
				end
			end
		end
	end

	return true
end

return {
	Gui = npcGui,
	Run = runDialog,
}
