--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local InputController = require(script.Parent.Parent.Controllers.InputController)
local Juice = require(script.Parent.Juice)
local UiKit = require(script.Parent.UiKit)

local TitleCard = { open = false }

function TitleCard.show()
	TitleCard.open = true
	InputController.menuOpen = true
	local root = UiKit.screen("Title", 20)
	local panel =
		UiKit.panel(root, UDim2.fromOffset(620, 340), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Palette.purple)
	panel.Rotation = -2

	local title = UiKit.label(panel, "SURF OR DIE", 104, Palette.yellow)
	title.Size = UDim2.new(1, 0, 0, 120)
	title.Position = UDim2.fromOffset(0, 16)

	local hook = UiKit.label(panel, "Surf fast. Slice balloons. Crack boxes.\nDon't get COOKED.", 30, Palette.white)
	hook.Size = UDim2.new(1, 0, 0, 80)
	hook.Position = UDim2.fromOffset(0, 140)

	local done = false
	local connection: RBXScriptConnection
	local function go()
		if done then
			return
		end
		done = true
		connection:Disconnect()
		root.Parent = nil
		TitleCard.open = false
		InputController.menuOpen = false
		Juice.fanfare(4)
		Juice.flash(Palette.acid, 0.3)
	end

	local button = UiKit.button(panel, "DROP IN", Palette.acid, go)
	button.TextSize = 48
	button.Size = UDim2.fromOffset(300, 74)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -20)

	connection = UserInputService.InputBegan:Connect(function(input)
		local code = input.KeyCode
		if code == Enum.KeyCode.Space or code == Enum.KeyCode.Return or code == Enum.KeyCode.ButtonA then
			go()
		end
	end)
end

return TitleCard
