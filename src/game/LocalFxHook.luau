-- @module LocalFxHook: Hooks LocalFX client events to track field effects and hide configured particles
local taskManager = Modules.TaskQueue()
local state = Modules.ConfigManager().State
local localPlayer = Modules.Services().LocalPlayer

local runtime = Modules.SessionState()
local context = runtime.Context

local fields = Modules.Fields()
local fieldNames = fields.FieldNames
local findField = fields.Find

local hooks = Modules.TrackedItemsStore()
local hookList = hooks.List
local trackedItems = hooks.Items

local lobPathOk, lobPathModule = pcall(function()
	return require(Modules.Services().ReplicatedStorage.LobPath)
end)

local function predictLobLanding(flight, radius, walls, wallBounces)
	local current = flight
	local totalTime = 0
	local remainingWalls = if type(wallBounces) == "number" and wallBounces >= 1 then math.floor(wallBounces) else 0

	if lobPathOk and type(lobPathModule) == "table" and type(walls) == "table" and remainingWalls > 0 then
		for _ = 1, math.min(remainingWalls, 4) do
			local wallAge = lobPathModule.WallAge(current, walls, radius)
			if not wallAge or wallAge <= 0 or wallAge >= current.TimeFloor then
				break
			end
			local hitPos, hitVel = lobPathModule.Reflect(current, wallAge, walls, radius)
			totalTime += wallAge
			current = lobPathModule.MakeFrom(hitPos, hitVel, current.Gravity, current.FloorY, current.TopY)
		end
	end

	totalTime += current.TimeFloor
	return Vector3.new(current.GoalX, current.TopY, current.GoalZ), totalTime
end

local puffshroomFilter = Modules.PuffshroomFilter()
local enabledTasks = taskManager.EnabledTasks
local cancelTask1 = taskManager.CancelTask1
local cancelTask2 = taskManager.CancelTask2

local showers = trackedItems.Shower
local lobs = trackedItems.Lob
local bubbles = trackedItems.Bubble
local cogSaws = trackedItems.CogSaw
local flames = trackedItems.Flame

local crabCoconuts = trackedItems.CrabCoconut
local comboCoconuts = trackedItems.ComboCoconut
local coconuts = trackedItems.Coconut

local preciseTargets = trackedItems.Precise
local preciseGroup = trackedItems.PreciseGroup

local fieldDataMap = trackedItems.Field
local serverTimeValue = workspace.ServerTime
local clock = os.clock

local events = Modules.GameBridge().Events
local fxConnections = getconnections(events.LocalFX.OnClientEvent)
local localFxCallback = if fxConnections and fxConnections[1] then fxConnections[1].Function else nil
local originalLocalFx
local hiddenParticleTypes = {
	AquaWave = true,
	BeamShot = true,
	BubbleBloatCollect = true,
	CCRocket = true,
	CCRocketCrosshairs = true,
	CCRocketCrosshairsOld = true,
	DiamondDrain = true,
	EggShield = true,
	FallingCoal = true,
	FallingSnowflake = true,
	FieldRectPulses = true,
	GoldenRake = true,
	Gummyball = true,
	GummyStar = true,
	HoneyHammer = true,
	InspireStar = true,
	JellyBeanToss = true,
	KickableCoconut = true,
	KickedComboCoconut = true,
	MechsquitoShot = true,
	OrbExplode = true,
	PartyPopper = true,
	PetalShuriken = true,
	PopStar = true,
	PorcelainDipperAbility = true,
	["Precise Shot"] = true,
	RectPulse = true,
	RingPulse = true,
	ScorchingStar = true,
	SnowballThrow = true,
	SnowflakeBreeze = true,
	SpitBubble = true,
	SpotlightBeam = true,
	StarShowerGuide = true,
	StickerTokenBeam = true,
	SweepArch = true,
	WaterRipple = true,
}

local function shouldHideParticle(category)
	return state.hide_particles and not state.hide_particles_bl[category]
end

local function onLocalFx(fxName, payload)
	if fxName == "FallingStar" or fxName == "BeesmasLightsFallingStar" then
		if payload.Target == localPlayer and state.showers then
			local now = clock()
			showers[payload.Pos] = {
				Start = now,
				End = now + 2,
			}

			enabledTasks.showers = true
			cancelTask2("showers")
		end

		if shouldHideParticle("Showers") then
			return
		end
	elseif fxName == "PluckedPetal" then
		if (state.petals or state.quest_petals) and fieldNames[payload.ZoneName] then
			local fieldData = fieldDataMap[payload.ZoneName]
			fieldData.Petal[payload.GoalPos] = {
				End = clock() + payload.Duration,
				Color = payload.Color,
			}

			enabledTasks.petals = true
			cancelTask2("petals")
		end

		if shouldHideParticle("Petals") then
			return
		end
	elseif fxName == "Lob" then
		if payload.Caught then
			lobs[payload.Caught] = nil
		elseif payload.Bounce then
			local existing = lobs[payload.Bounce]
			if
				state.lobs
				and existing
				and lobPathOk
				and type(lobPathModule) == "table"
				and typeof(payload.Pos) == "Vector3"
				and typeof(payload.Velocity) == "Vector3"
				and type(payload.Gravity) == "number"
			then
				local serverNow = workspace:GetServerTimeNow()
				local startTime = if type(payload.StartTime) == "number" then payload.StartTime else serverNow
				local floorY = if type(payload.FloorY) == "number" then payload.FloorY else existing.FloorY
				local topY = if type(payload.TopY) == "number" then payload.TopY else existing.TopY
				local walls = if type(payload.Walls) == "table" then payload.Walls else existing.Walls
				local wallBounces = if type(payload.WallBounces) == "number" then payload.WallBounces else existing.WallBounces
				local flight = lobPathModule.MakeFrom(payload.Pos, payload.Velocity, payload.Gravity, floorY, topY)
				local landPos, totalFlight = predictLobLanding(flight, existing.Radius, walls, wallBounces)
				local remaining = startTime + totalFlight - serverNow

				if remaining > 0.05 then
					existing.Pos = landPos
					existing.End = clock() + remaining
					existing.FloorY = floorY
					existing.TopY = topY
					existing.Walls = walls
					existing.WallBounces = wallBounces
					existing.Field = nil
					enabledTasks.lobs = true
					cancelTask2("lobs")
				else
					lobs[payload.Bounce] = nil
				end
			else
				lobs[payload.Bounce] = nil
			end
		elseif state.lobs and payload.ID ~= nil and typeof(payload.Start) == "Vector3" and typeof(payload.Goal) == "Vector3" then
			local serverNow = workspace:GetServerTimeNow()
			local startTime = if type(payload.StartTime) == "number" then payload.StartTime else serverNow
			local flightTime = if type(payload.FlightTime) == "number" then payload.FlightTime else 2
			local floorY = if type(payload.FloorY) == "number" then payload.FloorY else (payload.Start.Y - 3)
			local topY = if type(payload.TopY) == "number" then payload.TopY else floorY
			local diameter = if type(payload.Size) == "number" and payload.Size > 0 then payload.Size else (if lobPathOk and lobPathModule.BALL_DIAMETER then lobPathModule.BALL_DIAMETER else 3.85)
			local radius = diameter * 0.5
			local landPos = payload.Goal
			local totalFlight = flightTime

			if lobPathOk and type(lobPathModule) == "table" and type(lobPathModule.Make) == "function" then
				local okFlight, flight = pcall(lobPathModule.Make, payload.Start, payload.Goal, floorY, topY, payload.PeakHeight, flightTime)
				if okFlight and type(flight) == "table" then
					landPos, totalFlight = predictLobLanding(flight, radius, payload.Walls, payload.WallBounces)
				end
			end

			local remaining = startTime + totalFlight - serverNow
			if remaining > 0.05 then
				lobs[payload.ID] = {
					End = clock() + remaining,
					Icon = payload.Icon,
					IconColor = payload.IconColor,
					Pos = landPos,
					FloorY = floorY,
					TopY = topY,
					Radius = radius,
					Walls = payload.Walls,
					WallBounces = payload.WallBounces,
				}

				enabledTasks.lobs = true
				cancelTask2("lobs")
			end
		end

		if shouldHideParticle("Lobs") then
			return
		end
	elseif fxName == "Bubble" then
		local action = payload.Action or "Spawn"

		if action == "Pop" then
			bubbles[payload.ID] = nil
		elseif action == "TurnGold" then
			local bubble = bubbles[payload.ID]
			if bubble then
				bubble.Gold = true
			end
		elseif
			action == "Spawn"
			and (state.bubbles or state.pop_star or state.face_bubbles or state.face_gbubbles)
		then
			bubbles[payload.ID] = {
				Position = payload.Pos,
				Gold = payload.Gold,
				End = clock() + (payload.Dur or 4),
			}

			enabledTasks.bubbles = true
			cancelTask2("bubbles")
		end

		if shouldHideParticle("Bubbles") then
			return
		end
	elseif fxName == "CogSawProjectile" then
		local cogSaw = {
			Start = payload.Pos1,
			EndPos = payload.Pos2,
			End = clock() + (payload.EndTime - serverTimeValue.Value),
		}

		cogSaws[cogSaw] = true
		local task1 = runtime.Task1

		if runtime.Status == "farm" and task1 and task1.Name == "rbc" then
			context.Cancelled2 = true
		end
	elseif fxName == "FallingCoconut" then
		local radius = payload.Radius

		if payload.Target == localPlayer or payload.Combo then
			if radius == 20 then
				crabCoconuts[payload.Pos] = {
					Start = clock(),
					End = clock() + payload.FallDuration,
				}

				if runtime.Status == "farm" then
					context.Cancelled2 = true
				end
			elseif radius == 13 and payload.Friendly then
				if payload.Points and state.combo then
					comboCoconuts[payload.Pos] = {
						End = clock() + payload.Dur,
						Points = payload.Points,
					}

					enabledTasks.combo = true
					if state.combo_field then
						enabledTasks.combo_field = true
						cancelTask1("combo_field")
					else
						cancelTask2("combo")
					end
				elseif state.coconuts or state.convert_coconut_stand then
					coconuts[payload.Pos] = {
						Start = clock(),
						End = clock() + payload.Dur,
					}

					enabledTasks.coconuts = true
					cancelTask2("coconuts")
				end
			end
		end

		if radius ~= 20 and shouldHideParticle(payload.Combo and "Combo Coconuts" or "Coconuts") then
			return
		end
	elseif fxName == "PrecisionPopUp" then
		if payload.Player ~= localPlayer or shouldHideParticle("Precise Targets") then
			return
		end
	elseif fxName == "LocalTargetPracticeBeam" then
		local action = payload.Action

		if action == "Make" then
			if
				payload.Player == localPlayer
				and (
					state.precise
					or state.precise_mark
					or state.convert_precise_stand
					or state.xflame
				)
			then
				local pos = payload.Pos
				local fieldName = findField(pos)

				if fieldName then
					local targetId = payload.ID
					preciseGroup[targetId] = payload.FEID

					preciseTargets[targetId] = {
						Field = fieldName,
						Position = pos,
						End = clock() + 2.5,
						Mark = payload.Mark,
					}

					enabledTasks.precise = true
					enabledTasks.precise_avoid = true
					enabledTasks.precise_maintain = true
					cancelTask2("precise_avoid")
				end
			end

			if payload.Player ~= localPlayer or shouldHideParticle("Precise Targets") then
				return
			end
		elseif action == "Touch" then
			local preciseTarget = preciseTargets[payload.ID]
			if preciseTarget then
				preciseTarget.Touched = true
			end

			if shouldHideParticle("Precise Targets") then
				return
			end
		elseif action == "TurnPurple" and shouldHideParticle("Precise Targets") then
			return
		end
	elseif fxName == "LocalFlames" then
		if payload.PID == localPlayer.UserId and (state.flames or state.scorching or state.face_fires) then
			local pos = payload.P
			local flame = flames[pos]
			local endTime = clock() + math.min(payload.T, 12)

			if not flame then
				flames[pos] = {
					Active = true,
					Position = pos,
					Dark = payload.D,
					Start = clock(),
					End = endTime,
				}

				enabledTasks.flames = true
				if state.scorching then
					cancelTask2("xflame")
				end
				cancelTask2("flames")
			else
				flame.Active = true
				if not flame.Dark and payload.D then
					flame.Start = clock()
				end
				flame.Dark = payload.D
				flame.End = endTime
			end
		end

		if shouldHideParticle("Flames") then
			return
		end
	elseif
		fxName == "PuffshroomSporeThrow"
		and (state.puffs_enabled or state.quest_enabled and state.quest_puffs)
	then
		local startPos, endPos = payload.Start, payload.End

		for _, puffshroom in trackedItems.Puffshroom do
			if puffshroom.Pos.X ~= startPos.X or puffshroom.Pos.Z ~= startPos.Z then
				continue
			end

			local fieldName = findField(endPos)
			if fieldName and puffshroomFilter.IsAllowed(puffshroom) and puffshroomFilter.IsFieldAllowed(fieldName) then
				local flightDuration = math.pow((endPos - startPos).Magnitude, 0.7) / 6 + 0.2

				trackedItems.PuffshroomSpore[endPos] = {
					End = clock() + flightDuration,
					Field = fieldName,
				}

				enabledTasks.puffshrooms = true
				cancelTask1("puffshrooms")
			end

			break
		end
	elseif fxName == "MythicMeteor" then

	elseif fxName == "Triangulate" then
		if shouldHideParticle("Triangulate") then
			return
		end
	elseif fxName == "StarSaw" then
		if shouldHideParticle("Star Saw") then
			return
		end
	elseif hiddenParticleTypes[fxName] and state.hide_particles then
		return
	end

	return originalLocalFx(fxName, payload)
end

if localFxCallback then
	originalLocalFx = hookfunction(localFxCallback, newcclosure(onLocalFx))
	hookList[localFxCallback] = true
end
return nil
