--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local MovementTestMap = require(Shared.Map.MovementTestMap)
local MapBuilder = require(script.MapBuilder)
local MovementService = require(script.MovementService)
local CrateService = require(script.CrateService)

Remotes.createAll()
MapBuilder.build(MovementTestMap)
MovementService.start(MovementTestMap)
CrateService.start(MovementTestMap)
