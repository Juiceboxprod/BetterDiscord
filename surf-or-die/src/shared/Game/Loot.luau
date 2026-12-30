--!strict
local LootConfig = require(script.Parent.Parent.Config.LootConfig)

local Loot = {}

function Loot.totalWeight(): number
	local total = 0
	for _, rarity in LootConfig.rarities do
		total += rarity.weight
	end
	return total
end

assert(math.abs(Loot.totalWeight() - 100) < 1e-6, "Dopamine Box odds must sum to 100%")

-- Both arguments are uniform in [0, 1). Returns the rarity index and the knife id.
function Loot.roll(rarityRoll: number, itemRoll: number): (number, string)
	local remaining = rarityRoll * 100
	local index = #LootConfig.rarities
	for i, rarity in LootConfig.rarities do
		if remaining < rarity.weight then
			index = i
			break
		end
		remaining -= rarity.weight
	end
	local items = LootConfig.rarities[index].items
	return index, items[math.min(#items, math.floor(itemRoll * #items) + 1)]
end

return Loot
