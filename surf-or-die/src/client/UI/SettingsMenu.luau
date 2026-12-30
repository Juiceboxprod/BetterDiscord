--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local Settings = require(script.Parent.Parent.Controllers.Settings)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local UiKit = require(script.Parent.UiKit)

local SettingsMenu = {}

local panel: Frame
local first: TextButton? = nil

type Row = { label: string, value: () -> string, change: (direction: number) -> () }

local function onOff(value: boolean): string
	return if value then "ON" else "OFF"
end

local rows: { Row } = {
	{
		label = "Look sensitivity",
		value = function()
			return string.format("%.1f", Settings.sensitivity)
		end,
		change = function(d)
			Settings.sensitivity = math.clamp(Settings.sensitivity + d * 0.1, 0.1, 4)
		end,
	},
	{
		label = "Field of view",
		value = function()
			return tostring(Settings.baseFov)
		end,
		change = function(d)
			Settings.baseFov = math.clamp(Settings.baseFov + d * 2, 70, 110)
		end,
	},
	{
		label = "Speed FOV",
		value = function()
			return onOff(Settings.dynamicFov)
		end,
		change = function()
			Settings.dynamicFov = not Settings.dynamicFov
		end,
	},
	{
		label = "Camera motion",
		value = function()
			return onOff(Settings.cameraMotion)
		end,
		change = function()
			Settings.cameraMotion = not Settings.cameraMotion
		end,
	},
	{
		label = "Speed lines",
		value = function()
			return onOff(Settings.speedLines)
		end,
		change = function()
			Settings.speedLines = not Settings.speedLines
		end,
	},
	{
		label = "Reduce flashes",
		value = function()
			return onOff(Settings.reduceFlashes)
		end,
		change = function()
			Settings.reduceFlashes = not Settings.reduceFlashes
		end,
	},
	{
		label = "Auto bunny hop",
		value = function()
			return onOff(Settings.autoHop)
		end,
		change = function()
			Settings.autoHop = not Settings.autoHop
		end,
	},
	{
		label = "Graphics quality",
		value = function()
			return ({ "LOW", "MEDIUM", "HIGH" })[Settings.quality]
		end,
		change = function(d)
			Settings.quality = math.clamp(Settings.quality + d, 1, 3)
		end,
	},
}

function SettingsMenu.toggle()
	panel.Visible = not panel.Visible
	InputController.menuOpen = panel.Visible
	local guiService = game:GetService("GuiService")
	-- Gives controller players a selection to navigate from.
	guiService.SelectedObject = if panel.Visible and game:GetService("UserInputService").GamepadEnabled
		then first
		else nil
end

function SettingsMenu.start()
	local gui = UiKit.screen("Settings", 10)
	panel = UiKit.panel(
		gui,
		UDim2.fromOffset(440, 130 + #rows * 44),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		Palette.purple
	)
	panel.Visible = false
	panel.Rotation = -1
	local title = UiKit.label(panel, "SETTINGS", 44, Palette.yellow)
	title.Size = UDim2.new(1, 0, 0, 60)

	for i, row in rows do
		local y = 64 + (i - 1) * 44
		local name = UiKit.label(panel, row.label, 24, Palette.white)
		name.Size = UDim2.fromOffset(200, 36)
		name.Position = UDim2.fromOffset(20, y)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = UiKit.label(panel, row.value(), 24, Palette.acid)
		value.Size = UDim2.fromOffset(90, 36)
		value.Position = UDim2.fromOffset(272, y)
		for _, direction in { -1, 1 } do
			local button = UiKit.button(panel, if direction < 0 then "<" else ">", Palette.white, function()
				row.change(direction)
				value.Text = row.value()
			end)
			button.Size = UDim2.fromOffset(40, 34)
			button.Position = UDim2.fromOffset(if direction < 0 then 228 else 370, y)
			first = first or button
		end
	end

	local close = UiKit.button(panel, "BACK TO IT", Palette.acid, SettingsMenu.toggle)
	close.Size = UDim2.fromOffset(200, 42)
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -14)
end

return SettingsMenu
