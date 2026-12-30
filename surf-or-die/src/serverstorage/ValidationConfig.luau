--!strict
-- Lives in ServerStorage so clients cannot read the thresholds.

return {
	speedTolerance = 1.2, -- multiple of maxSpeed allowed between samples
	burstSeconds = 1.5, -- how much unused travel time can be banked through a network stall
	slack = 8, -- studs of constant leeway for jitter
	maxSamplesPerSecond = 45,
	snapshotRate = 20,
	worldLimit = 20000,
}
