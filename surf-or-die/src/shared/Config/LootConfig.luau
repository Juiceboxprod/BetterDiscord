--!strict
-- Dopamine Box odds. Free to open, cosmetic only, never sold. Weights are percentages.

export type Rarity = { name: string, weight: number, color: string, items: { string } }

local rarities: { Rarity } = {
	{ name = "Common", weight = 50, color = "#F5F3EA", items = { "butter", "picnic" } },
	{ name = "Uncommon", weight = 25, color = "#B8FF32", items = { "cardboard" } },
	{ name = "Rare", weight = 15, color = "#3FA9FF", items = { "rubber_chicken" } },
	{ name = "Epic", weight = 7, color = "#854DFF", items = { "neon_razor" } },
	{ name = "Legendary", weight = 2.5, color = "#FFE347", items = { "glitch" } },
	{ name = "Mythic", weight = 0.49, color = "#FF398B", items = { "golden_spoon" } },
	{ name = "Secret", weight = 0.01, color = "#FF3B30", items = { "cosmic" } },
}

return {
	rarities = rarities,
	starterKnife = "butter",
	cooldown = 25, -- seconds before the same box can be opened again
	reach = 70, -- server tolerance in studs: its copy of a fast player lags behind
}
