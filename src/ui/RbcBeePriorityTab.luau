-- @module RbcBeePriorityTab: Modal schema for configuring priority for all 46 bees during Robo Bear Challenge
local ui = Modules.UiSchema()

local beeList = {
	{ Name = "Digital Bee", Rarity = "Event" },
	{ Name = "Precise Bee", Rarity = "Mythic" },
	{ Name = "Spicy Bee", Rarity = "Mythic" },
	{ Name = "Tadpole Bee", Rarity = "Mythic" },
	{ Name = "Buoyant Bee", Rarity = "Mythic" },
	{ Name = "Fuzzy Bee", Rarity = "Mythic" },
	{ Name = "Vector Bee", Rarity = "Mythic" },
	{ Name = "Bear Bee", Rarity = "Event" },
	{ Name = "Gummy Bee", Rarity = "Event" },
	{ Name = "Vicious Bee", Rarity = "Event" },
	{ Name = "Festive Bee", Rarity = "Event" },
	{ Name = "Tabby Bee", Rarity = "Event" },
	{ Name = "Photon Bee", Rarity = "Event" },
	{ Name = "Crimson Bee", Rarity = "Event" },
	{ Name = "Cobalt Bee", Rarity = "Event" },
	{ Name = "Puppy Bee", Rarity = "Event" },
	{ Name = "Windy Bee", Rarity = "Event" },
	{ Name = "Baby Bee", Rarity = "Legendary" },
	{ Name = "Carpenter Bee", Rarity = "Legendary" },
	{ Name = "Demon Bee", Rarity = "Legendary" },
	{ Name = "Diamond Bee", Rarity = "Legendary" },
	{ Name = "Lion Bee", Rarity = "Legendary" },
	{ Name = "Music Bee", Rarity = "Legendary" },
	{ Name = "Ninja Bee", Rarity = "Legendary" },
	{ Name = "Shy Bee", Rarity = "Legendary" },
	{ Name = "Bubble Bee", Rarity = "Epic" },
	{ Name = "Bucko Bee", Rarity = "Epic" },
	{ Name = "Commander Bee", Rarity = "Epic" },
	{ Name = "Demo Bee", Rarity = "Epic" },
	{ Name = "Exhausted Bee", Rarity = "Epic" },
	{ Name = "Fire Bee", Rarity = "Epic" },
	{ Name = "Frosty Bee", Rarity = "Epic" },
	{ Name = "Honey Bee", Rarity = "Epic" },
	{ Name = "Rage Bee", Rarity = "Epic" },
	{ Name = "Riley Bee", Rarity = "Epic" },
	{ Name = "Shocked Bee", Rarity = "Epic" },
	{ Name = "Bomber Bee", Rarity = "Rare" },
	{ Name = "Brave Bee", Rarity = "Rare" },
	{ Name = "Bumble Bee", Rarity = "Rare" },
	{ Name = "Cool Bee", Rarity = "Rare" },
	{ Name = "Hasty Bee", Rarity = "Rare" },
	{ Name = "Looker Bee", Rarity = "Rare" },
	{ Name = "Rad Bee", Rarity = "Rare" },
	{ Name = "Rascal Bee", Rarity = "Rare" },
	{ Name = "Stubborn Bee", Rarity = "Rare" },
	{ Name = "Basic Bee", Rarity = "Common" },
}

local folders = {
	ui.Folder("General", {
		ui.Switch("Prefer Gifted Bees (Tie-Break)", "rbc_bee_prefer_gifted", true),
	}),
}
local maxPriority = #beeList

for index, bee in beeList do
	local key = "rbc_bee_" .. string.lower((bee.Name:gsub("%s+", "_")))
	table.insert(folders, ui.Folder(bee.Name .. " (" .. bee.Rarity .. ")", {
		ui.Switch("Prioritize", key, true),
		ui.Slider("Priority", key .. "_prio", 1, maxPriority, index, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = key },
		}),
	}))
end

return ui.Tab("RBC Bee Priority", "", folders)
