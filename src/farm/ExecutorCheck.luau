-- @module ExecutorCheck: Validates required executor capabilities and game hooks on startup
local gameBridge = Modules.GameBridge()
local starterGui = Modules.Services().StarterGui
local npcGui = Modules.NpcDialog().Gui

return function()
	if
		not gameBridge.Cache()
		or type(gameBridge.GetPlanters()) ~= "table"
		or not getconnections(npcGui.ButtonOverlay.MouseButton1Click)[1].Function
	then
		starterGui:SetCore("SendNotification", {
			Title = "Warning",
			Text = "Your executor is not supported.",
			Duration = 10,
		})
		return false
	end

	return true
end
