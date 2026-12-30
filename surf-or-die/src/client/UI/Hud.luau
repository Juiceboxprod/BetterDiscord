--!strict
-- Speed lines, pop-up quips, the crosshair and the control hints.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local Settings = require(script.Parent.Parent.Controllers.Settings)
local UiKit = require(script.Parent.UiKit)

local LINES = 28

local Hud = {}

local toast: TextLabel
local knifeName: TextLabel
local lines: { Frame } = {}
local linesGui: ScreenGui
local toastId = 0
local lineTimer = 0

function Hud.start()
	linesGui = Instance.new("ScreenGui")
	linesGui.Name = "SpeedLines"
	linesGui.IgnoreGuiInset = true
	linesGui.ResetOnSpawn = false
	for i = 1, LINES do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Palette.white
		line.Visible = false
		line.Parent = linesGui
		lines[i] = line
	end
	linesGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

	local gui = UiKit.screen("Hud", 1)

	local dot = UiKit.panel(gui, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Palette.acid)
	local dotStroke = dot:FindFirstChildOfClass("UIStroke")
	if dotStroke then
		dotStroke.Thickness = 1.5
	end

	toast = UiKit.label(gui, "", 40, Palette.yellow)
	toast.Size = UDim2.new(1, 0, 0, 50)
	toast.Position = UDim2.fromScale(0, 0.2)
	toast.Rotation = -3
	toast.Visible = false

	knifeName = UiKit.label(gui, "", 26, Palette.white)
	knifeName.Size = UDim2.fromOffset(300, 30)
	knifeName.AnchorPoint = Vector2.new(1, 1)
	knifeName.Position = UDim2.new(1, -20, 1, -24)
	knifeName.TextXAlignment = Enum.TextXAlignment.Right

	if UserInputService.KeyboardEnabled then
		local hint = UiKit.label(
			gui,
			"WASD move · SPACE jump · SHIFT slide · CLICK slash · F inspect · G flip · Q/E knife · X skip\nR checkpoint · T restart · 1-6 stations · M settings · B debug · V visuals · N tuning",
			17,
			Palette.white
		)
		hint.Size = UDim2.fromOffset(560, 44)
		hint.AnchorPoint = Vector2.new(0, 1)
		hint.Position = UDim2.new(0, 16, 1, -150)
		hint.TextXAlignment = Enum.TextXAlignment.Left
		task.delay(20, function()
			hint.Visible = false
		end)
	end
end

function Hud.say(text: string)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	toast.TextSize = 56
	TweenService:Create(toast, TweenInfo.new(0.18, Enum.EasingStyle.Back), { TextSize = 40 }):Play()
	task.delay(2.2, function()
		if id == toastId then
			toast.Visible = false
		end
	end)
end

function Hud.setKnifeName(name: string)
	knifeName.Text = name
end

function Hud.update(dt: number, speed: number)
	local intensity = math.clamp((speed - 70) / 130, 0, 1)
	if not Settings.speedLines or Settings.quality == 1 then
		intensity = 0
	end
	-- Redrawn at a stepped rate for a hand-drawn flicker.
	lineTimer += dt
	if lineTimer < 1 / 15 then
		return
	end
	lineTimer = 0
	local size = linesGui.AbsoluteSize
	local radius = size.Magnitude / 2
	local count = math.floor(LINES * intensity)
	for i, line in lines do
		if i > count then
			line.Visible = false
			continue
		end
		local angle = math.random() * math.pi * 2
		local length = radius * (0.12 + 0.2 * intensity * math.random())
		local distance = radius - length / 2
		line.Visible = true
		line.Size = UDim2.fromOffset(length, 1 + math.random(0, 2))
		line.Position =
			UDim2.fromOffset(size.X / 2 + math.cos(angle) * distance, size.Y / 2 + math.sin(angle) * distance)
		line.Rotation = math.deg(angle)
		line.BackgroundTransparency = 0.75 - 0.35 * intensity
	end
end

return Hud
