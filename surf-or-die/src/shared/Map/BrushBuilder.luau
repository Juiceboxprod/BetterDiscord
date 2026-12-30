--!strict
-- Feeds the collision world from map data (tests) or from tagged Parts (game).

local BrushWorld = require(script.Parent.Parent.Movement.BrushWorld)
local MapTypes = require(script.Parent.MapTypes)

local BrushBuilder = {}

local function addBox(
	world: BrushWorld.BrushWorld,
	cframe: CFrame,
	size: Vector3,
	isWedge: boolean,
	solid: boolean,
	launch: Vector3?
)
	if launch then
		-- Trigger volumes are axis-aligned and a little taller than the pad.
		local half = size / 2 + Vector3.new(0, 1, 0)
		table.insert(world.triggers, { min = cframe.Position - half, max = cframe.Position + half, velocity = launch })
	elseif solid then
		BrushWorld.addBrush(
			world,
			BrushWorld.makeBrush(
				cframe.Position,
				size,
				cframe.RightVector,
				cframe.UpVector,
				-cframe.LookVector,
				isWedge
			)
		)
	end
end

function BrushBuilder.cframeOf(spec: MapTypes.PartSpec): CFrame
	return CFrame.new(spec.position)
		* CFrame.fromEulerAnglesYXZ(math.rad(spec.pitch), math.rad(spec.yaw), math.rad(spec.roll))
end

function BrushBuilder.fromDefinition(definition: MapTypes.MapDefinition): BrushWorld.BrushWorld
	local world = BrushWorld.new()
	for _, spec in definition.parts do
		addBox(world, BrushBuilder.cframeOf(spec), spec.size, spec.shape == "Wedge", spec.solid, spec.launch)
	end
	return world
end

-- Any Block Part or WedgePart can be passed in, including ones placed by hand in Studio.
function BrushBuilder.fromParts(solids: { Instance }, pads: { Instance }): BrushWorld.BrushWorld
	local world = BrushWorld.new()
	for _, instance in solids do
		if instance:IsA("BasePart") then
			addBox(world, instance.CFrame, instance.Size, instance:IsA("WedgePart"), true, nil)
		end
	end
	for _, instance in pads do
		if instance:IsA("BasePart") then
			local velocity = instance:GetAttribute("LaunchVelocity")
			if typeof(velocity) == "Vector3" then
				addBox(world, instance.CFrame, instance.Size, false, false, velocity)
			end
		end
	end
	return world
end

return BrushBuilder
