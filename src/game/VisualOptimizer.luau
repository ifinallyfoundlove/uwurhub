-- @module VisualOptimizer: Strips textures, particles, and map decorations to improve client performance
local localPlayer = Modules.Services().LocalPlayer
local events = Modules.GameBridge().Events

local config = Modules.ConfigManager()
local state = config.State

local function setHideTextures(enabled)
	if not enabled then
		return
	end

	local honeycombObj = localPlayer:FindFirstChild("Honeycomb")
	local honeycomb = if honeycombObj and honeycombObj:IsA("ObjectValue") then honeycombObj.Value else nil
	local collectibles = workspace:FindFirstChild("Collectibles")
	local particles = workspace.Particles
	local planters = workspace.Planters
	local sprouts = workspace.Sprouts
	local toys = workspace.Toys

	for _, descendant in workspace:GetDescendants() do
		if
			descendant:IsA("BasePart")
			or descendant:IsA("Part")
			or descendant:IsA("WedgePart")
			or descendant:IsA("TrussPart")
			or descendant:IsA("UnionOperation")
			or descendant:IsA("SpawnLocation")
		then
			if descendant.CollisionGroup == "BoostBallBarrier" then
				descendant:Destroy()
			else
				descendant.Material = Enum.Material.Plastic
				descendant.Reflectance = 0
			end
		elseif
			(descendant:IsA("Decal") or descendant:IsA("Texture"))
			and descendant.Texture ~= "rbxassetid://3581259086"
			and not descendant:IsDescendantOf(toys)
			and (not honeycomb or not descendant:IsDescendantOf(honeycomb))
			and (not collectibles or not descendant:IsDescendantOf(collectibles))
			and not descendant:IsDescendantOf(particles)
		then
			descendant:Destroy()
		elseif
			descendant.ClassName == "ParticleEmitter"
			and descendant.Name ~= "PuffshroomSpores"
			and not descendant:IsDescendantOf(particles)
			and not descendant:IsDescendantOf(planters)
			and not descendant:IsDescendantOf(sprouts)
		then
			descendant:Destroy()
		end
	end
end

local function setHideDecorations(enabled)
	if not enabled then
		return
	end

	for _, connection in getconnections(events.LocalAmuletEvent.OnClientEvent) do
		connection:Disable()
	end

	for _, folderName in
		{
			"Amulets",
			"Shell Amulets",
			"Stickbug Amulets",
			"BallArrowFolder",
			"BoostBalls",
			"Campsite",
			"ClassicMinigame",
			"Cubs",
			"Faces",
			"FieldDecos",
			"Frame",
			"Frogs",
			"Goo",
			"Paths",
			"Invisible Walls",
			"Leaderboards",
			"Territories",
			"TheGamesEvent",
			"TheGames_WideBanners",
			"Bee Bear Hive",
			"Noob Bear",
			"OnettNPC",
			"Pro Bear",
			"Top Bear",
			"BuckoAtHQ",
			"RileyAtHQ",
			"Honey",
			"Lion",
		}
	do
		local target = workspace:FindFirstChild(folderName)
		if target then
			target:Destroy()
		end
	end

	local map = workspace:FindFirstChild("Map")
	local fences = if map then map:FindFirstChild("Fences") else nil

	if fences then
		fences:Destroy()
	end

	local hiveDeco = workspace:FindFirstChild("HiveDeco")
	local hiveModels = if hiveDeco then hiveDeco:FindFirstChild("HiveModels") else nil

	if hiveModels then
		hiveModels:Destroy()
	end

	local hivePlatforms = workspace:FindFirstChild("HivePlatforms")
	if hivePlatforms then
		for _, platformGroup in hivePlatforms:GetChildren() do
			for _, child in platformGroup:GetChildren() do
				if child.Name == "Platform" and child:IsA("Part") then
					child.CanCollide = false
				elseif child.Name ~= "Hive" and child.Name ~= "PlayerRef" then
					child:Destroy()
				end
			end
		end
	end

	local decorations = workspace:FindFirstChild("Decorations")
	if decorations then
		local sbNpc = workspace:FindFirstChild("NPCs") and workspace.NPCs:FindFirstChild("Stick Bug")
		local sbPlatform = sbNpc and sbNpc:FindFirstChild("Platform")
		local sbPos = if sbPlatform and sbPlatform:IsA("BasePart")
			then sbPlatform.Position
			else Vector3.new(-128.8, 46.4, 147.4)

		local misc = decorations:FindFirstChild("Misc")
		if misc then
			for _, child in misc:GetChildren() do
				if child.Name == "Mushroom" then
					local pivotPos = if child:IsA("Model")
						then child:GetPivot().Position
						elseif child:IsA("BasePart") then child.Position
						else nil
					if pivotPos and (Vector3.new(pivotPos.X - sbPos.X, 0, pivotPos.Z - sbPos.Z)).Magnitude < 45 then
						-- Preserve Stick Bug's giant mushroom platform
						continue
					end
					child:Destroy()
				elseif
					string.find(child.Name, "Blue Flower", 1, true)
					or child.Name == "Bamboo"
					or child.Name == "Bush"
				then
					child:Destroy()
				end
			end
		end

		for _, decorationName in
			{
				"35ZoneCave",
				"BubbleWandChimney",
				"TreatBooth",
				"Coconut Field",
				"Pepper Patch",
				"Pine Tree",
				"SpiderCave",
				"Petal Shop",
				"JumpGames",
				"PEggMaze",
			}
		do
			local decoration = decorations:FindFirstChild(decorationName)
			if decoration then
				decoration:Destroy()
			end
		end

		for _, child in decorations:GetChildren() do
			local childName = child.Name
			if
				childName == "ShopWord"
				or string.find(childName, "Dandelion", 1, true)
				or string.find(childName, "Clover", 1, true)
				or string.find(childName, "Rose", 1, true)
				or string.find(childName, "Sign", 1, true)
				or string.find(childName, "Glider", 1, true)
			then
				child:Destroy()
			end
		end
	end

	for _, child in workspace:GetChildren() do
		if child:IsA("Part") and child.CollisionGroup == "BoostBallBarrier" then
			child:Destroy()
		end
	end
end

config.OnChange("hide_textures", setHideTextures)
setHideTextures(state.hide_textures)

config.OnChange("hide_decorations", setHideDecorations)
setHideDecorations(state.hide_decorations)
return nil
