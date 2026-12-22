--!strict
-- The driver simulates their own boat, so steering has no input delay

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

-- MODULES
local BoatEngine = require(ReplicatedStorage.Shared.Vehicles.BoatEngine)
local BuoyancyService = require(ServerScriptService.Server.Services.World.Buoyancy.BuoyancyService)
local FloatTags = require(ReplicatedStorage.Shared.World.Buoyancy.FloatTags)
local Registry = require(ReplicatedStorage.Shared.Definitions.Registry)
local TagUtils = require(ReplicatedStorage.Shared.Utils.TagUtils)

local BOATS: { [string]: BoatEngine.BoatDefinition } =
	Registry.new(ReplicatedStorage.Shared.Definitions.Vehicles.Boats)

local BoatService = {
	SeatConnections = {} :: { [Instance]: RBXScriptConnection },
}

function BoatService.UpdateOwner(Root: BasePart, Seat: VehicleSeat)
	local Occupant = Seat.Occupant
	local Driver = if Occupant then Players:GetPlayerFromCharacter(Occupant.Parent :: Model) else nil
	if Root:IsDescendantOf(Workspace) and Root:CanSetNetworkOwnership() then
		Root:SetNetworkOwner(Driver)
	end
end

function BoatService.Add(Boat: Instance)
	local Definition = BOATS[FloatTags.BoatId:Get(Boat)]
	local Root = FloatTags.GetRoot(Boat)
	local Seat = Boat:FindFirstChildWhichIsA("VehicleSeat", true)
	if not Definition or not Root or not Seat then
		warn(`{Boat:GetFullName()} needs a valid BoatId, a PrimaryPart and a VehicleSeat`)
		return
	end

	BuoyancyService.Add(Boat, Definition.Float)
	BoatService.SeatConnections[Boat] = Seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		BoatService.UpdateOwner(Root, Seat)
	end)
end

function BoatService.Remove(Boat: Instance)
	BuoyancyService.Remove(Boat)
	local Connection = BoatService.SeatConnections[Boat]
	if Connection then
		Connection:Disconnect()
		BoatService.SeatConnections[Boat] = nil
	end
end

function BoatService.Start()
	TagUtils.Observe(FloatTags.Boat, BoatService.Add, BoatService.Remove)
end

return BoatService
