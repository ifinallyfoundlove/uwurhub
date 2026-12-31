-- @module ConfirmPrompt: Double-click confirmation guard using warning notifications with a 4-second timeout
local notifications = Modules.SessionState()

return function(title, message, confirmOn)
	local confirmDeadline = 0

	return function(newValue)
		if (confirmOn == "Enable" and newValue == false) or (confirmOn == "Disable" and newValue == true) then
			confirmDeadline = 0
			return true
		end

		local messageText = if type(message) == "function" then message() else message
		local now = os.clock()

		if now < confirmDeadline then
			confirmDeadline = 0
			return true
		end

		confirmDeadline = now + 4
		local notify = notifications.Notify
		notify(title, messageText, { Type = "warning" })
		return false
	end
end
