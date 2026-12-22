--!strict
-- Settings are attributes on Workspace, so they can be changed while playtesting:
-- OceanLook ("Realistic", "Cartoon"), OceanQuality ("Auto", "Low", "Medium", "High"), OceanFaceted

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- MODULES
local Attribute = require(ReplicatedStorage.Shared.Utils.Attribute)
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local OceanPaint = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanPaint)
local OceanQualityPicker = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanQualityPicker)
local OceanSurface = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanSurface)
local Registry = require(ReplicatedStorage.Shared.Definitions.Registry)

local DEFINITIONS = ReplicatedStorage.Shared.Definitions.World
local LOOKS: { [string]: OceanPaint.Look } = Registry.new(DEFINITIONS.OceanLooks)
local QUALITIES: { [string]: OceanSurface.Quality } = Registry.new(DEFINITIONS.OceanQualities)

local DEFAULT_LOOK = "Realistic"
local QUALITY_ORDER = { "Low", "Medium", "High" }
local START_QUALITY = 2

local OceanController = {
	Look = Attribute.new("OceanLook", DEFAULT_LOOK),
	Quality = Attribute.new("OceanQuality", "Auto"),
	ActiveQuality = Attribute.new("OceanActiveQuality", ""),
	Faceted = Attribute.new("OceanFaceted", false),
	Picker = OceanQualityPicker.new(START_QUALITY, #QUALITY_ORDER),
	Surface = nil :: OceanSurface.Surface?,
	Building = false,
	Outdated = false,
}

function OceanController.GetQualityName(): string
	local Chosen = OceanController.Quality:Get(Workspace)
	return if QUALITIES[Chosen] then Chosen else QUALITY_ORDER[OceanController.Picker.Index]
end

function OceanController.Build()
	local Look = LOOKS[OceanController.Look:Get(Workspace)] or LOOKS[DEFAULT_LOOK]
	local QualityName = OceanController.GetQualityName()
	local Faceted = OceanController.Faceted:Get(Workspace)

	local Success, Result = pcall(OceanSurface.Create, Workspace, Look, QUALITIES[QualityName], Faceted)
	if not Success then
		warn(`Ocean surface failed to build. Is "Allow Mesh / Image APIs" on? {Result}`)
		return
	end

	local Previous = OceanController.Surface
	OceanController.Surface = Result
	OceanController.ActiveQuality:Set(Workspace, QualityName)
	if Previous then
		OceanSurface.Destroy(Previous)
	end
end

-- Building yields, so a change that comes in meanwhile triggers one more build
function OceanController.Rebuild()
	OceanController.Outdated = true
	if OceanController.Building then
		return
	end

	OceanController.Building = true
	while OceanController.Outdated do
		OceanController.Outdated = false
		OceanController.Build()
	end
	OceanController.Building = false
end

function OceanController.Step()
	local Surface = OceanController.Surface
	local Camera = Workspace.CurrentCamera
	if not Surface or not Camera then
		return
	end

	local StartTime = os.clock()
	OceanSurface.Update(Surface, Camera.CFrame.Position, Ocean.GetTime())
	local CostMs = (os.clock() - StartTime) * 1000

	local IsAuto = QUALITIES[OceanController.Quality:Get(Workspace)] == nil
	if IsAuto and not OceanController.Building and OceanQualityPicker.Record(OceanController.Picker, CostMs) then
		task.spawn(OceanController.Rebuild)
	end
end

function OceanController.Start()
	OceanController.Look:Observe(Workspace, OceanController.Rebuild)
	OceanController.Quality:Observe(Workspace, OceanController.Rebuild)
	OceanController.Faceted:Observe(Workspace, OceanController.Rebuild)
	RunService.PreRender:Connect(OceanController.Step)
	OceanController.Rebuild()
end

return OceanController
