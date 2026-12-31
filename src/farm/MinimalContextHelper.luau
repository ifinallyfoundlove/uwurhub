-- @module MinimalContextHelper: Configures a task context to skip non-essential farming steps
return function(context)
	local avoid = context.Avoid or {}
	context.Avoid = avoid

	context.SkipMask = true
	context.SkipMats = true
	context.SkipConvert = true
	context.SkipSprinklers = true
	context.SkipAvoidMobs = true
	context.SkipStatus = true

	return avoid
end
