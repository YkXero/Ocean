--!strict
-- Floats everything the server simulates. Boats with a driver are handled by BoatController

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- MODULES
local Floater = require(ReplicatedStorage.Shared.World.Buoyancy.Floater)
local FloatTags = require(ReplicatedStorage.Shared.World.Buoyancy.FloatTags)
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local Registry = require(ReplicatedStorage.Shared.Definitions.Registry)
local TagUtils = require(ReplicatedStorage.Shared.Utils.TagUtils)

-- How long clients smooth movement they receive, on top of the trip from the server
local SMOOTHING_DELAY = 0.14

local FLOATS: { [string]: Floater.FloatSettings } = Registry.new(ReplicatedStorage.Shared.Definitions.World.Floats)

local BuoyancyService = {
	Floaters = {} :: { [Instance]: Floater.Floater },
}

function BuoyancyService.Add(Object: Instance, Settings: Floater.FloatSettings)
	local Root = FloatTags.GetRoot(Object)
	if not Root then
		warn(`{Object:GetFullName()} can't float: it needs to be a part, or a Model with a PrimaryPart`)
		return
	end
	-- Automatic ownership would hand it to a nearby player, who isn't running this code
	if Root:CanSetNetworkOwnership() then
		Root:SetNetworkOwner(nil)
	end
	BuoyancyService.Floaters[Object] = Floater.new(Root, Settings)
end

function BuoyancyService.Remove(Object: Instance)
	BuoyancyService.Floaters[Object] = nil
end

function BuoyancyService.AddTagged(Object: Instance)
	local FloatId = FloatTags.FloatId:Get(Object)
	local Settings = FLOATS[FloatId]
	if not Settings then
		warn(`{Object:GetFullName()} has an unknown FloatId "{FloatId}"`)
		return
	end
	BuoyancyService.Add(Object, Settings)
end

-- Players see server physics late, so objects float on the waves that will be there by then.
-- There is one simulation for everyone, so this is the average player
function BuoyancyService.GetViewDelay(): number
	local Everyone = Players:GetPlayers()
	local TotalPing = 0
	for _, Player in Everyone do
		TotalPing += Player:GetNetworkPing()
	end
	-- Ping is there and back, movement only goes one way
	return SMOOTHING_DELAY + TotalPing / math.max(1, #Everyone) / 2
end

function BuoyancyService.Step(DeltaTime: number)
	local Phases = Ocean.GetPhases(Ocean.GetTime() + BuoyancyService.GetViewDelay())
	for _, Entry in BuoyancyService.Floaters do
		local Root = Entry.Root
		if Root:IsDescendantOf(Workspace) and not Root:IsGrounded() and Root:GetNetworkOwner() == nil then
			Floater.Step(Entry, Phases, DeltaTime)
		end
	end
end

function BuoyancyService.Start()
	TagUtils.Observe(FloatTags.Floater, BuoyancyService.AddTagged, BuoyancyService.Remove)
	RunService.PreSimulation:Connect(BuoyancyService.Step)
end

return BuoyancyService
