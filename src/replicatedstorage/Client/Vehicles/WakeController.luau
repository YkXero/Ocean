--!strict
-- Draws the wake of every boat, whoever is driving it

-- SERVICES
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- MODULES
local BoatEngine = require(ReplicatedStorage.Shared.Vehicles.BoatEngine)
local BoatWake = require(ReplicatedStorage.Client.Vehicles.Helpers.BoatWake)
local FloatTags = require(ReplicatedStorage.Shared.World.Buoyancy.FloatTags)
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local OceanController = require(ReplicatedStorage.Client.World.Ocean.OceanController)
local Registry = require(ReplicatedStorage.Shared.Definitions.Registry)
local TagUtils = require(ReplicatedStorage.Shared.Utils.TagUtils)

local BOATS: { [string]: BoatEngine.BoatDefinition } =
	Registry.new(ReplicatedStorage.Shared.Definitions.Vehicles.Boats)

local WakeController = {
	Wakes = {} :: { [Instance]: BoatWake.Wake },
}

function WakeController.Add(Boat: Instance)
	local Definition = BOATS[FloatTags.BoatId:Get(Boat)]
	if not Definition then
		return
	end
	local Wake = BoatWake.new(Definition.Wake)
	-- Creating it yields, so the boat can be gone by now
	if CollectionService:HasTag(Boat, FloatTags.Boat) and Boat:IsDescendantOf(game) then
		WakeController.Wakes[Boat] = Wake
	else
		BoatWake.Destroy(Wake)
	end
end

function WakeController.Remove(Boat: Instance)
	local Wake = WakeController.Wakes[Boat]
	if Wake then
		WakeController.Wakes[Boat] = nil
		BoatWake.Destroy(Wake)
	end
end

function WakeController.Step(DeltaTime: number)
	local Surface = OceanController.Surface
	local Camera = Workspace.CurrentCamera
	if not Surface or not Camera then
		return
	end

	debug.profilebegin("BoatWakes")
	local View: BoatWake.View = {
		Look = Surface.Look,
		FadeEnds = Surface.FadeEnds,
		Phases = Ocean.GetPhases(),
		Position = Camera.CFrame.Position,
	}
	for Boat, Wake in WakeController.Wakes do
		local Root = FloatTags.GetRoot(Boat)
		if Root then
			BoatWake.Step(Wake, Root, View, DeltaTime)
		end
	end
	debug.profileend()
end

function WakeController.Start()
	TagUtils.Observe(FloatTags.Boat, WakeController.Add, WakeController.Remove)
	RunService.PreRender:Connect(WakeController.Step)
end

return WakeController
