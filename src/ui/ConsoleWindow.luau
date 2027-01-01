-- @module ConsoleWindow: Initializes the toggleable Atlas Console window and connects logger controls
local createWindow = Modules.ResizableWindow()
local consoleUI = Modules.ConsoleUI()
local createConsoleLogger = Modules.ConsoleLogger()
local createBarButton = Modules.BarButton()

local services = Modules.Services()
local GuiService = services.GuiService
local windowMargin = 8

return function(screenGui, anchorFrame)
	local consoleElements = consoleUI.CreateConsole()
	local mainFrame = consoleElements.Main

	local initialSize = Vector2.new(450, anchorFrame.AbsoluteSize.Y)
	local windowController = createWindow(mainFrame, "uwurhub Console", screenGui, initialSize, Vector2.new(300, 180))

	local closeButton = createBarButton(windowController.Bar, "Close", UDim2.new(1, -90, 0, 3.5))
	closeButton.Activated:Connect(function()
		mainFrame.Visible = false
	end)

	local logger = createConsoleLogger(consoleElements.Box, consoleElements.Layout)
	consoleElements.CopyButton.Activated:Connect(logger.Copy)
	consoleElements.ClearButton.Activated:Connect(logger.Clear)

	local function toggleConsole()
		if mainFrame.Visible then
			mainFrame.Visible = false
		else
			local newSize = windowController.SetSize(windowController.GetExpandedSize().X, anchorFrame.AbsoluteSize.Y)
			local windowWidth = newSize.X

			local containerSize = screenGui.AbsoluteSize
			local desiredX = anchorFrame.AbsolutePosition.X + anchorFrame.AbsoluteSize.X + windowMargin
			local clampedX = math.clamp(desiredX, windowMargin, math.max(windowMargin, containerSize.X - windowWidth - windowMargin))

			mainFrame.Position = UDim2.fromOffset(clampedX, anchorFrame.AbsolutePosition.Y + GuiService:GetGuiInset().Y)
			mainFrame.Visible = true
		end
	end

	local consoleApi = {
		Toggle = toggleConsole,

		Log = logger.Log,
		Warn = logger.Warn,
		Error = logger.Error,
		Table = logger.Table,
		Status = logger.Status,
	}

	mainFrame.Parent = screenGui
	return consoleApi
end
