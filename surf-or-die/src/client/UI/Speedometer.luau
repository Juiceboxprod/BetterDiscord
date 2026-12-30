--!strict
-- The signature HUD element: a sticker that gets angrier as you go faster.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIConfig = require(Shared.Config.UIConfig)
local Palette = require(Shared.Config.Palette)

local Settings = require(script.Parent.Parent.Controllers.Settings)
local UiKit = require(script.Parent.UiKit)

local SEGMENTS = 16

local Speedometer = {}

local panel: Frame
local number: TextLabel
local tierLabel: TextLabel
local peakLabel: TextLabel
local scale: UIScale
local segments: { Frame } = {}
local tierIndex = 1
local lastShown = -1
local lastPeak = -1

function Speedometer.start()
	local gui = UiKit.screen("Speedometer", 2)
	panel = UiKit.panel(gui, UDim2.fromOffset(250, 104), UDim2.new(0.5, 0, 1, -28), Vector2.new(0.5, 1), Palette.black)
	scale = Instance.new("UIScale")
	scale.Parent = panel

	number = UiKit.label(panel, "0", 66, Palette.white, Enum.Font.GothamBlack)
	number.Size = UDim2.new(1, 0, 0, 70)
	number.Position = UDim2.fromOffset(0, 6)

	tierLabel = UiKit.label(panel, "CHILL", 30, Palette.white)
	tierLabel.Size = UDim2.fromOffset(150, 30)
	tierLabel.Position = UDim2.fromOffset(-26, -22)
	tierLabel.Rotation = -8

	peakLabel = UiKit.label(panel, "PEAK 0", 18, Palette.white)
	peakLabel.Size = UDim2.fromOffset(110, 20)
	peakLabel.AnchorPoint = Vector2.new(1, 0)
	peakLabel.Position = UDim2.new(1, 0, 0, -20)

	for i = 1, SEGMENTS do
		local segment = Instance.new("Frame")
		segment.BorderSizePixel = 0
		segment.Size = UDim2.new(1 / SEGMENTS, -5, 0, 14)
		segment.Position = UDim2.new((i - 1) / SEGMENTS, 2, 1, -20)
		segment.BackgroundColor3 = Palette.white
		segment.Rotation = 12
		segment.Parent = panel
		segments[i] = segment
	end
end

function Speedometer.update(speed: number, peak: number)
	local shown = math.floor(speed + 0.5)
	if shown ~= lastShown then
		lastShown = shown
		number.Text = tostring(shown)

		local newTier = 1
		for i, tier in UIConfig.speedTiers do
			if speed >= tier.from then
				newTier = i
			end
		end
		local tier = UIConfig.speedTiers[newTier]
		if newTier ~= tierIndex then
			scale.Scale = if newTier > tierIndex then 1.18 else 0.94
			tierIndex = newTier
			tierLabel.Text = tier.label
			tierLabel.TextColor3 = tier.color
			number.TextColor3 = tier.color
		end
		local lit = math.ceil(math.clamp(speed / UIConfig.speedBarMax, 0, 1) * SEGMENTS)
		for i, segment in segments do
			segment.BackgroundColor3 = if i <= lit then tier.color else Palette.white
			segment.BackgroundTransparency = if i <= lit then 0 else 0.85
		end
	end

	local peakShown = math.floor(peak + 0.5)
	if peakShown ~= lastPeak then
		lastPeak = peakShown
		peakLabel.Text = `PEAK {peakShown}`
	end

	scale.Scale += (1 - scale.Scale) * 0.15
	local shake = if Settings.cameraMotion then math.max(0, tierIndex - 3) * 1.5 else 0
	panel.Rotation = -2 + (math.random() - 0.5) * shake
end

return Speedometer
