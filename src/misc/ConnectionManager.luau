-- @module ConnectionManager: Named RBXScriptConnection registry and lifecycle manager
local connections = {}

local function add(name, connection)
	local existing = connections[name]
	connections[name] = connection

	if existing then
		pcall(existing.Disconnect, existing)
	end
end

local function get(name)
	return connections[name]
end

local function disconnect(name)
	local connection = connections[name]
	if connection then
		pcall(connection.Disconnect, connection)
		connections[name] = nil
	end
end

local function disconnectAll()
	for name in connections do
		disconnect(name)
	end
end

return {
	Add = add,
	Get = get,
	Disconnect = disconnect,
	DisconnectAll = disconnectAll,
}
