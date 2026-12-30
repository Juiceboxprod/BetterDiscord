--!strict
-- Runs the shared simulation at a fixed tick and keeps the server informed.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared.Config.MovementConfig)
local MessageConfig = require(Shared.Config.MessageConfig)
local MovementSim = require(Shared.Movement.MovementSim)
local FixedStep = require(Shared.Movement.FixedStep)
local BrushWorld = require(Shared.Movement.BrushWorld)
local BrushBuilder = require(Shared.Map.BrushBuilder)
local MapTypes = require(Shared.Map.MapTypes)
local Remotes = require(Shared.Net.Remotes)

local InputController = require(script.Parent.InputController)
local Settings = require(script.Parent.Settings)

local SEND_INTERVAL = 1 / 30
local CHECKPOINT_RADIUS = 14

local config: MovementConfig.MovementConfig = table.clone(MovementConfig)

local MovementController = {
	config = config, -- live copy, edited by the tuning panel
	state = MovementSim.newState(Vector3.new(0, 200, 0)),
	yaw = 0,
	pitch = 0,
	renderPosition = Vector3.new(0, 200, 0),
	wishDirection = Vector3.zero,
	substeps = 0,
	ready = false,
	checkpoint = 2, -- start facing the ring line
	teleports = 0,
	-- Position before this frame's ticks, for swept pickup tests.
	frameStart = Vector3.new(0, 200, 0),
}

local messageEvent = Instance.new("BindableEvent")
MovementController.message = messageEvent.Event

local definition: MapTypes.MapDefinition
local world = BrushWorld.new()
local worldDirty = true
local stepper = FixedStep.new()
local previousPosition = MovementController.state.position
local stepOffset = 0
local epoch = 0
local sendTimer = 0
local requestedAt = -10
local fastAnnounced = false

local input: MovementSim.Input = {
	moveX = 0,
	moveZ = 0,
	yaw = 0,
	jumpPressed = false,
	jumpHeld = false,
	slideHeld = false,
}

local function say(category: string)
	local lines = MessageConfig[category]
	if lines then
		messageEvent:Fire(lines[math.random(#lines)])
	end
end

function MovementController.respawn(index: number?)
	local now = os.clock()
	if now - requestedAt < 0.6 then
		return
	end
	requestedAt = now
	Remotes.reliable("RequestRespawn"):FireServer(index or MovementController.checkpoint)
end

local function rebuildWorld()
	worldDirty = false
	world =
		BrushBuilder.fromParts(CollectionService:GetTagged("SurfSolid"), CollectionService:GetTagged("SurfLaunchPad"))
end

function MovementController.start(map: MapTypes.MapDefinition)
	definition = map
	if not workspace:GetAttribute("MapReady") then
		workspace:GetAttributeChangedSignal("MapReady"):Wait()
	end

	for _, tag in { "SurfSolid", "SurfLaunchPad" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function()
			worldDirty = true
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function()
			worldDirty = true
		end)
	end
	rebuildWorld()

	Remotes.reliable("Teleport").OnClientEvent:Connect(function(newEpoch: number, position: Vector3, yaw: number?)
		epoch = newEpoch
		local peak = MovementController.state.peakSpeed
		MovementController.state = MovementSim.newState(position)
		MovementController.state.peakSpeed = peak
		previousPosition = position
		MovementController.frameStart = position
		MovementController.teleports += 1
		MovementController.renderPosition = position
		stepOffset = 0
		if yaw then
			MovementController.yaw = math.rad(yaw)
			MovementController.pitch = 0
		end
		MovementController.ready = true
	end)

	-- The server creates our session slightly after we join; ask until it answers.
	task.spawn(function()
		while not MovementController.ready do
			MovementController.respawn(MovementController.checkpoint)
			task.wait(1)
		end
	end)
end

local function updateCheckpoint(state: MovementSim.State)
	if not state.onGround then
		return
	end
	for index, checkpoint in definition.checkpoints do
		if index ~= MovementController.checkpoint then
			if (state.position - checkpoint.position).Magnitude < CHECKPOINT_RADIUS then
				MovementController.checkpoint = index
				say("checkpoint")
			end
		end
	end
end

local function send(dt: number)
	sendTimer += dt
	if sendTimer < SEND_INTERVAL then
		return
	end
	sendTimer %= SEND_INTERVAL
	local state = MovementController.state
	Remotes.unreliable("MoveState"):FireServer(epoch, state.position, state.velocity, MovementController.yaw)

	-- Keep the hidden local character with us for anything that reads its position.
	local character = Players.LocalPlayer.Character
	if character and character.PrimaryPart then
		character:PivotTo(CFrame.new(state.position) * CFrame.Angles(0, MovementController.yaw, 0))
	end
end

-- Returns the state so callers can react to this frame's events.
function MovementController.update(dt: number, lookYaw: number, lookPitch: number): MovementSim.State
	MovementController.yaw += lookYaw
	MovementController.pitch = math.clamp(MovementController.pitch + lookPitch, math.rad(-89), math.rad(89))

	local state = MovementController.state
	state.jumpCount = 0
	state.landImpact = 0
	state.launched = false
	if not MovementController.ready then
		return state
	end
	if worldDirty then
		rebuildWorld()
	end

	config.autoHop = Settings.autoHop
	input.moveX = InputController.moveX
	input.moveZ = InputController.moveZ
	input.yaw = MovementController.yaw
	input.jumpHeld = InputController.jumpHeld
	input.slideHeld = InputController.slideHeld
	MovementController.wishDirection = MovementSim.wishDirection(input)

	MovementController.frameStart = state.position
	local steps, alpha = FixedStep.advance(stepper, dt, config.tickRate, config.maxSubsteps)
	MovementController.substeps = steps
	for i = 1, steps do
		-- A press belongs to exactly one tick, and waits for the next frame if none ran.
		input.jumpPressed = i == 1 and InputController.consumeJump()
		previousPosition = state.position
		local wasGrounded = state.onGround
		MovementSim.step(state, input, world, config, 1 / config.tickRate)
		-- Smooth out instant height changes from stair stepping.
		local rise = state.position.Y - previousPosition.Y
		if wasGrounded and state.onGround and rise > 0.35 then
			stepOffset -= rise
			previousPosition += Vector3.new(0, rise, 0)
		end
	end

	stepOffset *= math.exp(-14 * dt)
	MovementController.renderPosition = previousPosition:Lerp(state.position, alpha) + Vector3.new(0, stepOffset, 0)

	if state.launched then
		say("launch")
	end
	local speed = state.velocity.Magnitude
	if speed > 150 and not fastAnnounced then
		fastAnnounced = true
		say("highSpeed")
	elseif speed < 100 then
		fastAnnounced = false
	end

	updateCheckpoint(state)
	if state.position.Y < definition.killY then
		if os.clock() - requestedAt >= 0.6 then
			say("fall")
		end
		MovementController.respawn()
	end
	send(dt)
	return state
end

return MovementController
