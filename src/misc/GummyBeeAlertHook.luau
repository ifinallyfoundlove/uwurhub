-- @module GummyBeeAlertHook: Hooks ReceiveAlert to track when Gummy Bee wants gumdrops until the player leaves its platform
local runtime = Modules.SessionState()
local events = Modules.GameBridge().Events

local registry = Modules.TrackedItemsStore()
local hookedList = registry.List
local items = registry.Items

local alertHandler = getconnections(events.ReceiveAlert.OnClientEvent)[1].Function
local originalAlertHandler

local function onReceiveAlert(message, ...)
	if message == "The Gummy Bee wants Gumdrops" then
		items.GummyBee = os.clock()

		task.spawn(function()
			local root = runtime.Root
			local claimer = workspace.Toys:FindFirstChild("Gummy Bee Claimer")
			local platform = if claimer then claimer:FindFirstChild("Platform") else nil

			if platform and platform:IsA("BasePart") then
				while (root.Position - platform.Position).Magnitude < 50 do
					task.wait(1)
				end
			end

			items.GummyBee = nil
		end)
	end

	return originalAlertHandler(message, ...)
end

if alertHandler then
	originalAlertHandler = hookfunction(alertHandler, newcclosure(onReceiveAlert))
	hookedList[alertHandler] = true
end

return nil
