--!strict
export type RaceClock = { course: string?, started: number, best: { [string]: number } }

local RaceClock = {}

function RaceClock.new(): RaceClock
	return { course = nil, started = 0, best = {} }
end

function RaceClock.start(self: RaceClock, course: string, now: number)
	self.course = course
	self.started = now
end

function RaceClock.cancel(self: RaceClock)
	self.course = nil
end

-- Returns the time and whether it is a new best, or nil if this course was not running.
function RaceClock.finish(self: RaceClock, course: string, now: number): (number?, boolean)
	if self.course ~= course then
		return nil, false
	end
	self.course = nil
	local time = now - self.started
	local best = self.best[course]
	local record = best == nil or time < best
	if record then
		self.best[course] = time
	end
	return time, record
end

return RaceClock
