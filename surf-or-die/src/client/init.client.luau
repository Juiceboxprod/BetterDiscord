--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementTestMap = require(Shared.Map.MovementTestMap)

local Controllers = script.Controllers
local InputController = require(Controllers.InputController)
local MovementController = require(Controllers.MovementController)
local CameraController = require(Controllers.CameraController)
local Viewmodel = require(Controllers.Viewmodel)
local RemoteCharacters = require(Controllers.RemoteCharacters)

local UI = script.UI
local Speedometer = require(UI.Speedometer)
local Hud = require(UI.Hud)
local DebugTools = require(UI.DebugTools)
local SettingsMenu = require(UI.SettingsMenu)
local TouchControls = require(UI.TouchControls)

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

local function equip(index: number)
	Viewmodel.equip(index)
	Hud.setKnifeName(Viewmodel.name())
end

MovementController.message:Connect(Hud.say)
InputController.action:Connect(function(name: string)
	local checkpoint = tonumber(string.match(name, "^checkpoint(%d)$"))
	if name == "menu" then
		SettingsMenu.toggle()
	elseif InputController.menuOpen then
		return
	elseif name == "inspect" or name == "flip" or name == "light" or name == "heavy" then
		Viewmodel.play(name :: any)
	elseif name == "nextKnife" then
		equip(Viewmodel.index + 1)
	elseif name == "prevKnife" then
		equip(Viewmodel.index - 1)
	elseif name == "respawn" then
		MovementController.respawn()
	elseif name == "restart" then
		MovementController.checkpoint = 1
		MovementController.respawn(1)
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
equip(1)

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
