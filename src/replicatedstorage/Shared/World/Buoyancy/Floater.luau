--!strict
-- Only the machine that simulates the object may call Step, or the forces are applied twice

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- MODULES
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)

-- TYPES
export type FloatSettings = {
	SinkDepth: number, -- Studs under water for the full push
	Lift: number, -- Full push as a multiple of the weight, floats above 1
	Damping: number,
	ForwardDrag: number,
	SideDrag: number,
	TurnDrag: number,
	SelfRight: number?, -- Degrees per second when capsized
}

export type Floater = {
	Root: BasePart,
	Settings: FloatSettings,
	Points: { Vector3 },
}

local FLOAT_POINT_NAME = "FloatPoint"
local CAPSIZED_BELOW = math.cos(math.rad(60))

local Floater = {}

-- Uses attachments named FloatPoint, or the corners if there aren't any
function Floater.new(Root: BasePart, Settings: FloatSettings): Floater
	local Points: { Vector3 } = {}
	for _, Child in Root:GetChildren() do
		if Child:IsA("Attachment") and Child.Name == FLOAT_POINT_NAME then
			table.insert(Points, Child.Position)
		end
	end
	if #Points == 0 then
		local Half = Root.Size / 2
		for _, X in { -1, 1 } do
			for _, Y in { -1, 1 } do
				for _, Z in { -1, 1 } do
					table.insert(Points, Half * Vector3.new(X, Y, Z))
				end
			end
		end
	end
	return { Root = Root, Settings = Settings, Points = Points }
end

function Floater.RollUpright(Root: BasePart, Speed: number)
	local Axis = Root.CFrame.UpVector:Cross(Vector3.yAxis)
	-- There is no shortest way when exactly upside down
	local Direction = if Axis.Magnitude > 0.05 then Axis.Unit else Root.CFrame.LookVector
	Root.AssemblyAngularVelocity = Direction * Speed
end

-- Returns how much of the object is under water, from 0 to 1
function Floater.Step(self: Floater, Phases: { number }, DeltaTime: number): number
	local Root, Settings = self.Root, self.Settings
	local Mass = Root.AssemblyMass
	local MassPerPoint = Mass / #self.Points
	local Weight = MassPerPoint * Workspace.Gravity
	local TotalSunk = 0
	local Capsized = Settings.SelfRight ~= nil and Root.CFrame.UpVector.Y < CAPSIZED_BELOW

	-- Exponential, so it feels the same at any frame rate
	local DampingShare = 1 - math.exp(-Settings.Damping * DeltaTime)

	for _, Point in self.Points do
		local Position = Root.CFrame:PointToWorldSpace(Point)
		local WaterHeight, RiseSpeed = Ocean.GetSurface(Phases, Position)
		local Sunk = math.clamp((WaterHeight - Position.Y) / Settings.SinkDepth, 0, 1)
		if Sunk > 0 then
			TotalSunk += Sunk
			-- Relative to the water, so waves carry the object up
			local SpeedInWater = Root:GetVelocityAtPosition(Position).Y - RiseSpeed
			local Impulse = Weight * Settings.Lift * Sunk * DeltaTime
				- MassPerPoint * SpeedInWater * DampingShare * Sunk
			if Capsized then
				-- Pushing at the points would hold it upside down
				Root:ApplyImpulse(Vector3.yAxis * Impulse)
			else
				Root:ApplyImpulseAtPosition(Vector3.yAxis * Impulse, Position)
			end
		end
	end

	local Submerged = TotalSunk / #self.Points
	if Submerged > 0 then
		local Grip = math.min(1, Submerged * Settings.Lift)
		local Velocity = Root.AssemblyLinearVelocity
		local Forward = Root.CFrame.LookVector
		local Flat = Vector3.new(Velocity.X, 0, Velocity.Z)
		local Along = Forward * Flat:Dot(Forward)
		local Sideways = Flat - Along
		local Slowdown = Along * (1 - math.exp(-Settings.ForwardDrag * Grip * DeltaTime))
			+ Sideways * (1 - math.exp(-Settings.SideDrag * Grip * DeltaTime))
		Root:ApplyImpulse(-Slowdown * Mass)
		if Capsized then
			Floater.RollUpright(Root, math.rad(Settings.SelfRight :: number))
		else
			Root.AssemblyAngularVelocity *= math.exp(-Settings.TurnDrag * Grip * DeltaTime)
		end
	end

	return Submerged
end

return Floater
