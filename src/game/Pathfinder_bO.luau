-- @module Pathfinder: Graph-based path calculation and character route execution with cannons, jumps, and gliders

local playerState = Modules.SessionState()
local configState = Modules.ConfigManager().State

local solveAStarPath = Modules.Pathfinder()
local buildRestrictions = Modules.PathBlockFilter()
local executeTravelAction = Modules.TravelActionRouter()
local getGliderRoute = Modules.GliderNavigation().GetRoute

local nodeLookup = Modules.PathNodeFinder()
local findNearestNodes = nodeLookup.Find
local hasObstacle = nodeLookup.HasObstacle
local canWalkDirect = nodeLookup.CanWalkDirect

local movement = Modules.Movement()
local horizontalDistSq = movement.HorizontalDistanceSquared
local isStopped = movement.Stopped
local isInAir = movement.InAir
local jump = movement.Jump
local walkRoute = movement.WalkRoute

local services = Modules.Services()
local waitWhile = services.WaitWhile
local localPlayer = services.LocalPlayer

local defaultNodes = Modules.NavNodes()
local defaultEdges = Modules.NavEdges()
local blockedEdges = Modules.BlockedPathEdges()
local blockedNodes = Modules.BlockedPathNodes()
local cannonEdges = Modules.CannonGraphEdges()
local jumpShortcutEdges = Modules.JumpShortcutEdges()

local cannonsEnabled = false
local jumpShortcutsEnabled = false

local function setEdgeGroupEnabled(edgeGroup, enabled)
	for fromNode, targets in edgeGroup do
		local adjacencyList = defaultEdges[fromNode]

		for toNode, label in targets do
			adjacencyList[toNode] = if enabled then label else nil
		end
	end
end

local function getPath(
	startPos,
	goalPos,
	useCannons,
	useJumpShortcuts,
	customNodes,
	customEdges
)
	if not customEdges then
		local wantCannons = useCannons == true
		if cannonsEnabled ~= wantCannons then
			cannonsEnabled = wantCannons
			setEdgeGroupEnabled(cannonEdges, wantCannons)
		end

		local wantJumpShortcuts = useJumpShortcuts == true
		if jumpShortcutsEnabled ~= wantJumpShortcuts then
			jumpShortcutsEnabled = wantJumpShortcuts
			setEdgeGroupEnabled(jumpShortcutEdges, wantJumpShortcuts)
		end
	end

	local nodes = customNodes or defaultNodes
	local edges = customEdges or defaultEdges
	local restrictions = if not customEdges then buildRestrictions(blockedEdges, blockedNodes) else nil

	local startNode, goalNode = findNearestNodes(startPos, goalPos, nodes, restrictions and restrictions.Nodes)
	if not startNode or not goalNode then
		return nil
	end

	local activeCannonEdges = if useCannons and not customEdges then cannonEdges else nil
	local obstacleCheck = if not customEdges
		then function(pos)
			return hasObstacle(startPos, pos)
		end
		else nil

	return solveAStarPath(nodes, edges, startNode, goalNode, startPos, goalPos, activeCannonEdges, restrictions, obstacleCheck)
end

local function smoothRoute(startPos, route)
	local total = #route
	if total <= 1 then
		return route
	end

	local smoothed = {}
	local anchorPos = startPos
	local i = 1

	while i <= total do
		local current = route[i]
		local nextNode = route[i + 1]
		if current.Label ~= "" or (nextNode and nextNode.Label == "Night") then
			table.insert(smoothed, current)
			anchorPos = current.Position
			i += 1
			continue
		end

		local runEnd = i
		local maxLookahead = math.min(total, i + 12)
		while runEnd < maxLookahead do
			local candidate = route[runEnd + 1]
			local afterCandidate = route[runEnd + 2]
			if candidate.Label ~= "" or (afterCandidate and afterCandidate.Label == "Night") then
				break
			end
			if math.abs(candidate.Position.Y - anchorPos.Y) > 3 then
				break
			end
			runEnd += 1
		end

		local picked = i
		for j = runEnd, i + 1, -1 do
			if canWalkDirect(anchorPos, route[j].Position) then
				picked = j
				break
			end
		end

		table.insert(smoothed, route[picked])
		anchorPos = route[picked].Position
		i = picked + 1
	end

	return smoothed
end

local function pathfind(targetPos, targetName, precomputedPath)
	local character = playerState.Character
	local humanoid = playerState.Humanoid
	local rootPart = playerState.Root

	local debugDrawer = nil

	for attempt = 0, 2 do
		movement.WaitUntilLanded(character, humanoid)
		if isStopped(humanoid) then
			return false
		end

		local path = if precomputedPath and attempt == 0
			then precomputedPath
			else getPath(rootPart.Position, targetPos, configState.cannon, configState.jump_shortcuts)
		if not path then
			if attempt == 0 then
				local notify = playerState.Notify
				notify("No path found", targetName or "<no name>", { Type = "error" })

				if horizontalDistSq(rootPart.Position, localPlayer.SpawnPos.Value.Position) > 81 then
					humanoid.Health = 0
					localPlayer.CharacterAdded:Wait()

					playerState.Context.Cancelled = nil
				end

				task.wait(1)
			end

			return false
		end

		local route = if configState.glider then getGliderRoute(rootPart.Position, path) else path
		if configState.pathfind_mode == "Direct Shortcut (Experimental)" then
			route = smoothRoute(rootPart.Position, route)
		end
		local debugHandle = if debugDrawer then debugDrawer.Draw(rootPart.Position, route) else nil
		local succeeded = true

		for stepIndex, waypoint in route do
			if isStopped(humanoid) then
				succeeded = false
				break
			end

			local label = waypoint.Label
			local isJump = label == "Jump" or label == "Jump1"

			if label ~= "" and not isJump then
				if executeTravelAction(label, waypoint.Position) == false then
					succeeded = false
					break
				end
			else
				local waypointPos = waypoint.Position
				local startY = rootPart.Position.Y

				if isJump then
					if label == "Jump1" and humanoid.WalkSpeed > 55 then
						task.wait(0.1)
					end

					local distSq

					waitWhile(function()
						distSq = horizontalDistSq(rootPart.Position, waypointPos)
						return distSq > 16 and not isStopped(humanoid) and isInAir(character, humanoid)
					end, 4)

					if isStopped(humanoid) then
						succeeded = false
						break
					end

					if distSq > 16 or math.abs(startY - waypointPos.Y) > 2 then
						jump()
					end
				end

				local nextWaypoint = route[stepIndex + 1]
				local isNightEdge = nextWaypoint ~= nil and nextWaypoint.Label == "Night"
				local nextTarget = if nextWaypoint and not isNightEdge then nextWaypoint.Position else nil
				local radius = if isNightEdge then 1.2 else nil

				if not walkRoute(humanoid, rootPart, waypointPos, nextTarget, startY, radius) then
					succeeded = false
					break
				end
			end
		end

		humanoid:Move(Vector3.zero, false)

		if debugDrawer then
			debugDrawer.Clear(debugHandle)
		end

		if succeeded or isStopped(humanoid) then
			return succeeded
		end
	end

	return false
end

return {
	GetPath = getPath,
	Pathfind = pathfind,
}
