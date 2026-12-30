--!strict
-- Screen flashes, confetti and one-shot sounds shared by every reward moment.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local Settings = require(script.Parent.Parent.Controllers.Settings)

local Juice = {}

local sounds = {
	ping = "rbxasset://sounds/electronicpingshort.wav",
	tick = "rbxasset://sounds/clickfast.wav",
	pop = "rbxasset://sounds/action_jump_land.mp3",
	slash = "rbxasset://sounds/swordlunge.wav",
}

local screen: ScreenGui
local flashFrame: Frame

function Juice.start()
	screen = Instance.new("ScreenGui")
	screen.Name = "Juice"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 8
	flashFrame = Instance.new("Frame")
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.Parent = screen
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function Juice.sound(name: "ping" | "tick" | "pop" | "slash", pitch: number?, volume: number?)
	local sound = Instance.new("Sound")
	sound.SoundId = sounds[name]
	sound.PlaybackSpeed = pitch or 1
	sound.Volume = volume or 0.4
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 3)
end

-- A rising arpeggio for bigger rewards.
function Juice.fanfare(notes: number)
	for i = 1, notes do
		task.delay((i - 1) * 0.07, Juice.sound, "ping", 0.8 + i * 0.16, 0.45)
	end
end

function Juice.flash(color: Color3, strength: number)
	if Settings.reduceFlashes then
		return
	end
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = 1 - math.clamp(strength, 0, 0.6)
	TweenService:Create(flashFrame, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
end

function Juice.confetti(count: number)
	if Settings.quality == 1 then
		return
	end
	local colors = { Palette.acid, Palette.pink, Palette.yellow, Palette.purple, Palette.white }
	for _ = 1, count do
		local piece = Instance.new("Frame")
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = colors[math.random(#colors)]
		piece.Size = UDim2.fromOffset(math.random(8, 16), math.random(6, 10))
		piece.Position = UDim2.fromScale(0.5, 0.55)
		piece.Rotation = math.random(0, 360)
		piece.Parent = screen
		local x, y = math.random() * 1.2 - 0.1, math.random() * 1.1
		local tween = TweenService:Create(
			piece,
			TweenInfo.new(0.5 + math.random() * 0.5, Enum.EasingStyle.Quad),
			{ Position = UDim2.fromScale(x, y), Rotation = piece.Rotation + 360, BackgroundTransparency = 1 }
		)
		tween.Completed:Once(function()
			piece:Destroy()
		end)
		tween:Play()
	end
end

return Juice
