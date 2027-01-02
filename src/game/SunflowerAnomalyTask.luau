-- @module SunflowerAnomalyTask: Automates the Sunflower Beams Anomaly (dodges red beams, farms inside the white good beam, and collects loot)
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

local RED_BEAM_MARGIN = 3.5

-- Listen to SunflowerBeamsAnomalyEvent to wake up immediately when anomaly starts
task.spawn(function()
	local ok, eventsMod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	if not ok or not eventsMod or not eventsMod.ClientListen then
		return
	end
	eventsMod.ClientListen("SunflowerBeamsAnomalyEvent", function(payload)
		if type(payload) == "table" and payload.Action == "Start" and configState.anomaly_sunflower then
			tasks.Cancel("sunflower_anomaly", true, sessionState.Task1, "Cancelled", true)
		end
	end)
end)

local function getSunflowerFolder()
	local happenings = workspace:FindFirstChild("Happenings")
	return if happenings then happenings:FindFirstChild("SunflowerBeamsAnomaly") else nil
end

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.anomaly_sunflower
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

local function readBeams(folder, rootY)
	local goodIndex = tonumber(folder:GetAttribute("Good")) or 1
	local goodBeam = nil
	local badBeams = {}
	local avoidMap = {}
	local nowServer = workspace:GetServerTimeNow()

	for i = 1, 8 do
		local beam = folder:FindFirstChild("Beam" .. i)
		if not beam then
			continue
		end
		local centre = beam:FindFirstChild("Centre")
		local posAttr = beam:GetAttribute("Pos")
		local pos
		if typeof(posAttr) == "Vector3" then
			pos = posAttr
			local vel = beam:GetAttribute("Vel")
			local at = beam:GetAttribute("At")
			if typeof(vel) == "Vector3" and type(at) == "number" then
				local dt = math.clamp(nowServer - at, 0, 0.3)
				pos = pos + vel * dt
			end
		elseif centre and centre:IsA("BasePart") then
			pos = centre.Position
		else
			continue
		end

		-- Exact ground circle radius from SunflowerBeamsAnomalyListener: CircleRadius(13.5) * clamp(Radius / CircleBase(12), 0.1, 4)
		local rawRadius = tonumber(beam:GetAttribute("Radius")) or 12
		local radius = math.clamp(rawRadius / 12, 0.1, 4) * 13.5
		local isOn = beam:GetAttribute("On") == true
		local isDark = beam:GetAttribute("Dark") == true

		if i == goodIndex then
			goodBeam = {
				Index = i,
				Pos = pos,
				Radius = radius,
				On = isOn,
				Dark = isDark,
			}
		elseif isOn and not isDark then
			local extraMargin = 0
			local pulseAt = beam:GetAttribute("PulseAt")
			if beam:GetAttribute("Big") == true or (type(pulseAt) == "number" and pulseAt > 0 and pulseAt - nowServer <= 2.5) then
				extraMargin = 2.5
			end
			local dangerRadius = radius + RED_BEAM_MARGIN + extraMargin
			local flatPos = Vector3.new(pos.X, rootY, pos.Z)
			table.insert(badBeams, {
				Pos = flatPos,
				Radius = dangerRadius,
			})
			avoidMap[flatPos] = dangerRadius
		end
	end

	return goodBeam, badBeams, avoidMap
end

local function isPointInBadBeam(pos, badBeams)
	for _, bad in ipairs(badBeams) do
		local dx = pos.X - bad.Pos.X
		local dz = pos.Z - bad.Pos.Z
		if dx * dx + dz * dz < bad.Radius * bad.Radius then
			return true, bad
		end
	end
	return false, nil
end

-- Find a safe point inside the good beam (or closest safe point in field) that does not overlap any red beam
local function pickSafeTarget(goodBeam, badBeams, rootPos, fieldPos, fieldSize)
	if goodBeam then
		if not isPointInBadBeam(goodBeam.Pos, badBeams) then
			return goodBeam.Pos
		end

		-- Sample ring points inside the good beam to find the safest spot away from red beams
		local bestPos = nil
		local bestClearance = -math.huge
		local sampleR = math.max(3, goodBeam.Radius - 3.5)

		for angleStep = 0, 11 do
			local angle = angleStep * (math.pi / 6)
			local cand = clampToField(
				Vector3.new(
					goodBeam.Pos.X + math.cos(angle) * sampleR,
					rootPos.Y,
					goodBeam.Pos.Z + math.sin(angle) * sampleR
				),
				fieldPos,
				fieldSize,
				2.5
			)
			local minClearance = math.huge
			for _, bad in ipairs(badBeams) do
				local dx = cand.X - bad.Pos.X
				local dz = cand.Z - bad.Pos.Z
				local clearance = math.sqrt(dx * dx + dz * dz) - bad.Radius
				if clearance < minClearance then
					minClearance = clearance
				end
			end
			if minClearance > bestClearance then
				bestClearance = minClearance
				bestPos = cand
			end
		end

		if bestPos and bestClearance > 0 then
			return bestPos
		end
	end

	-- Fallback: push away from all nearby red beams inside Sunflower Field
	local pushX, pushZ = 0, 0
	for _, bad in ipairs(badBeams) do
		local dx = rootPos.X - bad.Pos.X
		local dz = rootPos.Z - bad.Pos.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist < bad.Radius + 10 then
			if dist < 0.1 then
				dx, dz, dist = 1, 0, 1
			end
			local weight = (bad.Radius + 10 - dist) / (bad.Radius + 10)
			pushX += (dx / dist) * weight
			pushZ += (dz / dist) * weight
		end
	end

	if pushX * pushX + pushZ * pushZ > 0.01 then
		local dir = Vector3.new(pushX, 0, pushZ).Unit
		return clampToField(rootPos + dir * 18, fieldPos, fieldSize, 3)
	end

	return fieldPos or rootPos
end

tasks.Add("sunflower_anomaly", function()
	local folder = getSunflowerFolder()
	if not configState.anomaly_sunflower or not folder or not fields.List()["Sunflower Field"] then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Log("Sunflower Beams Anomaly detected — moving to Sunflower Field")
		console.Status(true, "Sunflower Anomaly")
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	fields.Set("Sunflower Field", false)

	local sunflowerPos = sessionState.FieldPosition
	if sunflowerPos and sessionState.Root and (sessionState.Root.Position - sunflowerPos).Magnitude > 60 then
		if not movement.Move(sunflowerPos, "Sunflower Field") then
			if prevFieldName and prevFieldName ~= "Sunflower Field" then
				fields.Set(prevFieldName, false)
			end
			return false
		end
	end

	local fieldPos = sessionState.FieldPosition or sunflowerPos
	local fieldSize = sessionState.FieldSize

	while getSunflowerFolder() ~= nil and not isAborted() do
		folder = getSunflowerFolder()
		if not folder then
			break
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		if not root or not hum then
			break
		end

		local rootPos = root.Position
		local goodBeam, badBeams, avoidMap = readBeams(folder, rootPos.Y)
		local inDanger = isPointInBadBeam(rootPos, badBeams)
		local safePos = pickSafeTarget(goodBeam, badBeams, rootPos, fieldPos, fieldSize)

		if inDanger then
			if console then
				console.Status(true, "Sunflower Anomaly: Dodging red beam")
			end
			hum:MoveTo(Vector3.new(safePos.X, rootPos.Y, safePos.Z))
			preRender:Wait()
			continue
		end

		-- Move inside the white good beam if we're currently outside it
		if goodBeam then
			local dx = rootPos.X - safePos.X
			local dz = rootPos.Z - safePos.Z
			local maxStay = math.max(5, goodBeam.Radius - 3)
			if dx * dx + dz * dz > maxStay * maxStay then
				if console then
					console.Status(true, "Sunflower Anomaly: Moving to white beam")
				end
				hum:MoveTo(Vector3.new(safePos.X, rootPos.Y, safePos.Z))
				preRender:Wait()
				continue
			end
		end

		local lvl = folder:GetAttribute("Level") or 1
		if console then
			console.Status(true, `Sunflower Anomaly (Lvl {lvl}): Farming white beam`)
		end

		local farmRadius = if goodBeam then math.max(6, goodBeam.Radius - 2.5) else 14
		local startFrame = sessionState.Frame
		farm({
			Origin = safePos,
			Range = farmRadius,
			Avoid = if next(avoidMap) ~= nil then avoidMap else nil,
			AvoidMobs = true,
		})
		if sessionState.Frame == startFrame then
			preRender:Wait()
		end
	end

	stopCharacter()

	if configState.anomaly_sunflower_loot and not isAborted() then
		if console then
			console.Status(true, "Sunflower Anomaly: Collecting loot")
		end
		lootHelper("Sunflower Field", 2.5, 20)
	end

	if prevFieldName and prevFieldName ~= "Sunflower Field" then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncSunflowerAnomaly(enabled)
	tasks.Cancel("sunflower_anomaly", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncSunflowerAnomaly(configState.anomaly_sunflower)
config.OnChange("anomaly_sunflower", syncSunflowerAnomaly)

return nil
