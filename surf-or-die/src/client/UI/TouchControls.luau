--!strict
-- Phone controls: left thumbstick, drag anywhere on the right to look, big action buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local InputController = require(script.Parent.Parent.Controllers.InputController)
local UiKit = require(script.Parent.UiKit)

local RADIUS = 70

local TouchControls = {}

function TouchControls.start()
	if not UserInputService.TouchEnabled then
		return
	end
	local gui = UiKit.screen("TouchControls", 3)

	local function circle(size: number, position: UDim2, color: Color3): Frame
		local frame = UiKit.panel(gui, UDim2.fromOffset(size, size), position, Vector2.new(0.5, 0.5), color)
		local corner = frame:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(1, 0)
		end
		frame.BackgroundTransparency = 0.45
		return frame
	end

	local base = circle(RADIUS * 2, UDim2.new(0, 130, 1, -130), Palette.black)
	local knob = circle(60, base.Position, Palette.white)
	base.Visible, knob.Visible = false, false

	local moveTouch: InputObject? = nil
	local lookTouch: InputObject? = nil
	local origin = Vector2.zero

	UserInputService.TouchStarted:Connect(function(touch, processed)
		if processed or InputController.menuOpen then
			return
		end
		local viewport = (workspace.CurrentCamera :: Camera).ViewportSize
		if touch.Position.X < viewport.X * 0.45 then
			if not moveTouch then
				moveTouch = touch
				origin = Vector2.new(touch.Position.X, touch.Position.Y)
				local scale = (gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
				local inset = gui.AbsolutePosition
				base.Position = UDim2.fromOffset((origin.X - inset.X) / scale, (origin.Y - inset.Y) / scale)
				knob.Position = base.Position
				base.Visible, knob.Visible = true, true
			end
		elseif not lookTouch then
			lookTouch = touch
		end
	end)

	UserInputService.TouchMoved:Connect(function(touch)
		if touch == moveTouch then
			local offset = Vector2.new(touch.Position.X, touch.Position.Y) - origin
			local clamped = if offset.Magnitude > RADIUS then offset.Unit * RADIUS else offset
			local scale = (gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
			knob.Position = base.Position + UDim2.fromOffset(clamped.X / scale, clamped.Y / scale)
			InputController.touchMove = Vector2.new(clamped.X, -clamped.Y) / RADIUS
		elseif touch == lookTouch then
			InputController.touchLook += Vector2.new(touch.Delta.X, touch.Delta.Y)
		end
	end)

	UserInputService.TouchEnded:Connect(function(touch)
		if touch == moveTouch then
			moveTouch = nil
			InputController.touchMove = Vector2.zero
			base.Visible, knob.Visible = false, false
		elseif touch == lookTouch then
			lookTouch = nil
		end
	end)

	local function button(text: string, size: number, position: UDim2, color: Color3): TextButton
		local result = UiKit.button(gui, text, color, function() end)
		result.Size = UDim2.fromOffset(size, size)
		result.AnchorPoint = Vector2.new(0.5, 0.5)
		result.Position = position
		result.BackgroundTransparency = 0.25
		local corner = result:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(1, 0)
		end
		return result
	end

	local function hold(target: TextButton, set: (boolean) -> ())
		target.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				set(true)
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						set(false)
					end
				end)
			end
		end)
	end

	hold(button("JUMP", 100, UDim2.new(1, -100, 1, -150), Palette.acid), function(pressed)
		InputController.touchJump = pressed
		if pressed then
			InputController.queueJump()
		end
	end)
	hold(button("SLIDE", 74, UDim2.new(1, -210, 1, -90), Palette.yellow), function(pressed)
		InputController.touchSlide = pressed
	end)

	for _, entry in
		{
			{ "SLASH", "light", UDim2.new(1, -210, 1, -200), Palette.pink },
			{ "STAB", "heavy", UDim2.new(1, -90, 1, -270), Palette.pink },
			{ "LOOK", "inspect", UDim2.new(1, -200, 1, -300), Palette.white },
			{ "SKIP", "skip", UDim2.new(1, -220, 0, 130), Palette.yellow },
			{ "KNIFE", "nextKnife", UDim2.new(1, -60, 0, 130), Palette.white },
			{ "RESET", "respawn", UDim2.new(1, -140, 0, 130), Palette.white },
			{ "MENU", "menu", UDim2.new(1, -60, 0, 50), Palette.purple },
		} :: { { any } }
	do
		button(entry[1], 66, entry[3], entry[4]).Activated:Connect(function()
			InputController.fire(entry[2])
		end)
	end
end

return TouchControls
