-- @module CorruptedFieldAlert: Monitors ScreenGui alerts for Science Bear field corruption messages

local trackedItems = Modules.TrackedItemsStore().Items
local connectionManager = Modules.ConnectionManager()

local alertsGui = Modules.Services().LocalPlayer.PlayerGui.ScreenGui.Alerts
local fieldNames = Modules.Fields().FieldNames

local corruptedExpireTime = 0

local function isCorruptionAlert(alertText)
	if not string.find(alertText, "Science Bear", 1, true) then
		return false
	end

	return string.find(alertText, "I've managed to corrupt", 1, true) ~= nil
		or string.find(alertText, "It seems I was able to corrupt", 1, true) ~= nil
		or string.find(alertText, "Ah ha! My device is glitching out", 1, true) ~= nil
end

local function onAlertAdded(child)
	if not child:IsA("TextLabel") then
		return
	end

	task.defer(function()
		if not child.Parent or not connectionManager.Get("alerts") then
			return
		end

		local alertText = child.Text
		if not isCorruptionAlert(alertText) then
			return
		end

		local matchedField
		for fieldName in fieldNames do
			if string.find(alertText, fieldName, 1, true) then
				matchedField = fieldName
				break
			end
		end

		if matchedField then
			trackedItems.CorruptedField = matchedField
			local expireTime = os.clock() + 240
			corruptedExpireTime = expireTime

			task.delay(240, function()
				if corruptedExpireTime == expireTime and trackedItems.CorruptedField == matchedField then
					trackedItems.CorruptedField = nil
				end
			end)
		end
	end)
end

return function(enabled)
	if enabled and not connectionManager.Get("alerts") then
		connectionManager.Add("alerts", alertsGui.ChildAdded:Connect(onAlertAdded))
	elseif not enabled then
		connectionManager.Disconnect("alerts")
		corruptedExpireTime = 0
		trackedItems.CorruptedField = nil
	end
end
