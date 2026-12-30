--!strict
-- Collision world made of convex brushes (blocks and wedges), traced with a swept
-- axis-aligned player hull. The sweep is continuous, so speed cannot tunnel through walls.

export type Plane = { normal: Vector3, dist: number }

export type Brush = {
	planes: { Plane },
	min: Vector3,
	max: Vector3,
	stamp: number,
}

export type Trigger = {
	min: Vector3,
	max: Vector3,
	velocity: Vector3,
}

export type TraceResult = {
	fraction: number,
	endPosition: Vector3,
	normal: Vector3,
	hit: boolean,
	startSolid: boolean,
	allSolid: boolean,
}

export type BrushWorld = {
	brushes: { Brush },
	triggers: { Trigger },
	cells: { [number]: { Brush } },
	stamp: number,
}

local BrushWorld = {}

local CELL = 64
local CLIP_EPSILON = 0.01

local function cellKey(x: number, y: number, z: number): number
	return (x + 512) * 1048576 + (y + 512) * 1024 + (z + 512)
end

function BrushWorld.new(): BrushWorld
	return { brushes = {}, triggers = {}, cells = {}, stamp = 0 }
end

local function addPlane(planes: { Plane }, normal: Vector3, vertices: { Vector3 })
	for _, plane in planes do
		if plane.normal:Dot(normal) > 0.99999 then
			return
		end
	end
	local dist = -math.huge
	for _, v in vertices do
		dist = math.max(dist, normal:Dot(v))
	end
	table.insert(planes, { normal = normal, dist = dist })
end

-- right, up and back are the unit axes of the part (CFrame RightVector, UpVector, -LookVector).
-- A wedge matches Roblox's WedgePart: flat bottom, vertical face at +Z, slope facing up and -Z.
function BrushWorld.makeBrush(
	center: Vector3,
	size: Vector3,
	right: Vector3,
	up: Vector3,
	back: Vector3,
	isWedge: boolean
): Brush
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local function point(x: number, y: number, z: number): Vector3
		return center + right * (x * hx) + up * (y * hy) + back * (z * hz)
	end

	local vertices: { Vector3 }
	local faces: { Vector3 }
	local edges: { Vector3 }
	if isWedge then
		vertices = {
			point(-1, -1, -1),
			point(1, -1, -1),
			point(-1, -1, 1),
			point(1, -1, 1),
			point(-1, 1, 1),
			point(1, 1, 1),
		}
		local slopeNormal = (up * size.Z - back * size.Y).Unit
		local slopeEdge = (up * size.Y + back * size.Z).Unit
		faces = { -up, back, right, -right, slopeNormal }
		edges = { right, up, back, slopeEdge }
	else
		vertices = {}
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					table.insert(vertices, point(x, y, z))
				end
			end
		end
		faces = { up, -up, right, -right, back, -back }
		edges = { right, up, back }
	end

	local axes = { Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1) }
	local planes: { Plane } = {}
	-- Real faces go first so they win ties and supply the surface normal.
	for _, normal in faces do
		addPlane(planes, normal, vertices)
	end
	-- Bevel planes make the swept-box test exact at edges and corners.
	for _, axis in axes do
		addPlane(planes, axis, vertices)
		addPlane(planes, -axis, vertices)
		for _, edge in edges do
			local cross = edge:Cross(axis)
			if cross.Magnitude > 1e-4 then
				addPlane(planes, cross.Unit, vertices)
				addPlane(planes, -cross.Unit, vertices)
			end
		end
	end

	local min, max = vertices[1], vertices[1]
	for _, v in vertices do
		min = Vector3.new(math.min(min.X, v.X), math.min(min.Y, v.Y), math.min(min.Z, v.Z))
		max = Vector3.new(math.max(max.X, v.X), math.max(max.Y, v.Y), math.max(max.Z, v.Z))
	end

	return { planes = planes, min = min, max = max, stamp = 0 }
end

function BrushWorld.addBrush(world: BrushWorld, brush: Brush)
	table.insert(world.brushes, brush)
	for x = math.floor(brush.min.X / CELL), math.floor(brush.max.X / CELL) do
		for y = math.floor(brush.min.Y / CELL), math.floor(brush.max.Y / CELL) do
			for z = math.floor(brush.min.Z / CELL), math.floor(brush.max.Z / CELL) do
				local key = cellKey(x, y, z)
				local list = world.cells[key]
				if not list then
					list = {}
					world.cells[key] = list
				end
				table.insert(list :: { Brush }, brush)
			end
		end
	end
end

function BrushWorld.newTraceResult(): TraceResult
	return {
		fraction = 1,
		endPosition = Vector3.zero,
		normal = Vector3.zero,
		hit = false,
		startSolid = false,
		allSolid = false,
	}
end

local function clipToBrush(brush: Brush, start: Vector3, finish: Vector3, half: Vector3, out: TraceResult)
	local enter, leave = -1, 1
	local startOut, getOut = false, false
	local clipNormal = Vector3.zero

	for _, plane in brush.planes do
		local n = plane.normal
		local dist = plane.dist + math.abs(n.X) * half.X + math.abs(n.Y) * half.Y + math.abs(n.Z) * half.Z
		local d1 = n:Dot(start) - dist
		local d2 = n:Dot(finish) - dist
		if d2 > 0 then
			getOut = true
		end
		if d1 > 0 then
			startOut = true
		end
		if d1 > 0 and (d2 >= CLIP_EPSILON or d2 >= d1) then
			return
		end
		if d1 <= 0 and d2 <= 0 then
			continue
		end
		if d1 > d2 then
			local f = math.max(0, (d1 - CLIP_EPSILON) / (d1 - d2))
			if f > enter then
				enter = f
				clipNormal = n
			end
		else
			local f = math.min(1, (d1 + CLIP_EPSILON) / (d1 - d2))
			leave = math.min(leave, f)
		end
	end

	if not startOut then
		out.startSolid = true
		if not getOut then
			out.allSolid = true
			out.fraction = 0
			out.hit = true
		end
		return
	end

	if enter < leave and enter > -1 and enter < out.fraction then
		out.fraction = math.max(enter, 0)
		out.normal = clipNormal
		out.hit = true
	end
end

-- Sweeps a box of half extents `half` from start to finish and writes into `out`.
function BrushWorld.trace(world: BrushWorld, start: Vector3, finish: Vector3, half: Vector3, out: TraceResult)
	out.fraction = 1
	out.normal = Vector3.zero
	out.hit = false
	out.startSolid = false
	out.allSolid = false

	world.stamp += 1
	local stamp = world.stamp

	local minX = math.min(start.X, finish.X) - half.X - 1
	local minY = math.min(start.Y, finish.Y) - half.Y - 1
	local minZ = math.min(start.Z, finish.Z) - half.Z - 1
	local maxX = math.max(start.X, finish.X) + half.X + 1
	local maxY = math.max(start.Y, finish.Y) + half.Y + 1
	local maxZ = math.max(start.Z, finish.Z) + half.Z + 1

	for x = math.floor(minX / CELL), math.floor(maxX / CELL) do
		for y = math.floor(minY / CELL), math.floor(maxY / CELL) do
			for z = math.floor(minZ / CELL), math.floor(maxZ / CELL) do
				local list = world.cells[cellKey(x, y, z)]
				if not list then
					continue
				end
				for _, brush in list :: { Brush } do
					if brush.stamp == stamp then
						continue
					end
					brush.stamp = stamp
					local bmin, bmax = brush.min, brush.max
					if
						bmin.X > maxX
						or bmax.X < minX
						or bmin.Y > maxY
						or bmax.Y < minY
						or bmin.Z > maxZ
						or bmax.Z < minZ
					then
						continue
					end
					clipToBrush(brush, start, finish, half, out)
				end
			end
		end
	end

	out.endPosition = start:Lerp(finish, out.fraction)
end

-- Pushes a hull that is inside geometry out along the shallowest face. Returns the new position.
function BrushWorld.depenetrate(world: BrushWorld, position: Vector3, half: Vector3): Vector3
	for _ = 1, 4 do
		local moved = false
		for _, brush in world.brushes do
			local bmin, bmax = brush.min, brush.max
			if
				bmin.X > position.X + half.X
				or bmax.X < position.X - half.X
				or bmin.Y > position.Y + half.Y
				or bmax.Y < position.Y - half.Y
				or bmin.Z > position.Z + half.Z
				or bmax.Z < position.Z - half.Z
			then
				continue
			end
			local best = -math.huge
			local bestNormal = Vector3.zero
			for _, plane in brush.planes do
				local n = plane.normal
				local dist = plane.dist + math.abs(n.X) * half.X + math.abs(n.Y) * half.Y + math.abs(n.Z) * half.Z
				local d = n:Dot(position) - dist
				if d > best then
					best = d
					bestNormal = n
				end
			end
			if best < 0 then
				position += bestNormal * (-best + CLIP_EPSILON)
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	return position
end

return BrushWorld
