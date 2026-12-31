-- @module FieldResolver: Resolves and caches an object's field name from its position
local findField = Modules.Fields().Find

return function(position, entry, registry, key)
	if entry.Field then
		return entry.Field
	end

	local fieldName = findField(position)
	if not fieldName then
		registry[key] = nil
	end

	entry.Field = fieldName
	return fieldName
end
