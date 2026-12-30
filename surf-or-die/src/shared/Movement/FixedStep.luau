--!strict
-- Turns variable frame times into a bounded number of fixed simulation ticks.

export type FixedStep = { accumulator: number }

local FixedStep = {}

function FixedStep.new(): FixedStep
	return { accumulator = 0 }
end

-- Returns how many ticks to run and the 0..1 blend between the last two for rendering.
function FixedStep.advance(self: FixedStep, frameTime: number, tickRate: number, maxSubsteps: number): (number, number)
	local dt = 1 / tickRate
	self.accumulator += math.max(frameTime, 0)
	local steps = math.floor(self.accumulator / dt + 1e-6)
	if steps > maxSubsteps then
		steps = maxSubsteps
		self.accumulator = 0
	else
		self.accumulator = math.max(0, self.accumulator - steps * dt)
	end
	return steps, math.clamp(self.accumulator / dt, 0, 1)
end

return FixedStep
