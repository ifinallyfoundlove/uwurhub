-- @module PlanterDeployer: Validates planter capacity and plants planters in target fields
local waitWhile = Modules.Services().WaitWhile
local moveTo = Modules.MovementController().Move

local farmEngine = Modules.SessionState()
local context = farmEngine.Context

local gameApi = Modules.GameBridge()
local planterTypes = gameApi.PlanterTypes

local retryAt = Modules.PlanterManager().RetryAt
local fieldUtils = Modules.Fields()

local function canPlant()
	return not context.Cancelled and #gameApi.GetPlanters() < 3 and os.clock() >= (retryAt.Plant or 0)
end

local function isPlanterActive(planterType)
	for _, planter in gameApi.GetPlanters() do
		if planter.Type == planterType then
			return true
		end
	end

	return false
end

local function plant(planterType, fieldName, reason)
	local fieldZone = workspace.FlowerZones:FindFirstChild(fieldName)
	local targetPos = fieldZone.Position

	if fieldName == "Coconut Field" then
		targetPos += Vector3.new(0, 0, -10)
	end

	local console = farmEngine.Console
	local displayName = planterTypes[planterType].DisplayName
	console.Status(nil, "Planting", displayName, "in", fieldName, if reason then `({reason})` else "")
	moveTo(targetPos, fieldName)

	if not context.Cancelled and fieldUtils.Find(farmEngine.Root.Position) == fieldName then
		gameApi.Event.PlayerActivesCommand({
			Name = displayName,
		})

		waitWhile(function()
			return not context.Cancelled and not isPlanterActive(planterType)
		end, 10)
	end

	if isPlanterActive(planterType) then
		return true
	elseif not context.Cancelled then
		retryAt.Plant = os.clock() + 60
		retryAt[fieldName] = os.clock() + 300
		console.Warn("Failed to plant", displayName, "in", fieldName)
	end

	return false
end

return {
	CanPlant = canPlant,
	Plant = plant,
}
