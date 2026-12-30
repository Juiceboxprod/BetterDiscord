--!strict
-- Card-strip reveal for a result the server has already decided. It sits low on the screen so
-- you can keep surfing. Filler cards are drawn with the real odds, so nothing fakes a near miss.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local LootConfig = require(Shared.Config.LootConfig)
local KnifeConfig = require(Shared.Config.KnifeConfig)
local Loot = require(Shared.Game.Loot)

local Juice = require(script.Parent.Juice)
local UiKit = require(script.Parent.UiKit)

local CARD = 118
local CARDS = 24
local WINNER = 21
local SPIN_TIME = 2.2

local CrateReveal = {}

local root: Frame
local current: (() -> ())? = nil

local names: { [string]: string } = {}
for _, knife in KnifeConfig.knives do
	names[knife.id] = knife.name
end

local function odds(): string
	local parts = {}
	for _, rarity in LootConfig.rarities do
		table.insert(parts, `{rarity.name} {rarity.weight}%`)
	end
	return table.concat(parts, " · ")
end

function CrateReveal.start()
	root = UiKit.screen("CrateReveal", 6)
end

-- Jumps straight to the result.
function CrateReveal.skip()
	if current then
		current()
	end
end

local function card(parent: Instance, index: number, rarityIndex: number, knife: string)
	local rarity = LootConfig.rarities[rarityIndex]
	local frame = UiKit.panel(
		parent,
		UDim2.fromOffset(CARD - 10, 86),
		UDim2.fromOffset((index - 1) * CARD, 7),
		Vector2.zero,
		Color3.fromHex(rarity.color)
	)
	local label = UiKit.label(frame, names[knife], 20, Palette.white)
	label.TextWrapped = true
end

function CrateReveal.play(rarityIndex: number, knife: string, isNew: boolean, onDone: () -> ())
	-- A box opened during a reveal settles the previous one first.
	CrateReveal.skip()

	local window = UiKit.panel(
		root,
		UDim2.fromOffset(CARD * 4, 100),
		UDim2.new(0.5, 0, 0.74, 0),
		Vector2.new(0.5, 0.5),
		Palette.black
	)
	window.ClipsDescendants = true
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(CARDS * CARD, 100)
	strip.Parent = window
	for i = 1, CARDS do
		if i == WINNER then
			card(strip, i, rarityIndex, knife)
		else
			local fillerRarity, fillerKnife = Loot.roll(math.random(), math.random())
			card(strip, i, fillerRarity, fillerKnife)
		end
	end
	local pointer =
		UiKit.panel(window, UDim2.new(0, 4, 1, 0), UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0), Palette.white)
	pointer.ZIndex = 5

	local oddsLabel = UiKit.label(root, odds(), 16, Palette.white)
	oddsLabel.Size = UDim2.new(1, 0, 0, 20)
	oddsLabel.Position = UDim2.new(0, 0, 0.74, 56)

	local skip = UiKit.button(root, "SKIP (X)", Palette.white, CrateReveal.skip)
	skip.Size = UDim2.fromOffset(100, 30)
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 0.74, -56)

	local finalX = -((WINNER - 1) * CARD + (CARD - 10) / 2 - CARD * 2)
	local elapsed, lastCard = 0, 0
	local finished = false
	local connection: RBXScriptConnection

	local function finish()
		if finished then
			return
		end
		finished = true
		current = nil
		connection:Disconnect()
		strip.Position = UDim2.fromOffset(finalX, 0)
		skip:Destroy()

		local rarity = LootConfig.rarities[rarityIndex]
		local color = Color3.fromHex(rarity.color)
		local banner = UiKit.label(
			root,
			`{string.upper(rarity.name)}! {names[knife]}{if isNew then " · NEW" else " · DUPLICATE"}`,
			46,
			color
		)
		banner.Size = UDim2.new(1, 0, 0, 52)
		banner.Position = UDim2.new(0, 0, 0.74, -110)
		banner.Rotation = -3
		Juice.fanfare(2 + rarityIndex)
		if rarityIndex >= 3 then
			Juice.flash(color, 0.15 + rarityIndex * 0.06)
			Juice.confetti(rarityIndex * 30)
		end
		onDone()
		task.delay(2, function()
			window:Destroy()
			banner:Destroy()
			oddsLabel:Destroy()
		end)
	end

	connection = game:GetService("RunService").RenderStepped:Connect(function(dt)
		elapsed += dt
		local t = math.min(1, elapsed / SPIN_TIME)
		local x = finalX * (1 - (1 - t) ^ 3)
		strip.Position = UDim2.fromOffset(x, 0)
		local passing = math.floor((-x + CARD * 2) / CARD)
		if passing ~= lastCard then
			lastCard = passing
			Juice.sound("tick", 1 + t * 0.4, 0.3)
		end
		if t >= 1 then
			finish()
		end
	end)
	current = finish
end

return CrateReveal
