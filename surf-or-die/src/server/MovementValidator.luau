--!strict
-- Plausibility check for client movement: the client simulates, the server limits how far
-- and how fast it can have gone. Geometry (noclip) checks are not done yet.

export type Settings = {
	speedTolerance: number,
	burstSeconds: number,
	slack: number,
	worldLimit: number,
}

export type Record = { position: Vector3, time: number, budget: number }

local MovementValidator = {}

function MovementValidator.reset(position: Vector3, now: number): Record
	return { position = position, time = now, budget = 0 }
end

local function finite(v: any, limit: number): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	-- NaN fails every comparison, so it is rejected here too.
	return math.abs(v.X) <= limit and math.abs(v.Y) <= limit and math.abs(v.Z) <= limit
end

-- Arguments come straight from the client and are untrusted.
function MovementValidator.check(
	record: Record,
	now: number,
	position: any,
	velocity: any,
	maxSpeed: number,
	settings: Settings
): (boolean, string?)
	if not finite(position, settings.worldLimit) or not finite(velocity, settings.worldLimit) then
		return false, "malformed"
	end
	if (velocity :: Vector3).Magnitude > maxSpeed * settings.speedTolerance then
		return false, "velocity"
	end

	local rate = maxSpeed * settings.speedTolerance
	local budget = math.min(record.budget + math.max(0, now - record.time) * rate, rate * settings.burstSeconds)
	record.time = now
	record.budget = budget

	local distance = ((position :: Vector3) - record.position).Magnitude
	if distance > budget + settings.slack then
		return false, "distance"
	end

	record.budget = math.max(-settings.slack, budget - distance)
	record.position = position :: Vector3
	return true, nil
end

return MovementValidator
