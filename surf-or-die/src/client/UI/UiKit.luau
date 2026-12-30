--!strict
-- Comic sticker widgets shared by every screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local UiKit = {}

-- Returns a full-screen root frame. One scale covers desktop, phone and TV.
function UiKit.screen(name: string, order: number): Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Parent = root
	local camera = workspace.CurrentCamera :: Camera
	local function fit()
		scale.Scale = math.clamp(camera.ViewportSize.Y / 800, 0.65, 1.6)
		-- Oversize the frame by the inverse so that it still covers exactly the screen.
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return root
end

function UiKit.stroke(parent: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color or Palette.black
	stroke.Parent = parent
	return stroke
end

function UiKit.panel(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	UiKit.stroke(frame, 4)
	frame.Parent = parent
	return frame
end

function UiKit.label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = font or Enum.Font.Bangers
	label.TextSize = size
	label.TextColor3 = color
	label.Text = text
	local outline = UiKit.stroke(label, 2)
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	label.Parent = parent
	return label
end

function UiKit.button(parent: Instance, text: string, color: Color3, onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.Bangers
	button.TextSize = 22
	button.TextColor3 = Palette.black
	button.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	local border = UiKit.stroke(button, 3)
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function pop(target: number)
		TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Back), { Scale = target }):Play()
	end
	button.MouseEnter:Connect(function()
		pop(1.06)
	end)
	button.MouseLeave:Connect(function()
		pop(1)
	end)
	button.Activated:Connect(function()
		scale.Scale = 0.92
		pop(1)
		onClick()
	end)
	button.Parent = parent
	return button
end

return UiKit
