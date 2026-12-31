-- @module PlantersTab: UI tab definition for manual, nectar, cycle, and reward planter automation
local ui = Modules.UiSchema()
local fields = Modules.Fields()

local nectarTypes = Modules.NectarTypes()
local allPlanters = Modules.AllPlanters()
local rewardPlanters = Modules.RewardPlanters()

local cyclePlanterOptions = { "None" }
for _, planterName in allPlanters do
	table.insert(cyclePlanterOptions, planterName)
end

local function createFieldDropdown(label, optionId, defaultToDandelion)
	if defaultToDandelion then
		return ui.Dropdown(label, optionId, nil, "Dandelion Field", { Field = true, Width = 250, Values = fields.List })
	end

	return ui.Dropdown(label, optionId, nil, "None", { Field = true, Start = "None", Width = 250, Values = fields.List })
end

local function createManualPlanterFolder(slotIndex)
	local prefix = `planters_manual_planter{slotIndex}_`
	local controls = {
		ui.Switch("Auto Harvest", prefix .. "harvest", false),
		ui.Switch("Auto Plant", prefix .. "plant", false),
	}

	if slotIndex == 1 then
		table.insert(controls, ui.Switch("Farm In Field", "planters_manual_farm_field", false))
	end

	table.insert(controls, ui.Switch("Don't Harvest Smoking", prefix .. "ignore_smoking", false))
	table.insert(
		controls,
		ui.Dropdown("Planter", prefix .. "planter", allPlanters, "Plastic Planter", { Planter = true, Width = 250 })
	)

	for fieldIndex = 1, 4 do
		table.insert(
			controls,
			createFieldDropdown(`Field {fieldIndex}`, prefix .. "field" .. fieldIndex, fieldIndex == 1)
		)
	end

	table.insert(controls, ui.Switch("Harvest At Percentage", prefix .. "harvest_at_percentage", true))
	table.insert(controls, ui.Slider("Harvest At", prefix .. "harvest_at", 1, 100, 100))
	table.insert(controls, ui.Switch("Harvest After Time", prefix .. "harvest_after_time", false))
	table.insert(controls, ui.Slider("Time To Harvest (hours)", prefix .. "time_to_harvest", 1, 16, 4))

	return ui.Folder(`Planter {slotIndex}`, controls, {
		ShowIf = { Id = "planters_method", Value = "Manual" },
	})
end

local function createCycleFolder(cycleIndex)
	local prefix = `planters_cycles_cycle{cycleIndex}_`
	local controls = {
		ui.Switch("Harvest At Percentage", prefix .. "harvest_at_percentage", true),
		ui.Slider("Harvest At", prefix .. "harvest_at", 1, 100, 100),
		ui.Switch("Harvest After Time", prefix .. "harvest_after_time", false),
		ui.Slider("Time To Harvest (hours)", prefix .. "time_to_harvest", 1, 6, 2),
		ui.Switch("Don't Harvest Smoking", prefix .. "ignore_smoking", false),
	}

	for planterSlot = 1, 3 do
		table.insert(controls, ui.Space(5))
		table.insert(controls, ui.Label(`Planter {planterSlot}`))
		table.insert(
			controls,
			ui.Dropdown("Planter", prefix .. "planter" .. planterSlot, cyclePlanterOptions, "None", {
				Planter = true,
				Width = 250,
			})
		)
		table.insert(controls, createFieldDropdown("Field", prefix .. "field" .. planterSlot, true))
	end

	return ui.Folder(`Cycle {cycleIndex}`, controls, {
		ShowIf = { Id = "planters_method", Value = "Cycles" },
	})
end

return ui.Tab("Planters", "rbxassetid://10747362748", {
	ui.Folder("Planters", {
		ui.Switch("Auto Planters", "planters_enabled", false),
		ui.Dropdown("Method", "planters_method", { "Manual", "Nectar", "Cycles" }, "Manual", { Width = 250 }),
	}, { Enabled = true }),

	ui.Folder("Planter Timers", {
		ui.Label("Planter 1: 0?", "planter_timer1"),
		ui.Label("Planter 2: 0?", "planter_timer2"),
		ui.Label("Planter 3: 0?", "planter_timer3"),
	}, { Right = true, Enabled_D = true }),

	ui.Folder(
		"Nectar",
		(function()
			local controls = {
				ui.Switch("Farm In Field", "planters_nectar_farm_field", false),
				ui.Switch("Don't Harvest Smoking", "planters_nectar_ignore_smoking", false),
				ui.Switch("Ignore Field Degradation", "planters_nectar_ignore_field_degradation", true),
				ui.Dropdown("Preset", "planters_nectar_preset", { "Blue", "Red", "White", "Custom" }, "Custom", {
					Width = 250,
				}),
				ui.Dropdown("Allowed Planters", "planters_nectar_allowed_planters", allPlanters, nil, {
					Planter = true,
					Multiple = true,
					Width = 250,
				}),
				ui.Dropdown("Allowed Fields", "planters_nectar_fields_bl", fields.AllFields, nil, {
					Field = true,
					Multiple = true,
					Blacklist = true,
					Width = 250,
				}),
				ui.Switch("Harvest At Percentage", "planters_nectar_harvest_at_percentage", false),
				ui.Slider("Harvest At", "planters_nectar_harvest_at", 1, 100, 100),
				ui.Switch("Harvest After Time", "planters_nectar_harvest_after_time", true),
				ui.Slider("Time To Harvest (hours)", "planters_nectar_time_to_harvest", 1, 6, 2),
			}

			for index, nectarName in nectarTypes do
				local nectarKey = string.lower(nectarName)
				table.insert(controls, ui.Switch(`Farm {nectarName} Nectar`, `planters_nectar_{nectarKey}`, false))
				table.insert(controls, ui.Slider("Priority", `planters_nectar_{nectarKey}_p`, 1, 5, index))
				table.insert(controls, ui.Slider("Minimum (hours)", `planters_nectar_{nectarKey}_min`, 1, 24, 16))
			end

			table.insert(controls, ui.Label("Priority 1 is more important"))
			return controls
		end)(),
		{
			ShowIf = { Id = "planters_method", Value = "Nectar" },
			Enabled_D = true,
		}
	),

	ui.Folder("Monthly Rewards", {
		ui.Label("This is not done yet"),
		ui.Switch("Auto Monthly Rewards", "planters_rewards_enabled", false),
		ui.Switch("Farm Swirled Wax", "planters_rewards_swirled", false),
		ui.Dropdown("Swirled Wax Planters", "planters_rewards_swirled_p", rewardPlanters, nil, {
			Planter = true,
			Multiple = true,
		}),
		ui.Switch("Farm Caustic Wax", "planters_rewards_caustic", false),
		ui.Dropdown("Caustic Wax Planters", "planters_rewards_caustic_p", rewardPlanters, nil, {
			Planter = true,
			Multiple = true,
		}),
		ui.Button("Configure Rewards", "planters_rewards_open"),
		ui.Button("Print Timers", "planters_rewards_print_timers"),
	}, { Right = true, Enabled_D = true }),

	createManualPlanterFolder(1),
	createManualPlanterFolder(2),
	createManualPlanterFolder(3),
	createCycleFolder(1),
	createCycleFolder(2),
	createCycleFolder(3),
	createCycleFolder(4),
	createCycleFolder(5),
})
