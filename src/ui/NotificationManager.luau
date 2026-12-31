-- @module NotificationManager: Displays and manages timed toast notifications with action buttons
local notificationTemplate = Modules.NotificationTemplate()
local RunService = Modules.Services().RunService
local uiTheme = Modules.UiTheme()

local typeColors = {
	info = uiTheme.OriginalColor,
	success = Color3.fromRGB(94, 196, 139),
	warning = Color3.fromRGB(240, 177, 79),
	error = Color3.fromRGB(234, 107, 112),
}

return function(parent)
	local container = Instance.new("Frame")
	container.AnchorPoint = Vector2.new(0, 1)
	container.BackgroundTransparency = 1
	container.Position = UDim2.new(0, 12, 1, -12)
	container.Size = UDim2.new(1, -24, 1, -24)
	container.Parent = parent

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(390, math.huge)
	sizeConstraint.Parent = container

	local listLayout = Instance.new("UIListLayout")
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 8)
	listLayout.Parent = container

	local function notify(title, description, options)
		local notification = notificationTemplate.CloneNotification()
		local progressFrame = notification.Progress
		local progressFill = progressFrame.Fill

		local notificationType = (options and options.Type) or "info"
		progressFill.BackgroundColor3 = typeColors[notificationType] or typeColors.info

		local actions = if options then options.Actions else nil
		local actionCount = if actions then #actions else 0
		notification.Actions.Visible = actionCount > 0

		local duration = (options and options.Duration) or 4
		local hasTimer = not (options and options.Persistent) and duration > 0 and duration < math.huge
		progressFrame.Visible = hasTimer

		local messageFrame = notification.Message
		messageFrame.Description.Text = description
		messageFrame.Description.Visible = description ~= ""

		local headerFrame = messageFrame.Header
		headerFrame.Title.Text = title
		headerFrame.Title.Size = UDim2.new(1, if hasTimer then -84 else -23, 0, 18)
		headerFrame.Countdown.Visible = hasTimer

		local function dismiss()
			if notification.Parent then
				notification:Destroy()
			end
		end

		if actions then
			for index, action in actions do
				local actionButton = notificationTemplate.CreateAction(action.Text, index, actionCount)
				actionButton.Parent = notification.Actions

				actionButton.Activated:Once(function()
					dismiss()
					local success, err = pcall(action.Callback)

					if not success then
						notify("Action Failed", `Notification action failed: {err}`, { Type = "error" })
					end
				end)
			end
		end

		if hasTimer then
			local endTime = os.clock() + duration
			local lastSeconds = math.ceil(duration)
			headerFrame.Countdown.Text = `{lastSeconds}s`

			local heartbeatConn = RunService.Heartbeat:Connect(function()
				local remaining = endTime - os.clock()
				if remaining <= 0 then
					dismiss()
					return
				end

				progressFill.Size = UDim2.fromScale(remaining / duration, 1)
				local currentSeconds = math.ceil(remaining)

				if currentSeconds ~= lastSeconds then
					lastSeconds = currentSeconds
					headerFrame.Countdown.Text = `{lastSeconds}s`
				end
			end)

			notification.Destroying:Once(function()
				heartbeatConn:Disconnect()
			end)
		end

		headerFrame.ImageButton.Activated:Once(dismiss)
		notification.Parent = container
		return dismiss
	end

	return notify
end
