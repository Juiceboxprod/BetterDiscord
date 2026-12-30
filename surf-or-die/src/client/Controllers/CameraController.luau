--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementSim = require(Shared.Movement.MovementSim)

local Settings = require(script.Parent.Settings)

local MAX_FOV = 112

local CameraController = {}

local fov = 90
local dip = 0
local dipVelocity = 0
local roll = 0
local slide = 0
local kick = 0

-- A short FOV kick for rewards.
function CameraController.punch(amount: number)
	if Settings.cameraMotion then
		kick = math.min(14, kick + amount)
	end
end

function CameraController.update(
	dt: number,
	state: MovementSim.State,
	position: Vector3,
	yaw: number,
	pitch: number,
	eyeHeight: number
)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local motion = Settings.cameraMotion
	if motion and state.landImpact > 15 then
		dipVelocity -= math.min(state.landImpact, 100) * 0.12
	end
	local step = math.min(dt, 1 / 30)
	dipVelocity += (-190 * dip - 20 * dipVelocity) * step
	dip = math.clamp(dip + dipVelocity * step, -1, 0.3)

	-- Lean away from whatever we are surfing or wall riding.
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local surface = if state.wallNormal ~= Vector3.zero then state.wallNormal else state.surfNormal
	local targetRoll = if motion then -surface:Dot(right) * math.rad(4) else 0
	roll += (targetRoll - roll) * (1 - math.exp(-8 * dt))
	slide += ((if state.sliding then -1.2 else 0) - slide) * (1 - math.exp(-12 * dt))

	-- Look rotation is applied raw: no smoothing on mouse input.
	camera.CFrame = CFrame.new(position + Vector3.new(0, eyeHeight + dip + slide, 0))
		* CFrame.fromEulerAnglesYXZ(pitch, yaw, roll)

	local speed = state.velocity.Magnitude
	local target = Settings.baseFov
	if Settings.dynamicFov then
		target += math.max(0, MAX_FOV - Settings.baseFov) * math.clamp((speed - 24) / 150, 0, 1)
	end
	fov += (target - fov) * (1 - math.exp(-5 * dt))
	kick *= math.exp(-7 * dt)
	camera.MaxAxisFieldOfView = math.min(120, fov + kick)
end

return CameraController
