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
local trackedItems = Modules.TrackedItemsStore().Items
local movement = Modules.MovementController()
local movementLib = Modules.Movement()
local redCannonTravel = Modules.RedCannonTravel()
local farm = Modules.FarmRunner().Farm
local lootHelper = Modules.LootHelper()
local autoMaterials = Modules.AutoMaterials()

local STICK_BUG_AVOID_RADIUS = 18
local NYMPH_AVOID_RADIUS = 16
local TOTEM_AVOID_RADIUS = 13
local FREE_ENTRY_COOLDOWN = 129600 -- 36 hours (from StickBugInit)
local TICKET_ENTRY_COST = 50

local okOsTime, osTimeModule = pcall(function()
	return require(replicatedStorage.OsTime)
end)
local getGameOsTime = if okOsTime and type(osTimeModule) == "function"
	then osTimeModule
	else function()
		return workspace:GetServerTimeNow()
	end

local okStatTools, rawStatTools = pcall(function()
	return require(replicatedStorage.StatTools)
end)

local challengeState = {
	Active = false,
	TargetField = nil,
	Level = 1,
	Score = 0,
	EndClock = 0,
}

local lastSpawnAttempt = 0
local lastSkipReason = nil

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

-- Fallback: read active Stick Bug challenge GUI if script was executed mid-challenge.
-- Note: SBChallengeInfo starts with Visible=true off-screen (X.Scale=1) and placeholder text "(At the Pinapple Patch)".
local function readChallengeGui()
	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	local info = if screen then screen:FindFirstChild("ChallengeInfo") else nil
	local sb = if info then info:FindFirstChild("SBChallengeInfo") else nil
	if not info or not info.Visible or not sb or not sb.Visible then
		return false, nil, nil
	end
	if sb.Position.X.Scale >= 0.95 then
		return false, nil, nil
	end
	local targetLbl = sb:FindFirstChild("TargetValue")
	if targetLbl and targetLbl:IsA("TextLabel") then
		local lvlStr, fieldStr = string.match(targetLbl.Text, "^Lvl%s+(%d+)%s+at%s+(.+)$")
		if fieldStr and fields.List()[fieldStr] then
			return true, fieldStr, tonumber(lvlStr) or 1
		end
	end
	return false, nil, nil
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
		elseif string.find(name, "Nymph", 1, true) then
			table.insert(nymphs, { Model = mob, Root = root, Field = fields.Find(root.Position) })
		end
	end

	return stickBug, stickBugRoot, totems, nymphs
end

-- Find Stick Bug's underground PollenHealthBar in workspace.Particles (spawned when Stick Bug burrows and teleports to Y=1000)
local function findPollenHealthBar()
	local particles = workspace:FindFirstChild("Particles")
	if not particles then
		return nil, nil
	end
	for _, obj in ipairs(particles:GetChildren()) do
		if obj.Name == "PollenHealthBar" and obj:IsA("BasePart") then
			return obj, fields.Find(obj.Position)
		end
	end
	return nil, nil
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

	local pollenBar, barField = findPollenHealthBar()
	if pollenBar and barField then
		challengeState.Active = true
		challengeState.TargetField = barField
		return true, barField
	end

	local stickBug, stickBugRoot = scanStickEntities()
	if stickBugRoot then
		local mobField = fields.Find(stickBugRoot.Position)
		if mobField then
			return true, mobField
		end
		-- Stick Bug teleports to (0, 1000, 0) while burrowed; keep challenge active!
		if stickBugRoot.Position.Y > 500 then
			return true, challengeState.TargetField
		end
	end

	if challengeState.Active and (challengeState.EndClock == 0 or os.clock() < challengeState.EndClock) then
		return true, challengeState.TargetField
	end

	return false, nil
end

local function logSkipOnce(reason)
	if lastSkipReason == reason then
		return
	end
	lastSkipReason = reason
	local console = sessionState.Console
	if console then
		console.Log("Stick Bug:", reason)
	end
end

local function getAvailableStartMode()
	if not configState.stick_bug_spawn and not configState.stick_bug_tickets then
		return nil, nil
	end
	if os.clock() - lastSpawnAttempt < 30 then
		return nil, nil
	end

	local cache = gameBridge.Cache()
	if type(cache) ~= "table" then
		return nil, nil
	end

	local hasTranslator = false
	if okStatTools and type(rawStatTools) == "table" and type(rawStatTools.HasFlag) == "function" then
		local okFlag, res = pcall(rawStatTools.HasFlag, cache, "StickBugTranslated")
		hasTranslator = okFlag and res == true
	else
		local flags = cache.Flags
		hasTranslator = type(flags) == "table" and flags.StickBugTranslated ~= nil
	end
	if not hasTranslator then
		logSkipOnce("Translator not given to Stick Bug NPC yet")
		return nil, nil
	end

	local npcs = workspace:FindFirstChild("NPCs")
	local sbNpc = if npcs then npcs:FindFirstChild("Stick Bug") else nil
	if not sbNpc then
		logSkipOnce("Stick Bug NPC not found")
		return nil, nil
	end
	local avail = sbNpc:FindFirstChild("Available")
	if avail and avail:IsA("BoolValue") and not avail.Value then
		logSkipOnce("Stick Bug NPC is currently unavailable (challenge in progress or cooldown)")
		return nil, nil
	end

	local lastFree = 0
	if okStatTools and type(rawStatTools) == "table" and type(rawStatTools.GetLastCooldownTime) == "function" then
		local okCd, lastFreeRaw = pcall(rawStatTools.GetLastCooldownTime, cache, "StickBugFreeEntry")
		lastFree = if okCd then (tonumber(lastFreeRaw) or 0) else 0
	end
	local nowTime = getGameOsTime()
	local freeReady = (nowTime - lastFree) >= FREE_ENTRY_COOLDOWN

	if configState.stick_bug_spawn and freeReady then
		lastSkipReason = nil
		return "free", sbNpc
	end

	if configState.stick_bug_tickets then
		local eggs = cache.Eggs
		local tickets = if type(eggs) == "table" then (tonumber(eggs.Ticket) or 0) else 0
		if tickets >= TICKET_ENTRY_COST then
			lastSkipReason = nil
			return "tickets", sbNpc
		end
		logSkipOnce(`Not enough Tickets ({tickets}/{TICKET_ENTRY_COST}) to start Stick Bug`)
		return nil, nil
	end

	if configState.stick_bug_spawn and not freeReady then
		local rem = math.max(0, math.floor(FREE_ENTRY_COOLDOWN - (nowTime - lastFree)))
		local hrs = math.floor(rem / 3600)
		local mins = math.floor((rem % 3600) / 60)
		logSkipOnce(`Free entry on cooldown ({hrs}h {mins}m left) and Tickets start is off`)
	end

	return nil, nil
end

local function clickGuiButton(button, controller, async)
	if not button or not controller then
		return
	end
	for _, conn in ipairs(getconnections(button.MouseButton1Click)) do
		local fn = conn.Function
		if fn then
			if async then
				task.spawn(pcall, gameBridge.SecureCall, fn, controller)
			else
				pcall(gameBridge.SecureCall, fn, controller)
			end
		end
	end
end

local function moveToStickBugNpc(platform)
	local root = sessionState.Root
	local hum = sessionState.Humanoid
	if not root or not hum then
		return false
	end

	local targetPos = platform.Position
	local function isOnMushroom()
		local r = sessionState.Root
		if not r then
			return false
		end
		local dx = r.Position.X - targetPos.X
		local dz = r.Position.Z - targetPos.Z
		return r.Position.Y >= targetPos.Y - 6 and (dx * dx + dz * dz) <= 35 * 35
	end

	-- NavNodes has no node on top of Stick Bug's giant mushroom (Y=46.4), so glide from Red Cannon
	if not isOnMushroom() then
		local redCannon = workspace.Toys:FindFirstChild("Red Cannon")
		local rcPlatform = if redCannon then redCannon:FindFirstChild("Platform") else nil
		if not rcPlatform or not rcPlatform:IsA("BasePart") then
			return false
		end

		-- Aim for the center of the giant mushroom cap (slightly past the front-edge Platform)
		-- and use a generous steer duration (moveTowardFor exits early once within 4 studs)
		local landingTarget = targetPos + Vector3.new(-4, 0, -10)
		for attempt = 1, 2 do
			if isAborted() then
				return false
			end
			if not movement.Move(rcPlatform.Position, "Red Cannon") then
				return false
			end
			if isAborted() then
				return false
			end
			if redCannonTravel(landingTarget, 0.65, 6.0) and isOnMushroom() then
				break
			end
			task.wait(0.3)
		end
	end

	if not isOnMushroom() then
		return false
	end

	root = sessionState.Root
	hum = sessionState.Humanoid
	if not root or not hum then
		return false
	end
	return movementLib.WalkTo(hum, root, targetPos, 7, false)
end

local function dropOffStickBugMushroom(sbNpc)
	local platform = sbNpc and sbNpc:FindFirstChild("Platform")
	local root = sessionState.Root
	local hum = sessionState.Humanoid
	local char = sessionState.Character
	if not platform or not platform:IsA("BasePart") or not root or not hum then
		return
	end

	local pPos = platform.Position
	local dx = root.Position.X - pPos.X
	local dz = root.Position.Z - pPos.Z
	if root.Position.Y < pPos.Y - 12 or (dx * dx + dz * dz) > 40 * 40 then
		return
	end

	-- Walk off the front (+Z) edge of the giant mushroom cap down to ground NavNodes
	local dropTarget = Vector3.new(pPos.X + 10, root.Position.Y, pPos.Z + 38)
	local deadline = os.clock() + 6
	while os.clock() < deadline and not isAborted() do
		root = sessionState.Root
		hum = sessionState.Humanoid
		if not root or not hum then
			break
		end
		if root.Position.Y < pPos.Y - 20 then
			break
		end
		local d = Vector3.new(dropTarget.X - root.Position.X, 0, dropTarget.Z - root.Position.Z)
		if d.Magnitude > 1 then
			hum:Move(d.Unit, false)
		end
		preRender:Wait()
	end

	if hum then
		hum:Move(Vector3.zero, false)
	end
	if char and hum then
		movementLib.WaitUntilLanded(char, hum)
	end
end

local function tryStartChallenge(mode, sbNpc)
	lastSpawnAttempt = os.clock()
	local platform = sbNpc:FindFirstChild("Platform")
	if not platform or not platform:IsA("BasePart") then
		return false
	end

	local console = sessionState.Console
	local label = if mode == "tickets" then "50 Tickets challenge" else "free challenge"
	if console then
		console.Log(`Stick Bug: Moving to Stick Bug NPC to start {label}`)
		console.Status(true, `Stick Bug: Starting {label}`)
	end

	if not moveToStickBugNpc(platform) then
		if console then
			console.Warn("Stick Bug: Failed to reach Stick Bug NPC platform")
		end
		return false
	end
	if isAborted() then
		return false
	end

	local function isDialogAborted()
		return not sessionState.Active
			or not configState.autofarm
			or not configState.stick_bug
			or not sessionState.Humanoid
			or sessionState.Humanoid.Health <= 0
	end

	pcall(gameBridge.Button, "NPCs", nil, localPlayer, sbNpc)

	local pgui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = if pgui then pgui:FindFirstChild("ScreenGui") else nil
	local npcGui = if screen then screen:FindFirstChild("NPC") else nil
	local optionFrame = if npcGui then npcGui:FindFirstChild("OptionFrame") else nil
	local questionBox = if screen then screen:FindFirstChild("QuestionBox") else nil
	local npcController = pgui
		and pgui:FindFirstChild("Camera")
		and pgui.Camera:FindFirstChild("Controllers")
		and pgui.Camera.Controllers:FindFirstChild("NPC")

	local waitOpen = os.clock() + 4
	while npcGui and not npcGui.Visible and os.clock() < waitOpen and not isDialogAborted() do
		task.wait(0.1)
	end

	if not npcGui or not npcGui.Visible then
		if console then
			console.Warn("Stick Bug: NPC dialog did not open")
		end
		return false
	end

	-- Clear any transient context.Cancelled from background trackers while we finish the NPC dialog,
	-- otherwise exiting mid-dialog hands the open dialog to MenuTaskHandler which clicks Cancel.
	context.Cancelled = nil

	local lastOptionClick = 0
	local optionWaitDone = false
	local deadline = os.clock() + 25
	while npcGui.Visible and os.clock() < deadline and not isDialogAborted() do
		-- Handle SafeSelectionText confirmation ("Pay 50 Tickets?")
		-- NOTE: Do NOT use SecureCall here because SecureCall restores all upvalues after the call,
		-- which reverts QuestionBox's v_u_5 = 1 answer back to 0!
		if questionBox and questionBox.Visible then
			task.wait(0.25) -- QuestionBox.Ask unlocks debounce (v_u_4 = false) after 0.2s
			local box = questionBox:FindFirstChild("Box")
			local yesBtn = if box then box:FindFirstChild("YesButton") else nil
			if yesBtn then
				if firesignal then
					pcall(firesignal, yesBtn.MouseButton1Click)
				else
					for _, conn in ipairs(getconnections(yesBtn.MouseButton1Click)) do
						if conn.Fire then
							pcall(conn.Fire, conn)
						elseif conn.Function then
							pcall(conn.Function)
						end
					end
				end
			end
			task.wait(0.25)
			continue
		end

		if optionFrame and optionFrame.Visible then
			-- NPC controller ignores option clicks within 0.2s of opening OptionFrame
			if not optionWaitDone then
				optionWaitDone = true
				task.wait(0.25)
				continue
			end
			if os.clock() - lastOptionClick < 0.7 then
				task.wait(0.1)
				continue
			end
			local picked = nil
			local matchPaid = false

			-- Check if the Present prompt ("Give Present" / "Talk to Stick Bug") is shown first
			local hasPresentOption = false
			local talkOption = nil
			local nonPresentOption = nil
			for _, child in ipairs(optionFrame:GetChildren()) do
				if child:IsA("TextButton") and child.Visible then
					local lower = string.lower(child.Text)
					if string.find(lower, "present", 1, true) then
						hasPresentOption = true
					elseif string.find(lower, "talk", 1, true) then
						talkOption = child
					elseif not string.find(lower, "cancel", 1, true) then
						nonPresentOption = nonPresentOption or child
					end
				end
			end

			if hasPresentOption then
				picked = talkOption or nonPresentOption
			else
				local opt1 = optionFrame:FindFirstChild("Option1")
				local opt2 = optionFrame:FindFirstChild("Option2")
				local opt3 = optionFrame:FindFirstChild("Option3")

				-- 1) Free entry (Option1 or button with "free" and no cooldown timer "(HH:MM:SS)")
				if configState.stick_bug_spawn and opt1 and opt1:IsA("TextButton") and opt1.Visible then
					local lower1 = string.lower(opt1.Text)
					if string.find(lower1, "free", 1, true) and not string.find(lower1, "(", 1, true) then
						picked = opt1
					end
				end
				-- 2) 50 Tickets (Option2 or button with "ticket")
				if not picked and configState.stick_bug_tickets then
					if opt2 and opt2:IsA("TextButton") and opt2.Visible and string.find(string.lower(opt2.Text), "ticket", 1, true) then
						picked = opt2
						matchPaid = true
					else
						for _, child in ipairs(optionFrame:GetChildren()) do
							if child:IsA("TextButton") and child.Visible and string.find(string.lower(child.Text), "ticket", 1, true) then
								picked = child
								matchPaid = true
								break
							end
						end
					end
				end
				-- 3) Cancel (Option3)
				if not picked then
					if opt3 and opt3:IsA("TextButton") and opt3.Visible then
						picked = opt3
					else
						for _, child in ipairs(optionFrame:GetChildren()) do
							if child:IsA("TextButton") and child.Visible and string.find(string.lower(child.Text), "cancel", 1, true) then
								picked = child
								break
							end
						end
					end
				end
			end

			if picked and npcController then
				lastOptionClick = os.clock()
				-- Paid option calls QuestionBox.Ask synchronously, so spawn it to avoid deadlocking
				clickGuiButton(picked, npcController, matchPaid)
			end
			task.wait(0.25)
		else
			optionWaitDone = false
			local overlay = npcGui:FindFirstChild("ButtonOverlay")
			if overlay and npcController then
				clickGuiButton(overlay, npcController, false)
			end
			task.wait(0.2)
		end
	end

	task.wait(0.6)
	dropOffStickBugMushroom(sbNpc)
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
	local bestPos = nil
	local bestScore = -math.huge

	-- Search multiple distances around target/field so large red AoE rings are always escaped cleanly
	for _, ringRadius in ipairs({ 22, 32, 44 }) do
		for step = 0, 15 do
			local angle = step * (math.pi / 8)
			local cand = clampToField(
				Vector3.new(
					targetPos.X + math.cos(angle) * ringRadius,
					rootPos.Y,
					targetPos.Z + math.sin(angle) * ringRadius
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
			local distToTarget = (Vector3.new(cand.X - targetPos.X, 0, cand.Z - targetPos.Z)).Magnitude
			local score = (if minClear >= 1.5 then 400 else minClear * 40) - distToMe * 0.35 - distToTarget * 0.15
			if score > bestScore then
				bestScore = score
				bestPos = cand
			end
		end
	end

	return bestPos or fieldPos or rootPos
end

-- Detect Stick Bug's red ground AoE warning rings/discs in workspace.Particles (e.g. RingPulse / server warning discs)
local function collectRedHazardZones(rootPos, fieldPos, avoidZones, avoidMap)
	local particles = workspace:FindFirstChild("Particles")
	if not particles then
		return
	end
	local refPos = fieldPos or rootPos
	for _, obj in ipairs(particles:GetChildren()) do
		if not obj:IsA("BasePart") then
			continue
		end
		-- Ignore fully invisible parts
		if obj.Transparency >= 0.98 then
			continue
		end
		local c = obj.Color
		if c.R < 0.65 or c.G > 0.35 or c.B > 0.35 then
			continue
		end
		local sz = obj.Size
		-- RingPulse cylinders are oriented with X=height, Y/Z=diameter; flat discs may use X/Z=diameter
		local diameter = math.max(sz.X, sz.Y, sz.Z)
		local radius = diameter * 0.5
		if radius < 6 or radius > 60 then
			continue
		end
		local p = obj.Position
		if math.abs(p.Y - rootPos.Y) > 18 then
			continue
		end
		local dxRef = p.X - refPos.X
		local dzRef = p.Z - refPos.Z
		if dxRef * dxRef + dzRef * dzRef > 95 * 95 then
			continue
		end
		local flatPos = Vector3.new(p.X, rootPos.Y, p.Z)
		local avoidR = radius + 4.5
		table.insert(avoidZones, { Pos = flatPos, Radius = avoidR })
		avoidMap[flatPos] = avoidR
	end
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

local function launchToMountainTop(targetPos)
	local redCannon = workspace.Toys:FindFirstChild("Red Cannon")
	local rcPlatform = if redCannon then redCannon:FindFirstChild("Platform") else nil
	if not rcPlatform or not rcPlatform:IsA("BasePart") then
		return false
	end
	if not movement.Move(rcPlatform.Position, "Red Cannon") then
		return false
	end
	if isAborted() then
		return false
	end
	return redCannonTravel(targetPos, 2.25, 0)
end

local function moveToStickBugField(focusField, fPos, console)
	local root = sessionState.Root
	if not root or not fPos then
		return false
	end
	if fields.Find(root.Position) == focusField then
		return true
	end
	if console then
		console.Status(true, `Stick Bug: Moving to {focusField}`)
	end

	if focusField == "Mountain Top Field" then
		local curField = fields.Find(root.Position)
		if curField == "Cactus Field" then
			if launchToMountainTop(fPos) then
				return true
			end
		else
			-- From Pumpkin Patch (or elsewhere), try the normal path first; fall back to Red Cannon if stuck/below cliff
			if movement.Move(fPos, focusField) then
				local r = sessionState.Root
				if r and (fields.Find(r.Position) == focusField or r.Position.Y >= fPos.Y - 10) then
					return true
				end
			end
			if not isAborted() and launchToMountainTop(fPos) then
				return true
			end
			return false
		end
	end

	return movement.Move(fPos, focusField)
end

tasks.Add("stick_bug", function()
	if not configState.stick_bug then
		return true
	end

	local active = getActiveTargetField()
	if not active then
		local startMode, sbNpc = getAvailableStartMode()
		if startMode and sbNpc then
			active = tryStartChallenge(startMode, sbNpc)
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

	-- Ensure we are off Stick Bug's giant mushroom so ground NavNodes are reachable
	local npcsFolder = workspace:FindFirstChild("NPCs")
	if npcsFolder then
		dropOffStickBugMushroom(npcsFolder:FindFirstChild("Stick Bug"))
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	local currentField = nil
	local lastField = nil
	local lastStickBugPos = nil
	local lastStickBugField = nil
	local wasFocusingTotem = false
	local prevFieldNymphCount = 0
	local lootBurstUntil = 0
	local lootBurstLabel = nil

	while not isAborted() do
		local stillActive, targetField = getActiveTargetField()
		if not stillActive then
			break
		end

		local stickBug, stickBugRoot, totems, nymphs = scanStickEntities()
		local pollenBar, pollenBarField = findPollenHealthBar()

		-- Priority 1: Accessible Defense Totems (Stick Bug takes reduced damage while totems are up)
		local focusField = pollenBarField or targetField
		local focusPos = if pollenBar
			then pollenBar.Position
			elseif stickBugRoot and stickBugRoot.Position.Y < 500 then stickBugRoot.Position
			else nil
		local modeLabel = if pollenBar then `Stick Bug (Burrowed Lvl {challengeState.Level})` else `Stick Bug (Lvl {challengeState.Level})`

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

		-- Detect Defense Totem death or Stick Bug hop and loot according to the respective toggle
		local isNowFocusingTotem = modeLabel == "Stick Bug: Destroying Defense Totem"
		if currentField and focusField ~= currentField then
			local shouldLootPrev = if wasFocusingTotem
				then configState.stick_bug_totem_loot == true
				else configState.stick_bug_loot == true
			if shouldLootPrev then
				local lootLabel = if wasFocusingTotem then "Totem loot" else "Stick Bug loot"
				if console then
					console.Status(true, `Stick Bug: Looting {lootLabel} ({currentField})`)
				end
				lootHelper(currentField, if wasFocusingTotem then 1.8 else 2.5, if wasFocusingTotem then 8 else 12, nil, {
					WaitTreats = false,
					LootTreats = false,
					IgnoreTokenLink = true,
				})
				if isAborted() then
					break
				end
			end
			prevFieldNymphCount = 0
			lootBurstUntil = 0
		elseif wasFocusingTotem and not isNowFocusingTotem and currentField then
			-- Totem in the same field was just destroyed
			if configState.stick_bug_totem_loot then
				lootBurstUntil = math.max(lootBurstUntil, os.clock() + 4.5)
				lootBurstLabel = "Totem loot"
			end
		end
		wasFocusingTotem = isNowFocusingTotem

		if currentField ~= focusField then
			fields.Set(focusField, false)
			currentField = focusField
			lastField = focusField
		end

		local fPos = sessionState.FieldPosition
		if fPos and sessionState.Root then
			local curPlayerField = fields.Find(sessionState.Root.Position)
			local distToField = (sessionState.Root.Position - fPos).Magnitude
			local belowMountainTop = focusField == "Mountain Top Field" and sessionState.Root.Position.Y < fPos.Y - 12
			if curPlayerField ~= focusField and (distToField > 55 or belowMountainTop) then
				if not moveToStickBugField(focusField, fPos, console) then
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

		if stickBugRoot and stickBugRoot.Parent and stickBugRoot.Position.Y < 500 then
			lastStickBugPos = stickBugRoot.Position
			lastStickBugField = fields.Find(stickBugRoot.Position) or targetField
		end

		-- When Stick Bug burrows underground, the Stick Bug model teleports to (0, 1000, 0)
		-- and workspace.Particles.PollenHealthBar marks the exact spot to farm!
		local isFocusingTotem = modeLabel == "Stick Bug: Destroying Defense Totem"
		local isBurrowed = false
		local burrowPos = nil
		if not isFocusingTotem and pollenBar and pollenBar.Parent then
			isBurrowed = true
			burrowPos = pollenBar.Position
		end

		-- Build ground-projected avoid zones (Stick Bug when above ground + Totems + Nymphs + red AoE rings + Spinners)
		local avoidZones = {}
		local avoidMap = {}
		if stickBugRoot and stickBugRoot.Parent and stickBugRoot.Position.Y < 500 and not isBurrowed then
			local flatSB = Vector3.new(stickBugRoot.Position.X, rootPos.Y, stickBugRoot.Position.Z)
			table.insert(avoidZones, { Pos = flatSB, Radius = STICK_BUG_AVOID_RADIUS })
			avoidMap[flatSB] = STICK_BUG_AVOID_RADIUS
		end
		collectRedHazardZones(rootPos, fieldPos, avoidZones, avoidMap)
		-- Jump over Stick Bug's spinning laser bars (workspace.Particles.Spinner) if one sweeps close
		local particlesFolder = workspace:FindFirstChild("Particles")
		if particlesFolder then
			for _, obj in ipairs(particlesFolder:GetChildren()) do
				if obj.Name == "Spinner" and obj:IsA("Model") then
					local bar = obj:FindFirstChild("Part")
					if bar and bar:IsA("BasePart") then
						local localOffset = bar.CFrame:PointToObjectSpace(rootPos)
						local halfLen = bar.Size.Z * 0.5 + 2
						if math.abs(localOffset.Z) <= halfLen and math.abs(localOffset.X) <= 5.5 and math.abs(rootPos.Y - bar.Position.Y) <= 5 then
							if hum.FloorMaterial ~= Enum.Material.Air then
								hum.Jump = true
							end
						end
					end
				end
			end
		end
		for _, t in ipairs(totems) do
			if t.Root and t.Root.Parent then
				local tPos = t.Root.Position
				local dxT = tPos.X - rootPos.X
				local dzT = tPos.Z - rootPos.Z
				if t.Field == focusField or (dxT * dxT + dzT * dzT <= 75 * 75 and math.abs(tPos.Y - rootPos.Y) <= 20) then
					local flatT = Vector3.new(tPos.X, rootPos.Y, tPos.Z)
					table.insert(avoidZones, { Pos = flatT, Radius = TOTEM_AVOID_RADIUS })
					avoidMap[flatT] = TOTEM_AVOID_RADIUS
				end
			end
		end
		local currentFieldNymphs = 0
		for _, n in ipairs(nymphs) do
			if n.Root and n.Root.Parent then
				if n.Field == focusField then
					currentFieldNymphs += 1
				end
				local nPos = n.Root.Position
				local dxN = nPos.X - rootPos.X
				local dzN = nPos.Z - rootPos.Z
				if n.Field == focusField or (dxN * dxN + dzN * dzN <= 75 * 75 and math.abs(nPos.Y - rootPos.Y) <= 20) then
					local vel = n.Root.AssemblyLinearVelocity
					local predX = nPos.X + vel.X * 0.25
					local predZ = nPos.Z + vel.Z * 0.25
					local flatN = Vector3.new(nPos.X, rootPos.Y, nPos.Z)
					local predN = Vector3.new(predX, rootPos.Y, predZ)
					table.insert(avoidZones, { Pos = flatN, Radius = NYMPH_AVOID_RADIUS })
					table.insert(avoidZones, { Pos = predN, Radius = NYMPH_AVOID_RADIUS })
					avoidMap[flatN] = NYMPH_AVOID_RADIUS
					avoidMap[predN] = NYMPH_AVOID_RADIUS
					if not focusPos and configState.stick_bug_nymphs and n.Field == focusField then
						focusPos = nPos
					end
				end
			end
		end
		if currentFieldNymphs < prevFieldNymphCount and configState.stick_bug_nymph_loot then
			lootBurstUntil = math.max(lootBurstUntil, os.clock() + 3.5)
			lootBurstLabel = "Stick Nymph loot"
		end
		prevFieldNymphCount = currentFieldNymphs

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

		-- Prioritize Sticker + ItemToken drops ONLY right after Stick Bug, Totem, or Stick Nymph kill
		-- (ignores Honey/Treat tokens, bee ability tokens, and Token Link)
		local fieldBucket = trackedItems.Field[focusField]
		local fieldHasDrops = fieldBucket
			and (
				next(fieldBucket.Sticker) ~= nil
				or next(fieldBucket.ItemToken) ~= nil
			)
		local hasStickLoot = configState.stick_bug_loot and not stickBugRoot and not isBurrowed and not isFocusingTotem and fieldHasDrops
		local hasKillBurstLoot = os.clock() < lootBurstUntil and fieldHasDrops

		if hasStickLoot or hasKillBurstLoot then
			if console then
				local label = if hasStickLoot then "Stick Bug drops" else (lootBurstLabel or "drops")
				console.Status(true, `Stick Bug: Collecting {label} at {focusField}`)
			end
			local startFrame = sessionState.Frame
			farm({
				NoFarm = true,
				LootOnly = true,
				LootTreats = false,
				IgnoreTokenLink = true,
				IgnorePrioBuff = true,
				SkipFlower = true,
				SkipMask = true,
				SkipMats = true,
				SkipConvert = true,
				SkipStatus = true,
				Avoid = if next(avoidMap) ~= nil then avoidMap else nil,
				AvoidMobs = true,
			})
			if sessionState.Frame == startFrame then
				preRender:Wait()
			end
			continue
		end

		if isBurrowed and burrowPos then
			modeLabel = `Stick Bug (Burrowed)`
		end

		if console then
			console.Status(true, `{modeLabel} at {focusField}`)
		end

		local farmOrigin
		local farmRange = 22
		if isBurrowed and burrowPos then
			farmOrigin = clampToField(Vector3.new(burrowPos.X, rootPos.Y, burrowPos.Z), fieldPos, fieldSize, 2)
			farmRange = 10
		elseif focusPos then
			farmOrigin = pickSafePoint(focusPos, avoidZones, rootPos, fieldPos, fieldSize)
		else
			farmOrigin = fieldPos
		end
		local startFrame = sessionState.Frame
		farm({
			Origin = farmOrigin,
			Range = farmRange,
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
		lootHelper(lastField, 3.5, 22, nil, {
			WaitTreats = false,
			LootTreats = false,
			IgnoreTokenLink = true,
		})
	end

	if prevFieldName and prevFieldName ~= currentField then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncStickBug(enabled)
	if enabled then
		lastSpawnAttempt = 0
		lastSkipReason = nil
	end
	tasks.Cancel("stick_bug", configState.stick_bug == true, sessionState.Task1, "Cancelled", true)
end

syncStickBug(configState.stick_bug)
config.OnChange("stick_bug", syncStickBug)
config.OnChange("stick_bug_spawn", syncStickBug)
config.OnChange("stick_bug_tickets", syncStickBug)

return nil
