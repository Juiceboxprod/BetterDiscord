-- Just enough of the Roblox datatypes to run the pure game modules outside Studio.
local V = {}
local function vec(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__add = function(a, b)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a, b)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__mul = function(a, b)
	if type(a) == "number" then
		return vec(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return vec(a.X * b, a.Y * b, a.Z * b)
	end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b)
	return vec(a.X / b, a.Y / b, a.Z / b)
end
V.__unm = function(a)
	return vec(-a.X, -a.Y, -a.Z)
end
V.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
local methods = {}
function methods.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function methods.Cross(a, b)
	return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function methods.Lerp(a, b, t)
	return a + (b - a) * t
end
V.__index = function(v, key)
	if key == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif key == "Unit" then
		return v / math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	end
	return methods[key]
end

Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end, zero = vec(0, 0, 0) }

local C = {}
local function cf(p, r, u, b)
	return setmetatable({ p = p, r = r, u = u, b = b }, C)
end
local function rotate(c, v)
	return c.r * v.X + c.u * v.Y + c.b * v.Z
end
C.__mul = function(a, o)
	if getmetatable(o) == V then
		return a.p + rotate(a, o)
	end
	return cf(a.p + rotate(a, o.p), rotate(a, o.r), rotate(a, o.u), rotate(a, o.b))
end
C.__index = function(c, key)
	if key == "Position" then
		return c.p
	elseif key == "RightVector" then
		return c.r
	elseif key == "UpVector" then
		return c.u
	elseif key == "LookVector" then
		return -c.b
	end
	return nil
end
local function identity(p)
	return cf(p, vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1))
end
local function rx(a)
	return cf(vec(0, 0, 0), vec(1, 0, 0), vec(0, math.cos(a), math.sin(a)), vec(0, -math.sin(a), math.cos(a)))
end
local function ry(a)
	return cf(vec(0, 0, 0), vec(math.cos(a), 0, -math.sin(a)), vec(0, 1, 0), vec(math.sin(a), 0, math.cos(a)))
end
local function rz(a)
	return cf(vec(0, 0, 0), vec(math.cos(a), math.sin(a), 0), vec(-math.sin(a), math.cos(a), 0), vec(0, 0, 1))
end
CFrame = {
	new = function(p) return identity(p or vec(0, 0, 0)) end,
	Angles = function(x, y, z) return rx(x) * ry(y) * rz(z) end,
	fromEulerAnglesYXZ = function(x, y, z) return ry(y) * rx(x) * rz(z) end,
}

Color3 = { fromHex = function(hex) return hex end }

local nativeTypeof = typeof
typeof = function(value)
	if getmetatable(value) == V then
		return "Vector3"
	end
	return nativeTypeof(value)
end
