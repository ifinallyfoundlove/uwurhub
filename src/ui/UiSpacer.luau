-- @module UiSpacer: Inserts a transparent vertical spacer frame into a UI container
local spacerTemplate

return function(parentContainer, height)
	if not spacerTemplate then
		local template = Instance.new("Frame")
		spacerTemplate = template

		template.BackgroundTransparency = 1
		template.Size = UDim2.new(1, 0, 0, 20)
	end

	local spacer = spacerTemplate:Clone()
	if height then
		spacer.Size = UDim2.new(1, 0, 0, height)
	end

	spacer.Parent = parentContainer
	return spacer
end
