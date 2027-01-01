-- @module FollowPlayerTask: Follows a target player and farms in their current field
local env = Modules.SessionState()
local taskScheduler = Modules.TaskQueue()
local fieldManager = Modules.Fields()

local config = Modules.ConfigManager()
local configState = config.State

local Players = Modules.Services().Players
local followState = Modules.SharedState()
local playerActions = Modules.WebSocketStub()

taskScheduler.Add("follow", function(taskCtx)
	if not followState.Field or not followState.Following then
		local targetPlayer = Players:FindFirstChild(configState.follow)
		local character = if targetPlayer and targetPlayer:IsA("Player") then targetPlayer.Character else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local detectedField = if rootPart and rootPart:IsA("BasePart") then fieldManager.Find(rootPart.Position) else nil

		if not targetPlayer then
			followState.Field = nil
		elseif detectedField and detectedField ~= followState.Field and not configState.follow_fields_bl[detectedField] then
			followState.Field = detectedField
		end
	end

	local targetField = followState.Field
	if targetField then
		if not configState.follow_sprinkler_only or env.SprinklersField ~= targetField then
			if targetField ~= env.FieldName then
				fieldManager.Set(targetField, true)
			end

			local console = env.Console
			console.Status(true, "Following player in", targetField)

			return "farm"
		elseif configState.follow_sprinkler_only then
			taskCtx.SkipSprinklers = true
		end
	end

	return true
end)

local function syncFollowTask()
	taskScheduler.Cancel("follow", configState.follow ~= "None", env.Task1, "Cancelled", true)
end

syncFollowTask()
config.OnChange("follow", function()
	followState.Field = nil
	followState.Following = nil

	syncFollowTask()
	playerActions.FollowPlayer()
end)

return nil
