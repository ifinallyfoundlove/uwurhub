-- @module FieldSafetyCheck: Validates whether a field is safe from boss mobs
local fieldNames = Modules.Fields().FieldNames
local items = Modules.TrackedItemsStore().Items
local isMobReady = Modules.GameBridge().IsMobReady

return function(fieldName)
	return fieldNames[fieldName] == true
		and (fieldName ~= "Stump Field" or not isMobReady("StumpSnail"))
		and (fieldName ~= "Coconut Field" or not isMobReady("CoconutCrab"))
		and (fieldName ~= "Mountain Top Field" or not items.Mondo)
end
