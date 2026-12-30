--!strict
-- Snapshot buffer that smooths other players between network updates.

export type Sample = { time: number, position: Vector3, yaw: number }
export type Interpolator = { samples: { Sample } }

local Interpolator = {}

function Interpolator.new(): Interpolator
	return { samples = {} }
end

function Interpolator.push(self: Interpolator, time: number, position: Vector3, yaw: number)
	local samples = self.samples
	local last = samples[#samples]
	if last and time <= last.time then
		return -- unreliable events can arrive out of order
	end
	table.insert(samples, { time = time, position = position, yaw = yaw })
	if #samples > 20 then
		table.remove(samples, 1)
	end
end

function Interpolator.sample(self: Interpolator, time: number): (Vector3?, number)
	local samples = self.samples
	if #samples == 0 then
		return nil, 0
	end
	for i = #samples, 1, -1 do
		local a = samples[i]
		if a.time <= time then
			local b = samples[i + 1]
			if not b then
				return a.position, a.yaw
			end
			local alpha = (time - a.time) / (b.time - a.time)
			local turn = (b.yaw - a.yaw + math.pi) % (2 * math.pi) - math.pi
			return a.position:Lerp(b.position, alpha), a.yaw + turn * alpha
		end
	end
	return samples[1].position, samples[1].yaw
end

return Interpolator
