--!strict
-- Draws the hand and knife in front of the camera from KnifeAnimator poses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KnifeConfig = require(Shared.Config.KnifeConfig)
local KnifeAnimator = require(Shared.Knife.KnifeAnimator)
local MovementSim = require(Shared.Movement.MovementSim)
local Palette = require(Shared.Config.Palette)

local Settings = require(script.Parent.Settings)

-- Everything is built small and close so it rarely pokes through walls.
local SCALE = 0.45
local HAND_HOME = Vector3.new(1.25, -1.15, -2.4)
local KNIFE_GRIP = CFrame.Angles(math.rad(-25), math.rad(55), math.rad(18))

type Piece = { part: BasePart, offset: CFrame }

local Viewmodel = { index = 1 }

local model: Model? = nil
local handPieces: { Piece } = {}
local knifePieces: { Piece } = {}
local trail: Trail? = nil
local sparkles: ParticleEmitter? = nil
local animator = KnifeAnimator.new("standard")
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function sound(id: string, volume: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.Parent = script
	return s
end

local swing = sound("rbxasset://sounds/swordslash.wav", 0.35)
local draw = sound("rbxasset://sounds/unsheath.wav", 0.25)

local function makePart(spec: KnifeConfig.PieceSpec, parent: Instance): Piece
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
		part.Size = spec.size * SCALE
	else
		local block = Instance.new("Part")
		if spec.shape == "Ball" then
			block.Shape = Enum.PartType.Ball
		elseif spec.shape == "Cylinder" then
			block.Shape = Enum.PartType.Cylinder
		end
		block.Size = spec.size * SCALE
		part = block
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = Color3.fromHex(spec.color)
	part.Material = (Enum.Material :: any)[spec.material]
	part.Transparency = spec.transparency or 0
	part.Parent = parent
	return { part = part, offset = CFrame.new(spec.offset * SCALE) }
end

local function handSpec(size: Vector3, offset: Vector3, color: Color3): KnifeConfig.PieceSpec
	return { shape = "Block", size = size, offset = offset, color = color:ToHex(), material = "SmoothPlastic" }
end

function Viewmodel.equip(index: number)
	local count = #KnifeConfig.knives
	Viewmodel.index = (index - 1) % count + 1
	local knife = KnifeConfig.knives[Viewmodel.index]

	if model then
		model:Destroy()
	end
	local holder = Instance.new("Model")
	holder.Name = "Viewmodel"
	model = holder
	handPieces, knifePieces = {}, {}

	-- A chunky cartoon glove and sleeve.
	for _, spec in
		{
			handSpec(Vector3.new(0.62, 0.62, 0.72), Vector3.new(0, -0.05, 0.05), Palette.white),
			handSpec(Vector3.new(0.3, 0.3, 0.5), Vector3.new(-0.32, 0.2, -0.05), Palette.white),
			handSpec(Vector3.new(0.72, 0.72, 0.3), Vector3.new(0.08, -0.14, 0.5), Palette.black),
			handSpec(Vector3.new(0.6, 0.6, 1.8), Vector3.new(0.25, -0.4, 1.5), Palette.purple),
		}
	do
		table.insert(handPieces, makePart(spec, holder))
	end
	for _, spec in knife.pieces do
		table.insert(knifePieces, makePart(spec, holder))
	end

	local blade = knifePieces[math.min(3, #knifePieces)].part
	local low = Instance.new("Attachment")
	low.Position = Vector3.new(0, -blade.Size.Y / 2, 0)
	low.Parent = blade
	local high = Instance.new("Attachment")
	high.Position = Vector3.new(0, blade.Size.Y / 2, 0)
	high.Parent = blade
	local newTrail = Instance.new("Trail")
	newTrail.Attachment0 = low
	newTrail.Attachment1 = high
	newTrail.Color = ColorSequence.new(Color3.fromHex(knife.trailColor))
	newTrail.Transparency = NumberSequence.new(0.35, 1)
	newTrail.Lifetime = 0.12
	newTrail.LightEmission = 0.6
	newTrail.Enabled = false
	newTrail.Parent = blade
	trail = newTrail

	sparkles = nil
	if knife.sparkle then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromHex(knife.sparkle))
		emitter.Size = NumberSequence.new(0.05, 0)
		emitter.Lifetime = NumberRange.new(0.25, 0.5)
		emitter.Speed = NumberRange.new(0.2, 0.5)
		emitter.Rate = 14
		emitter.LockedToPart = true
		emitter.LightEmission = 1
		emitter.Parent = blade
		sparkles = emitter
	end

	-- Comic outline.
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Palette.black
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = holder

	parts, frames = {}, {}
	for _, list in { handPieces, knifePieces } do
		for _, piece in list do
			table.insert(parts, piece.part)
		end
	end
	holder.Parent = workspace.CurrentCamera
	animator = KnifeAnimator.new(knife.animationSet)
	draw:Play()
end

function Viewmodel.name(): string
	return KnifeConfig.knives[Viewmodel.index].name
end

function Viewmodel.play(action: KnifeAnimator.Action)
	if KnifeAnimator.play(animator, action) and (action == "light" or action == "heavy") then
		swing.PlaybackSpeed = if action == "heavy" then 0.8 else 1.1
		swing:Play()
	end
end

local function angles(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

function Viewmodel.update(dt: number, state: MovementSim.State, lookYaw: number, lookPitch: number)
	local camera = workspace.CurrentCamera
	if not camera or not model then
		return
	end
	local surface = if state.wallNormal ~= Vector3.zero then state.wallNormal else state.surfNormal
	local pose = KnifeAnimator.update(animator, dt, {
		speed = state.velocity.Magnitude,
		onGround = state.onGround,
		surfSide = -surface:Dot(camera.CFrame.RightVector),
		lookX = lookYaw,
		lookY = lookPitch,
		landImpact = state.landImpact,
	})

	local hand = camera.CFrame * CFrame.new((HAND_HOME + pose.handPosition) * SCALE) * angles(pose.handRotation)
	local knife = hand * CFrame.new(pose.knifePosition * SCALE) * KNIFE_GRIP * angles(pose.knifeRotation)

	local n = 0
	for _, piece in handPieces do
		n += 1
		frames[n] = hand * piece.offset
	end
	for _, piece in knifePieces do
		n += 1
		frames[n] = knife * piece.offset
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	if trail then
		trail.Enabled = pose.swinging and Settings.quality > 1
	end
	if sparkles then
		sparkles.Enabled = Settings.quality == 3
	end
end

return Viewmodel
