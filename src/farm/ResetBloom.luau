-- @module ResetBloom: Clears the Bloom tracking table on field data
return function(fieldData)
	fieldData.Bloom = {}
end
