-- @module SecureCall: Executes functions under a target script's spoofed environment and thread identity
local sentinelDepth = 2
local templateLines = {
	"return function(__renv, __func, ...)",
	"\tsetfenv(0, __renv)",
	`\tlocal function l{sentinelDepth}(...) return __func(...) end`,
}
for level = sentinelDepth - 1, 1, -1 do
	templateLines[#templateLines + 1] = `\tlocal function l{level}(...) return l{level + 1}(...) end`
end
templateLines[#templateLines + 1] = "\treturn l1(...)"
templateLines[#templateLines + 1] = "end"

local sentinelSource = table.concat(templateLines, "\n")
local sentinelCache = setmetatable({}, { __mode = "k" })

local function buildSentinel(targetScript, realEnv)
	local scriptPath = targetScript:GetFullName()
	local ok, scriptEnv = pcall(getsenv, targetScript)

	if not ok or type(scriptEnv) ~= "table" then
		scriptEnv = setmetatable({ script = targetScript }, { __index = realEnv, __newindex = realEnv })
	end

	local chunk, loadErr = loadstring(sentinelSource, `={scriptPath}`)
	if not chunk then
		error(`synthetic sentinel build failed: {loadErr}`, 2)
	end

	setfenv(chunk, scriptEnv)
	return chunk()
end

return function(targetFunc, targetScript, ...)
	local _ = type(targetFunc) == "function",
		`invalid argument #1 to 'secure_call' (function expected, got {typeof(targetFunc)})`
	local _ = debug.info(targetFunc, "s") ~= "[C]"
	local _ = typeof(targetScript) == "Instance" and targetScript:IsA("LuaSourceContainer"),
		`invalid argument #2 to 'secure_call' (LuaSourceContainer expected, got {typeof(targetScript)})`

	local savedIdentity = getthreadidentity()
	local realEnv = getrenv()
	local sentinel = sentinelCache[targetScript]

	if not sentinel then
		sentinel = buildSentinel(targetScript, realEnv)
		sentinelCache[targetScript] = sentinel
	end

	local sentinelCall = sentinel
	local upvalues = debug.getupvalues(targetFunc)

	for index = 1, #upvalues do
		local upvalue = upvalues[index]
		if typeof(upvalue) == "Instance" and upvalue:IsA("LuaSourceContainer") then
			debug.setupvalue(targetFunc, index, targetScript)
		end
	end

	local hasThreadEnv, savedThreadEnv = pcall(getfenv, 0)
	setthreadidentity(2)

	local args = table.pack(...)
	local results = table.pack(pcall(sentinelCall, realEnv, targetFunc, table.unpack(args, 1, args.n)))
	setthreadidentity(savedIdentity)

	if hasThreadEnv then
		pcall(setfenv, 0, savedThreadEnv)
	end

	for index = 1, #upvalues do
		debug.setupvalue(targetFunc, index, upvalues[index])
	end

	if not results[1] then
		error(results[2], 2)
	end
	return table.unpack(results, 2, results.n)
end
