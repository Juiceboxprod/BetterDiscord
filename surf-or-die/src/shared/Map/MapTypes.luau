--!strict
-- Maps are plain data. MapBuilder turns them into Parts; the tests turn them into brushes.

export type ColorName = "purple" | "acid" | "pink" | "yellow" | "black" | "white"

export type PartSpec = {
	name: string,
	shape: "Block" | "Wedge",
	size: Vector3,
	position: Vector3,
	-- Degrees, applied as yaw, then pitch, then roll (CFrame.fromEulerAnglesYXZ).
	yaw: number,
	pitch: number,
	roll: number,
	color: ColorName,
	neon: boolean?,
	solid: boolean, -- false for decoration and trigger volumes
	launch: Vector3?, -- touching this volume sets the player's velocity
}

export type Checkpoint = {
	name: string,
	position: Vector3,
	yaw: number, -- degrees
}

export type Label = { text: string, position: Vector3 }

export type MapDefinition = {
	name: string,
	killY: number,
	parts: { PartSpec },
	checkpoints: { Checkpoint },
	labels: { Label },
}

return nil
