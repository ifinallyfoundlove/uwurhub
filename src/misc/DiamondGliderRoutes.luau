-- @module DiamondGliderRoutes: Provides glider-only movement handlers for Diamond path segments.

local playerState = Modules.SessionState()
local walkTo = Modules.Movement().WalkTo
local glideOnly = Modules.GliderNavigation().GlideOnly

local diamond2ApproachPos = Vector3.new(-340, 132, -378)

return {
	DiamondGlider = glideOnly,
	Diamond1 = glideOnly,
	Diamond2 = function(targetPos)
		return walkTo(playerState.Humanoid, playerState.Root, diamond2ApproachPos, 5) and glideOnly(targetPos)
	end,
	Diamond3 = glideOnly,
}
