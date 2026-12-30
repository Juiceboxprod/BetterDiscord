--!strict
-- Knife cosmetics. Model space: the grip is at the origin, the blade points along +Y and the
-- flat of the blade faces +X. Every knife plays identically; only looks and flair differ.

export type PieceSpec = {
	shape: "Block" | "Wedge" | "Ball" | "Cylinder",
	size: Vector3,
	offset: Vector3,
	color: string, -- hex
	material: string, -- Enum.Material name
	transparency: number?,
}

export type AnimationSet = "standard" | "flippy" | "heavy" | "silly"

export type KnifeSpec = {
	id: string,
	name: string,
	animationSet: AnimationSet,
	trailColor: string,
	sparkle: string?, -- particle colour, if any
	pieces: { PieceSpec },
}

local V = Vector3.new

local function piece(
	shape: "Block" | "Wedge" | "Ball" | "Cylinder",
	size: Vector3,
	offset: Vector3,
	color: string,
	material: string?
): PieceSpec
	return { shape = shape, size = size, offset = offset, color = color, material = material or "SmoothPlastic" }
end

local knives: { KnifeSpec } = {
	{
		id = "butter",
		name = "Butter Knife",
		animationSet = "standard",
		trailColor = "#FFE347",
		pieces = {
			piece("Block", V(0.22, 0.9, 0.3), V(0, 0, 0), "#C9CCD6", "Metal"),
			piece("Block", V(0.1, 1.3, 0.34), V(0, 1.1, 0), "#E8EAF2", "Metal"),
			piece("Cylinder", V(0.1, 0.34, 0.34), V(0, 1.75, 0), "#E8EAF2", "Metal"),
			piece("Block", V(0.12, 0.5, 0.18), V(0, 1.2, -0.12), "#FFE347"),
		},
	},
	{
		id = "neon_razor",
		name = "Neon Razor",
		animationSet = "flippy",
		trailColor = "#FF398B",
		sparkle = "#FF398B",
		pieces = {
			piece("Block", V(0.26, 0.9, 0.32), V(0, 0, 0), "#12121A"),
			piece("Block", V(0.34, 0.12, 0.6), V(0, 0.5, 0), "#854DFF", "Neon"),
			piece("Block", V(0.08, 1.4, 0.36), V(0, 1.25, 0), "#FF398B", "Neon"),
			piece("Wedge", V(0.08, 0.5, 0.36), V(0, 2.2, 0), "#FF398B", "Neon"),
		},
	},
	{
		id = "cardboard",
		name = "Cardboard Blade",
		animationSet = "standard",
		trailColor = "#C59A62",
		pieces = {
			piece("Block", V(0.3, 0.9, 0.34), V(0, 0, 0), "#C59A62", "Cardboard"),
			piece("Block", V(0.36, 0.2, 0.42), V(0, 0.1, 0), "#B9B9A8", "Fabric"),
			piece("Block", V(0.14, 1.3, 0.55), V(0, 1.1, 0), "#B98D55", "Cardboard"),
			piece("Wedge", V(0.14, 0.55, 0.55), V(0, 2.02, 0), "#B98D55", "Cardboard"),
		},
	},
	{
		id = "cosmic",
		name = "Cosmic Cutter",
		animationSet = "heavy",
		trailColor = "#854DFF",
		sparkle = "#B8FF32",
		pieces = {
			piece("Block", V(0.28, 0.9, 0.32), V(0, 0, 0), "#1B1140", "Metal"),
			piece("Ball", V(0.42, 0.42, 0.42), V(0, -0.6, 0), "#B8FF32", "Neon"),
			piece("Block", V(0.1, 1.2, 0.7), V(0, 1.15, -0.1), "#3B1E8F", "Glass"),
			piece("Block", V(0.12, 1.3, 0.12), V(0, 1.2, -0.45), "#854DFF", "Neon"),
			piece("Wedge", V(0.1, 0.7, 0.7), V(0, 2.1, -0.1), "#854DFF", "Neon"),
		},
	},
	{
		id = "picnic",
		name = "Plastic Picnic Knife",
		animationSet = "silly",
		trailColor = "#F5F3EA",
		pieces = {
			piece("Block", V(0.12, 0.9, 0.26), V(0, 0, 0), "#F5F3EA"),
			piece("Block", V(0.06, 1.2, 0.3), V(0, 1.05, 0), "#F5F3EA"),
			piece("Wedge", V(0.06, 0.3, 0.3), V(0, 1.8, 0), "#F5F3EA"),
			piece("Block", V(0.07, 0.14, 0.14), V(0, 0.75, -0.2), "#F5F3EA"),
			piece("Block", V(0.07, 0.14, 0.14), V(0, 1.05, -0.2), "#F5F3EA"),
			piece("Block", V(0.07, 0.14, 0.14), V(0, 1.35, -0.2), "#F5F3EA"),
		},
	},
	{
		id = "golden_spoon",
		name = "Golden Spoon",
		animationSet = "heavy",
		trailColor = "#FFE347",
		sparkle = "#FFE347",
		pieces = {
			piece("Block", V(0.2, 0.9, 0.28), V(0, 0, 0), "#E9B824", "Foil"),
			piece("Block", V(0.12, 0.8, 0.16), V(0, 0.85, 0), "#FFD447", "Foil"),
			piece("Ball", V(0.75, 0.75, 0.75), V(0, 1.55, 0), "#FFD447", "Foil"),
		},
	},
	{
		id = "glitch",
		name = "Glitch Blade",
		animationSet = "flippy",
		trailColor = "#B8FF32",
		sparkle = "#854DFF",
		pieces = {
			piece("Block", V(0.26, 0.9, 0.32), V(0, 0, 0), "#12121A"),
			piece("Block", V(0.1, 0.5, 0.5), V(0, 0.8, 0.04), "#B8FF32", "Neon"),
			piece("Block", V(0.1, 0.45, 0.4), V(0.07, 1.3, -0.12), "#FF398B", "Neon"),
			piece("Block", V(0.1, 0.4, 0.45), V(-0.08, 1.75, 0.08), "#854DFF", "Neon"),
			piece("Block", V(0.1, 0.25, 0.25), V(0.05, 2.2, -0.05), "#B8FF32", "Neon"),
		},
	},
	{
		id = "rubber_chicken",
		name = "Rubber Chicken Blade",
		animationSet = "silly",
		trailColor = "#FFE347",
		pieces = {
			piece("Block", V(0.24, 0.8, 0.24), V(0, 0, 0), "#FF9E2C"),
			piece("Ball", V(0.7, 0.7, 0.7), V(0, 0.8, 0), "#FFE347"),
			piece("Block", V(0.24, 0.8, 0.24), V(0, 1.4, 0), "#FFE347"),
			piece("Ball", V(0.45, 0.45, 0.45), V(0, 1.9, 0), "#FFE347"),
			piece("Wedge", V(0.14, 0.14, 0.3), V(0, 1.9, -0.32), "#FF9E2C"),
			piece("Block", V(0.1, 0.22, 0.26), V(0, 2.2, 0), "#FF398B"),
		},
	},
}

return { knives = knives }
