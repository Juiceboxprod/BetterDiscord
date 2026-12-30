--!strict
-- Movement readout (B / F3), world-space visualisation (V / F4) and live tuning (N / F2).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local MovementConfig = require(Shared.Config.MovementConfig)

local MovementController = require(script.Parent.Parent.Controllers.MovementController)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local UiKit = require(script.Parent.UiKit)

local DebugTools = {}

local readout: Frame
local readoutText: TextLabel
local tuning: Frame
local visuals: Folder
local frameTime = 0
local refresh = 0

local arrows: { [string]: BasePart } = {}
local hull: BasePart
local trail: { BasePart } = {}
local trailIndex = 0
local trailTimer = 0

local TUNABLE = {
	{ key = "groundSpeed", step = 1 },
	{ key = "jumpVelocity", step = 2 },
	{ key = "gravity", step = 5 },
	{ key = "airSpeedCap", step = 0.2 },
	{ key = "airAccel", step = 1 },
	{ key = "friction", step = 0.5 },
	{ key = "slideFriction", step = 0.05 },
	{ key = "wallRideGravityScale", step = 0.05 },
}

local function neon(name: string, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.Parent = visuals
	return part
end

local function buildTuning(gui: Frame)
	tuning = UiKit.panel(
		gui,
		UDim2.fromOffset(330, 60 + #TUNABLE * 34),
		UDim2.new(0, 16, 0, 60),
		Vector2.zero,
		Palette.purple
	)
	tuning.Visible = false
	local title = UiKit.label(tuning, "LIVE TUNING (session only)", 24, Palette.white)
	title.Size = UDim2.new(1, 0, 0, 36)

	local values = MovementController.config :: any
	for i, entry in TUNABLE do
		local y = 40 + (i - 1) * 34
		local label = UiKit.label(tuning, "", 19, Palette.white, Enum.Font.GothamBold)
		label.Size = UDim2.fromOffset(230, 28)
		label.Position = UDim2.fromOffset(12, y)
		label.TextXAlignment = Enum.TextXAlignment.Left
		local function show()
			label.Text = `{entry.key}: {string.format("%.2f", values[entry.key])}`
		end
		for j, direction in { -1, 1 } do
			local button = UiKit.button(tuning, if direction < 0 then "-" else "+", Palette.yellow, function()
				values[entry.key] = math.max(0, values[entry.key] + entry.step * direction)
				show()
			end)
			button.Size = UDim2.fromOffset(30, 28)
			button.Position = UDim2.fromOffset(248 + (j - 1) * 38, y)
		end
		show()
	end
	local reset = UiKit.button(tuning, "RESET", Palette.acid, function()
		for _, entry in TUNABLE do
			values[entry.key] = (MovementConfig :: any)[entry.key]
		end
		tuning:Destroy()
		buildTuning(gui)
		tuning.Visible = true
	end)
	reset.Size = UDim2.fromOffset(90, 26)
	reset.AnchorPoint = Vector2.new(0.5, 0)
	reset.Position = UDim2.new(0.5, 0, 1, 6)
end

function DebugTools.start()
	local gui = UiKit.screen("DebugTools", 5)
	readout = UiKit.panel(gui, UDim2.fromOffset(270, 190), UDim2.new(1, -16, 0, 16), Vector2.new(1, 0), Palette.black)
	readout.BackgroundTransparency = 0.25
	readout.Visible = false
	readoutText = UiKit.label(readout, "", 16, Palette.acid, Enum.Font.Code)
	readoutText.Size = UDim2.new(1, -20, 1, -16)
	readoutText.Position = UDim2.fromOffset(10, 8)
	readoutText.TextXAlignment = Enum.TextXAlignment.Left
	readoutText.TextYAlignment = Enum.TextYAlignment.Top
	buildTuning(gui)

	visuals = Instance.new("Folder")
	visuals.Name = "MovementDebug"
	arrows.velocity = neon("Velocity", Palette.acid)
	arrows.wish = neon("Wish", Palette.yellow)
	arrows.normal = neon("Normal", Palette.pink)
	hull = neon("Hull", Palette.white)
	hull.Transparency = 0.8
	for i = 1, 60 do
		trail[i] = neon("Path", Palette.purple)
		trail[i].Size = Vector3.new(0.35, 0.35, 0.35)
	end
end

function DebugTools.toggleReadout()
	readout.Visible = not readout.Visible
end

function DebugTools.toggleTuning()
	-- Tuning changes physics, so it is limited to Studio.
	if RunService:IsStudio() then
		tuning.Visible = not tuning.Visible
		InputController.cursorFree = tuning.Visible
	end
end

function DebugTools.toggleVisuals()
	visuals.Parent = if visuals.Parent then nil else workspace
end

local function arrow(part: BasePart, from: Vector3, vector: Vector3)
	local length = vector.Magnitude
	if length < 0.05 then
		part.Transparency = 1
		return
	end
	part.Transparency = 0
	part.Size = Vector3.new(0.15, 0.15, length)
	part.CFrame = CFrame.lookAt(from + vector / 2, from + vector)
end

function DebugTools.update(dt: number)
	frameTime += (dt - frameTime) * 0.1
	local state = MovementController.state

	if visuals.Parent then
		local config = MovementController.config
		local position = MovementController.renderPosition
		local feet = position - Vector3.new(0, config.hullHalfHeight - 0.3, 0)
		arrow(arrows.velocity, feet, state.velocity * 0.12)
		arrow(arrows.wish, feet, MovementController.wishDirection * 5)
		local normal = if state.onGround then state.groundNormal else state.surfNormal
		arrow(arrows.normal, feet, normal * 5)
		hull.Size = Vector3.new(config.hullHalfWidth, config.hullHalfHeight, config.hullHalfWidth) * 2
		hull.CFrame = CFrame.new(position)
		trailTimer += dt
		if trailTimer > 0.1 then
			trailTimer = 0
			trailIndex = trailIndex % #trail + 1
			trail[trailIndex].Position = feet
		end
	end

	refresh += dt
	if not readout.Visible or refresh < 0.08 then
		return
	end
	refresh = 0
	local v = state.velocity
	local ground = if state.onGround
		then (if state.sliding then "SLIDING" else "GROUND")
		elseif state.wallNormal ~= Vector3.zero then "WALL"
		elseif state.surfNormal ~= Vector3.zero then "SURF"
		else "AIR"
	readoutText.Text = string.format(
		"speed     %6.1f\nflat      %6.1f\npeak      %6.1f\nvel  %5.0f %5.0f %5.0f\nstate     %s\nramp      %5.1f deg\nair time  %5.2f s\nframe     %5.1f ms\nsim ticks %d",
		v.Magnitude,
		Vector3.new(v.X, 0, v.Z).Magnitude,
		state.peakSpeed,
		v.X,
		v.Y,
		v.Z,
		ground,
		state.rampAngle,
		state.airTime,
		frameTime * 1000,
		MovementController.substeps
	)
end

return DebugTools
