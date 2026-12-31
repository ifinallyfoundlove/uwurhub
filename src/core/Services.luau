-- @module Services: Cached Roblox services and WaitWhile heartbeat utility
local function getService(serviceName)
	local service = game:GetService(serviceName)
	return if cloneref then cloneref(service) else service
end

local players = getService("Players")
local runService = getService("RunService")

local function waitWhile(predicate, timeoutSeconds)
	local duration = timeoutSeconds or 2
	local deadline = os.clock() + duration

	while predicate() do
		if os.clock() >= deadline then
			return false
		end
		runService.Heartbeat:Wait()
	end

	return true
end

return {
	WaitWhile = waitWhile,
	Players = players,
	RunService = runService,

	LocalPlayer = players.LocalPlayer,
	ReplicatedStorage = getService("ReplicatedStorage"),
	ReplicatedFirst = getService("ReplicatedFirst"),

	CoreGui = getService("CoreGui"),
	TweenService = getService("TweenService"),
	TextService = getService("TextService"),

	StarterGui = getService("StarterGui"),
	GuiService = getService("GuiService"),

	VirtualUser = getService("VirtualUser"),
	UserInputService = getService("UserInputService"),
	HttpService = getService("HttpService"),
	Lighting = getService("Lighting"),

	TeleportService = getService("TeleportService"),
	ExperienceService = getService("ExperienceService"),
}
