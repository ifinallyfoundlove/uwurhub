-- @module FirefliesTask: Automatically chases Fireflies at night in accessible fields and collects Moon Charms / loot
local tasks = Modules.TaskQueue()
local config = Modules.ConfigManager()
local configState = config.State

local sessionState = Modules.SessionState()
local context = sessionState.Context

local services = Modules.Services()
local runService = services.RunService
local preRender = runService.PreRender

local connections = Modules.ConnectionManager()
local fields = Modules.Fields()
local fieldSafetyCheck = Modules.FieldSafetyCheck()
local movement = Modules.MovementController()
local lootHelper = Modules.LootHelper()

local function getFireflyPart(obj)
	if not obj or not obj.Parent then
		return nil
	end
	if not string.find(obj.Name, "Firefly", 1, true) then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function isFieldAllowed(fieldName)
	if not fieldName or not fields.List()[fieldName] then
		return false
	end
	if not fieldSafetyCheck(fieldName) then
		return false
	end
	local bl = configState.fireflies_fields_bl
	if type(bl) == "table" and bl[fieldName] then
		return false
	end
	return true
end

local function isAborted()
	return not sessionState.Active
		or not configState.autofarm
		or not configState.fireflies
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

local function getFirefliesByField()
	local folder = workspace:FindFirstChild("NPCBees")
	if not folder then
		return {}
	end
	local byField = {}
	for _, child in ipairs(folder:GetChildren()) do
		local part = getFireflyPart(child)
		if not part then
			continue
		end
		local fieldName = fields.Find(part.Position)
		if not isFieldAllowed(fieldName) then
			continue
		end
		local bucket = byField[fieldName]
		if not bucket then
			bucket = {}
			byField[fieldName] = bucket
		end
		table.insert(bucket, part)
	end
	return byField
end

local function pickBestField(byField)
	local root = sessionState.Root
	local rootPos = if root then root.Position else nil
	local bestField = nil
	local bestScore = -math.huge

	for fieldName, list in pairs(byField) do
		local count = #list
		if count <= 0 then
			continue
		end
		local dist = 0
		if rootPos and list[1] then
			dist = (list[1].Position - rootPos).Magnitude
		end
		local score = count * 50 - dist * 0.1
		if score > bestScore then
			bestScore = score
			bestField = fieldName
		end
	end

	return bestField
end

local function pickNearestFirefly(list, rootPos, fieldY)
	local bestPart = nil
	local bestDistSq = math.huge
	local maxY = if fieldY then fieldY + 14 else math.huge

	for _, part in ipairs(list) do
		if not part or not part.Parent then
			continue
		end
		local pos = part.Position
		if pos.Y > maxY then
			continue
		end
		local dx = pos.X - rootPos.X
		local dz = pos.Z - rootPos.Z
		local dSq = dx * dx + dz * dz
		if dSq < bestDistSq then
			bestDistSq = dSq
			bestPart = part
		end
	end

	return bestPart
end

local function chaseSingleFirefly(part, fieldY)
	local hum = sessionState.Humanoid
	local root = sessionState.Root
	if not hum or not root or not part or not part.Parent then
		return false
	end

	local startPos = part.Position
	local deadline = os.clock() + 3.5
	local lastMoveTo = 0

	while os.clock() < deadline and not isAborted() do
		if not part.Parent then
			return true
		end
		local fPos = part.Position
		-- If firefly flew away or hopped far from where we started chasing, it's been chased
		if fieldY and fPos.Y > fieldY + 15 then
			return true
		end
		local movedSq = (fPos.X - startPos.X) ^ 2 + (fPos.Z - startPos.Z) ^ 2
		if movedSq > 100 then
			return true
		end

		local rootPos = root.Position
		local dx = fPos.X - rootPos.X
		local dz = fPos.Z - rootPos.Z
		if dx * dx + dz * dz <= 9 then
			-- Reached firefly; hold briefly for server touch registration
			task.wait(0.12)
			return true
		end

		local now = os.clock()
		if now - lastMoveTo >= 0.2 then
			hum:MoveTo(Vector3.new(fPos.X, rootPos.Y, fPos.Z))
			lastMoveTo = now
		end

		preRender:Wait()
	end

	return false
end

-- Wake up immediately when Fireflies spawn in workspace.NPCBees
local npcBees = workspace:FindFirstChild("NPCBees")
if npcBees then
	connections.Add("fireflies_spawn", npcBees.ChildAdded:Connect(function(child)
		if configState.fireflies and string.find(child.Name, "Firefly", 1, true) then
			tasks.Cancel("fireflies", true, sessionState.Task1, "Cancelled", true)
		end
	end))
end

tasks.Add("fireflies", function()
	if not configState.fireflies then
		return true
	end

	local byField = getFirefliesByField()
	local targetField = pickBestField(byField)
	if not targetField then
		return true
	end

	local console = sessionState.Console
	if console then
		console.Log(`Fireflies detected in {targetField}`)
		console.Status(true, `Chasing Fireflies ({targetField})`)
	end

	local prevFieldName = sessionState.FarmingFieldName or sessionState.FieldName
	fields.Set(targetField, false)

	local fieldPos = sessionState.FieldPosition
	if fieldPos and sessionState.Root and (sessionState.Root.Position - fieldPos).Magnitude > 55 then
		if not movement.Move(fieldPos, targetField) then
			if prevFieldName and prevFieldName ~= targetField then
				fields.Set(prevFieldName, false)
			end
			return false
		end
	end

	local chasedAny = false
	local idleSince = nil

	while not isAborted() do
		local currentByField = getFirefliesByField()
		local list = currentByField[targetField]
		if not list or #list == 0 then
			break
		end

		local root = sessionState.Root
		if not root then
			break
		end

		local targetPart = pickNearestFirefly(list, root.Position, fieldPos and fieldPos.Y)
		if targetPart then
			idleSince = nil
			if console then
				console.Status(true, `Chasing Fireflies ({#list} in {targetField})`)
			end
			if chaseSingleFirefly(targetPart, fieldPos and fieldPos.Y) then
				chasedAny = true
			end
		else
			-- Fireflies are currently flying high in the air; wait briefly or loot
			idleSince = idleSince or os.clock()
			if os.clock() - idleSince > 5 then
				break
			end
			if configState.fireflies_loot and chasedAny then
				lootHelper(targetField, 0.4, 2)
			else
				task.wait(0.2)
			end
		end
	end

	stopCharacter()

	if chasedAny and configState.fireflies_loot and not isAborted() then
		if console then
			console.Status(true, `Fireflies: Collecting loot ({targetField})`)
		end
		lootHelper(targetField, 2.0, 10)
	end

	if prevFieldName and prevFieldName ~= targetField then
		fields.Set(prevFieldName, false)
	end

	return true
end)

local function syncFireflies(enabled)
	tasks.Cancel("fireflies", enabled == true, sessionState.Task1, "Cancelled", true)
end

syncFireflies(configState.fireflies)
config.OnChange("fireflies", syncFireflies)

return nil
