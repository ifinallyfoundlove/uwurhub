-- @module DiscordCopyAction: Registers the discord_copy config action to copy the invite link
local onChange = Modules.ConfigManager().OnChange
local state = Modules.SessionState()

onChange("discord_copy", function()
	local notify = state.Notify
	notify("Discord", "Copied the invite! (discord.gg/KevBAZ3SE9)")
	setclipboard("discord.gg/KevBAZ3SE9")
end)

return nil
