-- @module DiscordCopyAction: Registers the discord_copy config action to copy the invite link
local onChange = Modules.ConfigManager().OnChange
local state = Modules.SessionState()

onChange("discord_copy", function()
	local notify = state.Notify
	if notify then
		notify("Discord", "Copied the invite! (discord.gg/KevBAZ3SE9)")
	end
	if setclipboard then
		setclipboard("discord.gg/KevBAZ3SE9")
	end
end)

return nil
