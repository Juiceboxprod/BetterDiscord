--!strict
-- Style combos: keep flowing to grow the pot and multiplier, land safely to bank it,
-- fall and lose it. Local only; nothing here grants anything persistent.

export type Frame = {
	speed: number,
	onGround: boolean,
	sliding: boolean,
	surfing: boolean,
	wallRiding: boolean,
	airTime: number,
	yawDelta: number,
	jumped: boolean,
}

export type Event = { type: "trick" | "bank" | "lost", text: string, points: number }

export type Score = {
	pot: number,
	multiplier: number,
	total: number,
	best: number,
	idle: number,
	spin: number,
	spins: number,
	hops: number,
	milestone: number,
	bigAir: boolean,
	wasWall: boolean,
}

local Score = {}

local BANK_DELAY = 1.2
local MAX_MULTIPLIER = 25
local FLOW_SPEED = 30

local milestones = {
	{ speed = 75, text = "SPICY" },
	{ speed = 125, text = "UNHINGED" },
	{ speed = 200, text = "ACTUALLY ILLEGAL" },
}

local ranks = {
	{ from = 0, text = "MID" },
	{ from = 1000, text = "CLEAN" },
	{ from = 5000, text = "COOKING" },
	{ from = 15000, text = "ABSOLUTE CINEMA" },
	{ from = 40000, text = "ILLEGALLY SMOOTH" },
}

local pickups = {
	ring = { text = "RING", points = 200 },
	balloon = { text = "BONK", points = 300 },
	slash = { text = "SLICED", points = 600 },
	crate = { text = "DOPAMINE", points = 500 },
}

function Score.new(): Score
	return {
		pot = 0,
		multiplier = 1,
		total = 0,
		best = 0,
		idle = 0,
		spin = 0,
		spins = 0,
		hops = 0,
		milestone = 0,
		bigAir = false,
		wasWall = false,
	}
end

function Score.rank(points: number): string
	local text = ranks[1].text
	for _, rank in ranks do
		if points >= rank.from then
			text = rank.text
		end
	end
	return text
end

local function emit(events: { Event }, kind: "trick" | "bank" | "lost", text: string, points: number)
	local event: Event = { type = kind, text = text, points = points }
	table.insert(events, event)
end

local function reset(self: Score)
	self.pot = 0
	self.multiplier = 1
	self.idle = 0
	self.spin = 0
	self.spins = 0
	self.hops = 0
	self.milestone = 0
	self.bigAir = false
end

local function trick(self: Score, events: { Event }, text: string, points: number)
	self.pot += points
	self.multiplier = math.min(MAX_MULTIPLIER, self.multiplier + 1)
	self.idle = 0
	emit(events, "trick", text, points)
end

function Score.collect(self: Score, kind: "ring" | "balloon" | "slash" | "crate", events: { Event })
	local pickup = pickups[kind]
	trick(self, events, pickup.text, pickup.points)
end

function Score.wipeout(self: Score, events: { Event })
	if self.pot >= 1 then
		emit(events, "lost", "COOKED", math.floor(self.pot * self.multiplier))
	end
	reset(self)
end

function Score.update(self: Score, dt: number, frame: Frame, events: { Event })
	local grounded = frame.onGround and not frame.sliding
	local flowing = frame.speed >= FLOW_SPEED and not grounded

	if flowing then
		local style = if frame.surfing or frame.wallRiding then 2 else 1
		self.pot += (frame.speed - 20) * dt * style
		self.idle = 0

		for i = self.milestone + 1, #milestones do
			if frame.speed >= milestones[i].speed then
				self.milestone = i
				trick(self, events, milestones[i].text, 250 * i)
			end
		end
		if frame.jumped then
			self.hops += 1
			if self.hops % 3 == 0 then
				trick(self, events, `HOP CHAIN x{self.hops}`, 150)
			end
		end
	end

	-- Spins only count in open air.
	if frame.onGround or frame.surfing or frame.wallRiding then
		self.spin, self.spins = 0, 0
		self.bigAir = false
	else
		self.spin += frame.yawDelta
		if math.abs(self.spin) >= math.pi * 2 * (self.spins + 1) and frame.airTime > 0.3 then
			self.spins += 1
			trick(self, events, `{self.spins * 360} NO CAP`, 500 * self.spins)
		end
		if frame.airTime > 2.5 and not self.bigAir then
			self.bigAir = true
			trick(self, events, "FREQUENT FLYER", 400)
		end
	end

	if frame.wallRiding and not self.wasWall then
		trick(self, events, "WALL GREMLIN", 250)
	end
	self.wasWall = frame.wallRiding

	if grounded then
		self.idle += dt
		if self.idle >= BANK_DELAY and self.pot >= 1 then
			local points = math.floor(self.pot * self.multiplier)
			self.total += points
			self.best = math.max(self.best, points)
			emit(events, "bank", Score.rank(points), points)
			reset(self)
		end
	end
end

return Score
