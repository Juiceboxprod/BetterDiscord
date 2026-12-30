--!strict
local Palette = require(script.Parent.Palette)

return {
	-- Speedometer personality; the last tier whose `from` is reached wins.
	speedTiers = {
		{ from = 0, label = "CHILL", color = Palette.white },
		{ from = 30, label = "QUICK", color = Palette.acid },
		{ from = 60, label = "SPICY", color = Palette.yellow },
		{ from = 110, label = "UNHINGED", color = Palette.pink },
		{ from = 180, label = "ILLEGAL", color = Palette.purple },
	},
	speedBarMax = 220,
}
