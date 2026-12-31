-- @module TableSerializer: Serializes Luau tables and values into formatted strings with optional RichText highlighting
local config = { spaces = 4, highlighting = true }
local cloneFn = clonefunction
local stringLib = string
local gameInstance = game
local strSub = cloneFn(stringLib.sub)
local strFormat = cloneFn(stringLib.format)
local strRep = cloneFn(stringLib.rep)
local strByte = cloneFn(stringLib.byte)
local strMatch = cloneFn(stringLib.match)
local getFullName = cloneFn(gameInstance.GetFullName)
local debugGetInfo = cloneFn(debug.getinfo)
local infinity = math.huge
local getType = cloneFn(typeof)
local pairsFn = cloneFn(pairs)
local assertFn = cloneFn(assert)
local toStringFn = cloneFn(tostring)
local tableConcat = cloneFn(table.concat)
local getMetatableFn = cloneFn(getmetatable)
local rawGetFn = cloneFn(rawget)
local rawSetFn = cloneFn(rawset)
local indentUnit = strRep(" ", config.spaces or 4)
local serializeTable

local constructibleTypes = {
	Axes = true,
	BrickColor = true,
	CatalogSearchParams = true,
	CFrame = true,
	Color3 = true,
	ColorSequence = true,
	ColorSequenceKeypoint = true,
	DateTime = true,
	DockWidgetPluginGuiInfo = true,
	Enum = true,
	Faces = true,
	Instance = true,
	NumberRange = true,
	NumberSequence = true,
	NumberSequenceKeypoint = true,
	OverlapParams = true,
	PathWaypoint = true,
	PhysicalProperties = true,
	Random = true,
	Ray = true,
	RaycastParams = true,
	RaycastResult = true,
	Rect = true,
	Region3 = true,
	Region3int16 = true,
	TweenInfo = true,
	UDim = true,
	UDim2 = true,
	Vector2 = true,
	Vector2int16 = true,
	Vector3 = true,
	Vector3int16 = true,
}

local function safeToString(value)
	local mt, result, origToString = getMetatableFn(value)
	if not mt or getType(mt) ~= "table" then
		return toStringFn(value)
	end

	origToString = rawGetFn(mt, "__tostring")
	rawSetFn(mt, "__tostring", nil)
	result = toStringFn(value)
	rawSetFn(mt, "__tostring", origToString)
	return result
end

local function formatArguments(...)
	local parts = {}

	for _, arg in pairsFn({ ... }) do
		local argType = getType(arg)
		local nextIndex = #parts + 1
		if argType == "string" then
			parts[nextIndex] = strFormat('<font color="#00ff00">"%s"</font>', arg)
		elseif argType == "table" then
			parts[nextIndex] = serializeTable(arg, 0)
		else
			parts[nextIndex] = safeToString(arg)
		end
	end

	return tableConcat(parts, ", ")
end

local function formatFunction(fn)
	if debugGetInfo then
		local info = debugGetInfo(fn)
		local params = {}

		if info.nparams then
			for paramIdx = 1, info.nparams do
				params[paramIdx] = strFormat("p%d", paramIdx)
			end
			if info.isvararg then
				params[#params + 1] = "..."
			end
		end

		return strFormat(
			'function (%s) --[[ Function Name: "%s" ]] end',
			tableConcat(params, ", "),
			info.namewhat or info.name or ""
		)
	end
	return "function () end"
end

local function formatString(str)
	local idx = 1
	local chars = {}
	while idx <= #str do
		local ch = strSub(str, idx, idx)
		if ch == "\n" then
			chars[idx] = "\\n"
		elseif ch == "\t" then
			chars[idx] = "\\t"
		elseif ch == '"' then
			chars[idx] = '\\"'
		else
			local byteVal = strByte(ch)
			if byteVal < 32 or byteVal > 126 then
				chars[idx] = strFormat("\\%d", byteVal)
			else
				chars[idx] = ch
			end
		end
		idx = idx + 1
	end
	return tableConcat(chars)
end

local function formatNumberOrBool(val)
	if val == infinity then
		return "math.huge"
	elseif val == -infinity then
		return "-math.huge"
	end
	return safeToString(val)
end

local function formatKey(key, depth)
	local keyType = getType(key)
	local formatted = key

	if keyType == "string" then
		if strMatch(key, "[^_%a%d]+") then
			formatted = strFormat(config.highlighting and '<font color="#00ff00">"%s"</font>' or '"%s"', formatString(key))
		else
			return key
		end
	elseif keyType == "table" then
		depth = depth + 1
		formatted = serializeTable(key, depth)
	elseif keyType == "number" or keyType == "boolean" then
		if config.highlighting then
			formatted = strFormat('<font color="#ffff00">%s</font>', formatNumberOrBool(key))
		else
			formatted = formatNumberOrBool(key)
		end
	elseif keyType == "function" then
		formatted = formatFunction(key)
	elseif keyType == "Instance" then
		formatted = getFullName(key)
	else
		formatted = safeToString(key)
	end

	return strFormat("[%s]", formatted)
end

serializeTable = function(tbl, depth, visited)
	visited = visited or {}

	if visited[tbl] then
		return strFormat('"%s -- recursive table"', safeToString(tbl))
	end

	visited[tbl] = true
	depth = depth or 0

	local lines = {}
	local closingIndent = strRep(indentUnit, depth)
	local entryIndent = strRep(indentUnit, depth + 1)

	local count = 0
	for key, value in pairsFn(tbl) do
		local isNonSequential = count + 1 ~= key
		local keyPrefix = strFormat(isNonSequential and "%s = " or "", formatKey(key, depth))
		local valType = getType(value)
		local lineIndex = #lines + 1

		if valType == "string" then
			lines[lineIndex] = strFormat(
				config.highlighting and '%s%s<font color="#00ff00">"%s"</font>,\n' or '%s%s"%s",\n',
				entryIndent,
				keyPrefix,
				formatString(value)
			)
		elseif valType == "number" or valType == "boolean" then
			lines[lineIndex] = strFormat(
				config.highlighting and '%s%s<font color="#ffff00">%s</font>,\n' or "%s%s%s,\n",
				entryIndent,
				keyPrefix,
				formatNumberOrBool(value)
			)
		elseif valType == "table" then
			lines[lineIndex] = strFormat("%s%s%s,\n", entryIndent, keyPrefix, serializeTable(value, depth + 1, visited))
		elseif valType == "userdata" then
			lines[lineIndex] = strFormat("%s%s newproxy(),\n", entryIndent, keyPrefix)
		elseif valType == "function" then
			lines[lineIndex] = strFormat("%s%s%s,\n", entryIndent, keyPrefix, formatFunction(value))
		elseif valType == "Instance" then
			lines[lineIndex] = strFormat("%s%s%s,\n", entryIndent, keyPrefix, getFullName(value))
		elseif constructibleTypes[valType] then
			lines[lineIndex] = strFormat("%s%s%s.new(%s),\n", entryIndent, keyPrefix, valType, safeToString(value))
		else
			lines[lineIndex] = strFormat('%s%s"%s",\n', entryIndent, keyPrefix, safeToString(value))
		end

		count = count + 1
	end

	local lastLine = lines[#lines]
	if lastLine then
		lines[#lines] = `{strSub(lastLine, 0, -3)}\n`
	end

	if count > 0 then
		if depth < 1 then
			return strFormat("{\n%s}", tableConcat(lines))
		else
			return strFormat("{\n%s%s}", tableConcat(lines), closingIndent)
		end
	else
		return "{}"
	end
end

local serializer = {}

serializer.Serialize = function(tbl)
	if getType(tbl) ~= "table" then
		error("invalid argument #1 to 'Serialize' (table expected)")
	end
	assertFn(getType(tbl) == "table", "")
	return serializeTable(tbl)
end

serializer.FormatArguments = function(...)
	return formatArguments(...)
end

serializer.FormatString = function(str)
	if getType(str) ~= "string" then
		error("invalid argument #1 to 'FormatString' (string expected)")
	end
	return formatString(str)
end

serializer.UpdateConfig = function(newConfig)
	assertFn(getType(newConfig) == "table", "invalid argument #1 to 'UpdateConfig' (table expected)")
	config.spaces = newConfig.spaces or 4
	config.highlighting = newConfig.highlighting
	indentUnit = strRep(" ", config.spaces or 4)
end

return serializer
