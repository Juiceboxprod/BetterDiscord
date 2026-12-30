--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KnifeConfig = require(Shared.Config.KnifeConfig)
local LootConfig = require(Shared.Config.LootConfig)
local Palette = require(Shared.Config.Palette)
local Score = require(Shared.Game.Score)
local RaceClock = require(Shared.Game.RaceClock)
local MapTypes = require(Shared.Map.MapTypes)
local Remotes = require(Shared.Net.Remotes)
local MovementTestMap = require(Shared.Map.MovementTestMap)

local Controllers = script.Controllers
local InputController = require(Controllers.InputController)
local MovementController = require(Controllers.MovementController)
local CameraController = require(Controllers.CameraController)
local Viewmodel = require(Controllers.Viewmodel)
local RemoteCharacters = require(Controllers.RemoteCharacters)
local PickupController = require(Controllers.PickupController)

local UI = script.UI
local Speedometer = require(UI.Speedometer)
local Hud = require(UI.Hud)
local DebugTools = require(UI.DebugTools)
local SettingsMenu = require(UI.SettingsMenu)
local TouchControls = require(UI.TouchControls)
local Juice = require(UI.Juice)
local ScoreHud = require(UI.ScoreHud)
local CrateReveal = require(UI.CrateReveal)
local TitleCard = require(UI.TitleCard)

local player = Players.LocalPlayer

-- Roblox's own walking controls and touch buttons are replaced entirely.
local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: ModuleScript
local controls = (require(playerModule) :: any):GetControls()
controls:Disable()

for _, coreGui in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	StarterGui:SetCoreGuiEnabled(coreGui, false)
end

Speedometer.start()
Hud.start()
DebugTools.start()
SettingsMenu.start()
TouchControls.start()
InputController.start()
RemoteCharacters.start()
Juice.start()
ScoreHud.start()
CrateReveal.start()

local score = Score.new()
local events: { Score.Event } = {}
local clock = RaceClock.new()

local function flushEvents()
	for _, event in events do
		ScoreHud.event(event)
	end
	table.clear(events)
end

-- Knives you own this session. Boxes add to it.
local owned: { [string]: boolean } = { [LootConfig.starterKnife] = true }

local function equip(index: number)
	Viewmodel.equip(index)
	Hud.setKnifeName(Viewmodel.name())
end

local function cycle(direction: number)
	local count = #KnifeConfig.knives
	for offset = 1, count - 1 do
		local index = (Viewmodel.index - 1 + direction * offset) % count + 1
		if owned[KnifeConfig.knives[index].id] then
			equip(index)
			return
		end
	end
	Hud.say("Open boxes to find more knives.")
end

local function slash()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local popped = PickupController.slash(camera.CFrame)
	for _ = 1, popped do
		Score.collect(score, "slash", events)
	end
	if popped > 0 then
		Juice.sound("slash", 1.2, 0.6)
		Juice.sound("ping", 1.6, 0.5)
		Juice.confetti(18 * popped)
		CameraController.punch(6)
		flushEvents()
	end
end

local ringChain, lastRing = 0, 0

local function onPickup(pickup: MapTypes.Pickup, index: number)
	local now = os.clock()
	if pickup.kind == "ring" then
		-- Chained rings climb in pitch.
		ringChain = if now - lastRing < 6 then math.min(ringChain + 1, 12) else 0
		lastRing = now
		Juice.sound("ping", 1 + ringChain * 0.09, 0.55)
		Juice.flash(Palette.yellow, 0.1)
		CameraController.punch(4)
		Score.collect(score, "ring", events)
	elseif pickup.kind == "balloon" then
		Juice.sound("pop", 1.7, 0.6)
		Juice.confetti(10)
		Score.collect(score, "balloon", events)
	elseif pickup.kind == "crate" then
		Juice.sound("tick", 0.6, 0.6)
		CameraController.punch(5)
		Remotes.reliable("RequestCrate"):FireServer(index)
	elseif pickup.kind == "start" then
		RaceClock.start(clock, pickup.course :: string, now)
		ScoreHud.announce(`{pickup.course}: GO!`, Palette.acid)
		Juice.fanfare(2)
	else
		local course = pickup.course :: string
		local time, record = RaceClock.finish(clock, course, now)
		if time then
			ScoreHud.announce(
				string.format("%s %.2fs%s", course, time, if record then " · NEW BEST!" else ""),
				if record then Palette.yellow else Palette.white
			)
			if record then
				Juice.fanfare(6)
				Juice.confetti(90)
				Juice.flash(Palette.yellow, 0.3)
			end
		end
	end
	flushEvents()
end

Remotes.reliable("CrateResult").OnClientEvent:Connect(function(_: number, rarity: number, knife: string, isNew: boolean)
	CrateReveal.play(rarity, knife, isNew, function()
		owned[knife] = true
		Score.collect(score, "crate", events)
		flushEvents()
		if isNew then
			for i, spec in KnifeConfig.knives do
				if spec.id == knife then
					equip(i)
					Viewmodel.play("flip")
				end
			end
		end
	end)
end)

MovementController.message:Connect(Hud.say)
InputController.action:Connect(function(name: string)
	local checkpoint = tonumber(string.match(name, "^checkpoint(%d)$"))
	if TitleCard.open then
		return
	elseif name == "menu" then
		SettingsMenu.toggle()
	elseif InputController.menuOpen then
		return
	elseif name == "inspect" or name == "flip" then
		Viewmodel.play(name :: any)
	elseif name == "light" or name == "heavy" then
		Viewmodel.play(name :: any)
		slash()
	elseif name == "skip" then
		CrateReveal.skip()
	elseif name == "unlockAll" and RunService:IsStudio() then
		for _, knife in KnifeConfig.knives do
			owned[knife.id] = true
		end
		Hud.say("Studio: every knife unlocked")
	elseif name == "nextKnife" then
		cycle(1)
	elseif name == "prevKnife" then
		cycle(-1)
	elseif name == "respawn" then
		MovementController.respawn()
	elseif name == "restart" then
		MovementController.checkpoint = 2
		MovementController.respawn(2)
	elseif checkpoint and MovementTestMap.checkpoints[checkpoint] then
		MovementController.checkpoint = checkpoint
		MovementController.respawn(checkpoint)
	elseif name == "debug" then
		DebugTools.toggleReadout()
	elseif name == "visuals" then
		DebugTools.toggleVisuals()
	elseif name == "tuning" then
		DebugTools.toggleTuning()
	end
end)

MovementController.start(MovementTestMap)
PickupController.start(MovementTestMap)
equip(1)
TitleCard.show()

local wind = Instance.new("Sound")
wind.SoundId = "rbxasset://sounds/action_falling.mp3"
wind.Looped = true
wind.Volume = 0
wind.Parent = script
wind:Play()

local jumpSound = Instance.new("Sound")
jumpSound.SoundId = "rbxasset://sounds/action_jump.mp3"
jumpSound.Volume = 0.3
jumpSound.Parent = script

local landSound = Instance.new("Sound")
landSound.SoundId = "rbxasset://sounds/action_jump_land.mp3"
landSound.Parent = script

local seenTeleports = 0
local lastYaw = 0

RunService:BindToRenderStep("SurfOrDie", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local lookYaw, lookPitch = InputController.update(dt)
	local state = MovementController.update(dt, lookYaw, lookPitch)
	CameraController.update(
		dt,
		state,
		MovementController.renderPosition,
		MovementController.yaw,
		MovementController.pitch,
		MovementController.config.eyeHeight
	)
	Viewmodel.update(dt, state, lookYaw, lookPitch)

	if MovementController.teleports ~= seenTeleports then
		-- Falling or resetting drops the combo and the race.
		seenTeleports = MovementController.teleports
		Score.wipeout(score, events)
		RaceClock.cancel(clock)
		lastYaw = MovementController.yaw
	elseif MovementController.ready then
		PickupController.update(MovementController.frameStart, state.position, onPickup)
		Score.update(score, dt, {
			speed = state.velocity.Magnitude,
			onGround = state.onGround,
			sliding = state.sliding,
			surfing = state.surfNormal ~= Vector3.zero,
			wallRiding = state.wallNormal ~= Vector3.zero,
			airTime = state.airTime,
			yawDelta = MovementController.yaw - lastYaw,
			jumped = state.jumpCount > 0,
		}, events)
		lastYaw = MovementController.yaw
	end
	flushEvents()
	ScoreHud.update(dt, score)
	ScoreHud.race(if clock.course then string.format("%s  %.2f", clock.course, os.clock() - clock.started) else "")
	RemoteCharacters.update()

	local speed = state.velocity.Magnitude
	Speedometer.update(speed, state.peakSpeed)
	Hud.update(dt, speed)
	DebugTools.update(dt)

	wind.Volume = math.clamp((speed - 35) / 150, 0, 1)
	wind.PlaybackSpeed = 0.8 + math.clamp(speed / 300, 0, 1)
	if state.jumpCount > 0 then
		jumpSound:Play()
	end
	if state.landImpact > 20 then
		landSound.Volume = math.clamp(state.landImpact / 90, 0.2, 0.8)
		landSound:Play()
	end
end)
