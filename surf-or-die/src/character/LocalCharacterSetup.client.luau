--!strict
-- The local avatar is invisible in first person and never runs Roblox's walk animations.
local character = script.Parent :: Instance

local animate = character:WaitForChild("Animate", 5)
if animate and animate:IsA("LocalScript") then
	animate.Enabled = false
end

local function hide(instance: Instance)
	if instance:IsA("BasePart") then
		instance.LocalTransparencyModifier = 1
		instance:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
			instance.LocalTransparencyModifier = 1
		end)
	elseif instance:IsA("Decal") then
		instance.Transparency = 1
	end
end

for _, descendant in character:GetDescendants() do
	hide(descendant)
end
character.DescendantAdded:Connect(hide)
