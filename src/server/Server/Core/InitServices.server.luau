--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- MODULES
local Lifecycle = require(ReplicatedStorage.Shared.Core.Lifecycle)

Lifecycle.Run({ ServerScriptService.Server.Services })
