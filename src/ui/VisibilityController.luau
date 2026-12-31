-- @module VisibilityController: Manages conditional visibility and animated height transitions for UI containers
local config = Modules.ConfigManager()
local TweenService = Modules.Services().TweenService
local theme = Modules.UiTheme()

local trackedContainers = setmetatable({}, { __mode = "k" })

local function setVisible(guiObject, visible, animate)
	local parent = guiObject.Parent
	local updateTracked = if parent then trackedContainers[parent] else nil

	if updateTracked then
		updateTracked(guiObject, visible, animate)
	else
		guiObject.Visible = visible
	end
end

local function bindVisibility(guiObject, condition, onChanged)
	if not condition then
		return
	end

	local conditionId = condition.Id
	local targetValue = if condition.Value ~= nil then condition.Value else true

	local function applyState(isVisible, animate)
		if onChanged then
			onChanged(isVisible)
		else
			setVisible(guiObject, isVisible, animate)
		end
	end

	if type(conditionId) == "boolean" then
		applyState(conditionId == targetValue, false)
	else
		applyState(config.Values[conditionId] == targetValue, false)
		guiObject.Destroying:Once(config.Subscribe(conditionId, function(value)
			applyState(value == targetValue, true)
		end))
	end
end

local function trackContainer(container, onLayoutChanged)
	local pendingEntries = {}

	local function cancelAnimation(entry)
		local animation = entry.Animation
		entry.Animation = nil

		if animation then
			animation.Tween:Cancel()
			animation.Tween:Destroy()
		end
	end

	local function finishTransition(child)
		local entry = pendingEntries[child]
		if not entry then
			return
		end

		pendingEntries[child] = nil
		cancelAnimation(entry)

		child.ClipsDescendants = entry.Clipped
		child.Size = entry.Size
		child.Visible = entry.Visible
	end

	trackedContainers[container] = function(child, visible, animate)
		local entry = pendingEntries[child]

		if not animate then
			if entry then
				entry.Visible = visible
				finishTransition(child)
			elseif child.Visible ~= visible then
				child.Visible = visible
			else
				return
			end
		elseif entry then
			if entry.Visible == visible then
				return
			end

			entry.Visible = visible
		elseif child.Visible ~= visible then
			pendingEntries[child] = {
				Visible = visible,
				Size = child.Size,
				Clipped = child.ClipsDescendants,
			}
		else
			return
		end

		onLayoutChanged()
	end

	local function getTargetHeight(child)
		local entry = pendingEntries[child]

		return if entry
			then if entry.Visible then entry.Size.Y.Offset else nil
			else if child.Visible then child.Size.Y.Offset else nil
	end

	local function applyPending(animate)
		for child, entry in pendingEntries do
			if not animate or child.Parent ~= container then
				finishTransition(child)
				continue
			end

			local targetVisible = entry.Visible
			local animation = entry.Animation
			local currentVisible = if animation then animation.Visible else child.Visible

			if currentVisible == targetVisible then
				if not animation then
					finishTransition(child)
				end
				continue
			end

			cancelAnimation(entry)
			local collapsedSize = UDim2.new(entry.Size.X.Scale, entry.Size.X.Offset, 0, 0)
			child.ClipsDescendants = true

			if not child.Visible then
				child.Size = collapsedSize
				child.Visible = true
			end

			local tween = TweenService:Create(child, theme.LayoutTween, {
				Size = if targetVisible then entry.Size else collapsedSize,
			})

			tween.Completed:Once(function()
				local activeAnimation = entry.Animation

				if activeAnimation and activeAnimation.Tween == tween and entry.Visible == targetVisible then
					entry.Animation = nil
					tween:Destroy()
					finishTransition(child)
				end
			end)

			entry.Animation = { Tween = tween, Visible = targetVisible }
			tween:Play()
		end
	end

	container.ChildAdded:Connect(onLayoutChanged)
	container.ChildRemoved:Connect(function(child)
		if child:IsA("GuiObject") then
			finishTransition(child)
		end

		onLayoutChanged()
	end)

	container.Destroying:Once(function()
		trackedContainers[container] = nil
		applyPending(false)
	end)

	return {
		GetTargetHeight = getTargetHeight,
		ApplyPending = applyPending,
		FinishTransition = finishTransition,
	}
end

return {
	Bind = bindVisibility,
	Track = trackContainer,
	SetVisible = setVisible,
}
