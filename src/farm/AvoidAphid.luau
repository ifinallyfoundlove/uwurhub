-- @module AvoidAphid: Registers the avoid_aphid farm task for Aphid avoidance and positioning
local Tasks = Modules.TaskQueue()
local CharacterState = Modules.SessionState()

local getAvoidMap = Modules.MinimalContextHelper()
local aphidItems = Modules.TrackedItemsStore().Items.Aphid

local activeAphidModel
local activeAphidData

Tasks.Add("avoid_aphid", function(taskCtx)
	if activeAphidModel and activeAphidData and (not activeAphidModel.Parent or activeAphidData.Field ~= CharacterState.FieldName) then
		activeAphidModel = nil
		activeAphidData = nil
	end

	if not activeAphidModel then
		for aphidModel, aphidData in aphidItems do
			if aphidData.Field == CharacterState.FieldName then
				activeAphidModel = aphidModel
				activeAphidData = aphidData
				break
			end
		end
	end

	local aphidModel = activeAphidModel
	local aphidData = activeAphidData

	if not aphidModel or not aphidData then
		return true
	end

	local avoidMap = getAvoidMap(taskCtx)
	avoidMap[aphidData.Root] = 20

	taskCtx.Origin = aphidData.Root.Position
	taskCtx.Range = 60

	return true
end, { "NoField" })
return nil
