-- @module CoconutsTask: Catches falling coconuts when enabled or when standing pollen threshold is reached
local tasks = Modules.TaskQueue()
local playerState = Modules.SessionState()

local configState = Modules.ConfigManager().State
local coconuts = Modules.TrackedItemsStore().Items.Coconut

local collectFallingItems = Modules.ParticleChainPlanner()

local services = Modules.Services()
local coreStats = services.LocalPlayer.CoreStats
local capacity = coreStats.Capacity
local pollen = coreStats.Pollen

local function getTarget(pos, data)
	return pos, math.min(data.Start + 2.5, data.End), 1
end

tasks.Add("coconuts", function(task)
	if not next(coconuts) then
		tasks.EnabledTasks.coconuts = nil
		return false
	end

	local fieldName = playerState.FieldName
	if not fieldName then
		return false
	end

	local shouldConvertStand = configState.convert_coconut_stand
		and pollen.Value / capacity.Value * 100 >= configState.convert_coconut_stand_at

	if not shouldConvertStand and not configState.coconuts then
		return true
	end

	return collectFallingItems(
		task,
		coconuts,
		fieldName,
		getTarget,
		64,
		task.XFlame == true,
		nil,
		if shouldConvertStand then tasks.Priorities.precise_avoid else nil
	)
end, { "NoFarm", "NoWait" })
return nil
