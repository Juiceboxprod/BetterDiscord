--!strict
-- MOVEMENT LAB: one station per mechanic, each reachable with a number key.

local MapTypes = require(script.Parent.MapTypes)

type PartSpec = MapTypes.PartSpec
type ColorName = MapTypes.ColorName
type MapDefinition = MapTypes.MapDefinition

local parts: { PartSpec } = {}
local checkpoints: { MapTypes.Checkpoint } = {}
local labels: { MapTypes.Label } = {}

local function add(
	name: string,
	size: Vector3,
	position: Vector3,
	color: ColorName,
	yaw: number?,
	pitch: number?,
	roll: number?
): PartSpec
	local spec: PartSpec = {
		name = name,
		shape = "Block",
		size = size,
		position = position,
		yaw = yaw or 0,
		pitch = pitch or 0,
		roll = roll or 0,
		color = color,
		solid = true,
	}
	table.insert(parts, spec)
	return spec
end

-- A floor whose top surface sits at `top`.
local function floor(name: string, x: number, top: number, z: number, width: number, length: number, color: ColorName)
	add(name, Vector3.new(width, 4, length), Vector3.new(x, top - 2, z), color)
	-- Bright edge strips keep platform borders readable at speed.
	for _, side in { -1, 1 } do
		local strip = add(
			name .. "Edge",
			Vector3.new(1, 0.2, length),
			Vector3.new(x + side * (width / 2 - 0.5), top, z),
			"yellow"
		)
		strip.neon = true
		strip.solid = false
	end
end

local function checkpoint(name: string, x: number, top: number, z: number, yaw: number)
	table.insert(checkpoints, { name = name, position = Vector3.new(x, top + 3, z), yaw = yaw })
	table.insert(labels, { text = name, position = Vector3.new(x, top + 14, z - 12) })
end

-- One face of a surf ramp. `ridge` is the middle of the top edge, travel is toward -Z and
-- `pitch` tilts it downhill. `side` +1 is the face on the +X side of the ridge.
local function ramp(
	name: string,
	ridge: Vector3,
	yaw: number,
	pitch: number,
	angle: number,
	width: number,
	length: number,
	side: number,
	color: ColorName
)
	local thickness = 2
	local base = CFrame.new(ridge) * CFrame.fromEulerAnglesYXZ(math.rad(-pitch), math.rad(yaw), 0)
	local face = base * CFrame.Angles(0, 0, math.rad(-angle * side))
	local center = face * Vector3.new(side * width / 2, -thickness / 2, 0)
	add(name, Vector3.new(width, thickness, length), center, color, yaw, -pitch, -angle * side)

	local lip = add(
		name .. "Lip",
		Vector3.new(0.6, 0.3, length),
		face * Vector3.new(side * (width - 0.3), 0.1, 0),
		"white",
		yaw,
		-pitch,
		-angle * side
	)
	lip.neon = true
	lip.solid = false

	-- Cross stripes make speed readable at a glance.
	for k = 1, math.floor(length / 20) - 1 do
		local stripe = add(
			name .. "Stripe",
			Vector3.new(width - 2, 0.1, 1.2),
			face * Vector3.new(side * width / 2, 0.02, -length / 2 + k * 20),
			"black",
			yaw,
			-pitch,
			-angle * side
		)
		stripe.solid = false
	end
end

local function aFrame(
	name: string,
	ridge: Vector3,
	yaw: number,
	pitch: number,
	angle: number,
	width: number,
	length: number
)
	ramp(name .. "Right", ridge, yaw, pitch, angle, width, length, 1, "purple")
	ramp(name .. "Left", ridge, yaw, pitch, angle, width, length, -1, "pink")
end

local function launchPad(name: string, x: number, top: number, z: number, velocity: Vector3, size: number)
	local pad = add(name, Vector3.new(size, 1, size), Vector3.new(x, top + 0.5, z), "acid")
	pad.neon = true
	pad.solid = false
	pad.launch = velocity
end

-- 1. Spawn plaza with a bunny hop strip.
floor("Plaza", 0, 100, 0, 100, 100, "black")
checkpoint("1 PLAZA / BHOP", 0, 100, 30, 0)
for i = 0, 5 do
	add("HopBlock" .. i, Vector3.new(8, 3, 8), Vector3.new(-35, 101 + i * 0.6, 35 - i * 17), "acid")
end

-- 2. Beginner surf: two long gentle A-frames, then a catch deck with a pad home.
checkpoint("2 SURF: CHILL", 8, 100, -35, 0)
aFrame("Chill1", Vector3.new(0, 84, -172), 0, 8, 48, 36, 220)
aFrame("Chill2", Vector3.new(0, 32, -416), 0, 9, 50, 36, 200)
floor("ChillCatch", 0, -20, -615, 120, 200, "black")
launchPad("ChillHome", 0, -20, -690, Vector3.new(0, 210, 186), 28)

-- 3. Angle gallery: the same ramp at five steepnesses.
floor("GalleryDeck", 200, 100, 10, 200, 40, "black")
checkpoint("3 ANGLES 35-70", 200, 100, 20, 0)
for index, angle in { 37, 45, 55, 63, 70 } do
	local x = 130 + (index - 1) * 36
	ramp(
		"Gallery" .. angle,
		Vector3.new(x, 98, -100),
		0,
		6,
		angle,
		18,
		160,
		1,
		if index % 2 == 0 then "pink" else "purple"
	)
	table.insert(labels, { text = angle .. "°", position = Vector3.new(x + 6, 112, -28) })
end
floor("GalleryCatch", 208, 46, -230, 240, 70, "black")

-- 4. Wall ride corridor over a gap.
floor("WallStart", -200, 100, 10, 40, 60, "black")
checkpoint("4 WALL RIDE", -200, 100, 30, 0)
add("WallLeft", Vector3.new(2, 40, 130), Vector3.new(-213, 105, -90), "pink")
add("WallRight", Vector3.new(2, 40, 130), Vector3.new(-187, 105, -200), "purple")
floor("WallEnd", -200, 92, -300, 40, 60, "black")

-- 5. Slide hill: a walkable 22 degree slope.
floor("SlideTop", 0, 160, 140, 40, 30, "black")
checkpoint("5 SLIDE HILL", 0, 160, 140, 180)
add("SlideSlope", Vector3.new(40, 4, 160), Vector3.new(0, 128.2, 228.8), "acid", 0, 22, 0)
floor("SlideRunout", 0, 100.1, 352, 40, 100, "black")

-- 6. Speed gauntlet: a steep drop into a thin wall, to prove nothing tunnels.
floor("DropTop", 360, 320, 30, 40, 40, "black")
checkpoint("6 SPEED DROP", 360, 320, 35, 0)
aFrame("Drop", Vector3.new(360, 220, -177), 0, 28, 55, 36, 420)
floor("DropCatch", 360, 40, -520, 160, 240, "black")
add("ThinWall", Vector3.new(160, 60, 0.5), Vector3.new(360, 70, -638), "yellow")

local V = Vector3.new
local pickups: { MapTypes.Pickup } = {}

local function addPickup(pickup: MapTypes.Pickup)
	table.insert(pickups, pickup)
end

local function place(kind: "ring" | "balloon" | "crate", radius: number, positions: { Vector3 })
	for _, position in positions do
		addPickup({ kind = kind, position = position, radius = radius })
	end
end

local function course(name: string, start: Vector3, startRadius: number, finish: Vector3, finishRadius: number)
	addPickup({ kind = "start", position = start, radius = startRadius, course = name })
	addPickup({ kind = "finish", position = finish, radius = finishRadius, course = name })
end

-- Ring lines follow paths recorded from simulated riders.
place("ring", 9, {
	-- Chill route, then the launch flight home.
	V(10, 89, -84),
	V(9, 84, -127),
	V(9, 76, -183),
	V(9, 67, -253),
	V(11, 33, -350),
	V(13, 21, -405),
	V(13, 14, -460),
	V(11, 4, -520),
	V(0, 116, -529),
	V(0, 170, -436),
	V(0, 198, -343),
	-- Slide hill.
	V(0, 155, 174),
	V(0, 138, 218),
	V(0, 113, 278),
	-- Speed drop.
	V(370, 263, -73),
	V(370, 208, -181),
	V(369, 129, -330),
})
place("balloon", 3, {
	-- Just ahead of the spawn point.
	V(-6, 103, -44),
	V(20, 103, -43),
	V(17, 103, -30),
	V(4, 94, -105),
	V(4, 80, -215),
	V(-6, 103, 330),
	V(6, 103, 355),
	V(-5, 103, 380),
	V(345, 43, -520),
	V(375, 43, -560),
	V(360, 43, -600),
})
-- The first box sits right in the path from the spawn point.
place("crate", 5, {
	V(8, 103, -46),
	V(0, -17, -640),
	V(0, 103, 395),
	V(380, 43, -500),
	V(-200, 95, -300),
	V(208, 49, -230),
})
course("CHILL RUN", V(8, 101, -55), 12, V(0, -12, -570), 34)
course("THE DROP", V(360, 320, 4), 14, V(360, 48, -480), 70)

local MovementTestMap: MapDefinition = {
	name = "MOVEMENT LAB",
	killY = -80,
	parts = parts,
	checkpoints = checkpoints,
	labels = labels,
	pickups = pickups,
}

return MovementTestMap
