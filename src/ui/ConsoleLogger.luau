-- @module ConsoleLogger: Manages console output lines, pooling, auto-scrolling, status, and clipboard export
local notifications = Modules.SessionState()
local RunService = Modules.Services().RunService

local tableSerializer = Modules.TableSerializer()
local consoleUI = Modules.ConsoleUI()

local maxLogs = 30
local infoColor = Color3.new(1, 1, 1)
local warnColor = Color3.fromRGB(255, 230, 30)
local errorColor = Color3.fromRGB(255, 0, 0)
local tableColor = Color3.fromRGB(200, 200, 255)
local baseIdentity = math.max(8, if getthreadidentity then getthreadidentity() else 8)

local function ensureHighIdentity()
	if setthreadidentity and getthreadidentity then
		if getthreadidentity() < baseIdentity then
			pcall(setthreadidentity, baseIdentity)
		end
	end
end

local function joinArgs(...)
	local argCount = select("#", ...)
	if argCount == 1 then
		return tostring((...))
	end

	local parts = table.create(argCount)

	for index = 1, argCount do
		parts[index] = tostring(select(index, ...))
	end

	return table.concat(parts, " ")
end

return function(scrollBox, listLayout)
	local labelPool = {}
	local activeLabels = {}

	local statusLabel
	local lastStatusText
	local shouldArchiveStatus = false

	local function acquireLabel()
		return table.remove(labelPool) or consoleUI.CloneLogLabel()
	end

	local wasAtBottom = true
	local scrollScheduled = false

	local function isAtBottom()
		ensureHighIdentity()
		if not scrollBox or not scrollBox.Parent then
			return true
		end
		return scrollBox.CanvasPosition.Y >= scrollBox.AbsoluteCanvasSize.Y - scrollBox.AbsoluteWindowSize.Y - 1
	end

	scrollBox:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		wasAtBottom = isAtBottom()
	end)

	local function scrollToBottom()
		if scrollScheduled then
			return
		end

		scrollScheduled = true
		RunService.Heartbeat:Once(function()
			scrollScheduled = false
			ensureHighIdentity()
			if not scrollBox or not scrollBox.Parent or not listLayout or not listLayout.Parent then
				return
			end
			pcall(function()
				local targetY = math.max(0, listLayout.AbsoluteContentSize.Y - scrollBox.AbsoluteWindowSize.Y)
				scrollBox.CanvasPosition = Vector2.new(scrollBox.CanvasPosition.X, targetY)
				wasAtBottom = true
			end)
		end)
	end

	local function shouldAutoScroll()
		return wasAtBottom or isAtBottom()
	end

	local function clearLogs()
		ensureHighIdentity()
		pcall(function()
			for _, label in activeLabels do
				label.Parent = nil
				table.insert(labelPool, label)
			end
			table.clear(activeLabels)

			if statusLabel then
				statusLabel.Parent = nil
				table.insert(labelPool, statusLabel)
				statusLabel = nil

				lastStatusText = nil
				shouldArchiveStatus = false
			end
		end)
	end

	local function copyLogs()
		ensureHighIdentity()
		local notify = notifications.Notify
		local plainLines = table.create(#activeLabels)

		for index, label in activeLabels do
			local stripped = string.gsub(label.Text, '<font color="#00ff00">', "")
			stripped = string.gsub(stripped, '<font color="#ffff00">', "")
			stripped = string.gsub(stripped, "</font>", "")
			plainLines[index] = stripped
		end

		if #plainLines == 0 then
			notify("Console", "There is nothing to copy", { Type = "warning" })
			return
		end

		local success, err = pcall(setclipboard, table.concat(plainLines, "\n"))
		if success then
			notify("Console", "Console output copied", { Type = "success" })
		else
			notify("Console", `Copy failed: {err}`, { Type = "error" })
		end
	end

	local function appendLines(lines, textColor)
		ensureHighIdentity()
		pcall(function()
			local autoScroll = shouldAutoScroll()
			local nextOrder = if #activeLabels == 0 then 1 else activeLabels[#activeLabels].LayoutOrder + 1

			for _, lineText in lines do
				local recycled = if #activeLabels == maxLogs then table.remove(activeLabels, 1) else nil
				local label = recycled or acquireLabel()

				label.LayoutOrder = nextOrder
				nextOrder += 1

				label.TextColor3 = textColor
				label.Text = lineText

				if not recycled then
					label.Parent = scrollBox
				end
				table.insert(activeLabels, label)
			end

			if statusLabel then
				statusLabel.LayoutOrder = nextOrder
			end

			if autoScroll then
				scrollToBottom()
			end
		end)
	end

	local function logFormatted(level, textColor, ...)
		local prefix = `[{os.date("%X")}] [{level}] `
		local lines = joinArgs(...):split("\n")
		lines[1] = prefix .. lines[1]
		appendLines(lines, textColor)
	end

	local function logTable(...)
		local argCount = select("#", ...)
		if argCount == 0 then
			return
		end

		local prefix = `[{os.date("%X")}] [Table] `
		local bufferedLines = {}

		for argIndex = 1, argCount do
			local value = select(argIndex, ...)
			local serialized = tostring(if type(value) == "table" then tableSerializer.Serialize(value) else value)
			local entryLines = serialized:split("\n")
			entryLines[1] = prefix .. entryLines[1]

			if #entryLines >= maxLogs then
				table.move(entryLines, #entryLines - maxLogs + 1, #entryLines, 1, bufferedLines)
			else
				local overflow = math.max(0, #bufferedLines + #entryLines - maxLogs)
				local keepCount = #bufferedLines - overflow

				if overflow > 0 then
					table.move(bufferedLines, overflow + 1, #bufferedLines, 1)
				end

				table.move(entryLines, 1, #entryLines, keepCount + 1, bufferedLines)
			end
		end

		appendLines(bufferedLines, tableColor)
	end

	local function setStatus(ephemeral, ...)
		ensureHighIdentity()
		local statusText = joinArgs(...)
		if statusLabel and lastStatusText == statusText then
			shouldArchiveStatus = not ephemeral
			return
		end

		if shouldArchiveStatus and lastStatusText then
			logFormatted("Info", infoColor, lastStatusText)
		end

		pcall(function()
			local label = statusLabel or acquireLabel()
			if not statusLabel then
				label.LayoutOrder = if #activeLabels == 0 then 1 else activeLabels[#activeLabels].LayoutOrder + 1
				label.TextColor3 = infoColor
				statusLabel = label
			end

			label.Text = statusText
			shouldArchiveStatus = not ephemeral
			lastStatusText = statusText

			if not label.Parent then
				local autoScroll = shouldAutoScroll()
				label.Parent = scrollBox

				if autoScroll then
					scrollToBottom()
				end
			end
		end)
	end

	return {
		Clear = clearLogs,
		Copy = copyLogs,
		Log = function(...)
			logFormatted("Info", infoColor, ...)
		end,
		Warn = function(...)
			logFormatted("Warn", warnColor, ...)
		end,
		Error = function(...)
			logFormatted("Error", errorColor, ...)
		end,
		Table = logTable,
		Status = setStatus,
	}
end
