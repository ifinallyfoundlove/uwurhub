-- @module PathBlockFilter: Evaluates navigation block conditions and builds blocked edges and nodes.
local playerState = Modules.SessionState()
local settings = Modules.ConfigManager()

local decorationsWereHidden = settings.State.hide_decorations == true
settings.Subscribe("hide_decorations", function(isHidden)
	if isHidden == true then
		decorationsWereHidden = true
	end
end)

local blockConditions = {
	Requires35Bees = function()
		return not (playerState.Bees >= 35)
	end,
	RequiresDecorationsDestroyed = function()
		return not (decorationsWereHidden or settings.State.hide_decorations)
	end,
}

local function addBlockedEdge(blockedEdges, fromNode, toNode)
	local neighbors = blockedEdges[fromNode]

	if not neighbors then
		neighbors = {}
		blockedEdges[fromNode] = neighbors
	end

	neighbors[toNode] = true
end

return function(conditionalEdges, conditionalNodes)
	local blockedEdges = {}
	local blockedNodes = {}
	local conditionCache = {}

	local function isConditionBlocked(conditionName)
		local cached = conditionCache[conditionName]
		if cached ~= nil then
			return cached
		end

		local evaluator = blockConditions[conditionName]
		local isBlocked = true

		if evaluator then
			isBlocked = evaluator()
		end

		conditionCache[conditionName] = isBlocked
		return isBlocked
	end

	for conditionName, edges in conditionalEdges do
		if #edges == 0 or not isConditionBlocked(conditionName) then
			continue
		end

		for _, edge in edges do
			addBlockedEdge(blockedEdges, edge.From, edge.To)

			if edge.BothWays then
				addBlockedEdge(blockedEdges, edge.To, edge.From)
			end
		end
	end

	for conditionName, nodes in conditionalNodes do
		if #nodes > 0 and isConditionBlocked(conditionName) then
			for _, nodeId in nodes do
				blockedNodes[nodeId] = true
			end
		end
	end

	local edgesResult = if next(blockedEdges) then blockedEdges else nil
	local nodesResult = if next(blockedNodes) then blockedNodes else nil
	return if edgesResult or nodesResult then { Edges = edgesResult, Nodes = nodesResult } else nil
end
