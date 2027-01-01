-- @module PathAvoidanceCheck: Checks if a 3D line segment intersects any spherical avoidance zone
local context = Modules.SessionState().Context

return function(avoidMap, startPos, endPos)
	local startX, startY, startZ = startPos.X, startPos.Y, startPos.Z
	local segX = endPos.X - startX
	local segY = endPos.Y - startY
	local segZ = endPos.Z - startZ

	local segLenSq = segX * segX + segY * segY + segZ * segZ

	for target, radius in avoidMap do
		local targetPos = if typeof(target) == "Vector3" then target else target.Position
		local radiusSq = radius * radius

		local relX, relY, relZ = targetPos.X - startX, targetPos.Y - startY, targetPos.Z - startZ

		local endDeltaX, endDeltaY, endDeltaZ = relX - segX, relY - segY, relZ - segZ
		if endDeltaX * endDeltaX + endDeltaY * endDeltaY + endDeltaZ * endDeltaZ < radiusSq then
			return true
		end

		local pathRadiusSq = radiusSq
		local startDistSq = relX * relX + relY * relY + relZ * relZ
		if startDistSq <= radiusSq then
			local reach = if context.AvoidMobs and typeof(target) ~= "Vector3" then radius - 5 else 0
			pathRadiusSq = reach * reach
			if startDistSq <= pathRadiusSq then
				continue
			end
		end

		local dot = relX * segX + relY * segY + relZ * segZ

		if dot > 0 and dot < segLenSq then
			local proj = dot / segLenSq

			local closestX = relX - segX * proj
			local closestY = relY - segY * proj
			local closestZ = relZ - segZ * proj

			if closestX * closestX + closestY * closestY + closestZ * closestZ < pathRadiusSq then
				return true
			end
		end
	end

	return false
end
