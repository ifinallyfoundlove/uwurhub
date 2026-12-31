-- @module FarmingPrioritiesModal: Modal UI for reordering farming task priorities with sliders
local config = Modules.ConfigManager()
local farmPriorities = Modules.FarmPriorities()

local createHeaderButton = Modules.BarButton()
local createModal = Modules.SearchModal()
local createSlider = Modules.UiSlider()

local activeModal

return function(uiContext)
	if activeModal then
		activeModal:Destroy()
		activeModal = nil
		return
	end

	local modal = createModal(uiContext.Screen, uiContext.Main, "Farming Priorities")
	activeModal = modal.Instance

	local box = modal.Box
	box.TextBox:Destroy()

	local resetButton = createHeaderButton(modal.Bar, "Reset", UDim2.new(1, -155, 0, 3.5))
	resetButton.Activated:Connect(function()
		config.Set("farm_priorities", farmPriorities.Default)
	end)

	local currentOrder = farmPriorities.Parse(config.State.farm_priorities)
	local slidersByTask = {}

	local function syncOrder()
		for rank, taskName in currentOrder do
			local updateEvent = config.GetUpdateEvent(`farm_priorities_{taskName}`)
			slidersByTask[taskName].LayoutOrder = rank

			if updateEvent then
				updateEvent(rank)
			end
		end
	end

	for _, taskInfo in farmPriorities.Tasks do
		local taskName = taskInfo.Name
		local currentRank = table.find(currentOrder, taskName) or 1

		local slider = createSlider(box, taskInfo.Title, `farm_priorities_{taskName}`, 1, #currentOrder, currentRank, function(_, newRank)
			local updatedOrder = table.clone(currentOrder)
			table.remove(updatedOrder, table.find(updatedOrder, taskName))
			table.insert(updatedOrder, newRank, taskName)
			config.Set("farm_priorities", table.concat(updatedOrder, ","))
		end, { Scale = true, Release = true })

		slider.Size = UDim2.new(1, -20, 0, 20)
		slidersByTask[taskName] = slider
	end
	syncOrder()

	local unsubscribe = config.Subscribe("farm_priorities", function(newValue)
		if type(newValue) == "string" then
			currentOrder = farmPriorities.Parse(newValue)
			syncOrder()
		end
	end)

	modal.Instance.Destroying:Once(function()
		activeModal = nil
		unsubscribe()
	end)
end
