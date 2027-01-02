-- @module BambooAnomalyTask: Automates the Bamboo Field Anomaly (grow bamboo shoots, spring-jump up shoots, collect floating token, and loot)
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
local walk = Modules.Movement()
local farm = Modules.FarmRunner().Farm
local lootHelper = Modules.LootHelper()

local anomalyState = {
	Active = false,
	Status = "Locked", -- "Locked" | "Unlocked" | "Claimed"
	TokenPos = nil,
	Centre = nil,
	EndTime = 0,
	SpringHeight = 40,
}

-- Listen directly to BambooMinigameEvent for exact status & token coordinates
task.spawn(function()
	local ok, eventsMod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	if not ok or not eventsMod or not eventsMod.ClientListen then
		return
	end
	eventsMod.ClientListen("BambooMinigameEvent", function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.Action == "Start" then
			anomalyState.Active = true
			anomalyState.Status = if type(payload.Status) == "string" then payload.Status else "Locked"
			anomalyState.Centre = if typeof(payload.Centre) == "Vector3" then payload.Centre else nil
			anomalyState.TokenPos = if typeof(payload.TokenPos) == "Vector3"
				then payload.TokenPos
				elseif anomalyState.Centre then anomalyState.Centre + Vector3.new(0, 31, 0)
				else nil
			anomalyState.EndTime = if type(payload.EndTime) == "number"
				then payload.EndTime
				elseif type(payload.TimeLeft) == "number" then workspace:GetServerTimeNow() + payload.TimeLeft
				else workspace:GetServerTimeNow() + 180
			if type(payload.Spring) == "table" and type(payload.Spring.Height) == "number" then
				anomalyState.SpringHeight = payload.Spring.Height
			else
				anomalyState.SpringHeight = 40
			end
			if configState.anomaly_bamboo then
				tasks.Cancel("bamboo_anomaly", true, sessionState.Task1, "Cancelled", true)
			end
		elseif payload.Action == "State" then
			if type(payload.Status) == "string" then
				anomalyState.Status = payload.Status
			end
		elseif payload.Action == "End" then
			anomalyState.Active = false
			anomalyState.Status = "Claimed"
			anomalyState.TokenPos = nil
		end
	end)
end)

local function getBambooFolder()
	local happenings = workspace:FindFirstChild("Happenings")
	return if happenings then happenings:FindFirstChild("BambooMinigame") else nil
end

local function getTokenPart()
	local particles = workspace:FindFirstChild("Particles")
	local tok = if particles then particles:FindFirstChild("BambooMinigameToken") else nil
	if not tok then
		tok = workspace:FindFirstChild("BambooMinigameToken")
	end
	return if tok and tok:IsA("BasePart") then tok else nil
end

local function getLockPart()
	local particles = workspace:FindFirstChild("Particles")
	return if particles then particles:FindFirstChild("BambooMinigameLock") else nil
end

local function isAnomalyLive()
	local folder = getBambooFolder()
	if folder and #folder:GetChildren() > 0 then
		return true
	end
	if anomalyState.Active and workspace:GetServerTimeNow() < anomalyState.EndTime then
		return true
	end
	return false
end

local function isTokenUnlocked()
	if anomalyState.Active then
		return anomalyState.Status == "Unlocked"
	end
	local tok = getTokenPart()
	if not tok then
		return false
	end
	local lock = getLockPart()
	if lock then
		local gui = lock:FindFirstChild("Lock")
		if gui and gui:IsA("BillboardGui") and gui.Size.X.Scale > 0.5 then
			return false
		end
	end
	return tok.Transparency < 0.25
end

local function isTokenClaimed()
	if anomalyState.Active and anomalyState.Status == "Claimed" then
		return true
	end
	return false
end

local function getTokenPosition()
	local tok = getTokenPart()
	if tok then
		return tok.Position
	end
	return anomalyState.TokenPos
end

local function getShoots()
	local folder = getBambooFolder()
	if not folder then
		return {}, {}
	end
	local ungrown = {}
	local solid = {}

	for _, model in ipairs(folder:GetChildren()) do
		local platform = model:FindFirstChild("Platform")
		local top = model:FindFirstChild("Top")
		if not platform or not platform:IsA("BasePart") then
			continue
		end

		local topY = platform.Position.Y + platform.Size.X * 0.5
		local radius = platform.Size.Y * 0.5
		local pos = Vector3.new(platform.Position.X, topY, platform.Position.Z)

		local info = {
			Model = model,
			Platform = platform,
			Top = top,
			Pos = pos,
			TopY = topY,
			Radius = radius,
			ShootID = tonumber(model:GetAttribute("ShootID")) or 0,
			Column = tonumber(model:GetAttribute("Column")) or 0,
			Solid = model:GetAttribute("Solid") == true,
			Locked = model:GetAttribute("Locked") == true,
			Need = tonumber(model:GetAttribute("Need")) or 0,
			Meter = tonumber(model:GetAttribute("Meter")) or 0,
		}

		if info.Solid then
			table.insert(solid, info)
		end
		if not info.Locked then
			table.insert(ungrown, info)
		end
	end

	-- Sort strictly by ascending height (Tier 1 -> Tier 2 -> ... -> Top Tier)
	table.sort(solid, function(a, b)
		if math.abs(a.TopY - b.TopY) > 0.5 then
			return a.TopY < b.TopY
		end
		return a.ShootID < b.ShootID
	end)

	for i, s in ipairs(solid) do
		s.Tier = i
	end

	return ungrown, solid
end

local function findStandingShoot(rootPos, hum, solidShoots)
	if not hum or hum.FloorMaterial == Enum.Material.Air then
		return nil, nil
	end
	local state = hum:GetState()
	if state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
		return nil, nil
	end
	for idx, s in ipairs(solidShoots) do
		local dx = rootPos.X - s.Pos.X
		local dz = rootPos.Z - s.Pos.Z
		local r = s.Radius + 1.5
		if dx * dx + dz * dz <= r * r and rootPos.Y > s.TopY + 0.5 and rootPos.Y < s.TopY + 7.5 then
			return s, idx
		end
	end
	return nil, nil
end

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.anomaly_bamboo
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

-- Steer horizontally in mid-air toward targetPos until landed or timeout
local function steerAirTo(targetPos, landRadius, timeout)
	local hum = sessionState.Humanoid
	local root = sessionState.Root
	if not hum or not root then
		return false
	end

	local startClock = os.clock()
	local deadline = startClock + (timeout or 2.5)
	local leftGround = false

	while os.clock() < deadline and not isAborted() do
		local pos = root.Position
		local dx = targetPos.X - pos.X
		local dz = targetPos.Z - pos.Z
		local horizDist = math.sqrt(dx * dx + dz * dz)

		if horizDist > (landRadius or 1.5) then
			hum:Move(Vector3.new(dx, 0, dz).Unit, false)
		else
			hum:Move(Vector3.zero, false)
		end

		local inAir = walk.InAir(sessionState.Character, hum)
		if inAir then
			leftGround = true
		elseif leftGround and os.clock() - startClock > 0.25 then
			break
		end

		preRender:Wait()
	end

	hum:Move(Vector3.zero, false)
	return not isAborted()
end

local function triggerSpringJump(hum, root)
	-- Hold still during the ~0.09s bamboo squash phase while holding Jump until spring launches upward
	hum:Move(Vector3.zero, false)
	local deadline = os.clock() + 0.45
	while os.clock() < deadline and not isAborted() do
		hum.Jump = true
		hum:Move(Vector3.zero, false)
		if root and root.AssemblyLinearVelocity.Y > 20 then
			break
		end
		preRender:Wait()
	end
end

local function climbToToken(solidShoots, tokenPos)
	local hum = sessionState.Humanoid
	local root = sessionState.Root
	if not hum or not root or #solidShoots == 0 or not tokenPos then
		return false
	end

	local currentShoot, currentIdx = findStandingShoot(root.Position, hum, solidShoots)
	local springReach = math.max(24, (anomalyState.SpringHeight or 40) - 3)
	local console = sessionState.Console

	if currentShoot and currentIdx then
		local tdx = tokenPos.X - root.Position.X
		local tdz = tokenPos.Z - root.Position.Z
		local tHoriz = math.sqrt(tdx * tdx + tdz * tdz)

		-- Only jump straight for the token from the top tier (or second-to-top if token is right above/next to us)
		local isTopTier = currentIdx >= #solidShoots
		local tokenCloseAtTop = currentIdx >= #solidShoots - 1
			and tokenPos.Y <= currentShoot.TopY + springReach
			and tHoriz <= 22

		if isTopTier or tokenCloseAtTop then
			if console then
				console.Status(true, `Bamboo Anomaly: Tier {currentIdx}/{#solidShoots} -> Token`)
			end
			triggerSpringJump(hum, root)
			steerAirTo(tokenPos, 0.8, 2.8)
			return true
		end

		-- Strictly climb tier-by-tier: pick the very next tier shoot immediately above currentShoot (never skip tiers!)
		local nextShoot
		for i = currentIdx + 1, #solidShoots do
			local cand = solidShoots[i]
			if cand.TopY > currentShoot.TopY + 1.0 then
				nextShoot = cand
				break
			end
		end
		if not nextShoot then
			nextShoot = solidShoots[currentIdx + 1]
		end

		if nextShoot then
			if console then
				console.Status(true, `Bamboo Anomaly: Tier {currentIdx} -> Tier {nextShoot.Tier}/{#solidShoots}`)
			end
			triggerSpringJump(hum, root)
			steerAirTo(nextShoot.Pos, math.max(0.9, nextShoot.Radius * 0.35), 2.8)
			return true
		end
	end

	-- On the ground: walk near Tier 1 (lowest solid shoot) and jump onto it
	local firstShoot = solidShoots[1]
	if not firstShoot then
		return false
	end

	if console then
		console.Status(true, `Bamboo Anomaly: Climbing onto Tier 1/{#solidShoots}`)
	end

	-- Walk to jump-off point just outside the shoot radius
	local fromCenter = Vector3.new(root.Position.X - firstShoot.Pos.X, 0, root.Position.Z - firstShoot.Pos.Z)
	local approachDir = if fromCenter.Magnitude > 0.1 then fromCenter.Unit else Vector3.new(1, 0, 0)
	local approachPos = Vector3.new(
		firstShoot.Pos.X + approachDir.X * (firstShoot.Radius + 4.5),
		root.Position.Y,
		firstShoot.Pos.Z + approachDir.Z * (firstShoot.Radius + 4.5)
	)

	movement.FarmParticle(approachPos, 3)
	if isAborted() then
		return false
	end

	-- Normal jump onto the lowest shoot
	walk.Jump()
	steerAirTo(firstShoot.Pos, math.max(1.2, firstShoot.Radius * 0.45), 1.6)
	return true
end

tasks.Add("bamboo_anomaly", function()
	if not configState.anomaly_bamboo or not isAnomalyLive() or not fields.List()["Bamboo Field"] then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Log("Bamboo Anomaly detected — moving to Bamboo Field")
		console.Status(true, "Bamboo Anomaly")
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	fields.Set("Bamboo Field", false)

	local bambooPos = sessionState.FieldPosition
	if bambooPos and sessionState.Root and (sessionState.Root.Position - bambooPos).Magnitude > 60 then
		if not movement.Move(bambooPos, "Bamboo Field") then
			if prevFieldName and prevFieldName ~= "Bamboo Field" then
				fields.Set(prevFieldName, false)
			end
			return false
		end
	end

	local claimedLoot = false

	while isAnomalyLive() and not isAborted() do
		if isTokenClaimed() then
			claimedLoot = true
			break
		end

		local ungrown, solid = getShoots()
		local tokenPos = getTokenPosition()

		if (isTokenUnlocked() or #ungrown == 0) and #solid > 0 and tokenPos then
			climbToToken(solid, tokenPos)
			preRender:Wait()
		else
			-- Grow bamboo shoots by farming around the shoot closest to finishing (or nearest)
			local targetShoot
			if #ungrown > 0 then
				local bestScore = -math.huge
				local rootPos = sessionState.Root.Position
				for _, s in ipairs(ungrown) do
					local ratio = if s.Need > 0 then (s.Meter / s.Need) else 0
					local dist = (Vector3.new(s.Pos.X, 0, s.Pos.Z) - Vector3.new(rootPos.X, 0, rootPos.Z)).Magnitude
					local score = ratio * 100 - dist * 0.2
					if score > bestScore then
						bestScore = score
						targetShoot = s
					end
				end
			end

			if console then
				console.Status(true, `Bamboo Anomaly: Growing shoots ({#ungrown} left)`)
			end

			local farmOrigin = if targetShoot then targetShoot.Pos else (anomalyState.Centre or sessionState.FieldPosition)
			local startFrame = sessionState.Frame
			farm({
				Origin = farmOrigin,
				Range = 18,
			})
			if sessionState.Frame == startFrame then
				preRender:Wait()
			end
		end
	end

	stopCharacter()

	if (claimedLoot or not isAnomalyLive()) and configState.anomaly_bamboo_loot and not isAborted() then
		if console then
			console.Status(true, "Bamboo Anomaly: Collecting loot")
		end
		lootHelper("Bamboo Field", 2.5, 20)
	end

	if prevFieldName and prevFieldName ~= "Bamboo Field" then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncBambooAnomaly(enabled)
	tasks.Cancel("bamboo_anomaly", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncBambooAnomaly(configState.anomaly_bamboo)
config.OnChange("anomaly_bamboo", syncBambooAnomaly)

return nil
