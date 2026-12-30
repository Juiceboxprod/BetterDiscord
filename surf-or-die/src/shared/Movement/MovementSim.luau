--!strict
-- Source-style player movement. Pure simulation: no Instances, no services, so the same
-- code runs in Studio and in the headless tests.

local BrushWorld = require(script.Parent.BrushWorld)
local Config = require(script.Parent.Parent.Config.MovementConfig)

type MovementConfig = Config.MovementConfig
type BrushWorld = BrushWorld.BrushWorld
type TraceResult = BrushWorld.TraceResult

export type Input = {
	moveX: number, -- strafe, +1 is right
	moveZ: number, -- +1 is forward
	yaw: number, -- radians, Roblox convention (0 looks toward -Z)
	jumpPressed: boolean, -- true for exactly one tick per press
	jumpHeld: boolean,
	slideHeld: boolean,
}

export type State = {
	position: Vector3,
	velocity: Vector3,
	onGround: boolean,
	groundNormal: Vector3,
	surfNormal: Vector3, -- zero when not touching a ramp
	surfGrace: number,
	rampAngle: number, -- degrees of the ground or ramp being touched
	sliding: boolean,
	wallNormal: Vector3, -- zero when not wall riding
	wallTime: number,
	wallCooldown: number,
	kickNormal: Vector3, -- wall just jumped from
	coyote: number,
	jumpBuffer: number,
	launchCooldown: number,
	airTime: number,
	peakSpeed: number,
	-- Accumulated events. The caller reads and clears them.
	jumpCount: number,
	landImpact: number,
	launched: boolean,
}

local MovementSim = {}

local MAX_BUMPS = 4
local UP = Vector3.new(0, 1, 0)

local trace: TraceResult = BrushWorld.newTraceResult()
local planes: { Vector3 } = {}

function MovementSim.newState(position: Vector3): State
	return {
		position = position,
		velocity = Vector3.zero,
		onGround = false,
		groundNormal = UP,
		surfNormal = Vector3.zero,
		surfGrace = 0,
		rampAngle = 0,
		sliding = false,
		wallNormal = Vector3.zero,
		wallTime = 0,
		wallCooldown = 0,
		kickNormal = Vector3.zero,
		coyote = 0,
		jumpBuffer = 0,
		launchCooldown = 0,
		airTime = 0,
		peakSpeed = 0,
		jumpCount = 0,
		landImpact = 0,
		launched = false,
	}
end

function MovementSim.hullHalf(config: MovementConfig): Vector3
	return Vector3.new(config.hullHalfWidth, config.hullHalfHeight, config.hullHalfWidth)
end

function MovementSim.wishDirection(input: Input): Vector3
	local sin, cos = math.sin(input.yaw), math.cos(input.yaw)
	local forward = Vector3.new(-sin, 0, -cos)
	local right = Vector3.new(cos, 0, -sin)
	local wish = forward * input.moveZ + right * input.moveX
	if wish.Magnitude > 1 then
		return wish.Unit
	end
	return wish
end

local function clipVelocity(velocity: Vector3, normal: Vector3, overclip: number): Vector3
	local into = velocity:Dot(normal)
	if into >= 0 then
		return velocity
	end
	return velocity - normal * (into * overclip)
end

local function accelerate(
	velocity: Vector3,
	wishDir: Vector3,
	wishSpeed: number,
	cap: number,
	accel: number,
	dt: number
)
	local add = cap - velocity:Dot(wishDir)
	if add <= 0 then
		return velocity
	end
	return velocity + wishDir * math.min(accel * wishSpeed * dt, add)
end

-- Moves along the velocity, sliding along every surface hit. Tangential momentum is kept
-- because only the component pointing into a surface is removed.
local function slideMove(state: State, world: BrushWorld, config: MovementConfig, half: Vector3, dt: number)
	local position = state.position
	local velocity = state.velocity
	local primal = velocity
	local original = velocity
	local timeLeft = dt
	table.clear(planes)

	for _ = 1, MAX_BUMPS do
		if velocity.Magnitude < 1e-6 then
			break
		end
		BrushWorld.trace(world, position, position + velocity * timeLeft, half, trace)
		if trace.allSolid then
			position = BrushWorld.depenetrate(world, position, half)
			velocity = Vector3.zero
			break
		end
		if trace.fraction > 0 then
			position = trace.endPosition
			original = velocity
			table.clear(planes)
		end
		if not trace.hit then
			break
		end

		local normal = trace.normal
		local angle = math.deg(math.acos(math.clamp(normal.Y, -1, 1)))
		if angle > config.maxGroundAngle and angle <= config.maxSurfAngle then
			state.surfNormal = normal
			state.surfGrace = 0.05
		end

		timeLeft -= timeLeft * trace.fraction
		table.insert(planes, normal)

		local clipped = velocity
		local found = false
		for i = 1, #planes do
			clipped = clipVelocity(original, planes[i], config.overclip)
			local ok = true
			for j = 1, #planes do
				if j ~= i and clipped:Dot(planes[j]) < -1e-6 then
					ok = false
					break
				end
			end
			if ok then
				found = true
				break
			end
		end

		if found then
			velocity = clipped
		elseif #planes == 2 then
			-- Wedged in a crease: keep only the motion along it.
			local crease = planes[1]:Cross(planes[2])
			if crease.Magnitude < 1e-6 then
				velocity = Vector3.zero
				break
			end
			crease = crease.Unit
			velocity = crease * crease:Dot(velocity)
		else
			velocity = Vector3.zero
			break
		end

		if velocity:Dot(primal) <= 0 then
			velocity = Vector3.zero
			break
		end
	end

	state.position = position
	state.velocity = velocity
end

-- On the ground, also try the move raised by one step and keep whichever goes further.
local function stepSlideMove(state: State, world: BrushWorld, config: MovementConfig, half: Vector3, dt: number)
	local startPosition, startVelocity = state.position, state.velocity
	slideMove(state, world, config, half, dt)
	local flatPosition, flatVelocity = state.position, state.velocity

	local expected = startVelocity * dt
	local moved = flatPosition - startPosition
	if moved.X * moved.X + moved.Z * moved.Z >= (expected.X * expected.X + expected.Z * expected.Z) * 0.98 then
		return
	end

	local step = Vector3.new(0, config.stepHeight, 0)
	BrushWorld.trace(world, startPosition, startPosition + step, half, trace)
	state.position = trace.endPosition
	state.velocity = startVelocity
	slideMove(state, world, config, half, dt)

	BrushWorld.trace(world, state.position, state.position - step, half, trace)
	local minNormalY = math.cos(math.rad(config.maxGroundAngle))
	local landed = trace.endPosition
	local stepped = landed - startPosition
	if
		trace.hit
		and not trace.startSolid
		and trace.normal.Y >= minNormalY
		and stepped.X * stepped.X + stepped.Z * stepped.Z > moved.X * moved.X + moved.Z * moved.Z + 1e-6
	then
		state.position = landed
		state.velocity = Vector3.new(state.velocity.X, flatVelocity.Y, state.velocity.Z)
	else
		state.position = flatPosition
		state.velocity = flatVelocity
	end
end

local function categorizeGround(state: State, world: BrushWorld, config: MovementConfig, half: Vector3)
	local wasOnGround = state.onGround
	local probe = state.position - Vector3.new(0, config.groundProbe, 0)
	BrushWorld.trace(world, state.position, probe, half, trace)

	local minNormalY = math.cos(math.rad(config.maxGroundAngle))
	local grounded = trace.hit
		and not trace.allSolid
		and trace.normal.Y >= minNormalY
		and state.velocity:Dot(trace.normal) <= config.groundMaxSeparationSpeed

	if grounded then
		local normal = trace.normal
		if not trace.startSolid then
			state.position = trace.endPosition
		end
		if not wasOnGround then
			state.landImpact = math.max(state.landImpact, -state.velocity:Dot(normal))
			-- Project onto the floor: falling onto a slope keeps the downhill part as speed.
			state.velocity = clipVelocity(state.velocity, normal, 1)
		end
		state.onGround = true
		state.groundNormal = normal
	else
		state.onGround = false
		state.groundNormal = UP
	end
end

local function findWall(
	state: State,
	world: BrushWorld,
	config: MovementConfig,
	half: Vector3,
	direction: Vector3
): Vector3
	BrushWorld.trace(world, state.position, state.position + direction * 0.6, half, trace)
	if trace.hit and not trace.startSolid then
		if math.abs(trace.normal.Y) <= math.cos(math.rad(config.wallRideMinAngle)) then
			return trace.normal
		end
	end
	return Vector3.zero
end

local function updateWallRide(
	state: State,
	input: Input,
	world: BrushWorld,
	config: MovementConfig,
	half: Vector3,
	wishDir: Vector3,
	dt: number
)
	local velocity = state.velocity
	local horizontal = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local riding = state.wallNormal ~= Vector3.zero
	local hasInput = input.moveX ~= 0 or input.moveZ ~= 0

	if state.onGround or not hasInput or state.wallCooldown > 0 or horizontal < config.wallRideMinSpeed then
		state.wallNormal = Vector3.zero
		if state.onGround then
			state.wallTime = 0
		end
		return
	end

	if riding then
		local normal = findWall(state, world, config, half, -state.wallNormal)
		state.wallTime += dt
		if normal == Vector3.zero or state.wallTime > config.wallRideMaxTime or wishDir:Dot(normal) > 0.5 then
			state.wallNormal = Vector3.zero
			state.wallCooldown = config.wallRideCooldown
		else
			state.wallNormal = normal
		end
	elseif wishDir.Magnitude > 0 then
		local normal = findWall(state, world, config, half, wishDir)
		if normal ~= Vector3.zero and wishDir:Dot(normal) < -0.1 then
			state.wallNormal = normal
			state.wallTime = 0
			if velocity.Y < 0 then
				state.velocity = Vector3.new(velocity.X, velocity.Y * 0.3, velocity.Z)
			end
		end
	end
end

local function applyFriction(velocity: Vector3, friction: number, stopSpeed: number, dt: number): Vector3
	local speed = velocity.Magnitude
	if speed < 0.05 then
		return Vector3.zero
	end
	local drop = math.max(speed, stopSpeed) * friction * dt
	return velocity * (math.max(speed - drop, 0) / speed)
end

function MovementSim.step(state: State, input: Input, world: BrushWorld, config: MovementConfig, dt: number)
	local half = MovementSim.hullHalf(config)
	local wishDir = MovementSim.wishDirection(input)

	if input.jumpPressed then
		state.jumpBuffer = config.jumpBufferTime
	else
		state.jumpBuffer = math.max(0, state.jumpBuffer - dt)
	end
	state.wallCooldown = math.max(0, state.wallCooldown - dt)
	state.launchCooldown = math.max(0, state.launchCooldown - dt)
	state.surfGrace = math.max(0, state.surfGrace - dt)
	if state.surfGrace == 0 then
		state.surfNormal = Vector3.zero
	end
	if state.onGround then
		state.coyote = config.coyoteTime
	else
		state.coyote = math.max(0, state.coyote - dt)
	end

	updateWallRide(state, input, world, config, half, wishDir, dt)

	-- Jumping happens before friction, which is what makes bunny hopping keep speed.
	local wantsJump = state.jumpBuffer > 0 or (config.autoHop and input.jumpHeld)
	if state.wallNormal ~= Vector3.zero then
		if state.jumpBuffer > 0 then
			local v = state.velocity + state.wallNormal * config.wallJumpOut
			state.velocity = Vector3.new(v.X, config.wallJumpUp, v.Z)
			state.kickNormal = state.wallNormal
			state.wallNormal = Vector3.zero
			state.wallCooldown = config.wallRideCooldown
			state.jumpBuffer = 0
			state.jumpCount += 1
		end
	elseif wantsJump and (state.onGround or state.coyote > 0) then
		local v = state.velocity
		state.velocity = Vector3.new(v.X, math.max(v.Y, config.jumpVelocity), v.Z)
		state.onGround = false
		state.groundNormal = UP
		state.coyote = 0
		state.jumpBuffer = 0
		state.jumpCount += 1
	end

	local velocity = state.velocity
	if state.onGround then
		local normal = state.groundNormal
		local speed = velocity.Magnitude
		state.sliding = input.slideHeld and speed >= config.slideMinSpeed * (if state.sliding then 0.5 else 1)

		local gravityVector = Vector3.new(0, -config.gravity, 0)
		if state.sliding then
			velocity = applyFriction(velocity, config.slideFriction, 0, dt)
			velocity += clipVelocity(gravityVector, normal, 1) * dt
		else
			velocity = applyFriction(velocity, config.friction, config.stopSpeed, dt)
			local onPlane = wishDir - normal * wishDir:Dot(normal)
			if onPlane.Magnitude > 1e-4 then
				local direction = onPlane.Unit
				local wishSpeed = config.groundSpeed * wishDir.Magnitude
				velocity = accelerate(velocity, direction, wishSpeed, wishSpeed, config.groundAccel, dt)
			end
		end

		-- Follow the floor without losing speed on slope changes.
		local flat = velocity - normal * velocity:Dot(normal)
		state.velocity = flat
		if flat.Magnitude > 1e-4 then
			stepSlideMove(state, world, config, half, dt)
		end
	else
		state.sliding = false
		local gravityScale = 1
		if state.wallNormal ~= Vector3.zero then
			gravityScale = config.wallRideGravityScale
		end
		local halfGravity = config.gravity * gravityScale * dt * 0.5
		velocity -= Vector3.new(0, halfGravity, 0)

		-- Right after a wall jump, held input must not cancel the kick away from the wall.
		if state.wallCooldown > 0 then
			local into = wishDir:Dot(state.kickNormal)
			if into < 0 then
				wishDir -= state.kickNormal * into
			end
		end
		if wishDir.Magnitude > 0 then
			local wishSpeed = config.groundSpeed * wishDir.Magnitude
			local cap = math.min(wishSpeed, config.airSpeedCap)
			velocity = accelerate(velocity, wishDir.Unit, wishSpeed, cap, config.airAccel, dt)
		end
		if state.wallNormal ~= Vector3.zero then
			velocity = Vector3.new(velocity.X, math.max(velocity.Y, -config.wallRideMaxFallSpeed), velocity.Z)
		end
		if velocity.Magnitude > config.maxSpeed then
			velocity = velocity.Unit * config.maxSpeed
		end

		state.velocity = velocity
		slideMove(state, world, config, half, dt)
		state.velocity -= Vector3.new(0, halfGravity, 0)
		if state.surfNormal ~= Vector3.zero and state.surfGrace > 0 then
			-- The second half of gravity must not push back into the ramp.
			state.velocity = clipVelocity(state.velocity, state.surfNormal, 1)
		end
	end

	categorizeGround(state, world, config, half)

	if state.launchCooldown == 0 then
		local p = state.position
		for _, trigger in world.triggers do
			if
				p.X + half.X >= trigger.min.X
				and p.X - half.X <= trigger.max.X
				and p.Y + half.Y >= trigger.min.Y
				and p.Y - half.Y <= trigger.max.Y
				and p.Z + half.Z >= trigger.min.Z
				and p.Z - half.Z <= trigger.max.Z
			then
				state.velocity = trigger.velocity
				state.onGround = false
				state.coyote = 0
				state.wallNormal = Vector3.zero
				state.launchCooldown = config.launchCooldown
				state.launched = true
				break
			end
		end
	end

	if state.velocity.Magnitude > config.maxSpeed then
		state.velocity = state.velocity.Unit * config.maxSpeed
	end

	local touching = if state.onGround then state.groundNormal else state.surfNormal
	if touching == Vector3.zero then
		state.rampAngle = 0
	else
		state.rampAngle = math.deg(math.acos(math.clamp(touching.Y, -1, 1)))
	end
	state.airTime = if state.onGround then 0 else state.airTime + dt
	state.peakSpeed = math.max(state.peakSpeed, state.velocity.Magnitude)
end

return MovementSim
