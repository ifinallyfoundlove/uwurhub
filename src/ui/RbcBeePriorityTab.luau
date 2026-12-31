-- @module RbcBeePriorityTab: Modal schema for configuring bee selection priority during Robo Bear Challenge
local ui = Modules.UiSchema()

local beeList = {
	"Digital Bee",
	"Precise Bee",
	"Spicy Bee",
	"Tadpole Bee",
	"Buoyant Bee",
	"Fuzzy Bee",
	"Vector Bee",
	"Bear Bee",
	"Gummy Bee",
	"Vicious Bee",
	"Festive Bee",
	"Tabby Bee",
	"Photon Bee",
	"Crimson Bee",
	"Cobalt Bee",
}

local folders = {}
local maxPriority = #beeList

for index, beeName in beeList do
	local key = "rbc_bee_" .. string.lower((beeName:gsub("%s+", "_")))
	table.insert(folders, ui.Folder(beeName, {
		ui.Switch("Prioritize", key, true),
		ui.Slider("Priority", key .. "_prio", 1, maxPriority, index, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = key },
		}),
	}))
end

return ui.Tab("RBC Bee Priority", "", folders)
