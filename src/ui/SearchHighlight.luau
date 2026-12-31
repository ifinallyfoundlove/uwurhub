-- @module SearchHighlight: Briefly highlights a target GUI element with a fading UIStroke border
local tweenService = Modules.Services().TweenService
local uiTheme = Modules.UiTheme()

return function(targetGui)
	local highlightStroke = Instance.new("UIStroke")
	highlightStroke.Name = "SearchHighlight"
	highlightStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	highlightStroke.Color = uiTheme.MainColor()
	highlightStroke.Thickness = 3
	highlightStroke.Parent = targetGui

	task.delay(0.9, function()
		if not highlightStroke.Parent then
			return
		end

		local fadeTween = tweenService:Create(highlightStroke, uiTheme.Tween16, {
			Transparency = 1,
		})

		fadeTween.Completed:Once(function()
			highlightStroke:Destroy()
		end)
		fadeTween:Play()
	end)
end
