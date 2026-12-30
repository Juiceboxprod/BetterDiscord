local KnifeAnimator = require(shared.Knife.KnifeAnimator)
local KnifeConfig = require(shared.Config.KnifeConfig)
local RateLimiter = require(shared.Net.RateLimiter)
local Interpolator = require(shared.Movement.Interpolator)
local ValidationConfig = require(__node("serverstorage").ValidationConfig)
local Validator = require(__node("server").MovementValidator)

local V = Vector3.new

test("validator accepts max speed movement at 30 Hz with jitter", function()
	local record = Validator.reset(V(0, 0, 0), 0)
	local now, position = 0, V(0, 0, 0)
	for i = 1, 300 do
		local sent = i / 30
		now = sent + (if i % 7 == 0 then 0.08 else 0)
		position = V(0, 0, -300 * sent)
		local ok, reason = Validator.check(record, now, position, V(0, 0, -300), 300, ValidationConfig)
		expect(ok, `rejected sample {i}: {reason}`)
	end
end)

test("validator accepts a burst after a one second network stall", function()
	local record = Validator.reset(V(0, 0, 0), 0)
	expect(Validator.check(record, 1, V(0, 0, -300), V(0, 0, -300), 300, ValidationConfig), "rejected")
end)

test("validator rejects teleports, speed hacks and junk", function()
	local function check(position, velocity, now)
		return (
			Validator.check(Validator.reset(V(0, 0, 0), 0), now or 1 / 30, position, velocity, 300, ValidationConfig)
		)
	end
	expect(not check(V(500, 0, 0), V(0, 0, 0)), "teleport")
	expect(not check(V(0, 0, 0), V(5000, 0, 0)), "velocity")
	expect(not check(V(0 / 0, 0, 0), V(0, 0, 0)), "nan")
	expect(not check(V(math.huge, 0, 0), V(0, 0, 0)), "inf")
	expect(not check("here", V(0, 0, 0)), "string")
	expect(not check(V(0, 0, 0), nil), "nil")
end)

test("validator does not let sustained overspeed through", function()
	local record = Validator.reset(V(0, 0, 0), 0)
	local rejected = false
	for i = 1, 90 do
		local ok = Validator.check(record, i / 30, V(0, 0, -600 * i / 30), V(0, 0, -300), 300, ValidationConfig)
		rejected = rejected or not ok
	end
	expect(rejected, "600 studs/s was accepted")
end)

test("rate limiter allows a burst then throttles", function()
	local limiter = RateLimiter.new(2, 4, 0)
	local allowed = 0
	for _ = 1, 10 do
		allowed += if RateLimiter.allow(limiter, 0) then 1 else 0
	end
	expect(allowed == 4, "burst " .. allowed)
	expect(RateLimiter.allow(limiter, 0.6), "did not refill")
end)

test("interpolator blends, wraps yaw and ignores late packets", function()
	local i = Interpolator.new()
	Interpolator.push(i, 1, V(0, 0, 0), 3.1)
	Interpolator.push(i, 2, V(10, 0, 0), -3.1)
	Interpolator.push(i, 1.5, V(99, 0, 0), 0)
	local position, yaw = Interpolator.sample(i, 1.5)
	expect(math.abs(position.X - 5) < 1e-6, "x " .. position.X)
	expect(math.abs(math.abs(yaw) - math.pi) < 0.01, "yaw " .. yaw)
end)

local function context(overrides)
	local c = { speed = 0, onGround = true, surfSide = 0, lookX = 0, lookY = 0, landImpact = 0 }
	for k, v in overrides or {} do
		c[k] = v
	end
	return c
end

test("every knife animation plays to the end with finite poses", function()
	for _, knife in KnifeConfig.knives do
		for _, action in { "equip", "inspect", "flip", "light", "heavy" } do
			local animator = KnifeAnimator.new(knife.animationSet)
			animator.action = action
			for frame = 1, 240 do
				local pose = KnifeAnimator.update(
					animator,
					1 / 60,
					context({
						speed = frame,
						onGround = frame % 50 < 25,
						landImpact = if frame == 30 then 80 else 0,
						lookX = 0.5,
					})
				)
				for _, v in { pose.handPosition, pose.handRotation, pose.knifePosition, pose.knifeRotation } do
					expect(v.X == v.X and v.Magnitude < 5000, `{knife.id} {action} bad pose`)
				end
				expect(pose.handPosition.Magnitude < 3, `{knife.id} {action} hand left the screen`)
			end
			expect(animator.action == "idle", `{knife.id} {action} never finished`)
		end
	end
end)

test("animations end where they started, so nothing pops", function()
	for _, set in { "standard", "flippy", "heavy", "silly" } do
		local animator = KnifeAnimator.new(set)
		animator.action = "inspect"
		local last
		while animator.action == "inspect" do
			local pose = KnifeAnimator.update(animator, 1 / 240, context())
			if animator.action == "inspect" then
				last = pose
			end
		end
		for _, axis in { "X", "Y", "Z" } do
			local turn = last.knifeRotation[axis] % 360
			expect(math.min(turn, 360 - turn) < 3, `{set} inspect ends rotated {turn} on {axis}`)
		end
	end
end)

test("attacks interrupt inspection but not the other way round", function()
	local animator = KnifeAnimator.new("standard")
	expect(not KnifeAnimator.play(animator, "inspect"), "inspect during equip")
	animator.action = "idle"
	expect(KnifeAnimator.play(animator, "inspect"), "inspect")
	expect(KnifeAnimator.play(animator, "heavy"), "attack cancels inspect")
	expect(not KnifeAnimator.play(animator, "inspect"), "inspect cancelled an attack")
	expect(not KnifeAnimator.play(animator, "light"), "light cancelled heavy")
end)
