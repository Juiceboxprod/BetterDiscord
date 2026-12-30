--!strict
-- The live combo pot, banked total, trick call-outs and race clock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local Score = require(Shared.Game.Score)

local Juice = require(script.Parent.Juice)
local UiKit = require(script.Parent.UiKit)

local ScoreHud = {}

local root: Frame
local totalLabel: TextLabel
local potLabel: TextLabel
local multiplierLabel: TextLabel
local raceLabel: TextLabel
local popScale: UIScale
local shownTotal = 0
local trickCount = 0

local function commas(n: number): string
	local text = tostring(math.floor(n))
	repeat
		local replaced
		text, replaced = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return text
end

function ScoreHud.start()
	root = UiKit.screen("Score", 4)

	totalLabel = UiKit.label(root, "0", 46, Palette.white, Enum.Font.GothamBlack)
	totalLabel.Size = UDim2.new(1, 0, 0, 50)
	totalLabel.Position = UDim2.fromOffset(0, 4)

	raceLabel = UiKit.label(root, "", 28, Palette.acid)
	raceLabel.Size = UDim2.new(1, 0, 0, 32)
	raceLabel.Position = UDim2.fromOffset(0, 56)

	local combo = Instance.new("Frame")
	combo.BackgroundTransparency = 1
	combo.Size = UDim2.fromOffset(260, 110)
	combo.AnchorPoint = Vector2.new(1, 0.5)
	combo.Position = UDim2.new(1, -20, 0.45, 0)
	combo.Rotation = -6
	combo.Parent = root
	popScale = Instance.new("UIScale")
	popScale.Parent = combo

	multiplierLabel = UiKit.label(combo, "", 64, Palette.pink)
	multiplierLabel.Size = UDim2.new(1, 0, 0, 64)
	potLabel = UiKit.label(combo, "", 36, Palette.yellow)
	potLabel.Size = UDim2.new(1, 0, 0, 40)
	potLabel.Position = UDim2.fromOffset(0, 66)
end

local function floatText(text: string, color: Color3, size: number, y: number, seconds: number)
	local label = UiKit.label(root, text, size, color)
	label.Size = UDim2.new(1, 0, 0, size)
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(math.random(-6, 6) / 100, 0, y, 0)
	label.Rotation = math.random(-8, 8)
	label.TextSize = size * 1.8
	TweenService:Create(label, TweenInfo.new(0.16, Enum.EasingStyle.Back), { TextSize = size }):Play()
	task.delay(seconds, function()
		local outline = label:FindFirstChildOfClass("UIStroke")
		if outline then
			TweenService:Create(outline, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		end
		local fade = TweenService:Create(label, TweenInfo.new(0.3), {
			TextTransparency = 1,
			Position = label.Position - UDim2.fromOffset(0, 40),
		})
		fade.Completed:Once(function()
			label:Destroy()
		end)
		fade:Play()
	end)
end

function ScoreHud.event(event: Score.Event)
	if event.type == "trick" then
		trickCount += 1
		floatText(`{event.text} +{commas(event.points)}`, Palette.acid, 30, 0.62 + (trickCount % 3) * 0.045, 0.7)
		popScale.Scale = 1.35
	elseif event.type == "bank" then
		floatText(event.text, Palette.yellow, 58, 0.3, 1.4)
		floatText(`+{commas(event.points)}`, Palette.white, 44, 0.38, 1.4)
		Juice.fanfare(if event.points >= 15000 then 7 elseif event.points >= 5000 then 5 else 3)
		if event.points >= 5000 then
			Juice.confetti(60)
			Juice.flash(Palette.yellow, 0.25)
		end
	else
		floatText(`{event.text}  -{commas(event.points)}`, Palette.pink, 44, 0.32, 1.4)
		Juice.sound("pop", 0.6, 0.6)
		Juice.flash(Palette.pink, 0.3)
	end
end

function ScoreHud.race(text: string)
	if raceLabel.Text ~= text then
		raceLabel.Text = text
	end
end

function ScoreHud.announce(text: string, color: Color3)
	floatText(text, color, 52, 0.26, 1.6)
end

function ScoreHud.update(dt: number, score: Score.Score)
	-- The total counts up rather than jumping.
	shownTotal += (score.total - shownTotal) * (1 - math.exp(-8 * dt))
	if score.total - shownTotal < 1 then
		shownTotal = score.total
	end
	totalLabel.Text = commas(shownTotal)

	local live = score.pot >= 1
	multiplierLabel.Text = if live then `x{score.multiplier}` else ""
	potLabel.Text = if live then commas(score.pot) else ""
	popScale.Scale += (1 - popScale.Scale) * math.min(1, dt * 10)
end

return ScoreHud
