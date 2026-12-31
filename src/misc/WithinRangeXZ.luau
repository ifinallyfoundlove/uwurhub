-- @module WithinRangeXZ: Checks if a position is within a horizontal XZ radius of an origin
return function(position, origin, radius)
	if origin and radius then
		local deltaX = position.X - origin.X
		local deltaZ = position.Z - origin.Z
		local distSq = deltaX * deltaX + deltaZ * deltaZ

		if distSq > radius * radius then
			return false
		end
	end

	return true
end
