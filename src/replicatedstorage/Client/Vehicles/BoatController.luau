--!strict
-- Simulates the boat the local player is driving

-- SERVICES
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- MODULES
local BoatEngine = require(ReplicatedStorage.Shared.Vehicles.BoatEngine)
local Floater = require(ReplicatedStorage.Shared.World.Buoyancy.Floater)
local FloatTags = require(ReplicatedStorage.Shared.World.Buoyancy.FloatTags)
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local Registry = require(ReplicatedStorage.Shared.Definitions.Registry)

-- TYPES
type DrivenBoat = {
	Seat: VehicleSeat,
	Definition: BoatEngine.BoatDefinition,
	Floater: Floater.Floater,
}

local HUMANOID_TIMEOUT = 10
local BOATS: { [string]: BoatEngine.BoatDefinition } =
	Registry.new(ReplicatedStorage.Shared.Definitions.Vehicles.Boats)

local BoatController = {
	Current = nil :: DrivenBoat?,
}

function BoatController.FindBoat(Seat: Instance): Instance?
	local Ancestor = Seat.Parent
	while Ancestor do
		if CollectionService:HasTag(Ancestor, FloatTags.Boat) then
			return Ancestor
		end
		Ancestor = Ancestor.Parent
	end
	return nil
end

function BoatController.OnSeated(IsSeated: boolean, Seat: Instance?)
	BoatController.Current = nil
	if not IsSeated or not Seat or not Seat:IsA("VehicleSeat") then
		return
	end

	local Boat = BoatController.FindBoat(Seat)
	if not Boat then
		return
	end

	local Root = FloatTags.GetRoot(Boat)
	local Definition = BOATS[FloatTags.BoatId:Get(Boat)]
	if Root and Definition then
		BoatController.Current = {
			Seat = Seat,
			Definition = Definition,
			Floater = Floater.new(Root, Definition.Float),
		}
	end
end

-- W + D only gives 0.71 on each axis. Stretch it so steering doesn't slow the boat down
function BoatController.GetInput(Seat: VehicleSeat): (number, number)
	local Throttle, Steer = Seat.ThrottleFloat, Seat.SteerFloat
	local Strongest = math.max(math.abs(Throttle), math.abs(Steer))
	if Strongest == 0 then
		return 0, 0
	end
	local Stretch = math.min(1, math.sqrt(Throttle * Throttle + Steer * Steer)) / Strongest
	return math.clamp(Throttle * Stretch, -1, 1), math.clamp(Steer * Stretch, -1, 1)
end

function BoatController.Step(DeltaTime: number)
	local Boat = BoatController.Current
	if not Boat or not Boat.Floater.Root:IsDescendantOf(Workspace) then
		return
	end
	local Throttle, Steer = BoatController.GetInput(Boat.Seat)
	local Submerged = Floater.Step(Boat.Floater, Ocean.GetPhases(), DeltaTime)
	BoatEngine.Step(Boat.Floater.Root, Boat.Definition, Throttle, Steer, Submerged, DeltaTime)
end

function BoatController.OnCharacterAdded(Character: Model)
	BoatController.Current = nil
	local Humanoid = Character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if Humanoid and Humanoid:IsA("Humanoid") then
		Humanoid.Seated:Connect(BoatController.OnSeated)
		Humanoid.Died:Connect(function()
			BoatController.Current = nil
		end)
	end
end

function BoatController.Start()
	local Player = Players.LocalPlayer
	Player.CharacterAdded:Connect(BoatController.OnCharacterAdded)
	if Player.Character then
		task.spawn(BoatController.OnCharacterAdded, Player.Character)
	end
	RunService.PreSimulation:Connect(BoatController.Step)
end

return BoatController
