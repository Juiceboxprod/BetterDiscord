--!strict
-- The one list of network events, shared by both sides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FOLDER = "SurfRemotes"
local definitions: { [string]: string } = {
	MoveState = "UnreliableRemoteEvent", -- client -> server: epoch, position, velocity, yaw
	Snapshot = "UnreliableRemoteEvent", -- server -> client: server time, { {userId, position, yaw} }
	RequestRespawn = "RemoteEvent", -- client -> server: checkpoint index
	Teleport = "RemoteEvent", -- server -> client: epoch, position, yaw in degrees or nil
	RequestCrate = "RemoteEvent", -- client -> server: pickup index
	CrateResult = "RemoteEvent", -- server -> client: pickup index, rarity index, knife id, is new
}

local Remotes = {}

function Remotes.createAll()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for name, className in definitions do
		local remote = Instance.new(className :: any)
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Remotes.reliable(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: RemoteEvent
end

function Remotes.unreliable(name: string): UnreliableRemoteEvent
	return ReplicatedStorage:WaitForChild(FOLDER):WaitForChild(name) :: UnreliableRemoteEvent
end

return Remotes
