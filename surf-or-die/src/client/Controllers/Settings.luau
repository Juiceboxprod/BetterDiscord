--!strict
-- Player preferences for this session. Persistence arrives with player data in Phase 4.

local Settings = {
	sensitivity = 1, -- mouse, controller and touch look multiplier
	baseFov = 90, -- along the wider screen axis, like Source games
	dynamicFov = true,
	cameraMotion = true, -- landing dip and roll
	speedLines = true,
	reduceFlashes = false,
	autoHop = true,
	quality = 3, -- 1 low, 2 medium, 3 high
}

return Settings
