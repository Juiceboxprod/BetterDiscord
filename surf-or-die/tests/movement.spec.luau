local BrushWorld = require(shared.Movement.BrushWorld)
local MovementSim = require(shared.Movement.MovementSim)
local FixedStep = require(shared.Movement.FixedStep)
local Config = require(shared.Config.MovementConfig)
local BrushBuilder = require(shared.Map.BrushBuilder)
local TestMap = require(shared.Map.MovementTestMap)

local DT = 1 / Config.tickRate
local V = Vector3.new

local function box(world, center, size)
	BrushWorld.addBrush(world, BrushWorld.makeBrush(center, size, V(1, 0, 0), V(0, 1, 0), V(0, 0, 1), false))
end

local function flatWorld()
	local world = BrushWorld.new()
	box(world, V(0, -2, 0), V(20000, 4, 20000))
	return world
end

local function input(overrides)
	local i = { moveX = 0, moveZ = 0, yaw = 0, jumpPressed = false, jumpHeld = false, slideHeld = false }
	for k, v in overrides or {} do
		i[k] = v
	end
	return i
end

local function run(state, world, seconds, i, each)
	for tick = 1, math.floor(seconds * Config.tickRate + 0.5) do
		MovementSim.step(state, i, world, Config, DT)
		i.jumpPressed = false
		if each then
			each(tick)
		end
	end
end

local function horizontal(v)
	return math.sqrt(v.X * v.X + v.Z * v.Z)
end

local function standing(world, x, z)
	local state = MovementSim.newState(V(x or 0, Config.hullHalfHeight + 0.05, z or 0))
	run(state, world, 0.2, input())
	return state
end

test("standing still stays put on flat ground", function()
	local world = flatWorld()
	local state = standing(world)
	run(state, world, 2, input())
	expect(state.onGround, "not grounded")
	expect(math.abs(state.position.Y - 2.5) < 0.05, "height " .. state.position.Y)
	expect(state.velocity.Magnitude < 0.001, "drifting")
end)

test("ground movement reaches 24 studs/s and no more", function()
	local world = flatWorld()
	local state = standing(world)
	run(state, world, 2, input({ moveZ = 1 }))
	local speed = horizontal(state.velocity)
	expect(math.abs(speed - 24) < 0.5, "speed " .. speed)
	expect(state.position.Z < -30, "did not travel forward")
end)

test("friction stops the player", function()
	local world = flatWorld()
	local state = standing(world)
	run(state, world, 1, input({ moveZ = 1 }))
	run(state, world, 1, input())
	expect(state.velocity.Magnitude < 0.01, "still sliding at " .. state.velocity.Magnitude)
end)

test("jump apex matches v^2/2g", function()
	local world = flatWorld()
	local state = standing(world)
	local top = 0
	run(state, world, 1.2, input({ jumpPressed = true }), function()
		top = math.max(top, state.position.Y - 2.5)
	end)
	expect(math.abs(top - 45 * 45 / 200) < 0.3, "apex " .. top)
	expect(state.onGround, "did not land")
end)

test("bunny hopping preserves speed above the run speed", function()
	local world = flatWorld()
	local state = standing(world)
	state.velocity = V(0, 0, -80)
	run(state, world, 4, input({ jumpHeld = true }))
	expect(state.jumpCount >= 4, "only " .. state.jumpCount .. " hops")
	expect(horizontal(state.velocity) > 79, "lost speed: " .. horizontal(state.velocity))
end)

test("air strafing with mouse turn gains speed", function()
	local world = flatWorld()
	local state = standing(world)
	state.velocity = V(0, 0, -24)
	local i = input({ jumpHeld = true, moveX = 1 })
	run(state, world, 5, i, function()
		-- Keep the view aligned with velocity while holding right, as a skilled player does.
		i.yaw = math.atan2(-state.velocity.X, -state.velocity.Z)
	end)
	expect(horizontal(state.velocity) > 55, "only reached " .. horizontal(state.velocity))
end)

test("holding forward in the air gains nothing", function()
	local world = flatWorld()
	local state = MovementSim.newState(V(0, 500, 0))
	state.velocity = V(0, 0, -60)
	run(state, world, 1, input({ moveZ = 1 }))
	expect(math.abs(horizontal(state.velocity) - 60) < 0.001, "speed " .. horizontal(state.velocity))
end)

test("speed is capped at maxSpeed", function()
	local world = BrushWorld.new()
	local state = MovementSim.newState(V(0, 0, 0))
	run(state, world, 8, input())
	expect(state.velocity.Magnitude <= Config.maxSpeed + 0.001, "speed " .. state.velocity.Magnitude)
	expect(state.velocity.Magnitude > 299, "gravity did not accelerate")
end)

test("no tunneling through a 0.5 stud wall at max speed", function()
	local world = flatWorld()
	box(world, V(0, 30, -100), V(200, 60, 0.5))
	for offset = 0, 9 do
		local state = MovementSim.newState(V(0, 30, -offset * 0.27))
		state.velocity = V(0, 0, -300)
		run(state, world, 1, input())
		expect(state.position.Z > -100, "passed through at offset " .. offset)
	end
end)

test("sliding into a wall at an angle keeps tangential speed", function()
	local world = BrushWorld.new()
	box(world, V(10, 0, 0), V(2, 400, 2000))
	local state = MovementSim.newState(V(0, 0, 0))
	state.velocity = V(50, 0, -50)
	run(state, world, 0.5, input())
	expect(math.abs(state.velocity.X) < 0.1, "still moving into wall")
	expect(math.abs(state.velocity.Z + 50) < 0.5, "tangential speed " .. state.velocity.Z)
end)

test("wedge slope face collides where Roblox draws it", function()
	local world = BrushWorld.new()
	BrushWorld.addBrush(
		world,
		BrushWorld.makeBrush(V(0, 0, 0), V(20, 10, 20), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1), true)
	)
	local out = BrushWorld.newTraceResult()
	local half = V(0.01, 0.01, 0.01)
	BrushWorld.trace(world, V(0, 20, -5), V(0, -20, -5), half, out)
	expect(out.hit and math.abs(out.endPosition.Y - -2.5) < 0.1, "front quarter height " .. out.endPosition.Y)
	expect(out.normal.Y > 0.5 and out.normal.Z < -0.3, "slope normal is wrong")
	BrushWorld.trace(world, V(0, 20, 5), V(0, -20, 5), half, out)
	expect(math.abs(out.endPosition.Y - 2.5) < 0.1, "rear quarter height " .. out.endPosition.Y)
end)

test("coyote time allows a late jump", function()
	local world = BrushWorld.new()
	box(world, V(0, -2, 0), V(20, 4, 20))
	local state = standing(world, 0, -8)
	state.velocity = V(0, 0, -24)
	local i = input({ moveZ = 1 })
	while state.onGround do
		MovementSim.step(state, i, world, Config, DT)
	end
	run(state, world, 0.05, i)
	i.jumpPressed = true
	MovementSim.step(state, i, world, Config, DT)
	expect(state.jumpCount == 1 and state.velocity.Y > 40, "jump refused")
end)

test("a jump pressed just before landing is buffered", function()
	local world = flatWorld()
	local state = MovementSim.newState(V(0, 4.2, 0))
	state.velocity = V(0, -20, 0)
	run(state, world, 0.02, input())
	expect(not state.onGround, "landed too early for this test")
	run(state, world, 0.1, input({ jumpPressed = true }))
	expect(state.jumpCount == 1, "buffered jump did not fire")
end)

test("walkable slopes ground the player, surf angles do not", function()
	for _, angle in { 10, 30, 36, 45, 55, 70 } do
		local world = BrushWorld.new()
		local face = CFrame.Angles(0, 0, -math.rad(angle))
		BrushWorld.addBrush(
			world,
			BrushWorld.makeBrush(V(0, 0, 0), V(100, 4, 100), face.RightVector, face.UpVector, -face.LookVector, false)
		)
		local state = MovementSim.newState(V(0, 14, 0))
		local grounded = false
		run(state, world, 0.6, input(), function()
			grounded = grounded or state.onGround
		end)
		expect(grounded == (angle < Config.maxGroundAngle), `angle {angle} grounded={grounded}`)
	end
end)

test("surfing: holding into the ramp stays on it, gains speed and never snags", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	-- Right face of the first chill ramp; "A" pushes into it when facing -Z.
	local state = MovementSim.newState(V(12, 90, -80))
	state.velocity = V(0, -5, -30)
	local contact, worst, total = 0, 0, 0
	local last = state.velocity
	run(state, world, 2.2, input({ moveX = -1 }), function(tick)
		total += 1
		if state.surfNormal ~= Vector3.zero then
			contact += 1
		end
		if tick > 60 then
			worst = math.max(worst, last.Magnitude - state.velocity.Magnitude)
		end
		last = state.velocity
		expect(not state.onGround, "grounded on a ramp at tick " .. tick)
	end)
	expect(contact / total > 0.8, "lost the ramp: contact " .. contact / total)
	expect(worst < 1, "sudden speed loss of " .. worst)
	expect(horizontal(state.velocity) > 50, "no downhill gain: " .. horizontal(state.velocity))
	expect(state.position.Z > -270 and state.position.Z < -100, "z " .. state.position.Z)
end)

test("every gallery angle is surfable", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	for index, angle in { 37, 45, 55, 63, 70 } do
		local x = 130 + (index - 1) * 36
		local down = math.cos(math.rad(angle)) * 9
		local state = MovementSim.newState(V(x + down, 112 - math.sin(math.rad(angle)) * 9, -40))
		state.velocity = V(0, 0, -30)
		local contact = 0
		run(state, world, 1.2, input({ moveX = -1 }), function()
			contact += if state.surfNormal ~= Vector3.zero then 1 else 0
		end)
		expect(contact > 80, `angle {angle}: only {contact} ticks on the ramp`)
		expect(horizontal(state.velocity) > 35, `angle {angle}: speed {horizontal(state.velocity)}`)
	end
end)

test("slide hill accelerates a slider well past run speed", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	local state = MovementSim.newState(V(0, 163, 152))
	run(state, world, 0.3, input({ yaw = math.pi }))
	local top = 0
	run(state, world, 5, input({ yaw = math.pi, moveZ = 1, slideHeld = true }), function()
		top = math.max(top, horizontal(state.velocity))
	end)
	expect(top > 60, "top speed " .. top)
end)

test("wall riding slows the fall and a wall jump kicks off", function()
	local world = BrushWorld.new()
	box(world, V(3, 0, 0), V(2, 400, 2000))
	local state = MovementSim.newState(V(0, 0, 0))
	state.velocity = V(0, -10, -50)
	run(state, world, 1, input({ moveX = 1 }))
	expect(state.wallNormal ~= Vector3.zero, "not wall riding")
	expect(state.velocity.Y >= -Config.wallRideMaxFallSpeed - 1, "falling at " .. state.velocity.Y)
	run(state, world, DT, input({ moveX = 1, jumpPressed = true }))
	expect(state.velocity.X < -25 and state.velocity.Y > 35, "weak wall jump")
end)

test("launch pad sets velocity", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	local state = MovementSim.newState(V(0, -17, -690))
	run(state, world, 0.1, input())
	expect(state.launched and state.velocity.Y > 150, "no launch")
end)

test("start-solid hull is pushed out instead of sticking", function()
	local world = flatWorld()
	local state = MovementSim.newState(V(0, 1, 0))
	run(state, world, 0.5, input({ moveZ = 1 }))
	expect(state.position.Y > 2.4 and horizontal(state.velocity) > 5, "stuck")
end)

test("small steps are walked up, tall ledges are not", function()
	for _, case in { { height = 1, climbs = true }, { height = 3, climbs = false } } do
		local world = flatWorld()
		box(world, V(0, case.height / 2, -20), V(20, case.height, 20))
		local state = standing(world)
		run(state, world, 1.2, input({ moveZ = 1 }))
		expect((state.position.Z < -12) == case.climbs, `height {case.height} z {state.position.Z}`)
	end
end)

test("every checkpoint spawns on solid ground", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	for _, checkpoint in TestMap.checkpoints do
		local state = MovementSim.newState(checkpoint.position)
		run(state, world, 1, input())
		expect(state.onGround, checkpoint.name)
		expect((state.position - checkpoint.position).Magnitude < 2, checkpoint.name .. " moved")
	end
end)

test("random input fuzz on the test map never breaks or enters geometry", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	local random = Random and Random.new(7)
	local seed = 7
	local function rand()
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
	local half = MovementSim.hullHalf(Config)
	local out = BrushWorld.newTraceResult()
	for _, checkpoint in TestMap.checkpoints do
		local state = MovementSim.newState(checkpoint.position)
		local i = input()
		run(state, world, 25, i, function(tick)
			if tick % 30 == 0 then
				i.moveX = math.floor(rand() * 3) - 1
				i.moveZ = math.floor(rand() * 3) - 1
				i.jumpHeld = rand() < 0.4
				i.jumpPressed = rand() < 0.3
				i.slideHeld = rand() < 0.2
			end
			i.yaw += (rand() - 0.5) * 0.08
			local p = state.position
			expect(p.X == p.X and p.Y == p.Y and p.Z == p.Z, "NaN at " .. checkpoint.name)
			expect(state.velocity.Magnitude <= Config.maxSpeed + 0.01, "too fast")
			if p.Y < TestMap.killY then
				state.position, state.velocity = checkpoint.position, Vector3.zero
			end
			BrushWorld.trace(world, state.position, state.position, half - V(0.05, 0.05, 0.05), out)
			expect(not out.startSolid, `inside geometry near {checkpoint.name} at {p.X},{p.Y},{p.Z}`)
		end)
	end
end)

test("frame rate does not change the simulation", function()
	local results = {}
	for _, fps in { 30, 60, 144, 240 } do
		local world = flatWorld()
		local state = standing(world)
		local stepper = FixedStep.new()
		local ticks = 0
		for _ = 1, fps * 2 do
			local steps = FixedStep.advance(stepper, 1 / fps, Config.tickRate, Config.maxSubsteps)
			for _ = 1, steps do
				if ticks < 230 then
					MovementSim.step(state, input({ moveZ = 1, jumpHeld = true }), world, Config, DT)
					ticks += 1
				end
			end
		end
		expect(ticks == 230, `{fps} fps ran {ticks}`)
		table.insert(results, state.position)
	end
	for _, p in results do
		expect((p - results[1]).Magnitude < 1e-6, "positions differ")
	end
end)

test("a long hitch is bounded", function()
	local steps = FixedStep.advance(FixedStep.new(), 3, 120, 12)
	expect(steps == 12, "steps " .. steps)
end)

test("a bot can ride the whole beginner route and launch back home", function()
	local world = BrushBuilder.fromDefinition(TestMap)
	local start = TestMap.checkpoints[2]
	local state = MovementSim.newState(start.position)
	run(state, world, 0.3, input())
	local i = input({ moveZ = 1 })
	local onSecondRamp, launched, home = 0, false, false
	run(state, world, 20, i, function()
		local p = state.position
		if state.surfNormal ~= Vector3.zero then
			-- Surfing: strafe into the right face, release forward.
			-- Ease off near the ridge so the climb does not carry over the top.
			i.moveZ, i.moveX = 0, if p.X > 9 then -1 else 0
			if p.Z < -320 then
				onSecondRamp += 1
			end
		elseif p.Z < -515 then
			-- On the catch deck: steer to the pad.
			i.moveX = math.clamp(p.X / 4, -1, 1) * -1
			i.moveZ = if launched then 0 else 1
		else
			i.moveX = 0
		end
		if state.launched then
			launched = true
			i.moveX, i.moveZ = 0, 0
		end
		if launched and state.onGround and p.Y > 95 and math.abs(p.X) < 55 and math.abs(p.Z) < 55 then
			home = true
		end
		expect(p.Y > TestMap.killY, `fell at {p.X},{p.Z}`)
		if home then
			i.moveX, i.moveZ = 0, 0
		end
	end)
	expect(onSecondRamp > 120, "second ramp ticks " .. onSecondRamp)
	expect(launched, `never launched, at {state.position.X},{state.position.Y},{state.position.Z}`)
	expect(home, `did not get home, at {state.position.X},{state.position.Y},{state.position.Z}`)
end)
