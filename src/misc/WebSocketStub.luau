-- @module WebSocketStub: No-op stub interface for WebSocket operations
local function noop() end

return {
	Close = noop,
	Connect = noop,
	FollowPlayer = noop,
	Send = noop,
}
