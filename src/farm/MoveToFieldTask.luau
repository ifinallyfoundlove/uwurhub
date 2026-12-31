-- @module MoveToFieldTask: Pathfinds the character to the target farming field
local tasks = Modules.TaskQueue()
local botState = Modules.SessionState()

local movement = Modules.MovementController()
local pathfind = Modules.Pathfinder_bO().Pathfind
local fields = Modules.Fields()

tasks.Add("move_to_field", function(context)
	local rootPart = botState.Root
	local currentPos = rootPart.Position

	local fieldName = botState.FieldName
	local targetPosition = botState.FieldPosition

	if not fieldName or not targetPosition then
		return false
	end

	if fields.Find(currentPos) == fieldName then
		return true
	end

	if not movement.GummyLeave() then
		return false
	end

	local origin = context.Origin
	if origin and fields.Find(origin) == fieldName then
		targetPosition = origin
	elseif fieldName == "Coconut Field" then
		targetPosition += Vector3.new(0, 0, -10)
	end

	if not pathfind(targetPosition, fieldName) then
		return false
	end

	return fields.Find(rootPart.Position) == fieldName
end, { "NoField" })

tasks.EnabledTasks.move_to_field = true
return nil
