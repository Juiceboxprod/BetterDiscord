--!strict
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local BrushBuilder = require(Shared.Map.BrushBuilder)
local MapTypes = require(Shared.Map.MapTypes)

local MapBuilder = {}

local function buildPart(spec: MapTypes.PartSpec): BasePart
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
	end
	part.Name = spec.name
	part.Anchored = true
	part.Size = spec.size
	part.CFrame = BrushBuilder.cframeOf(spec)
	part.Color = (Palette :: { [string]: Color3 })[spec.color]
	part.Material = if spec.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	part.CanCollide = spec.solid
	if spec.launch then
		part.Transparency = 0.2
		part.CanCollide = false
		part:SetAttribute("LaunchVelocity", spec.launch)
		CollectionService:AddTag(part, "SurfLaunchPad")
	elseif spec.solid then
		CollectionService:AddTag(part, "SurfSolid")
	end
	return part
end

local function buildLabel(label: MapTypes.Label): BasePart
	local anchor = Instance.new("Part")
	anchor.Name = "Label"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = label.position

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(26, 5)
	gui.MaxDistance = 700
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.Bangers
	text.TextScaled = true
	text.TextColor3 = Palette.yellow
	text.TextStrokeColor3 = Palette.black
	text.TextStrokeTransparency = 0
	text.Text = label.text
	text.Parent = gui
	gui.Parent = anchor
	return anchor
end

-- Blocky clouds far from the routes give a sense of speed and height.
local function buildClouds(parent: Instance)
	local random = Random.new(1999)
	for _ = 1, 45 do
		local x = random:NextNumber(-700, 900)
		local z = random:NextNumber(-900, 600)
		if math.abs(x) < 70 or (x > 90 and x < 470) then
			x -= 800
		end
		local y = random:NextNumber(-60, 260)
		for i = 0, 2 do
			local block = Instance.new("Part")
			block.Name = "Cloud"
			block.Anchored = true
			block.CanCollide = false
			block.CanQuery = false
			block.CastShadow = false
			block.Color = Palette.white
			block.Transparency = 0.15
			block.Size = Vector3.new(30 - i * 6, 8, 16)
			block.Position = Vector3.new(x + i * 14, y + (i % 2) * 6, z)
			block.Parent = parent
		end
	end
end

local function buildSky()
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Color = Color3.fromRGB(150, 190, 255)
	atmosphere.Decay = Color3.fromRGB(110, 90, 220)
	atmosphere.Parent = Lighting

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Saturation = 0.25
	grade.Contrast = 0.12
	grade.Parent = Lighting
end

function MapBuilder.build(definition: MapTypes.MapDefinition): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Map"
	for _, spec in definition.parts do
		buildPart(spec).Parent = folder
	end
	for _, label in definition.labels do
		buildLabel(label).Parent = folder
	end
	buildClouds(folder)
	buildSky()
	folder.Parent = workspace
	workspace:SetAttribute("MapReady", true)
	return folder
end

return MapBuilder
