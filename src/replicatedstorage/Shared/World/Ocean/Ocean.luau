--!strict
-- The sea is never replicated: everyone calculates the same waves from the same server clock

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- MODULES
local Moderate = require(ReplicatedStorage.Shared.Definitions.World.SeaStates.Moderate)
local Waves = require(ReplicatedStorage.Shared.World.Ocean.Waves)

local Ocean = {
	SeaLevel = 0,
	Sea = Waves.Compile(Moderate),
}

function Ocean.GetTime(): number
	return Workspace:GetServerTimeNow()
end

function Ocean.GetPhases(Time: number?): { number }
	return Waves.GetPhases(Ocean.Sea, Time or Ocean.GetTime())
end

-- Returns the height and how fast the water is rising
function Ocean.GetSurface(Phases: { number }, Position: Vector3): (number, number)
	local Height, RiseSpeed = Waves.GetHeight(Ocean.Sea, Phases, Position.X, Position.Z)
	return Ocean.SeaLevel + Height, RiseSpeed
end

function Ocean.GetHeight(Position: Vector3, Time: number?): number
	return (Ocean.GetSurface(Ocean.GetPhases(Time), Position))
end

return Ocean
