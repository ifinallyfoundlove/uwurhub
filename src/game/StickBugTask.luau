-- @module StickBugTask: Automates Stick Bug Challenge (field chasing, Defense Totems, Stick Nymphs, Stingers/Star Saw, dodging, looting, and optional free start)
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State

local sessionState = Modules.SessionState()
local context = sessionState.Context

local services = Modules.Services()
local runService = services.RunService
local localPlayer = services.LocalPlayer
local replicatedStorage = services.ReplicatedStorage
local preRender = runService.PreRender

local gameBridge = Modules.GameBridge()
local fields = Modules.Fields()
local movement = Modules.MovementController()
local farm = Modules.FarmRunner().Farm
local lootHelper = Modules.LootHelper()
local autoMaterials = Modules.AutoMaterials()

local STICK_BUG_AVOID_RADIUS = 14
local NYMPH_AVOID_RADIUS = 11.5
local FREE_ENTRY_COOLDOWN = 129600 -- 36 hours (from StickBugInit)

local challengeState = {
	Active = false,
	TargetField = nil,
	Level = 1,
	Score = 0,
	EndClock = 0,
}

local lastFreeSpawnAttempt = 0

-- Listen directly to StickBugEvent for live challenge status and target field hops
task.spawn(function()
	local ok, eventsMod = pcall(function()
		return require(replicatedStorage.Events)
	end)
	if not ok or not eventsMod or not eventsMod.ClientListen then
		return
	end
	eventsMod.ClientListen("StickBugEvent", function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.Action == "Start" then
			challengeState.Active = true
			challengeState.TargetField = if type(payload.Target) == "string" then payload.Target else nil
			challengeState.Level = tonumber(payload.Level) or 1
			challengeState.Score = tonumber(payload.Score) or 0
			challengeState.EndClock = os.clock() + (tonumber(payload.TimeLeft) or 600)
			if configState.stick_bug then
				tasks.Cancel("stick_bug", true, sessionState.Task1, "Cancelled", true)
			end
		elseif payload.Action == "UpdateTarget" then
			challengeState.Active = true
			if type(payload.Target) == "string" then
				challengeState.TargetField = payload.Target
			end
			if type(payload.Level) == "number" then
				challengeState.Level = payload.Level
			end
		elseif payload.Action == "UpdateScore" then
			if type(payload.Score) == "number" then
				challengeState.Score = payload.Score
			end
		elseif payload.Action == "Close" then
			challengeState.Active = false
			challengeState.TargetField = nil
			challengeState.EndClock = 0
		end
	end)
end)

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.stick_bug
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

local function getModelRoot(model)
	if not model or not model.Parent then
		return nil
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	if model:IsA("Model") and model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

-- Fallback: read active Stick Bug challenge GUI if script was executed mid-challenge
local function readChallengeGui()
	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	local info = if screen then screen:FindFirstChild("ChallengeInfo") else nil
	local sb = if info then info:FindFirstChild("SBChallengeInfo") else nil
	if not sb or not sb.Visible then
		return false, nil, nil
	end
	local targetLbl = sb:FindFirstChild("TargetValue")
	if targetLbl and targetLbl:IsA("TextLabel") then
		local lvlStr, fieldStr = string.match(targetLbl.Text, "Lvl%s+(%d+)%s+at%s+(.+)")
		if fieldStr then
			return true, fieldStr, tonumber(lvlStr) or 1
		end
	end
	return true, nil, nil
end

-- Scan workspace.Monsters for Stick Bug, Defense Totems, and Stick/Festive Nymphs
local function scanStickEntities()
	local stickBug = nil
	local stickBugRoot = nil
	local totems = {}
	local nymphs = {}

	local monsters = workspace:FindFirstChild("Monsters")
	if not monsters then
		return nil, nil, totems, nymphs
	end

	for _, mob in ipairs(monsters:GetChildren()) do
		if not mob:IsA("Model") then
			continue
		end
		local name = mob.Name
		local root = getModelRoot(mob)
		if not root then
			continue
		end

		if string.find(name, "Stick Bug", 1, true) then
			stickBug = mob
			stickBugRoot = root
		elseif string.find(name, "Totem", 1, true) then
			table.insert(totems, { Model = mob, Root = root, Field = fields.Find(root.Position) })
		elseif string.find(name, "Stick Nymph", 1, true) or string.find(name, "Festive Nymph", 1, true) then
			table.insert(nymphs, { Model = mob, Root = root, Field = fields.Find(root.Position) })
		end
	end

	return stickBug, stickBugRoot, totems, nymphs
end

local function getActiveTargetField()
	local guiActive, guiField, guiLvl = readChallengeGui()
	if guiActive then
		challengeState.Active = true
		if guiField then
			challengeState.TargetField = guiField
		end
		if guiLvl then
			challengeState.Level = guiLvl
		end
	end

	local stickBug, stickBugRoot = scanStickEntities()
	if stickBugRoot then
		local mobField = fields.Find(stickBugRoot.Position)
		if mobField then
			return true, mobField
		end
	end

	if challengeState.Active and (challengeState.EndClock == 0 or os.clock() < challengeState.EndClock) then
		return true, challengeState.TargetField
	end

	return false, nil
end

local function isFreeChallengeReady()
	if not configState.stick_bug_spawn then
		return false
	end
	if os.clock() - lastFreeSpawnAttempt < 120 then
		return false
	end

	local cache = gameBridge.Cache()
	if type(cache) ~= "table" then
		return false
	end

	if not gameBridge.StatTools.HasFlag(cache, "StickBugTranslated") then
		return false
	end

	local sysTimes = cache.SystemTimes
	local lastFree = if type(sysTimes) == "table" then tonumber(sysTimes.StickBugFreeEntry) else nil
	if lastFree and workspace:GetServerTimeNow() - lastFree < FREE_ENTRY_COOLDOWN then
		return false
	end

	local npcs = workspace:FindFirstChild("NPCs")
	local sbNpc = if npcs then npcs:FindFirstChild("Stick Bug") else nil
	if not sbNpc then
		return false
	end
	local avail = sbNpc:FindFirstChild("Available")
	if avail and avail:IsA("BoolValue") and not avail.Value then
		return false
	end

	return true, sbNpc
end

local function tryStartFreeChallenge(sbNpc)
	lastFreeSpawnAttempt = os.clock()
	local platform = sbNpc:FindFirstChild("Platform")
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	local console = sessionState.Console
	if console then
		console.Log("Stick Bug: Moving to Stick Bug NPC to start free challenge")
		console.Status(true, "Stick Bug: Starting free challenge")
	end

	if not movement.Move(platform.Position + Vector3.new(0, 0, 4), "Stick Bug") then
		return false
	end
	if isAborted() then
		return false
	end

	pcall(function()
		gameBridge.Button("NPCs", false, "Stick Bug")
	end)

	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	local npcGui = if screen then screen:FindFirstChild("NPC") else nil
	local optionFrame = if npcGui then npcGui:FindFirstChild("OptionFrame") else nil
	local npcController = pgui and pgui:FindFirstChild("Camera") and pgui.Camera:FindFirstChild("Controllers") and pgui.Camera.Controllers:FindFirstChild("NPC")

	local waitOpen = os.clock() + 3
	while npcGui and not npcGui.Visible and os.clock() < waitOpen and not isAborted() do
		task.wait(0.1)
	end

	local deadline = os.clock() + 12
	while npcGui and npcGui.Visible and os.clock() < deadline and not isAborted() do
		if optionFrame and optionFrame.Visible then
			local picked = nil
			for _, child in ipairs(optionFrame:GetChildren()) do
				if child:IsA("TextButton") and child.Visible then
					local lower = string.lower(child.Text)
					if string.find(lower, "free entry", 1, true) then
						picked = child
						break
					end
				end
			end
			if not picked then
				-- Cancel if free entry isn't available so we never spend tickets
				for _, child in ipairs(optionFrame:GetChildren()) do
					if child:IsA("TextButton") and child.Visible and string.find(string.lower(child.Text), "cancel", 1, true) then
						picked = child
						break
					end
				end
			end
			if picked and npcController then
				for _, conn in ipairs(getconnections(picked.MouseButton1Click)) do
					if conn.Function then
						pcall(gameBridge.SecureCall, conn.Function, npcController)
					end
				end
			end
			task.wait(0.25)
		else
			local overlay = npcGui:FindFirstChild("ButtonOverlay")
			if overlay and npcController then
				for _, conn in ipairs(getconnections(overlay.MouseButton1Click)) do
					if conn.Function then
						pcall(gameBridge.SecureCall, conn.Function, npcController)
					end
				end
			end
			task.wait(0.15)
		end
	end

	task.wait(0.5)
	return (getActiveTargetField())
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

local function pickSafePoint(targetPos, avoidZones, rootPos, fieldPos, fieldSize)
	local desiredRing = 18
	local bestPos = nil
	local bestScore = -math.huge

	for step = 0, 11 do
		local angle = step * (math.pi / 6)
		local cand = clampToField(
			Vector3.new(
				targetPos.X + math.cos(angle) * desiredRing,
				rootPos.Y,
				targetPos.Z + math.sin(angle) * desiredRing
			),
			fieldPos,
			fieldSize,
			3
		)
		local minClear = math.huge
		for _, z in ipairs(avoidZones) do
			local dx = cand.X - z.Pos.X
			local dz = cand.Z - z.Pos.Z
			local c = math.sqrt(dx * dx + dz * dz) - z.Radius
			if c < minClear then
				minClear = c
			end
		end
		local distToMe = (Vector3.new(cand.X - rootPos.X, 0, cand.Z - rootPos.Z)).Magnitude
		local score = (if minClear >= 1 then 200 else minClear * 25) - distToMe * 0.4
		if score > bestScore then
			bestScore = score
			bestPos = cand
		end
	end

	return bestPos or fieldPos or rootPos
end

local function isInDanger(pos, avoidZones)
	for _, z in ipairs(avoidZones) do
		local dx = pos.X - z.Pos.X
		local dz = pos.Z - z.Pos.Z
		if dx * dx + dz * dz < z.Radius * z.Radius then
			return true
		end
	end
	return false
end

local function triggerCombatMaterials()
	local useStingers = if configState.stingers and type(configState.stingers_wl) == "table"
		then configState.stingers_wl["Stick Bug"] == true
		else false
	local useStarSaw = if configState.starsaw and type(configState.starsaw_wl) == "table"
		then configState.starsaw_wl["Stick Bug"] == true
		else false
	if useStingers or useStarSaw then
		pcall(autoMaterials.Run, context, {
			Stingers = useStingers,
			StarSaw = useStarSaw,
			Skip = true,
		})
	end
end

tasks.Add("stick_bug", function()
	if not configState.stick_bug then
		return true
	end

	local active = getActiveTargetField()
	if not active then
		local ready, sbNpc = isFreeChallengeReady()
		if ready and sbNpc then
			active = tryStartFreeChallenge(sbNpc)
		end
	end

	if not active then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Log("Stick Bug Challenge active — engaging")
		console.Status(true, "Stick Bug Challenge")
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	local currentField = nil
	local lastField = nil

	while not isAborted() do
		local stillActive, targetField = getActiveTargetField()
		if not stillActive then
			break
		end

		local stickBug, stickBugRoot, totems, nymphs = scanStickEntities()

		-- Priority 1: Accessible Defense Totems (Stick Bug takes reduced damage while totems are up)
		local focusField = targetField
		local focusPos = if stickBugRoot then stickBugRoot.Position else nil
		local modeLabel = `Stick Bug (Lvl {challengeState.Level})`

		if configState.stick_bug_totems and #totems > 0 then
			for _, t in ipairs(totems) do
				if t.Field and fields.List()[t.Field] then
					focusField = t.Field
					focusPos = t.Root.Position
					modeLabel = "Stick Bug: Destroying Defense Totem"
					break
				end
			end
		end

		if not focusField or not fields.List()[focusField] then
			task.wait(0.25)
			continue
		end

		-- If Stick Bug hopped to a new field, briefly collect drops from the previous field first
		if currentField and focusField ~= currentField and configState.stick_bug_loot then
			if console then
				console.Status(true, `Stick Bug: Looting {currentField}`)
			end
			lootHelper(currentField, 1.8, 7)
			if isAborted() then
				break
			end
		end

		if currentField ~= focusField then
			fields.Set(focusField, false)
			currentField = focusField
			lastField = focusField
			local fPos = sessionState.FieldPosition
			if fPos and sessionState.Root and (sessionState.Root.Position - fPos).Magnitude > 55 then
				if console then
					console.Status(true, `Stick Bug: Moving to {focusField}`)
				end
				if not movement.Move(fPos, focusField) then
					task.wait(0.25)
					continue
				end
			end
		end

		local root = sessionState.Root
		local hum = sessionState.Humanoid
		if not root or not hum then
			break
		end

		local rootPos = root.Position
		local fieldPos = sessionState.FieldPosition
		local fieldSize = sessionState.FieldSize

		-- Build ground-projected avoid zones (Stick Bug + Stick/Festive Nymphs in current field)
		local avoidZones = {}
		local avoidMap = {}
		if stickBugRoot and stickBugRoot.Parent then
			local flatSB = Vector3.new(stickBugRoot.Position.X, rootPos.Y, stickBugRoot.Position.Z)
			table.insert(avoidZones, { Pos = flatSB, Radius = STICK_BUG_AVOID_RADIUS })
			avoidMap[flatSB] = STICK_BUG_AVOID_RADIUS
		end
		for _, n in ipairs(nymphs) do
			if n.Field == focusField and n.Root and n.Root.Parent then
				local flatN = Vector3.new(n.Root.Position.X, rootPos.Y, n.Root.Position.Z)
				table.insert(avoidZones, { Pos = flatN, Radius = NYMPH_AVOID_RADIUS })
				avoidMap[flatN] = NYMPH_AVOID_RADIUS
				if not focusPos and configState.stick_bug_nymphs then
					focusPos = n.Root.Position
				end
			end
		end

		triggerCombatMaterials()

		if isInDanger(rootPos, avoidZones) then
			local safePos = pickSafePoint(focusPos or fieldPos or rootPos, avoidZones, rootPos, fieldPos, fieldSize)
			if console then
				console.Status(true, `{modeLabel} (Dodging)`)
			end
			hum:MoveTo(Vector3.new(safePos.X, rootPos.Y, safePos.Z))
			preRender:Wait()
			continue
		end

		if console then
			console.Status(true, `{modeLabel} at {focusField}`)
		end

		local farmOrigin = if focusPos
			then pickSafePoint(focusPos, avoidZones, rootPos, fieldPos, fieldSize)
			else fieldPos
		local startFrame = sessionState.Frame
		farm({
			Origin = farmOrigin,
			Range = 22,
			Avoid = if next(avoidMap) ~= nil then avoidMap else nil,
			AvoidMobs = true,
		})
		if sessionState.Frame == startFrame then
			preRender:Wait()
		end
	end

	stopCharacter()

	if lastField and configState.stick_bug_loot and not isAborted() then
		if console then
			console.Status(true, `Stick Bug: Collecting final loot ({lastField})`)
		end
		lootHelper(lastField, 2.5, 18)
	end

	if prevFieldName and prevFieldName ~= currentField then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncStickBug(enabled)
	tasks.Cancel("stick_bug", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncStickBug(configState.stick_bug)
config.OnChange("stick_bug", syncStickBug)

return nil
