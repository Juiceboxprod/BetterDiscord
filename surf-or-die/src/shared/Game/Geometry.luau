--!strict
local Geometry = {}

-- Swept test, so a fast player cannot skip over a pickup between two frames.
function Geometry.segmentHitsSphere(a: Vector3, b: Vector3, center: Vector3, radius: number): boolean
	local ab = b - a
	local length = ab:Dot(ab)
	local t = if length > 0 then math.clamp((center - a):Dot(ab) / length, 0, 1) else 0
	return (a + ab * t - center).Magnitude <= radius
end

return Geometry
