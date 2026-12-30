local Loot = require(shared.Game.Loot)
local Score = require(shared.Game.Score)
local Geometry = require(shared.Game.Geometry)
local RaceClock = require(shared.Game.RaceClock)
local LootConfig = require(shared.Config.LootConfig)
local KnifeConfig = require(shared.Config.KnifeConfig)
local BrushBuilder = require(shared.Map.BrushBuilder)
local MovementSim = require(shared.Movement.MovementSim)
local Config = require(shared.Config.MovementConfig)
local Map = require(shared.Map.MovementTestMap)

local V = Vector3.new

local function frame(overrides)
	local f = {
		speed = 0,
		onGround = false,
		sliding = false,
		surfing = false,
		wallRiding = false,
		airTime = 0,
		yawDelta = 0,
		jumped = false,
	}
	for k, v in overrides or {} do
		f[k] = v
	end
	return f
end

test("box odds sum to 100 and every knife can drop", function()
	expect(math.abs(Loot.totalWeight() - 100) < 1e-9, "total " .. Loot.totalWeight())
	local listed = {}
	for _, rarity in LootConfig.rarities do
		for _, id in rarity.items do
			listed[id] = true
		end
	end
	for _, knife in KnifeConfig.knives do
		expect(listed[knife.id], knife.id .. " cannot drop")
		listed[knife.id] = nil
	end
	expect(next(listed) == nil, "a box lists a knife that does not exist")
end)

test("rolls match the published odds", function()
	local counts = {}
	local n = 100000
	for i = 0, n - 1 do
		local rarity = Loot.roll((i + 0.5) / n, 0)
		counts[rarity] = (counts[rarity] or 0) + 1
	end
	for i, rarity in LootConfig.rarities do
		local percent = (counts[i] or 0) / n * 100
		expect(math.abs(percent - rarity.weight) < 0.002, `{rarity.name} {percent}`)
	end
	expect((Loot.roll(0.999999999, 0.999999999)) == #LootConfig.rarities, "top of the range")
end)

test("surfing builds a pot that banks once you settle", function()
	local score, events = Score.new(), {}
	for _ = 1, 120 do
		Score.update(score, 1 / 60, frame({ speed = 90, surfing = true }), events)
	end
	expect(score.pot > 200 and score.multiplier == 2, `pot {score.pot} x{score.multiplier}`)
	for _ = 1, 90 do
		Score.update(score, 1 / 60, frame({ speed = 10, onGround = true }), events)
	end
	expect(events[#events].type == "bank" and score.total > 400 and score.pot == 0, "did not bank")
end)

test("falling loses the pot but keeps what was banked", function()
	local score, events = Score.new(), {}
	Score.collect(score, "ring", events)
	Score.wipeout(score, events)
	expect(events[#events].type == "lost" and score.pot == 0 and score.total == 0, "pot survived")
	Score.wipeout(score, events)
	expect(#events == 2, "empty wipeout announced")
end)

test("a full spin in open air is one trick, spinning on the floor is none", function()
	local score, events = Score.new(), {}
	for i = 1, 70 do
		Score.update(score, 1 / 60, frame({ speed = 20, airTime = i / 60, yawDelta = 0.1 }), events)
	end
	expect(#events == 1 and events[1].text == "360 NO CAP", "air events " .. #events)
	events = {}
	for _ = 1, 200 do
		Score.update(score, 1 / 60, frame({ onGround = true, yawDelta = 0.2 }), events)
	end
	for _, event in events do
		expect(event.type ~= "trick", "floor spin counted")
	end
end)

test("multiplier is capped", function()
	local score = Score.new()
	for _ = 1, 100 do
		Score.collect(score, "balloon", {})
	end
	expect(score.multiplier == 25, "x" .. score.multiplier)
end)

test("swept pickup test catches a player moving past at max speed", function()
	expect(Geometry.segmentHitsSphere(V(0, 0, 10), V(0, 0, -10), V(2, 0, 0), 3), "missed")
	expect(not Geometry.segmentHitsSphere(V(0, 0, 10), V(0, 0, -10), V(5, 0, 0), 3), "false hit")
	expect(Geometry.segmentHitsSphere(V(1, 0, 0), V(1, 0, 0), V(0, 0, 0), 2), "standing still")
end)

test("race clock only finishes the course that was started and keeps the best", function()
	local clock = RaceClock.new()
	expect(RaceClock.finish(clock, "A", 1) == nil, "finished without starting")
	RaceClock.start(clock, "A", 1)
	expect(RaceClock.finish(clock, "B", 2) == nil, "wrong course")
	local time, record = RaceClock.finish(clock, "A", 11)
	expect(time == 10 and record, "first time")
	RaceClock.start(clock, "A", 20)
	time, record = RaceClock.finish(clock, "A", 32)
	expect(time == 12 and not record and clock.best.A == 10, "slower run replaced the best")
end)

test("a rider on the chill route collects the box, the rings and the race finish", function()
	local world = BrushBuilder.fromDefinition(Map)
	local state = MovementSim.newState(Map.checkpoints[2].position)
	local i = { moveX = 0, moveZ = 0, yaw = 0, jumpPressed = false, jumpHeld = false, slideHeld = false }
	local taken, launched = {}, false
	for _ = 1, 20 * 120 do
		if state.surfNormal ~= Vector3.zero then
			i.moveZ, i.moveX = 0, if state.position.X > 9 then -1 else 0
		elseif state.position.Z < -515 then
			i.moveX = -math.clamp(state.position.X / 4, -1, 1)
			i.moveZ = if launched then 0 else 1
		else
			i.moveX = 0
			i.moveZ = if state.position.Z > -50 then 1 else i.moveZ
		end
		local before = state.position
		MovementSim.step(state, i, world, Config, 1 / 120)
		launched = launched or state.launched
		if launched then
			i.moveX, i.moveZ = 0, 0
		end
		for index, pickup in Map.pickups do
			if Geometry.segmentHitsSphere(before, state.position, pickup.position, pickup.radius + 2) then
				taken[index] = true
			end
		end
	end
	local counts = {}
	for index in taken do
		local kind = Map.pickups[index].kind
		counts[kind] = (counts[kind] or 0) + 1
	end
	expect((counts.ring or 0) >= 10, "rings " .. (counts.ring or 0))
	expect((counts.crate or 0) >= 1, "no box")
	expect(counts.start == 1 and counts.finish == 1, "race gates")
end)

test("every box, balloon and ring can be reached without hitting geometry", function()
	local world = BrushBuilder.fromDefinition(Map)
	local BrushWorld = require(shared.Movement.BrushWorld)
	local out = BrushWorld.newTraceResult()
	for _, pickup in Map.pickups do
		if pickup.kind == "ring" or pickup.kind == "balloon" or pickup.kind == "crate" then
			BrushWorld.trace(world, pickup.position, pickup.position, V(0.1, 0.1, 0.1), out)
			expect(
				not out.startSolid,
				`{pickup.kind} buried at {pickup.position.X},{pickup.position.Y},{pickup.position.Z}`
			)
		end
	end
end)
