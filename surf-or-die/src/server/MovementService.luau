--!strict
-- Owns where the server believes each player is: spawns, validation and replication.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared.Config.MovementConfig)
local MapTypes = require(Shared.Map.MapTypes)
local Remotes = require(Shared.Net.Remotes)
local RateLimiter = require(Shared.Net.RateLimiter)
local ValidationConfig = require(ServerStorage:WaitForChild("ServerConfig").ValidationConfig)
local MovementValidator = require(script.Parent.MovementValidator)

type Session = {
	epoch: number,
	record: MovementValidator.Record,
	yaw: number,
	sampleLimit: RateLimiter.RateLimiter,
	respawnLimit: RateLimiter.RateLimiter,
}

local MovementService = {}

local sessions: { [Player]: Session } = {}

local function setupCharacter(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	-- Roblox physics stays out of it: clients simulate, everyone else interpolates.
	root.Anchored = true
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
		end
	end
	local session = sessions[player]
	if session then
		character:PivotTo(CFrame.new(session.record.position))
	end
end

-- Where the server last accepted this player, or nil before their first spawn.
function MovementService.positionOf(player: Player): Vector3?
	local session = sessions[player]
	if session and session.epoch > 0 then
		return session.record.position
	end
	return nil
end

function MovementService.start(definition: MapTypes.MapDefinition)
	local moveState = Remotes.unreliable("MoveState")
	local snapshot = Remotes.unreliable("Snapshot")
	local requestRespawn = Remotes.reliable("RequestRespawn")
	local teleport = Remotes.reliable("Teleport")

	local function addPlayer(player: Player)
		local now = os.clock()
		sessions[player] = {
			epoch = 0,
			record = MovementValidator.reset(definition.checkpoints[1].position, now),
			yaw = 0,
			sampleLimit = RateLimiter.new(ValidationConfig.maxSamplesPerSecond, 90, now),
			respawnLimit = RateLimiter.new(2, 4, now),
		}
		player.CharacterAdded:Connect(function(character)
			setupCharacter(player, character)
		end)
		if player.Character then
			task.spawn(setupCharacter, player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end

	requestRespawn.OnServerEvent:Connect(function(player: Player, index: unknown)
		local session = sessions[player]
		if not session or not RateLimiter.allow(session.respawnLimit, os.clock()) then
			return
		end
		if type(index) ~= "number" then
			return
		end
		local checkpoint = definition.checkpoints[index]
		if not checkpoint then
			return
		end
		session.epoch += 1
		session.record = MovementValidator.reset(checkpoint.position, os.clock())
		teleport:FireClient(player, session.epoch, checkpoint.position, checkpoint.yaw)
	end)

	moveState.OnServerEvent:Connect(function(player: Player, epoch: unknown, position: any, velocity: any, yaw: unknown)
		local session = sessions[player]
		local now = os.clock()
		if not session or not RateLimiter.allow(session.sampleLimit, now) then
			return
		end
		-- Samples sent before the last teleport are stale, not cheating.
		if epoch ~= session.epoch or session.epoch == 0 then
			return
		end
		local ok =
			MovementValidator.check(session.record, now, position, velocity, MovementConfig.maxSpeed, ValidationConfig)
		if not ok then
			session.epoch += 1
			session.record = MovementValidator.reset(session.record.position, now)
			teleport:FireClient(player, session.epoch, session.record.position, nil)
			return
		end
		if type(yaw) == "number" and math.abs(yaw) < 1e4 then
			session.yaw = yaw
		end
	end)

	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		local interval = 1 / ValidationConfig.snapshotRate
		if accumulated < interval then
			return
		end
		accumulated %= interval

		-- Unreliable events have a small size limit, so send players in groups.
		local batch = {}
		local serverTime = workspace:GetServerTimeNow()
		for player, session in sessions do
			if session.epoch > 0 then
				table.insert(batch, { player.UserId, session.record.position, session.yaw })
				if #batch == 10 then
					snapshot:FireAllClients(serverTime, batch)
					batch = {}
				end
			end
		end
		if #batch > 0 then
			snapshot:FireAllClients(serverTime, batch)
		end
	end)
end

return MovementService
