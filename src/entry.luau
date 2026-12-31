-- @entry Main entry point for uwurhub (isolated, standard Luau)
while not game:IsLoaded() do
	task.wait()
end

local Services = Modules.Services()
local localPlayer = Services.LocalPlayer

Services.WaitWhile(function()
	local loadingGui = localPlayer.PlayerGui:FindFirstChild("LoadingScreenGui")
	local loadingMsg = if loadingGui then loadingGui:FindFirstChild("LoadingMessage") else nil
	return not loadingMsg or (loadingMsg:IsA("GuiObject") and loadingMsg.Visible)
end, 10)

if _G.loading then
	return
end
_G.loading = true

local autoloadError
local ok, err = xpcall(function()
	if not Modules.ExecutorCheck()() then
		return false
	end

	local bindUi = Modules.FeatureBootstrap()
	Modules.Fields().Load()

	local tabs = Modules.TabList()
	local configState = Modules.ConfigManager()
	configState.GenerateDefaults(tabs)
	configState.GenerateDefaults(Modules.PopupModals().Schemas)

	local loadConfig = Modules.ConfigManager_ah().LoadConfig
	autoloadError = Modules.AutoloadManager().LoadPlayerConfig(loadConfig)

	local windowTitle = Modules.WindowTitle()
	local window = Modules.MainWindow()(windowTitle)

	local shutdown = Modules.Shutdown()
	window.Screen.Destroying:Connect(function()
		shutdown(window.Screen)
	end)

	window:Load(tabs)
	bindUi(window)
	return true
end, function(traceErr)
	return debug.traceback(tostring(traceErr), 2)
end)
_G.loading = nil

if not ok then
	error(err, 0)
elseif not err then
	return
end

if autoloadError then
	local notify = Modules.SessionState().Notify
	notify("Autofarm not started", `{autoloadError}\nLoad a config and set it as your autoload.`, {
		Type = "error",
		Persistent = true,
	})
end

local claimHive = Modules.HiveClaimer()
claimHive()
Modules.FeatureBootstrap_b_()
Modules.ModuleBootstrap()
Modules.FarmRunner().Start()
