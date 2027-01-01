-- @module BossTimerLoop: Periodically updates the five UI boss respawn timer labels
local threadManager = Modules.ThreadManager()
local getUpdateEvent = Modules.ConfigManager().GetUpdateEvent
local getMobCooldownRemaining = Modules.GameBridge().GetMobCooldownRemaining
local formatTime = Modules.FormatUtils().FormatTime

local bossEntries = {
	{ Label = "Commando Chick", Spawner = "Commando Chick", Update = getUpdateEvent("boss_timer_commando") },
	{ Label = "Coconut Crab", Spawner = "CoconutCrab", Update = getUpdateEvent("boss_timer_crab") },
	{ Label = "Tunnel Bear", Spawner = "TunnelBear", Update = getUpdateEvent("boss_timer_tunnel") },
	{ Label = "King Beetle", Spawner = "King Beetle Cave", Update = getUpdateEvent("boss_timer_kb") },
	{ Label = "Stump Snail", Spawner = "StumpSnail", Update = getUpdateEvent("boss_timer_snail") },
}

threadManager.Add("boss_timers", function()
	while true do
		for _, entry in bossEntries do
			local ok, remaining = pcall(getMobCooldownRemaining, entry.Spawner)
			if not ok or type(remaining) ~= "number" then
				entry.Update(`{entry.Label}: ?`)
			elseif remaining <= 0 then
				entry.Update(`{entry.Label}: Ready`)
			else
				entry.Update(`{entry.Label}: {formatTime(math.ceil(remaining))}`)
			end
		end

		task.wait(1)
	end
end)

return nil
