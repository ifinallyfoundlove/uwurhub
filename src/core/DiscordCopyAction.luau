-- @module DiscordCopyAction: Registers Home tab actions (discord_copy and reexecute_latest)
local onChange = Modules.ConfigManager().OnChange
local state = Modules.SessionState()

local LATEST_SCRIPT_URL = "https://raw.githubusercontent.com/ifinallyfoundlove/uwurhub/main/dist/script_readable.luau"
local isReexecuting = false

onChange("discord_copy", function()
	local notify = state.Notify
	if notify then
		notify("Discord", "Copied the invite! (discord.gg/KevBAZ3SE9)")
	end
	if setclipboard then
		setclipboard("discord.gg/KevBAZ3SE9")
	end
end)

onChange("reexecute_latest", function()
	if isReexecuting then
		return
	end
	isReexecuting = true

	local notify = state.Notify
	if notify then
		notify("uwurhub", "Downloading latest version...")
	end

	task.spawn(function()
		local url = `{LATEST_SCRIPT_URL}?t={os.time()}`
		local source = nil

		local reqFn = request or http_request
		if reqFn then
			local ok, res = pcall(reqFn, {
				Url = url,
				Method = "GET",
				Headers = {
					["Cache-Control"] = "no-cache",
				},
			})
			if ok and type(res) == "table" and (res.Success or res.StatusCode == 200) and type(res.Body) == "string" and #res.Body > 1000 then
				source = res.Body
			end
		end

		if not source then
			local ok, body = pcall(game.HttpGet, game, url, true)
			if ok and type(body) == "string" and #body > 1000 then
				source = body
			end
		end

		if not source then
			isReexecuting = false
			if notify then
				notify("uwurhub", "Failed to download latest script from GitHub.", { Type = "error" })
			end
			return
		end

		local chunk, compileErr = loadstring(source)
		if not chunk then
			isReexecuting = false
			if notify then
				notify("uwurhub", `Compile error: {tostring(compileErr)}`, { Type = "error" })
			end
			return
		end

		-- Spawn outside ThreadManager so MainWindow's _G.uwurhub:Destroy() -> Shutdown won't cancel the new instance
		task.spawn(chunk)
	end)
end)

return nil
