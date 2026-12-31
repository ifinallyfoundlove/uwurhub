-- @module ResetCloud: Clears the Cloud tracking table on field data
return function(fieldData)
	fieldData.Cloud = {}
end
