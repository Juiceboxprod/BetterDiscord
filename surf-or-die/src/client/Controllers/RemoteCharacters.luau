--!strict
-- Smoothly places other players from server snapshots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Interpolator = require(Shared.Movement.Interpolator)
local Remotes = require(Shared.Net.Remotes)

local DELAY = 0.1

local RemoteCharacters = {}

local buffers: { [Player]: Interpolator.Interpolator } = {}

function RemoteCharacters.start()
	Remotes.unreliable("Snapshot").OnClientEvent:Connect(function(time: number, batch: { { any } })
		for _, entry in batch do
			local player = Players:GetPlayerByUserId(entry[1])
			if player and player ~= Players.LocalPlayer then
				local buffer = buffers[player]
				if not buffer then
					buffer = Interpolator.new()
					buffers[player] = buffer
				end
				Interpolator.push(buffer :: Interpolator.Interpolator, time, entry[2], entry[3])
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		buffers[player] = nil
	end)
end

function RemoteCharacters.update()
	local time = workspace:GetServerTimeNow() - DELAY
	for player, buffer in buffers do
		local character = player.Character
		if character and character.PrimaryPart then
			local position, yaw = Interpolator.sample(buffer, time)
			if position then
				character:PivotTo(CFrame.new(position) * CFrame.Angles(0, yaw, 0))
			end
		end
	end
end

return RemoteCharacters
