--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- MODULES
local Controllers = require(ReplicatedStorage.Client.Core.Bootstrap.Controllers)

Controllers.Start()
