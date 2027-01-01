-- @module RbcUpgradesTab: Modal schema for configuring all 73 Robo Bear Challenge upgrades (Buy, Priority, Max Level)
local ui = Modules.UiSchema()

local upgrades = {
	{ Name = "Bluetooth", Slug = "bluetooth", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Boosts Blue Bee Attack and Blue Pollen." },
	{ Name = "Bruteforce", Slug = "bruteforce", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Boosts Super-Crit Chance and Red Pollen." },
	{ Name = "Codec", Slug = "codec", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Boosts Instant Conversion by lowering Bee Attack." },
	{ Name = "Corrupt", Slug = "corrupt", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Increases Ability Duplication chance and boosts Duped Ability Pollen." },
	{ Name = "Fluid Simulation", Slug = "fluid_simulation", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Boosts Goo and White Pollen." },
	{ Name = "Multi-Core", Slug = "multi_core", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Grants x1.04 Pollen and Capacity per active Hive Combo." },
	{ Name = "Optimize", Slug = "optimize", Rarity = "Legendary", MaxStacks = 25, DefaultPrio = 2, Desc = "Boosts Pollen, Capacity, and Convert Rate." },
	{ Name = "Overclock", Slug = "overclock", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Boost Bee Movespeed and Ability Rate by lowering Capacity." },
	{ Name = "Pseudo-RNG", Slug = "pseudo_rng", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Grants an additional Upgrade each roll. Boosts Crit Chance and Clover Field pollen." },
	{ Name = "Reboot", Slug = "reboot", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Grants 1 additional quest reroll this challenge." },
	{ Name = "Stack Overflow", Slug = "stack_overflow", Rarity = "Legendary", MaxStacks = 1, DefaultPrio = 2, Desc = "Grants bonus Cogs per Round." },
	{ Name = "The Cloud", Slug = "the_cloud", Rarity = "Legendary", MaxStacks = 3, DefaultPrio = 2, Desc = "Greatly boosts Capacity." },
	{ Name = "Wifi", Slug = "wifi", Rarity = "Legendary", MaxStacks = 10, DefaultPrio = 2, Desc = "Boosts Pollen in the late-game fields." },
	{ Name = "Autocomplete", Slug = "autocomplete", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "One Bee option always continues a Hive Combo." },
	{ Name = "Bandwidth", Slug = "bandwidth", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Conversion At Hive and pollen from Mark and Pulse abilities." },
	{ Name = "Base-15", Slug = "base_15", Rarity = "Epic", MaxStacks = 10, DefaultPrio = 5, Desc = "Boosts Pollen in the 15 Bee Zone." },
	{ Name = "beeBay", Slug = "beebay", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Increases the number of Bee options offered per round." },
	{ Name = "Client-Side", Slug = "client_side", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Player Movespeed and Tool Pollen by lowering Convert Rate." },
	{ Name = "DDoS", Slug = "ddos", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Bees with Bomb Abilities have a 10% chance to lob their Bomb when attacking and gathering." },
	{ Name = "Demarcate", Slug = "demarcate", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Mark tokens grant x1.03 Critical Power for 15s. Stacks up to 10 times." },
	{ Name = "F5", Slug = "f5", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Grants 1 additional quest reroll this challenge by lowering Cogs per Round." },
	{ Name = "Fission", Slug = "fission", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Pollen from Bombs, Cogs per Round, and Bee Attack by reducing Pollen." },
	{ Name = "FOV", Slug = "fov", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Increases the number of Upgrade options offered per round by lowering Critical Chance." },
	{ Name = "Furnace", Slug = "furnace", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Enhances Flames by reducing Cogs per Round." },
	{ Name = "HDD", Slug = "hdd", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Reduces Instant Conversion to greatly increase Capacity and Convert Rate at Hive." },
	{ Name = "Inject", Slug = "inject", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Improves Blue Bee Attack and Colorless Bee Attack and damage from Impale." },
	{ Name = "Invert", Slug = "invert", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Bubbles collect x4 from Red Flowers. Flames collect x4 from Blue Flowers." },
	{ Name = "Malware", Slug = "malware", Rarity = "Epic", MaxStacks = 3, DefaultPrio = 5, Desc = "Boosts Bee Attack by lowering Capacity and Convert Rate at Hive." },
	{ Name = "Network", Slug = "network", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Mark Duration and Convert Rate by lowering Bee Attack." },
	{ Name = "NFT", Slug = "nft", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Grants additional Cogs at the end of each round by reducing Attack." },
	{ Name = "Normalize", Slug = "normalize", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Increases Pollen and Bee Attack by negating Critical Chance." },
	{ Name = "Pop-Up", Slug = "pop_up", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Enhances Bubbles and Blue Bee Attack by reducing Cogs per Round." },
	{ Name = "Proxy", Slug = "proxy", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Haste tokens grant +2% Dodge Chance for 20s. Stacks up to 10 times." },
	{ Name = "Refactor", Slug = "refactor", Rarity = "Epic", MaxStacks = 10, DefaultPrio = 5, Desc = "Boosts Pollen from Bee Abilities by lowering Convert Rate." },
	{ Name = "Respec: Blue", Slug = "respec_blue", Rarity = "Epic", MaxStacks = 2, DefaultPrio = 5, Desc = "Sharply lowers Blue pollen to boost the other colors." },
	{ Name = "Respec: Red", Slug = "respec_red", Rarity = "Epic", MaxStacks = 2, DefaultPrio = 5, Desc = "Sharply lowers Red pollen to boost the other colors." },
	{ Name = "Respec: White", Slug = "respec_white", Rarity = "Epic", MaxStacks = 2, DefaultPrio = 5, Desc = "Sharply lowers White pollen to boost the other colors." },
	{ Name = "RGB", Slug = "rgb", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Critical Chance and Pollen from Flames and Bubbles by lowering Pollen from Bees." },
	{ Name = "Synchronize", Slug = "synchronize", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Increase Bomb power and grants permanent Bomb Sync if Crimson and Cobalt bee are active." },
	{ Name = "Torrent", Slug = "torrent", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Instant Conversion and Pollen from Tornados and Beamstorm." },
	{ Name = "Trojan", Slug = "trojan", Rarity = "Epic", MaxStacks = 10, DefaultPrio = 5, Desc = "Boosts Bee Attack by lowering Bee Movespeed." },
	{ Name = "Virtual Pet", Slug = "virtual_pet", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts Bee Movespeed and Pollen from Tabby's Scratch and Puppy's Ball." },
	{ Name = "White Noise", Slug = "white_noise", Rarity = "Epic", MaxStacks = 1, DefaultPrio = 5, Desc = "Boosts White pollen and Buzz Bomb pollen by reducing Cogs per round" },
	{ Name = "APM", Slug = "apm", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "Focus tokens grant x1.03 Tool Pollen and Collector Tool Speed for 20s. Stacks up to 10 times." },
	{ Name = "Blue Screen", Slug = "blue_screen", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "Blue Boost tokens grant x1.05 Attack. Stacks up to 10 times." },
	{ Name = "Commit", Slug = "commit", Rarity = "Rare", MaxStacks = 2, DefaultPrio = 8, Desc = "Grants Critical Chance by lowering Instant Conversion." },
	{ Name = "Crypto", Slug = "crypto", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Grants additional Cogs at the end of each round by reducing Pollen and Capacity." },
	{ Name = "Dynamo", Slug = "dynamo", Rarity = "Rare", MaxStacks = 10, DefaultPrio = 8, Desc = "Boosts Pollen from Bombs by lowering Pollen from Bees." },
	{ Name = "Equalize", Slug = "equalize", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "Boosts Bee Attack and Ungifted Bee Attack and Cogs Per Round." },
	{ Name = "Expansion", Slug = "expansion", Rarity = "Rare", MaxStacks = 100, DefaultPrio = 8, Desc = "Boost Capacity." },
	{ Name = "GPU", Slug = "gpu", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts Pollen by reducing Cogs Per Round." },
	{ Name = "Monetize", Slug = "monetize", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "+1 Cog per round per active Hive Combo." },
	{ Name = "Multithread", Slug = "multithread", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "Allows all Bee Ability Tokens to be created during Battle by reducing Cogs Per Round." },
	{ Name = "Nullify", Slug = "nullify", Rarity = "Rare", MaxStacks = 2, DefaultPrio = 8, Desc = "Increases Critical Power by lowering Pollen." },
	{ Name = "Outsource", Slug = "outsource", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts Pollen from Bees by reducing Tool Pollen." },
	{ Name = "RAM", Slug = "ram", Rarity = "Rare", MaxStacks = 10, DefaultPrio = 8, Desc = "Boost Capacity and Cogs Per Round." },
	{ Name = "Router", Slug = "router", Rarity = "Rare", MaxStacks = 10, DefaultPrio = 8, Desc = "Boosts Pollen in the 10-Bee Zone fields." },
	{ Name = "Saturate", Slug = "saturate", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Enhances Blue and Colorless Bee Attack by reducing Red Bee Attack." },
	{ Name = "SSD: Blue", Slug = "ssd_blue", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts Blue Field Capacity and Blue Bee Convert Rate by lowering Critical Chance." },
	{ Name = "SSD: Red", Slug = "ssd_red", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts Red Field Capacity and Red Bee Convert Rate by lowering Pollen from Bombs." },
	{ Name = "SSD: White", Slug = "ssd_white", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts White Field Capacity and Colorless Bee Convert Rate by lowering Bee Attack." },
	{ Name = "Subscribe", Slug = "subscribe", Rarity = "Rare", MaxStacks = 1, DefaultPrio = 8, Desc = "Increases Cogs per Round and Event Bee Ability pollen." },
	{ Name = "Virus", Slug = "virus", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Boosts Bee Attack and Critical Chance by lowering Pollen." },
	{ Name = "VPN", Slug = "vpn", Rarity = "Rare", MaxStacks = 3, DefaultPrio = 8, Desc = "Increases player dodge chance." },
	{ Name = "Botnet", Slug = "botnet", Rarity = "Common", MaxStacks = 1, DefaultPrio = 10, Desc = "Boosts Pollen from Bee Gathering." },
	{ Name = "Credit", Slug = "credit", Rarity = "Common", MaxStacks = 3, DefaultPrio = 10, Desc = "Grants additional Cogs at the end of each round." },
	{ Name = "Defragment", Slug = "defragment", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts Capacity by lowering Critical Power." },
	{ Name = "Homepage", Slug = "homepage", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts Pollen in the starting zone fields." },
	{ Name = "Iterate", Slug = "iterate", Rarity = "Common", MaxStacks = 100, DefaultPrio = 10, Desc = "Boosts Pollen by a small amount." },
	{ Name = "Overfit: Blue", Slug = "overfit_blue", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts Blue pollen by reducing Player and Bee movespeed." },
	{ Name = "Overfit: Red", Slug = "overfit_red", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts Red pollen by reducing Capacity." },
	{ Name = "Overfit: White", Slug = "overfit_white", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts White pollen by reducing Convert Rate." },
	{ Name = "Sharpen", Slug = "sharpen", Rarity = "Common", MaxStacks = 10, DefaultPrio = 10, Desc = "Boosts Bee Attack by lowering Capacity." },
}

local folders = {
	ui.Folder("General", {
		ui.Slider("Max Cog Cost", "rbc_upg_max_cost", 1, 500, 100, { Scale = true }),
		ui.Slider("Minimum Round", "rbc_upg_min_round", 1, 25, 1, { Scale = true }),
	}),
}

for _, upg in upgrades do
	local id = "rbc_upg_" .. upg.Slug
	local items = {
		ui.Switch("Buy", id, true, if upg.Desc ~= "" then { Tooltip = upg.Desc } else nil),
		ui.Slider("Priority", id .. "_prio", 1, 20, upg.DefaultPrio, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = id },
		}),
	}
	if upg.MaxStacks > 1 then
		table.insert(items, ui.Slider("Max Level", id .. "_max_lvl", 1, upg.MaxStacks, upg.MaxStacks, {
			Scale = true,
			Indent = true,
			ShowIf = { Id = id },
		}))
	end
	table.insert(folders, ui.Folder(upg.Name .. " (" .. upg.Rarity .. ")", items))
end

return ui.Tab("RBC Upgrades", "", folders)
