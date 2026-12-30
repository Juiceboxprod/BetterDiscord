--!strict
-- The server rolls every Dopamine Box before the client animates anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LootConfig = require(Shared.Config.LootConfig)
local Loot = require(Shared.Game.Loot)
local MapTypes = require(Shared.Map.MapTypes)
local Remotes = require(Shared.Net.Remotes)
local RateLimiter = require(Shared.Net.RateLimiter)
local MovementService = require(script.Parent.MovementService)

type Collection = {
	owned: { [string]: boolean },
	openedAt: { [number]: number },
	limit: RateLimiter.RateLimiter,
}

local CrateService = {}

function CrateService.start(definition: MapTypes.MapDefinition)
	local request = Remotes.reliable("RequestCrate")
	local result = Remotes.reliable("CrateResult")
	local random = Random.new()
	local collections: { [Player]: Collection } = {}

	Players.PlayerRemoving:Connect(function(player)
		collections[player] = nil
	end)

	request.OnServerEvent:Connect(function(player: Player, index: unknown)
		if type(index) ~= "number" then
			return
		end
		local now = os.clock()
		local collection = collections[player]
		if not collection then
			collection = {
				owned = { [LootConfig.starterKnife] = true },
				openedAt = {},
				limit = RateLimiter.new(1, 3, now),
			}
			collections[player] = collection
		end
		local mine = collection :: Collection
		local pickup = definition.pickups[index]
		local position = MovementService.positionOf(player)
		if not pickup or pickup.kind ~= "crate" or not position then
			return
		end
		if (position - pickup.position).Magnitude > LootConfig.reach then
			return
		end
		local opened = mine.openedAt[index]
		if (opened and now - opened < LootConfig.cooldown) or not RateLimiter.allow(mine.limit, now) then
			return
		end
		mine.openedAt[index] = now

		local rarity, knife = Loot.roll(random:NextNumber(), random:NextNumber())
		local isNew = not mine.owned[knife]
		mine.owned[knife] = true
		result:FireClient(player, index, rarity, knife, isNew)
	end)
end

return CrateService
