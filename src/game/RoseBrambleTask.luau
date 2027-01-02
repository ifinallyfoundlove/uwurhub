-- @module RoseBrambleTask: Automates the Rose Field Bramble Anomaly (prioritizes Writhing/Tenacious/nearly-broken brambles, dodges thorn pulses & glowing AoE, and loots)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State

local sessionState = Modules.SessionState()
local context = sessionState.Context

local services = Modules.Services()
local runService = services.RunService
local replicatedStorage = services.ReplicatedStorage
local preRender = runService.PreRender

local fields = Modules.Fields()
local movement = Modules.MovementController()
local farm = Modules.FarmRunner().Farm
local lootHelper = Modules.LootHelper()

local bushShapeCache = setmetatable({}, { __mode = "k" })
local pulseUntilByIndex = {}
local globalPulseUntil = 0
local activeWaves = {} -- [id] = { From, Dir, Dist, Speed, Start }

-- Listen to BrambleAnomalyEvent for immediate start wake-up, ThornPulse windows, and moving Wave projectiles
task.spawn(function()
	local ok, eventsMod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	if not ok or not eventsMod or not eventsMod.ClientListen then
		return
	end
	eventsMod.ClientListen("BrambleAnomalyEvent", function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.Action == "Start" and configState.anomaly_rose then
			table.clear(pulseUntilByIndex)
			table.clear(activeWaves)
			globalPulseUntil = 0
			tasks.Cancel("rose_anomaly", true, sessionState.Task1, "Cancelled", true)
		elseif payload.Action == "ThornPulse" then
			local startServer = tonumber(payload.Start) or workspace:GetServerTimeNow()
			local dur = (tonumber(payload.Warn) or 0.5)
				+ (tonumber(payload.Out) or 0.1)
				+ (tonumber(payload.Hold) or 0.2)
				+ (tonumber(payload.Back) or 0.1)
				+ (tonumber(payload.Travel) or 0.2)
				+ 0.25
			local endServer = startServer + dur
			local idx = tonumber(payload.Bramble) or tonumber(payload.Index)
			if idx then
				pulseUntilByIndex[idx] = endServer
			else
				globalPulseUntil = endServer
			end
		elseif payload.Action == "Wave" then
			if typeof(payload.From) == "Vector3" and typeof(payload.To) == "Vector3" then
				local delta = payload.To - payload.From
				local dist = delta.Magnitude
				local speed = tonumber(payload.Speed) or 28
				if dist > 0.5 and speed > 0 then
					local id = payload.ID or os.clock()
					activeWaves[id] = {
						From = payload.From,
						Dir = delta.Unit,
						Dist = dist,
						Speed = speed,
						Start = tonumber(payload.Start) or workspace:GetServerTimeNow(),
					}
				end
			end
		elseif payload.Action == "End" or payload.Action == "EndShow" then
			table.clear(pulseUntilByIndex)
			table.clear(activeWaves)
			globalPulseUntil = 0
		end
	end)
end)

local function getBrambleFolder()
	local happenings = workspace:FindFirstChild("Happenings")
	return if happenings then happenings:FindFirstChild("BrambleAnomaly") else nil
end

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.anomaly_rose
		or context.Cancelled
		or not sessionState.Humanoid
		or sessionState.Humanoid.Health <= 0
end

local function stopCharacter()
	local hum = sessionState.Humanoid
	local root = sessionState.Root
	if hum then
		if root then
			hum:MoveTo(root.Position)
		end
		hum:Move(Vector3.zero, false)
	end
end

local function clampToField(pos, fieldPos, fieldSize, pad)
	if not fieldPos or not fieldSize then
		return pos
	end
	local halfX = math.max(2, fieldSize.X * 0.5 - (pad or 3))
	local halfZ = math.max(2, fieldSize.Z * 0.5 - (pad or 3))
	return Vector3.new(
		math.clamp(pos.X, fieldPos.X - halfX, fieldPos.X + halfX),
		pos.Y,
		math.clamp(pos.Z, fieldPos.Z - halfZ, fieldPos.Z + halfZ)
	)
end

-- Extract deduplicated bush body points and thorn tip positions (cached 0.5s per model)
local function getBushShape(model)
	local cached = bushShapeCache[model]
	if cached and os.clock() - cached.At < 0.5 then
		return cached
	end

	local top = model:FindFirstChild("Top")
	local seen = {}
	local points = {}
	local tips = {}

	local function addUnique(list, pos, grid)
		local key = `{grid}:{math.floor(pos.X / grid)}:{math.floor(pos.Z / grid)}`
		if seen[key] then
			return
		end
		seen[key] = true
		table.insert(list, pos)
	end

	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") and (child == top or child:GetAttribute("T") ~= nil) then
			local baseAttr = child:GetAttribute("B")
			local basePos = if typeof(baseAttr) == "Vector3" then baseAttr else child.Position
			addUnique(points, basePos, 4)

			if typeof(baseAttr) == "Vector3" then
				local tipPos = baseAttr + child.CFrame.UpVector * math.clamp(child.Size.Y * 3, 7, 10)
				addUnique(tips, tipPos, 3)
			end
		end
	end

	local shape = {
		At = os.clock(),
		Top = top,
		Points = points,
		Tips = tips,
	}
	bushShapeCache[model] = shape
	return shape
end

local function scanBrambles(folder, rootY)
	local nowServer = workspace:GetServerTimeNow()

	local pulseAt = folder:GetAttribute("PulseAt")
	local pulseSpan = folder:GetAttribute("PulseSpan")
	local nearGlobalPulse = false
	if type(pulseAt) == "number" and type(pulseSpan) == "number" and pulseSpan > 0 then
		local timeLeft = pulseAt - nowServer
		if timeLeft >= -0.5 and timeLeft <= math.min(1.5, pulseSpan * 0.5) then
			nearGlobalPulse = true
		end
	end
	if nowServer < globalPulseUntil then
		nearGlobalPulse = true
	end

	local bushes = {}
	local dangerZones = {}
	local avoidMap = {}

	-- Track active moving Writhing vine waves (stuns on hit)
	for id, wave in pairs(activeWaves) do
		local traveled = math.max(0, nowServer - wave.Start) * wave.Speed
		if traveled >= wave.Dist + 6 then
			activeWaves[id] = nil
		else
			local wPos = wave.From + wave.Dir * math.min(traveled, wave.Dist)
			local flatWave = Vector3.new(wPos.X, rootY, wPos.Z)
			table.insert(dangerZones, { Pos = flatWave, Radius = 10.5 })
			avoidMap[flatWave] = 10.5
		end
	end

	for _, child in ipairs(folder:GetChildren()) do
		if not child:IsA("Model") or child:GetAttribute("State") ~= "Up" then
			continue
		end
		local top = child:FindFirstChild("Top")
		if not top or not top:IsA("BasePart") then
			continue
		end

		local shape = getBushShape(child)
		local idx = tonumber(string.match(child.Name, "%d+$"))
		local bushPulsing = nearGlobalPulse or (idx ~= nil and pulseUntilByIndex[idx] ~= nil and nowServer < pulseUntilByIndex[idx])
		local writhing = child:GetAttribute("Writhing") == true
		local tenacious = child:GetAttribute("Tenacious") == true
		local glowAt = child:GetAttribute("GlowAt")
		local glowSec = child:GetAttribute("GlowSeconds")
		local isGlowing = writhing
			and type(glowAt) == "number"
			and type(glowSec) == "number"
			and nowServer >= glowAt
			and nowServer < glowAt + glowSec + 0.35

		-- Project all avoid points onto rootY so 3D PathAvoidanceCheck never misses due to vertical offset
		local pointRadius = if bushPulsing then 6.0 else 4.2
		for _, pt in ipairs(shape.Points) do
			local flatPt = Vector3.new(pt.X, rootY, pt.Z)
			table.insert(dangerZones, { Pos = flatPt, Radius = pointRadius })
			avoidMap[flatPt] = pointRadius
		end

		if bushPulsing then
			for _, tip in ipairs(shape.Tips) do
				local flatTip = Vector3.new(tip.X, rootY, tip.Z)
				table.insert(dangerZones, { Pos = flatTip, Radius = 6.5 })
				avoidMap[flatTip] = 6.5
			end
		end

		if isGlowing then
			local flatTop = Vector3.new(top.Position.X, rootY, top.Position.Z)
			table.insert(dangerZones, { Pos = flatTop, Radius = 16.5 })
			avoidMap[flatTop] = 16.5
		end

		table.insert(bushes, {
			Model = child,
			Top = top,
			Pos = top.Position,
			Writhing = writhing,
			Tenacious = tenacious,
			IsGlowing = isGlowing,
			Pulsing = bushPulsing,
			Need = tonumber(child:GetAttribute("Need")) or 1,
			Meter = tonumber(child:GetAttribute("Meter")) or 0,
			Level = tonumber(child:GetAttribute("Level")) or 1,
		})
	end

	return bushes, dangerZones, avoidMap
end

local function isInDanger(pos, dangerZones)
	for _, z in ipairs(dangerZones) do
		local dx = pos.X - z.Pos.X
		local dz = pos.Z - z.Pos.Z
		if dx * dx + dz * dz < z.Radius * z.Radius then
			return true
		end
	end
	return false
end

local function minClearance(pos, dangerZones)
	local best = math.huge
	for _, z in ipairs(dangerZones) do
		local dx = pos.X - z.Pos.X
		local dz = pos.Z - z.Pos.Z
		local c = math.sqrt(dx * dx + dz * dz) - z.Radius
		if c < best then
			best = c
		end
	end
	return best
end

local function pickPriorityBush(bushes, rootPos)
	local bestBush
	local bestScore = -math.huge

	for _, b in ipairs(bushes) do
		local score = 0
		if b.Writhing then
			score += if b.IsGlowing then 30 else 300
		end
		if b.Tenacious then
			score += 180
		end

		local progress = math.clamp(b.Meter / math.max(1, b.Need), 0, 1)
		score += progress * 120

		local dx = b.Pos.X - rootPos.X
		local dz = b.Pos.Z - rootPos.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		score -= dist * 0.4

		if score > bestScore then
			bestScore = score
			bestBush = b
		end
	end

	return bestBush
end

-- Find a safe farming spot on a ring around targetBush outside all danger zones
local function pickSafeSpotAround(bush, dangerZones, rootPos, fieldPos, fieldSize)
	local desiredRing = if bush.IsGlowing then 18.5 elseif bush.Pulsing then 11.5 else 8.5
	local bestPos
	local bestScore = -math.huge

	for step = 0, 11 do
		local angle = step * (math.pi / 6)
		local cand = clampToField(
			Vector3.new(
				bush.Pos.X + math.cos(angle) * desiredRing,
				rootPos.Y,
				bush.Pos.Z + math.sin(angle) * desiredRing
			),
			fieldPos,
			fieldSize,
			2.5
		)
		local clear = minClearance(cand, dangerZones)
		local distToMe = (Vector3.new(cand.X - rootPos.X, 0, cand.Z - rootPos.Z)).Magnitude
		local score = (if clear >= 0.5 then 200 else clear * 25) - distToMe * 0.5
		if score > bestScore then
			bestScore = score
			bestPos = cand
		end
	end

	return bestPos or fieldPos or rootPos
end

tasks.Add("rose_anomaly", function()
	local folder = getBrambleFolder()
	if not configState.anomaly_rose or not folder or not fields.List()["Rose Field"] then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Log("Rose Bramble Anomaly detected — moving to Rose Field")
		console.Status(true, "Rose Bramble Anomaly")
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	fields.Set("Rose Field", false)

	local rosePos = sessionState.FieldPosition
	if rosePos and sessionState.Root and (sessionState.Root.Position - rosePos).Magnitude > 60 then
		if not movement.Move(rosePos, "Rose Field") then
			if prevFieldName and prevFieldName ~= "Rose Field" then
				fields.Set(prevFieldName, false)
			end
			return false
		end
	end

	local fieldPos = sessionState.FieldPosition or rosePos
	local fieldSize = sessionState.FieldSize

	while getBrambleFolder() ~= nil and not isAborted() do
		folder = getBrambleFolder()
		if not folder then
			break
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		if not root or not hum then
			break
		end

		local rootPos = root.Position
		local bushes, dangerZones, avoidMap = scanBrambles(folder, rootPos.Y)
		local targetBush = pickPriorityBush(bushes, rootPos)

		if configState.anomaly_rose_dodge and isInDanger(rootPos, dangerZones) then
			local safePos = if targetBush
				then pickSafeSpotAround(targetBush, dangerZones, rootPos, fieldPos, fieldSize)
				else (fieldPos or rootPos)
			if console then
				console.Status(true, "Rose Bramble: Dodging thorns / pulse")
			end
			hum:MoveTo(Vector3.new(safePos.X, rootPos.Y, safePos.Z))
			preRender:Wait()
			continue
		end

		if targetBush then
			local safeSpot = pickSafeSpotAround(targetBush, dangerZones, rootPos, fieldPos, fieldSize)
			local tag = if targetBush.Writhing then "Writhing" elseif targetBush.Tenacious then "Tenacious" else "Bramble"
			if console then
				console.Status(true, `Rose Bramble: Breaking {tag} (Lvl {targetBush.Level})`)
			end

			local startFrame = sessionState.Frame
			farm({
				Origin = safeSpot,
				Range = 13,
				Avoid = if configState.anomaly_rose_dodge and next(avoidMap) ~= nil then avoidMap else nil,
				AvoidMobs = true,
			})
			if sessionState.Frame == startFrame then
				preRender:Wait()
			end
		else
			local startFrame = sessionState.Frame
			farm({
				Origin = fieldPos,
				Range = 22,
			})
			if sessionState.Frame == startFrame then
				preRender:Wait()
			end
		end
	end

	stopCharacter()

	if configState.anomaly_rose_loot and not isAborted() then
		if console then
			console.Status(true, "Rose Bramble: Collecting loot")
		end
		lootHelper("Rose Field", 2.5, 22)
	end

	if prevFieldName and prevFieldName ~= "Rose Field" then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncRoseAnomaly(enabled)
	tasks.Cancel("rose_anomaly", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncRoseAnomaly(configState.anomaly_rose)
config.OnChange("anomaly_rose", syncRoseAnomaly)

return nil
