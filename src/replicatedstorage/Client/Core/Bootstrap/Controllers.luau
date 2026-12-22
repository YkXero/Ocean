--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Lifecycle = require(ReplicatedStorage.Shared.Core.Lifecycle)

-- Client folders that contain controllers
local AREAS = { "World", "Vehicles" }

local Controllers = {}

function Controllers.Start()
	local Roots: { Instance } = {}
	for _, Area in AREAS do
		table.insert(Roots, ReplicatedStorage.Client:WaitForChild(Area))
	end
	Lifecycle.Run(Roots)
end

return Controllers
