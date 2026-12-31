-- @module ChangelogsPopup: Creates a toggleable popup window displaying versioned changelog entries
local createPopup = Modules.SearchModal()
local changelogEntries = Modules.ChangelogData()

local function addTextLine(parent, text, isHeader)
	local label = Instance.new("TextLabel")
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Font = if isHeader then Enum.Font.GothamBold else Enum.Font.GothamMedium
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = if isHeader then 14 else 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = text
	label.Size = UDim2.new(1, 0, 0, if isHeader then 22 else 17)
	label.Parent = parent
end

local activePopup

return function(context)
	if activePopup then
		activePopup:Destroy()
		activePopup = nil
		return
	end

	local popup = createPopup(context.Screen, context.Main, "Changelogs")
	activePopup = popup.Instance

	local contentBox = popup.Box
	contentBox.TextBox:Destroy()

	for _, entry in changelogEntries do
		addTextLine(contentBox, entry.Version, true)

		for _, change in entry.Changes do
			addTextLine(contentBox, `• {change}`, false)
		end
	end

	popup.Instance.Destroying:Once(function()
		if activePopup == popup.Instance then
			activePopup = nil
		end
	end)
end
