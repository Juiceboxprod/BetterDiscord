--!strict
-- Merges keyboard, mouse, gamepad and touch into one movement intent plus named actions.

local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)

local InputController = {
	moveX = 0,
	moveZ = 0,
	jumpHeld = false,
	slideHeld = false,
	menuOpen = false,
	cursorFree = false, -- a panel needs the pointer, movement keys stay live
	-- Written by TouchControls.
	touchMove = Vector2.zero,
	touchLook = Vector2.zero,
	touchJump = false,
	touchSlide = false,
}

local MOUSE_SPEED = 0.0028 -- radians per pixel at sensitivity 1
local TOUCH_SPEED = 0.006
local STICK_SPEED = 3.4 -- radians per second
local DEADZONE = 0.18

local jumpQueued = false
local gamepadMove = Vector2.zero
local gamepadLook = Vector2.zero

local actionEvent = Instance.new("BindableEvent")
InputController.action = actionEvent.Event

local keyActions: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.F] = "inspect",
	[Enum.KeyCode.G] = "flip",
	[Enum.KeyCode.Q] = "prevKnife",
	[Enum.KeyCode.E] = "nextKnife",
	[Enum.KeyCode.R] = "respawn",
	[Enum.KeyCode.X] = "skip",
	[Enum.KeyCode.U] = "unlockAll",
	[Enum.KeyCode.T] = "restart",
	[Enum.KeyCode.M] = "menu",
	[Enum.KeyCode.F3] = "debug",
	[Enum.KeyCode.B] = "debug",
	[Enum.KeyCode.F4] = "visuals",
	[Enum.KeyCode.V] = "visuals",
	[Enum.KeyCode.F2] = "tuning",
	[Enum.KeyCode.N] = "tuning",
	[Enum.KeyCode.One] = "checkpoint1",
	[Enum.KeyCode.Two] = "checkpoint2",
	[Enum.KeyCode.Three] = "checkpoint3",
	[Enum.KeyCode.Four] = "checkpoint4",
	[Enum.KeyCode.Five] = "checkpoint5",
	[Enum.KeyCode.Six] = "checkpoint6",
}

local gamepadActions: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonX] = "inspect",
	[Enum.KeyCode.ButtonR3] = "flip",
	[Enum.KeyCode.ButtonR2] = "light",
	[Enum.KeyCode.ButtonL2] = "heavy",
	[Enum.KeyCode.ButtonY] = "respawn",
	[Enum.KeyCode.ButtonStart] = "menu",
	[Enum.KeyCode.ButtonSelect] = "debug",
	[Enum.KeyCode.DPadLeft] = "prevKnife",
	[Enum.KeyCode.DPadRight] = "nextKnife",
}

function InputController.fire(name: string)
	actionEvent:Fire(name)
end

function InputController.queueJump()
	jumpQueued = true
end

-- True once per jump press.
function InputController.consumeJump(): boolean
	local queued = jumpQueued
	jumpQueued = false
	return queued
end

local function applyDeadzone(v: Vector2): Vector2
	local magnitude = v.Magnitude
	if magnitude < DEADZONE then
		return Vector2.zero
	end
	return v.Unit * math.min(1, (magnitude - DEADZONE) / (1 - DEADZONE))
end

local function down(...: Enum.KeyCode): boolean
	for _, keyCode in { ... } do
		if UserInputService:IsKeyDown(keyCode) then
			return true
		end
	end
	return false
end

-- Call once per frame. Returns the camera turn (yaw, pitch) in radians.
function InputController.update(dt: number): (number, number)
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local active = not typing and not InputController.menuOpen

	local x, z = 0, 0
	local jump = InputController.touchJump
	local slide = InputController.touchSlide
	if active then
		if down(Enum.KeyCode.W, Enum.KeyCode.Up) then
			z += 1
		end
		if down(Enum.KeyCode.S, Enum.KeyCode.Down) then
			z -= 1
		end
		if down(Enum.KeyCode.D, Enum.KeyCode.Right) then
			x += 1
		end
		if down(Enum.KeyCode.A, Enum.KeyCode.Left) then
			x -= 1
		end
		jump = jump
			or down(Enum.KeyCode.Space)
			or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA)
		slide = slide
			or down(Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl, Enum.KeyCode.C)
			or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonB)
		x += gamepadMove.X + InputController.touchMove.X
		z += gamepadMove.Y + InputController.touchMove.Y
	end
	InputController.moveX = math.clamp(x, -1, 1)
	InputController.moveZ = math.clamp(z, -1, 1)
	InputController.jumpHeld = active and jump
	InputController.slideHeld = active and slide

	-- Roblox resets MouseBehavior on its own, so it is asserted every frame.
	local usingMouse = UserInputService.MouseEnabled and not InputController.menuOpen and not InputController.cursorFree
	UserInputService.MouseBehavior = if usingMouse then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not usingMouse

	local yaw, pitch = 0, 0
	local touchLook = InputController.touchLook
	InputController.touchLook = Vector2.zero
	if active then
		local sensitivity = Settings.sensitivity
		local mouse = if usingMouse then UserInputService:GetMouseDelta() else Vector2.zero
		-- Squared response gives fine aim near the centre of the stick.
		local stick = gamepadLook * gamepadLook.Magnitude
		yaw = -(mouse.X * MOUSE_SPEED + touchLook.X * TOUCH_SPEED + stick.X * STICK_SPEED * dt) * sensitivity
		pitch = -(mouse.Y * MOUSE_SPEED + touchLook.Y * TOUCH_SPEED - stick.Y * STICK_SPEED * 0.7 * dt) * sensitivity
	end
	return yaw, pitch
end

function InputController.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		local code = input.KeyCode
		local gamepadAction = gamepadActions[code]
		if code == Enum.KeyCode.ButtonA then
			jumpQueued = not InputController.menuOpen
		elseif gamepadAction then
			InputController.fire(gamepadAction)
		elseif keyActions[code] then
			InputController.fire(keyActions[code])
		elseif not processed and code == Enum.KeyCode.Space then
			jumpQueued = not InputController.menuOpen
		elseif not processed and not InputController.menuOpen then
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				InputController.fire("light")
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
				InputController.fire("heavy")
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			-- Scroll jump, the traditional bunny hop bind.
			if not InputController.menuOpen then
				jumpQueued = true
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
			gamepadMove = applyDeadzone(Vector2.new(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			gamepadLook = applyDeadzone(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			gamepadMove = Vector2.zero
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			gamepadLook = Vector2.zero
		end
	end)
end

return InputController
