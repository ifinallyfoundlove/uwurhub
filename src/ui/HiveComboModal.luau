-- @module HiveComboModal: Interactive 5x10 staggered hex-grid modal for choosing a Hive Combo anchor and previewing costs
local config = Modules.ConfigManager()
local configState = config.State

local createModal = Modules.SearchModal()
local createHeaderButton = Modules.BarButton()
local solver = Modules.HiveComboSolver()
local comboData = Modules.HiveComboData()

local activeModal

local RARITY_COLORS = {
	Common = Color3.fromRGB(92, 92, 98),
	Rare = Color3.fromRGB(72, 114, 152),
	Epic = Color3.fromRGB(168, 134, 54),
	Legendary = Color3.fromRGB(62, 166, 174),
	Mythic = Color3.fromRGB(142, 86, 186),
	Event = Color3.fromRGB(96, 168, 92),
}

local COLOR_LOCKED = Color3.fromRGB(28, 28, 34)
local COLOR_EMPTY = Color3.fromRGB(45, 45, 54)
local COLOR_WHITE_ROLL = Color3.fromRGB(230, 232, 240)
local COLOR_PURPLE_SWAP = Color3.fromRGB(168, 102, 235)
local COLOR_ANCHOR_STROKE = Color3.fromRGB(255, 212, 66)
local COLOR_GIFTED_STROKE = Color3.fromRGB(255, 236, 138)

local function getOptions()
	return {
		UseRoyalJelly = configState.hive_combos_rj == true,
		UseSlotSwapper = configState.hive_combos_swapper == true,
		AllowLegendaryRJ = configState.hive_combos_legendary == true,
		AllowRollGifted = configState.hive_combos_roll_gifted == true,
		AllowRollMythic = false,
	}
end

local function formatNumber(n)
	n = math.floor(tonumber(n) or 0)
	if n >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	elseif n >= 1000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(n)
end

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local modal = createModal(uiContext.Screen, uiContext.Main, "Hive Combos — Choose Place (5x10)")
	activeModal = modal.Instance

	local box = modal.Box
	if box:FindFirstChild("TextBox") then
		box.TextBox:Destroy()
	end

	-- Status header label
	local headerLabel = Instance.new("TextLabel")
	headerLabel.Name = "HeaderInfo"
	headerLabel.BackgroundTransparency = 1
	headerLabel.Font = Enum.Font.GothamBold
	headerLabel.TextSize = 13
	headerLabel.TextColor3 = Color3.fromRGB(235, 236, 242)
	headerLabel.TextXAlignment = Enum.TextXAlignment.Left
	headerLabel.Size = UDim2.new(1, -16, 0, 20)
	headerLabel.LayoutOrder = 1
	headerLabel.Parent = box

	-- Legend row
	local legendLabel = Instance.new("TextLabel")
	legendLabel.Name = "Legend"
	legendLabel.BackgroundTransparency = 1
	legendLabel.Font = Enum.Font.GothamMedium
	legendLabel.TextSize = 11
	legendLabel.TextColor3 = Color3.fromRGB(185, 188, 200)
	legendLabel.TextXAlignment = Enum.TextXAlignment.Left
	legendLabel.TextWrapped = true
	legendLabel.Text = "Gold border = Anchor | White = Rolled (RJ) | Purple = Borrowed & Returned (Slot-Swapper)"
	legendLabel.Size = UDim2.new(1, -16, 0, 26)
	legendLabel.LayoutOrder = 2
	legendLabel.Parent = box

	-- 5x10 Staggered Hex Grid Container
	local cellW, cellH = 54, 28
	local gapX, gapY = 4, 3
	local stepX = cellW + gapX
	local stepY = cellH + gapY
	local gridW = 5 * stepX
	local gridH = math.ceil(10.5 * stepY) + 6

	local gridContainer = Instance.new("Frame")
	gridContainer.Name = "HiveGrid"
	gridContainer.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
	gridContainer.BorderSizePixel = 0
	gridContainer.Size = UDim2.new(0, gridW + 12, 0, gridH + 12)
	gridContainer.LayoutOrder = 3
	gridContainer.Parent = box

	local gridCorner = Instance.new("UICorner")
	gridCorner.CornerRadius = UDim.new(0, 8)
	gridCorner.Parent = gridContainer

	-- Cost Preview Box
	local previewLabel = Instance.new("TextLabel")
	previewLabel.Name = "CostPreview"
	previewLabel.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
	previewLabel.BorderSizePixel = 0
	previewLabel.Font = Enum.Font.GothamMedium
	previewLabel.TextSize = 12
	previewLabel.TextColor3 = Color3.fromRGB(232, 234, 240)
	previewLabel.TextXAlignment = Enum.TextXAlignment.Left
	previewLabel.TextYAlignment = Enum.TextYAlignment.Top
	previewLabel.TextWrapped = true
	previewLabel.AutomaticSize = Enum.AutomaticSize.Y
	previewLabel.Size = UDim2.new(1, -16, 0, 80)
	previewLabel.LayoutOrder = 4
	previewLabel.Parent = box

	local previewPad = Instance.new("UIPadding")
	previewPad.PaddingLeft = UDim.new(0, 8)
	previewPad.PaddingRight = UDim.new(0, 8)
	previewPad.PaddingTop = UDim.new(0, 6)
	previewPad.PaddingBottom = UDim.new(0, 6)
	previewPad.Parent = previewLabel

	local previewCorner = Instance.new("UICorner")
	previewCorner.CornerRadius = UDim.new(0, 6)
	previewCorner.Parent = previewLabel

	local cellButtons = {}
	local refreshGrid

	for col = 1, 5 do
		for row = 1, 10 do
			local btn = Instance.new("TextButton")
			btn.Name = `Cell_{col}_{row}`
			btn.AutoButtonColor = false
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 10
			btn.TextTruncate = Enum.TextTruncate.AtEnd
			btn.Size = UDim2.new(0, cellW, 0, cellH)
			local yOffset = (10 - row + (if col % 2 == 0 then 0 else 0.5)) * stepY
			btn.Position = UDim2.new(0, 6 + (col - 1) * stepX, 0, 6 + math.floor(yOffset))
			btn.Parent = gridContainer

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 6)
			corner.Parent = btn

			local stroke = Instance.new("UIStroke")
			stroke.Name = "Stroke"
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Thickness = 1
			stroke.Color = Color3.fromRGB(52, 52, 64)
			stroke.Parent = btn

			btn.Activated:Connect(function()
				local snap = solver.GetHiveSnapshot()
				if not snap or not solver.IsCellUnlocked(col, row, snap.UnlockedCells) then
					return
				end
				config.Set("hive_combos_col", col)
				config.Set("hive_combos_row", row)
				refreshGrid()
			end)

			cellButtons[solver.CellKey(col, row)] = btn
		end
	end

	refreshGrid = function()
		local snap = solver.GetHiveSnapshot()
		if not snap then
			headerLabel.Text = "Claim a hive first to view your 5x10 grid."
			previewLabel.Text = "No hive data available."
			return
		end

		headerLabel.Text = `Discovered: {snap.DiscoveredCount}/{snap.TotalCombos}  |  RJ: {formatNumber(snap.OwnedRJ)}  |  Slot-Swappers: {snap.OwnedSwappers}`

		local anchorCol = tonumber(configState.hive_combos_col) or 1
		local anchorRow = tonumber(configState.hive_combos_row) or 1
		local eval = solver.EvaluateAnchor(anchorCol, anchorRow, getOptions())

		for col = 1, 5 do
			for row = 1, 10 do
				local k = solver.CellKey(col, row)
				local btn = cellButtons[k]
				local stroke = btn:FindFirstChild("Stroke")
				local unlocked = solver.IsCellUnlocked(col, row, snap.UnlockedCells)
				local cell = snap.Cells[k]
				local isAnchor = col == anchorCol and row == anchorRow

				if not unlocked then
					btn.BackgroundColor3 = COLOR_LOCKED
					btn.TextColor3 = Color3.fromRGB(90, 90, 102)
					btn.Text = "Locked"
					if stroke then
						stroke.Thickness = 1
						stroke.Color = Color3.fromRGB(40, 40, 48)
					end
				elseif not cell then
					btn.BackgroundColor3 = COLOR_EMPTY
					btn.TextColor3 = Color3.fromRGB(150, 152, 164)
					btn.Text = `{col},{row}`
					if stroke then
						stroke.Thickness = if isAnchor then 2 else 1
						stroke.Color = if isAnchor then COLOR_ANCHOR_STROKE else Color3.fromRGB(64, 64, 76)
					end
				else
					local isWhite = eval and eval.WhiteCells[k] == true
					local isPurple = eval and eval.PurpleCells[k] == true
					local gifted = solver.IsBeeGifted(cell)
					local rarity = comboData.BeeRarity[cell.Type] or "Rare"

					if isWhite then
						btn.BackgroundColor3 = COLOR_WHITE_ROLL
						btn.TextColor3 = Color3.fromRGB(20, 22, 28)
					elseif isPurple then
						btn.BackgroundColor3 = COLOR_PURPLE_SWAP
						btn.TextColor3 = Color3.fromRGB(255, 255, 255)
					else
						btn.BackgroundColor3 = RARITY_COLORS[rarity] or COLOR_EMPTY
						btn.TextColor3 = Color3.fromRGB(245, 246, 250)
					end

					btn.Text = (if gifted then "*" else "") .. tostring(cell.Type)
					if stroke then
						if isAnchor then
							stroke.Thickness = 2.5
							stroke.Color = COLOR_ANCHOR_STROKE
						elseif gifted then
							stroke.Thickness = 1.5
							stroke.Color = COLOR_GIFTED_STROKE
						else
							stroke.Thickness = 1
							stroke.Color = Color3.fromRGB(52, 52, 64)
						end
					end
				end
			end
		end

		if not eval or eval.TotalCombos == 0 then
			previewLabel.Text = `Anchor ({anchorCol}, {anchorRow}): No unlockable undiscovered combos with current settings.\nTry another cell or enable Use Royal Jelly / Use Slot-Swappers.`
			return
		end

		local lines = {
			`Anchor: Col {anchorCol}, Row {anchorRow}`,
			`Combos to unlock: {eval.TotalCombos} (Plain: {eval.PlainCombos}, Gifted-req: {eval.GiftedCombos})`,
			`White (rolled): {eval.RolledBees} bees (Gifted: {eval.RolledGifted}, Mythic: {eval.RolledMythic}) | Est. RJ: ~{formatNumber(eval.TotalEstRJ)}`,
			`Purple (Slot-Swapper): {eval.BorrowedBees} bees borrowed & returned | Swappers needed: {eval.TotalSwappers} (Owned: {eval.OwnedSwappers})`,
		}

		local sample = {}
		for i = 1, math.min(5, #eval.Plans) do
			local p = eval.Plans[i]
			table.insert(sample, `{p.Combo.Name} ({p.Combo.Reward})`)
		end
		if #sample > 0 then
			table.insert(lines, "Next up: " .. table.concat(sample, ", "))
		end

		previewLabel.Text = table.concat(lines, "\n")
	end

	local refreshBtn = createHeaderButton(modal.Bar, "Refresh", UDim2.new(1, -155, 0, 3.5))
	refreshBtn.Activated:Connect(refreshGrid)

	local unsubs = {
		config.Subscribe("hive_combos_col", refreshGrid),
		config.Subscribe("hive_combos_row", refreshGrid),
		config.Subscribe("hive_combos_rj", refreshGrid),
		config.Subscribe("hive_combos_swapper", refreshGrid),
		config.Subscribe("hive_combos_legendary", refreshGrid),
		config.Subscribe("hive_combos_roll_gifted", refreshGrid),
	}

	refreshGrid()

	modal.Instance.Destroying:Once(function()
		activeModal = nil
		for _, unsub in ipairs(unsubs) do
			if unsub then
				unsub()
			end
		end
	end)
end
