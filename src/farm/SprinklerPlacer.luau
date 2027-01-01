-- @module SprinklerPlacer: Registers the sprinklers farm task for placing equipped sprinklers in the current field
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()
local ConfigState = Modules.ConfigManager().State
local FollowState = Modules.SharedState()

local MovementUtils = Modules.Movement()
local farmParticle = Modules.MovementController().FarmParticle
local pathIntersectsAvoid = Modules.PathAvoidanceCheck()

local gameBridge = Modules.GameBridge()
local gameEvent = gameBridge.Event
local getCache = gameBridge.Cache

local SPRINKLER_OFFSETS = {
	["Silver Soakers"] = {
		Vector3.new(-12, 0, -12),
		Vector3.new(12, 0, 12),
	},
	["Golden Gushers"] = {
		Vector3.new(12, 0, -12),
		Vector3.new(-16, 0, -12),
		Vector3.new(0, 0, 12),
	},
	["Diamond Drenchers"] = {
		Vector3.new(-16, 0, 0),
		Vector3.new(16, 0, 0),
		Vector3.new(0, 0, 16),
		Vector3.new(0, 0, -16),
	},
}

Tasks.Add("sprinklers", function(taskCtx)
	local fieldName = CharacterState.FieldName
	local fieldPos = CharacterState.FieldPosition

	if not fieldName or not fieldPos then
		return true
	end

	local spot = taskCtx.OneSprinkler
	local alreadyPlaced = if spot then CharacterState.SprinklersSpot == spot else CharacterState.SprinklersField == fieldName

	local followSprinklerOnly = ConfigState.follow ~= "None" and ConfigState.follow_sprinkler_only
	if alreadyPlaced or followSprinklerOnly and FollowState.Field ~= fieldName then
		return true
	end

	local equippedSprinkler = getCache().EquippedSprinkler
	local positions

	if spot then
		positions = { spot }
	elseif equippedSprinkler == "The Supreme Saturator" or equippedSprinkler == "Basic Sprinkler" then
		positions = { fieldPos }
	else
		local offsets = if equippedSprinkler then SPRINKLER_OFFSETS[equippedSprinkler] else nil
		if not offsets then
			return true
		end

		positions = {}
		for index, offset in offsets do
			positions[index] = fieldPos + offset
		end
	end

	if taskCtx.Avoid then
		for _, pos in positions do
			if pathIntersectsAvoid(taskCtx.Avoid, CharacterState.Root.Position, pos) then
				return true
			end
		end
	end

	local totalCount = #positions
	for index, targetPos in positions do
		if taskCtx.Cancelled or taskCtx.Cancelled2 or not farmParticle(targetPos, 4) then
			return false
		end

		task.wait(0.1)
		if index > 1 then
			MovementUtils.Jump()
			task.wait(0.2)
		end

		local landed = MovementUtils.WaitUntilLanded(CharacterState.Character, CharacterState.Humanoid)
		if not landed or taskCtx.Cancelled or taskCtx.Cancelled2 then
			return false
		end

		gameEvent.PlayerActivesCommand({
			Name = "Sprinkler Builder",
		})

		if index < totalCount then
			task.wait(0.8)
		end
	end

	CharacterState.SprinklersField = if spot then nil else fieldName
	CharacterState.SprinklersSpot = spot
	return true
end, { "ComboField", "NoFarm", "SkipSprinklers" })
return nil
