--!strict
-- Procedural first-person knife animation. Produces numbers only; Viewmodel draws them.

local KnifeConfig = require(script.Parent.Parent.Config.KnifeConfig)

export type Action = "idle" | "equip" | "inspect" | "flip" | "light" | "heavy"

export type Context = {
	speed: number,
	onGround: boolean,
	surfSide: number, -- -1 ramp on the left, +1 ramp on the right, 0 none
	lookX: number, -- camera turn this frame, radians
	lookY: number,
	landImpact: number,
}

export type Pose = {
	handPosition: Vector3,
	handRotation: Vector3, -- degrees
	knifePosition: Vector3,
	knifeRotation: Vector3, -- degrees, relative to the hand
	swinging: boolean,
}

export type Animator = {
	action: Action,
	time: number,
	set: KnifeConfig.AnimationSet,
	clock: number,
	bobPhase: number,
	swayX: number,
	swayY: number,
	land: number,
	landVelocity: number,
	air: number,
	surf: number,
	combo: number,
}

type Key = { t: number, hp: Vector3, hr: Vector3, kp: Vector3, kr: Vector3 }

local KnifeAnimator = {}

local V = Vector3.new
local ZERO = Vector3.zero

local function key(t: number, hp: Vector3?, hr: Vector3?, kp: Vector3?, kr: Vector3?): Key
	return { t = t, hp = hp or ZERO, hr = hr or ZERO, kp = kp or ZERO, kr = kr or ZERO }
end

local equip = {
	key(0, V(0.2, -1.6, 0.3), V(-50, 0, 30), nil, V(360, 0, 0)),
	key(0.28, V(0, 0.08, -0.05), V(6, 0, -4)),
	key(0.42),
}

local inspects: { [KnifeConfig.AnimationSet]: { Key } } = {
	standard = {
		key(0),
		key(0.35, V(-0.55, 0.3, -0.2), V(8, 35, 25), nil, V(0, 75, 10)),
		key(1.1, V(-0.6, 0.34, -0.15), V(12, 40, 28), nil, V(0, 100, 14)),
		key(1.45, V(-0.55, 0.3, -0.2), V(2, 25, -20), nil, V(0, -80, -20)),
		key(2.2, V(-0.5, 0.28, -0.2), V(0, 20, -28), nil, V(0, -105, -24)),
		key(2.7, nil, nil, nil, V(0, -360, 0)),
	},
	flippy = {
		key(0),
		key(0.25, V(-0.45, 0.2, -0.2), V(5, 25, 20), nil, V(0, 90, 0)),
		key(0.5, V(-0.45, 0.1, -0.2), V(-12, 25, 20), nil, V(0, 90, 0)),
		key(1.0, V(-0.45, 0.35, -0.2), V(20, 25, 20), V(0, 1.1, 0), V(720, 90, 0)),
		key(1.35, V(-0.45, 0.15, -0.2), V(-10, 25, 20), nil, V(1080, 90, 0)),
		key(2.0, V(-0.55, 0.3, -0.2), V(8, 40, -15), nil, V(1080, -90, 15)),
		key(2.5, nil, nil, nil, V(1080, 0, 360)),
	},
	heavy = {
		key(0),
		key(0.5, V(-0.7, 0.35, -0.35), V(15, 50, 35), nil, V(0, 40, 0)),
		key(1.3, V(-0.7, 0.45, -0.35), V(15, 50, 35), V(0, 0.25, 0), V(0, 220, -10)),
		key(2.1, V(-0.7, 0.35, -0.35), V(15, 50, 35), nil, V(0, 360, 0)),
		key(2.6, nil, nil, nil, V(0, 360, 0)),
	},
	silly = {
		key(0),
		key(0.3, V(-0.6, 0.35, -0.2), V(0, 30, 40), nil, V(0, 90, 0)),
		key(0.55, V(-0.6, 0.25, -0.2), V(0, 30, 10), nil, V(25, 90, -25)),
		key(0.8, V(-0.6, 0.35, -0.2), V(0, 30, 40), nil, V(-25, 90, 25)),
		key(1.05, V(-0.6, 0.25, -0.2), V(0, 30, 10), nil, V(25, 90, -25)),
		key(1.6, V(-0.6, 0.55, -0.2), V(30, 30, 20), V(0, 0.8, 0), V(0, 90, 360)),
		key(2.2, nil, nil, nil, V(0, 0, 360)),
	},
}

local flip = {
	key(0),
	key(0.1, V(-0.2, -0.1, 0), V(-10, 0, 10)),
	key(0.35, V(-0.2, 0.2, 0), V(12, 0, 10), V(0, 0.9, 0), V(-540, 0, 0)),
	key(0.6, V(0, -0.1, 0), V(-6, 0, 0), nil, V(-1080, 0, 0)),
	key(0.72, nil, nil, nil, V(-1080, 0, 0)),
}

local lights = {
	{
		key(0),
		key(0.07, V(0.35, 0.15, 0.1), V(10, -25, -40), nil, V(-20, 0, 0)),
		key(0.17, V(-1.3, -0.15, -0.5), V(-25, 45, 70), nil, V(-70, 0, 0)),
		key(0.38),
	},
	{
		key(0),
		key(0.07, V(-1.0, 0.2, 0.1), V(10, 30, 60), nil, V(-20, 0, 0)),
		key(0.17, V(0.2, -0.3, -0.5), V(-25, -35, -45), nil, V(-70, 0, 0)),
		key(0.38),
	},
}

local heavy = {
	key(0),
	key(0.3, V(-0.3, 0.6, 0.35), V(65, 10, -10), nil, V(25, 0, 0)),
	key(0.42, V(-0.7, -0.35, -0.9), V(-55, 15, 15), nil, V(-95, 0, 0)),
	key(0.62, V(-0.7, -0.4, -0.85), V(-55, 15, 15), nil, V(-95, 0, 0)),
	key(0.95),
}

function KnifeAnimator.new(set: KnifeConfig.AnimationSet): Animator
	return {
		action = "equip",
		time = 0,
		set = set,
		clock = 0,
		bobPhase = 0,
		swayX = 0,
		swayY = 0,
		land = 0,
		landVelocity = 0,
		air = 0,
		surf = 0,
		combo = 0,
	}
end

local function tracks(self: Animator): { Key }?
	if self.action == "equip" then
		return equip
	elseif self.action == "inspect" then
		return inspects[self.set]
	elseif self.action == "flip" then
		return flip
	elseif self.action == "light" then
		return lights[self.combo % 2 + 1]
	elseif self.action == "heavy" then
		return heavy
	end
	return nil
end

-- Attacks interrupt flair; flair never interrupts an attack or the equip.
function KnifeAnimator.play(self: Animator, action: Action): boolean
	local current = self.action
	if action == "inspect" or action == "flip" then
		if current == "light" or current == "heavy" or current == "equip" then
			return false
		end
	elseif action == "light" or action == "heavy" then
		if current == "equip" or current == "heavy" or (current == "light" and self.time < 0.25) then
			return false
		end
		if action == "light" then
			self.combo += 1
		end
	end
	self.action = action
	self.time = 0
	return true
end

local function damp(current: number, target: number, rate: number, dt: number): number
	return target + (current - target) * math.exp(-rate * dt)
end

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
end

function KnifeAnimator.update(self: Animator, dt: number, context: Context): Pose
	self.clock += dt
	self.time += dt

	local handPosition, handRotation, knifePosition, knifeRotation = ZERO, ZERO, ZERO, ZERO
	local keys = tracks(self)
	if keys then
		local last = keys[#keys]
		if self.time >= last.t then
			self.action = "idle"
			self.time = 0
		else
			for i = 1, #keys - 1 do
				local a, b = keys[i], keys[i + 1]
				if self.time >= a.t and self.time <= b.t then
					local alpha = smooth((self.time - a.t) / (b.t - a.t))
					handPosition = a.hp:Lerp(b.hp, alpha)
					handRotation = a.hr:Lerp(b.hr, alpha)
					knifePosition = a.kp:Lerp(b.kp, alpha)
					knifeRotation = a.kr:Lerp(b.kr, alpha)
					break
				end
			end
		end
	end

	-- Sway lags behind the camera.
	self.swayX = math.clamp(damp(self.swayX, 0, 10, dt) + context.lookX * 0.35, -0.25, 0.25)
	self.swayY = math.clamp(damp(self.swayY, 0, 10, dt) + context.lookY * 0.35, -0.2, 0.2)

	-- Landing dip is a damped spring kicked by the impact.
	if context.landImpact > 8 then
		self.landVelocity -= math.min(context.landImpact, 90) * 0.06
	end
	local step = math.min(dt, 1 / 30)
	self.landVelocity += (-160 * self.land - 16 * self.landVelocity) * step
	self.land = math.clamp(self.land + self.landVelocity * step, -0.6, 0.3)

	self.air = damp(self.air, if context.onGround then 0 else 1, 8, dt)
	self.surf = damp(self.surf, context.surfSide, 8, dt)

	local speedAlpha = math.clamp((context.speed - 30) / 170, 0, 1)
	local bobWeight = if context.onGround then math.clamp(context.speed / 24, 0, 1) else 0
	self.bobPhase += dt * 10 * bobWeight
	local bob = V(math.cos(self.bobPhase) * 0.06, -math.abs(math.sin(self.bobPhase)) * 0.07, 0) * bobWeight

	local breathe = math.sin(self.clock * 1.7) * 0.02
	-- High speed pulls the hand in and makes it flutter.
	local flutter = V(math.sin(self.clock * 37) * 0.012, math.cos(self.clock * 29) * 0.012, 0) * speedAlpha

	handPosition += bob + flutter + V(
		self.swayX - self.surf * 0.12,
		breathe + self.land - self.swayY + self.air * 0.06,
		speedAlpha * 0.2
	)
	handRotation += V(
		self.air * 6 + self.land * 20 - self.swayY * 20,
		self.swayX * 30,
		-self.surf * 16 + self.air * 5 + speedAlpha * 10
	)

	return {
		handPosition = handPosition,
		handRotation = handRotation,
		knifePosition = knifePosition,
		knifeRotation = knifeRotation,
		swinging = self.action == "light"
			or self.action == "heavy"
			or self.action == "flip"
			or self.action == "inspect",
	}
end

return KnifeAnimator
