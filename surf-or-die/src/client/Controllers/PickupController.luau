--!strict
-- Draws rings, balloons, boxes and race gates, and notices when you fly through them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local Geometry = require(Shared.Game.Geometry)
local MapTypes = require(Shared.Map.MapTypes)
local LootConfig = require(Shared.Config.LootConfig)

local PLAYER_RADIUS = 2.5
-- Boxes wait a second longer than the server cooldown so a touch is never refused.
local RESPAWN: { [string]: number } = { ring = 6, balloon = 8, crate = LootConfig.cooldown + 1, start = 1, finish = 1 }
local SLASH_REACH = 18
local SEGMENTS = 14

type Item = {
	index: number,
	pickup: MapTypes.Pickup,
	model: Model,
	parts: { BasePart },
	readyAt: number,
	hidden: boolean,
}

local PickupController = {}

local items: { Item } = {}

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function hoop(model: Model, position: Vector3, radius: number, color: Color3)
	local chord = 2 * radius * math.sin(math.pi / SEGMENTS) * 1.05
	for i = 1, SEGMENTS do
		local angle = i / SEGMENTS * math.pi * 2
		part(
			model,
			Vector3.new(chord, 0.7, 0.7),
			CFrame.new(position + Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0))
				* CFrame.Angles(0, 0, angle + math.pi / 2),
			color,
			Enum.Material.Neon
		)
	end
end

local function build(pickup: MapTypes.Pickup, index: number, parent: Instance): Item
	local model = Instance.new("Model")
	model.Name = pickup.kind
	local p = pickup.position
	if pickup.kind == "ring" then
		hoop(model, p, pickup.radius * 0.8, Palette.yellow)
	elseif pickup.kind == "start" or pickup.kind == "finish" then
		hoop(model, p, math.min(pickup.radius, 20), if pickup.kind == "start" then Palette.acid else Palette.pink)
	elseif pickup.kind == "balloon" then
		local colors = { Palette.pink, Palette.acid, Palette.purple }
		local ball =
			part(model, Vector3.one * 3.4, CFrame.new(p), colors[index % #colors + 1], Enum.Material.SmoothPlastic)
		ball.Shape = Enum.PartType.Ball
		part(
			model,
			Vector3.new(0.15, 2.5, 0.15),
			CFrame.new(p - Vector3.new(0, 2.8, 0)),
			Palette.white,
			Enum.Material.SmoothPlastic
		)
	else
		part(model, Vector3.one * 4, CFrame.new(p), Palette.purple, Enum.Material.SmoothPlastic)
		for _, offset in { -1.4, 1.4 } do
			part(
				model,
				Vector3.new(4.2, 0.5, 4.2),
				CFrame.new(p + Vector3.new(0, offset, 0)),
				Palette.acid,
				Enum.Material.Neon
			)
		end
		local mark = part(model, Vector3.one, CFrame.new(p), Palette.black, Enum.Material.SmoothPlastic)
		mark.Transparency = 1
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(5, 5)
		gui.AlwaysOnTop = false
		gui.StudsOffset = Vector3.new(0, 4.5, 0)
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.Bangers
		text.TextScaled = true
		text.TextColor3 = Palette.yellow
		text.TextStrokeTransparency = 0
		text.Text = "?"
		text.Parent = gui
		gui.Parent = mark
	end
	local outline = if pickup.kind == "crate" then Instance.new("Highlight") else nil
	if outline then
		outline.FillTransparency = 1
		outline.OutlineColor = Palette.yellow
		outline.Parent = model
	end
	model.Parent = parent

	local parts = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	return { index = index, pickup = pickup, model = model, parts = parts, readyAt = 0, hidden = false }
end

function PickupController.start(definition: MapTypes.MapDefinition)
	local folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = workspace
	for index, pickup in definition.pickups do
		table.insert(items, build(pickup, index, folder))
	end
end

local function take(item: Item)
	item.readyAt = os.clock() + RESPAWN[item.pickup.kind]
	-- Race gates stay visible; everything else vanishes until it respawns.
	if item.pickup.kind ~= "start" and item.pickup.kind ~= "finish" then
		item.hidden = true
		item.model.Parent = nil
	end
end

-- `from` and `to` are the player's positions either side of this frame.
function PickupController.update(from: Vector3, to: Vector3, onTake: (MapTypes.Pickup, number) -> ())
	local now = os.clock()
	for _, item in items do
		if now < item.readyAt then
			continue
		end
		local pickup = item.pickup
		if item.hidden then
			item.hidden = false
			item.model.Parent = workspace:FindFirstChild("Pickups")
		end
		if Geometry.segmentHitsSphere(from, to, pickup.position, pickup.radius + PLAYER_RADIUS) then
			take(item)
			onTake(pickup, item.index)
		elseif pickup.kind == "balloon" or pickup.kind == "crate" then
			-- Only the ones close enough to notice are animated.
			if (pickup.position - to).Magnitude < 200 then
				local bob = Vector3.new(0, math.sin(now * 3 + item.index) * 0.5, 0)
				item.model:TranslateBy(pickup.position + bob - item.parts[1].Position)
			end
		end
	end
end

-- Pops every balloon in front of the camera and returns how many.
function PickupController.slash(view: CFrame): number
	local count = 0
	for _, item in items do
		if item.pickup.kind == "balloon" and not item.hidden then
			local offset = item.pickup.position - view.Position
			if
				offset.Magnitude <= SLASH_REACH and (offset.Magnitude < 4 or offset.Unit:Dot(view.LookVector) > 0.55)
			then
				take(item)
				count += 1
			end
		end
	end
	return count
end

return PickupController
