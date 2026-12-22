--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Floater = require(ReplicatedStorage.Shared.World.Buoyancy.Floater)

-- TYPES
export type WakeSettings = {
	Stern: Vector3, -- Where it starts, from the centre of the root part
	MinSpeed: number,
	FullSpeed: number,
	HalfWidth: number,
	Spread: number, -- Studs per second to each side
	Lifetime: number,
}

export type BoatDefinition = {
	MaxSpeed: number,
	ReverseSpeed: number,
	TurnRate: number,
	TurnFullSpeed: number,
	TurnResponse: number,
	Float: Floater.FloatSettings,
	Wake: WakeSettings,
}

local BoatEngine = {}

-- Throttle and Steer go from -1 to 1, Submerged comes from Floater.Step
function BoatEngine.Step(
	Root: BasePart,
	Boat: BoatDefinition,
	Throttle: number,
	Steer: number,
	Submerged: number,
	DeltaTime: number
)
	local Grip = math.min(1, Submerged * Boat.Float.Lift)
	if Grip <= 0 then
		return
	end

	local Look = Root.CFrame.LookVector
	local Flat = Vector3.new(Look.X, 0, Look.Z)
	if Flat.Magnitude < 0.1 then
		return
	end
	local Forward = Flat.Unit

	-- Cancels out against the drag at exactly TargetSpeed
	local TargetSpeed = Throttle * (if Throttle >= 0 then Boat.MaxSpeed else Boat.ReverseSpeed)
	Root:ApplyImpulse(Forward * TargetSpeed * Boat.Float.ForwardDrag * Root.AssemblyMass * Grip * DeltaTime)

	if Steer == 0 then
		return
	end

	-- A rudder does nothing when the boat isn't moving, and flips in reverse
	local Speed = Root.AssemblyLinearVelocity:Dot(Forward)
	local Flow = math.clamp(Speed / Boat.TurnFullSpeed, -1, 1)
	-- Makes up for TurnDrag, so the boat really reaches TurnRate
	local DragMakeup = 1 + Boat.Float.TurnDrag / Boat.TurnResponse
	local TargetTurn = -Steer * math.rad(Boat.TurnRate) * Flow * DragMakeup
	local Spin = Root.AssemblyAngularVelocity
	local Share = (1 - math.exp(-Boat.TurnResponse * DeltaTime)) * Grip
	Root.AssemblyAngularVelocity = Spin + Vector3.yAxis * (TargetTurn - Spin.Y) * Share
end

return BoatEngine
