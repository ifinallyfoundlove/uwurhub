-- @module AvoidMobsTask: Smart mob avoidance radius tracking and lunge jump timing
local mobs = Modules.TrackedItemsStore().Items.Mob
local walk = Modules.Movement()

local config = Modules.ConfigManager()
local configState = config.State

local taskQueue = Modules.TaskQueue()
local threadManager = Modules.ThreadManager()

local playerState = Modules.SessionState()
local context = playerState.Context

local services = Modules.Services()
local heartbeat = services.RunService.Heartbeat
local localPlayer = services.LocalPlayer

local JUMP_EARLY = 0.6
local DEFAULT_ATTACK_DELAY = 3
local MANTIS_ATTACK_DELAY = 0.8
local AVOID_MARGIN = 11
local DEFAULT_ATTACK_RADIUS = 14
local CHASE_SECONDS = 3

local chasedAt = {}
local lungeAt = {}

local function isChasing(mob)
	local target = mob:FindFirstChild("Target")
	local value = if target and target:IsA("ObjectValue") then target.Value else nil
	return value ~= nil and value.Name == localPlayer.Name
end

local function isAiming(mob)
	local lookAt = mob:FindFirstChild("LookAt")
	return lookAt ~= nil and lookAt:IsA("ObjectValue") and lookAt.Value ~= nil
end

local function getMobStat(mob, statName, defaultValue)
	local cfg = mob:FindFirstChild("Config")
	local stat = if cfg then cfg:FindFirstChild(statName) else nil
	return if stat and stat:IsA("NumberValue") then stat.Value else defaultValue
end

local function getAttackDelay(mob)
	local monsterType = mob:FindFirstChild("MonsterType")
	if monsterType and monsterType:IsA("StringValue") and monsterType.Value == "Mantis" then
		return MANTIS_ATTACK_DELAY
	end
	return getMobStat(mob, "AttackDelay", DEFAULT_ATTACK_DELAY)
end

local function getAvoidMap()
	local now = os.clock()
	local startPos = playerState.Root.Position
	local avoid

	for mob, lastChase in chasedAt do
		local root = mob:FindFirstChild("HumanoidRootPart")
		local hum = mob:FindFirstChildOfClass("Humanoid")

		if
			now - lastChase <= CHASE_SECONDS
			and root
			and root:IsA("BasePart")
			and (root.Position - startPos).Magnitude < 90
			and not (hum and hum.Health <= 0)
		then
			local map = avoid or {}
			map[root] = getMobStat(mob, "AttackRadius", DEFAULT_ATTACK_RADIUS) + AVOID_MARGIN
			avoid = map
		end
	end

	return avoid
end

local function updateAvoidState()
	for mob in chasedAt do
		if not mobs[mob] then
			chasedAt[mob] = nil
			lungeAt[mob] = nil
		end
	end

	local now = os.clock()
	local early = localPlayer:GetNetworkPing() + JUMP_EARLY
	local inAir = walk.InAir(playerState.Character, playerState.Humanoid)

	local shouldJump = false
	local newChase = false

	for mob in mobs do
		if not isChasing(mob) then
			lungeAt[mob] = nil
			continue
		end

		newChase = newChase or now - (chasedAt[mob] or 0) > CHASE_SECONDS
		chasedAt[mob] = now

		local at = lungeAt[mob]
		if not at and isAiming(mob) then
			at = now + getAttackDelay(mob)
		end

		if at and not inAir and now >= at - early then
			shouldJump = true
			at = nil
		end

		lungeAt[mob] = at
	end

	if shouldJump then
		walk.Jump()
	end

	local allGone = context.AvoidMobs and not getAvoidMap()
	if allGone or newChase and not context.SkipAvoidMobs then
		taskQueue.Cancel("avoid_mobs", true, playerState.Task2, "Cancelled2")
	end
end

taskQueue.Add("avoid_mobs", function(taskCtx)
	local avoid = getAvoidMap()
	taskCtx.Avoid = avoid
	taskCtx.AvoidMobs = avoid ~= nil
	return true
end, { "NoField", "SkipAvoidMobs", "Avoid", "Origin" })

local function refresh()
	if configState.avoid_mobs then
		taskQueue.EnabledTasks.avoid_mobs = true
		threadManager.Add("avoid_mobs", function()
			while heartbeat:Wait() do
				if playerState.Active and configState.autofarm and playerState.Humanoid.Health > 0 then
					updateAvoidState()
				end
			end
		end)
	else
		taskQueue.EnabledTasks.avoid_mobs = nil
		threadManager.Cancel("avoid_mobs")
		table.clear(chasedAt)
		table.clear(lungeAt)
	end
end

config.OnChange("avoid_mobs", refresh)
refresh()

return {
	GetAvoid = getAvoidMap,
	IsChasing = isChasing,
}
