-- @module HiveNectarRequirements: Minimum nectar hour targets per hive color
local nectarRequirements = {
	Blue = {
		{ Name = "Comforting", Minimum = 18 },
		{ Name = "Motivating", Minimum = 18 },
		{ Name = "Satisfying", Minimum = 18 },
		{ Name = "Refreshing", Minimum = 15 },
		{ Name = "Invigorating", Minimum = 10 },
	},
	Red = {
		{ Name = "Invigorating", Minimum = 18 },
		{ Name = "Refreshing", Minimum = 18 },
		{ Name = "Motivating", Minimum = 18 },
		{ Name = "Satisfying", Minimum = 15 },
		{ Name = "Comforting", Minimum = 10 },
	},
	White = {
		{ Name = "Satisfying", Minimum = 18 },
		{ Name = "Motivating", Minimum = 18 },
		{ Name = "Refreshing", Minimum = 18 },
		{ Name = "Comforting", Minimum = 15 },
		{ Name = "Invigorating", Minimum = 10 },
	},
}

return nectarRequirements
