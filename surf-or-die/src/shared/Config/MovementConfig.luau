--!strict
-- Central movement tuning. Units are studs and seconds.
-- The in-game tuning panel (F2, Studio only) edits a live copy of these values.

export type MovementConfig = {
	tickRate: number,
	maxSubsteps: number,

	hullHalfWidth: number,
	hullHalfHeight: number,
	eyeHeight: number,

	gravity: number,
	maxSpeed: number,

	groundSpeed: number,
	groundAccel: number,
	friction: number,
	stopSpeed: number,
	maxGroundAngle: number,
	maxSurfAngle: number,
	stepHeight: number,

	airAccel: number,
	airSpeedCap: number,

	jumpVelocity: number,
	coyoteTime: number,
	jumpBufferTime: number,
	autoHop: boolean,

	slideFriction: number,
	slideMinSpeed: number,

	wallRideMinSpeed: number,
	wallRideMinAngle: number,
	wallRideGravityScale: number,
	wallRideMaxTime: number,
	wallRideMaxFallSpeed: number,
	wallJumpOut: number,
	wallJumpUp: number,
	wallRideCooldown: number,

	overclip: number,
	groundProbe: number,
	groundMaxSeparationSpeed: number,
	launchCooldown: number,
}

local MovementConfig: MovementConfig = {
	tickRate = 120, -- fixed simulation rate; air strafe gain depends on it, so test after changing
	maxSubsteps = 12, -- a longer frame hitch slows time down instead of teleporting the player

	hullHalfWidth = 1.25,
	hullHalfHeight = 2.5,
	eyeHeight = 1.7, -- camera height above the hull centre

	gravity = 100,
	maxSpeed = 300,

	groundSpeed = 24,
	groundAccel = 10,
	friction = 5,
	stopSpeed = 8,
	maxGroundAngle = 34.5, -- steeper than this is a surf ramp, not a floor
	maxSurfAngle = 75,
	stepHeight = 1.2,

	-- Any airAccel above ~12 gives identical strafe gain; higher only makes counter-braking harsher.
	airAccel = 15,
	airSpeedCap = 2.4, -- the classic strafe rule: caps speed added along the wish direction

	jumpVelocity = 45,
	coyoteTime = 0.1,
	jumpBufferTime = 0.12,
	autoHop = true,

	slideFriction = 0.35,
	slideMinSpeed = 16,

	wallRideMinSpeed = 28,
	wallRideMinAngle = 80,
	wallRideGravityScale = 0.2,
	wallRideMaxTime = 1.4,
	wallRideMaxFallSpeed = 8,
	wallJumpOut = 30,
	wallJumpUp = 42,
	wallRideCooldown = 0.35,

	overclip = 1.001,
	groundProbe = 0.15,
	groundMaxSeparationSpeed = 10,
	launchCooldown = 0.4,
}

return MovementConfig
