--!strict
-- The visible sea: a detailed mesh that follows the camera, with flat tiles out to the horizon

-- SERVICES
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local OceanGrid = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanGrid)
local OceanMesh = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanMesh)
local OceanPaint = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanPaint)
local Waves = require(ReplicatedStorage.Shared.World.Ocean.Waves)

-- TYPES
export type Quality = {
	BaseCell: number,
	LevelCount: number,
	CellsPerSide: number,
	UpdateEvery: { number },
	Foam: boolean,
}

type FarTile = { Part: MeshPart, Offset: Vector3 }

export type Surface = {
	Folder: Folder,
	Mesh: EditableMesh,
	Part: MeshPart,
	FoamPart: MeshPart?,
	FarMesh: EditableMesh,
	FarBlock: OceanMesh.TextureBlock,
	FarTiles: { FarTile },
	Blocks: { OceanMesh.Block },
	FadeEnds: { number },
	Palette: { Color3 },
	FoamPalette: { number }?,
	Look: OceanPaint.Look,
	Faceted: boolean,
	Frame: number,
	SnapX: number,
	SnapZ: number,
}

-- Distance from the camera to the edge of the mesh, the same for every quality
local REACH = 256
-- The mesh moves in steps, otherwise its points slide over the waves and shimmer
local SNAP_SIZE = 16
-- Waves with fewer cells than this per wavelength flicker
local CELLS_PER_WAVE = 3.5

local FAR_TILE_SIZE = 2 * REACH
local FAR_RINGS = 2 -- Has to reach past Lighting.FogEnd

-- Only the closest levels slide their texture on every update
local SMOOTH_LEVELS = 2
local FAR_SLIDE_EVERY = 4

local FOAM_TRANSPARENCY = 0.02 -- Vertex alpha is ignored at 0
local FOAM_LIFT = Vector3.new(0, 0.04, 0) -- Avoids z-fighting with the water

local OceanSurface = {}

-- How far from the camera each wave can still be drawn
function OceanSurface.GetFadeEnds(Grid: OceanGrid.Grid): { number }
	local FadeEnds = {}
	for Index, Wave in Ocean.Sea.Waves do
		local Reach = 0
		for _, Level in Grid.Levels do
			if Level.CellSize * CELLS_PER_WAVE <= Wave.Wavelength then
				Reach = Level.HalfExtent
			end
		end
		FadeEnds[Index] = Reach - SNAP_SIZE
	end
	return FadeEnds
end

-- Not every look has a Foam material
function OceanSurface.GetMaterial(Look: OceanPaint.Look, Name: string): Instance?
	local Materials = ReplicatedStorage.Assets:WaitForChild("Ocean"):WaitForChild(Look.Materials)
	return Materials:FindFirstChild(Name)
end

function OceanSurface.CreatePart(Name: string, Mesh: EditableMesh, Material: Instance?): MeshPart
	local Part = AssetService:CreateMeshPartAsync(Content.fromObject(Mesh), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	Part.Name = Name
	Part.Anchored = true
	Part.CanCollide = false
	Part.CanTouch = false
	Part.CanQuery = false
	Part.CastShadow = false
	if Material then
		Material:Clone().Parent = Part
	end
	return Part
end

function OceanSurface.CreateFarTiles(Template: MeshPart, Parent: Instance): { FarTile }
	local Tiles: { FarTile } = {}
	for X = -FAR_RINGS, FAR_RINGS do
		for Z = -FAR_RINGS, FAR_RINGS do
			if X == 0 and Z == 0 then
				continue
			end
			local Tile = Template:Clone()
			Tile.Parent = Parent
			table.insert(Tiles, { Part = Tile, Offset = Vector3.new(X, 0, Z) * FAR_TILE_SIZE })
		end
	end
	return Tiles
end

function OceanSurface.Create(Parent: Instance, Look: OceanPaint.Look, Quality: Quality, Faceted: boolean): Surface
	local Grid = OceanGrid.Build(Quality.BaseCell, Quality.LevelCount, Quality.CellsPerSide)
	assert(Grid.Levels[#Grid.Levels].HalfExtent == REACH, `An ocean quality must reach {REACH} studs`)
	assert(FAR_TILE_SIZE / Look.TextureSize % 1 == 0, `{FAR_TILE_SIZE} must be a multiple of TextureSize`)

	local WaterMaterial = OceanSurface.GetMaterial(Look, "Water")
	local FoamMaterial = OceanSurface.GetMaterial(Look, "Foam")

	local Folder = Instance.new("Folder")
	Folder.Name = "OceanSurface"

	local Mesh, VertexIds = OceanMesh.Create(Grid, Faceted)
	local Blocks = table.create(#Grid.Levels)
	for Index, Level in Grid.Levels do
		Blocks[Index] = OceanMesh.CreateBlock(Mesh, VertexIds, Level, Quality.UpdateEvery[Index], Faceted)
	end

	local Part = OceanSurface.CreatePart("Water", Mesh, WaterMaterial)
	Part.Color = Color3.new(1, 1, 1)
	Part.Parent = Folder

	-- Foam is a second part with the same mesh, so the waves are only calculated once
	local FoamPart: MeshPart?
	if Quality.Foam and FoamMaterial then
		local NewPart = OceanSurface.CreatePart("Foam", Mesh, FoamMaterial)
		NewPart.Transparency = FOAM_TRANSPARENCY
		NewPart.Parent = Folder
		FoamPart = NewPart
	end

	local FarMesh, FarBlock = OceanMesh.CreateFlat(FAR_TILE_SIZE)
	local FarTemplate = OceanSurface.CreatePart("FarTile", FarMesh, WaterMaterial)
	FarTemplate.Color = Look.Flat
	local FarTiles = OceanSurface.CreateFarTiles(FarTemplate, Folder)
	FarTemplate:Destroy()

	Folder.Parent = Parent

	return {
		Folder = Folder,
		Mesh = Mesh,
		Part = Part,
		FoamPart = FoamPart,
		FarMesh = FarMesh,
		FarBlock = FarBlock,
		FarTiles = FarTiles,
		Blocks = Blocks,
		FadeEnds = OceanSurface.GetFadeEnds(Grid),
		Palette = OceanPaint.CreatePalette(Look),
		FoamPalette = if FoamPart then OceanPaint.CreateFoamPalette(Look) else nil,
		Look = Look,
		Faceted = Faceted,
		Frame = 0,
		SnapX = math.huge,
		SnapZ = math.huge,
	}
end

-- Returns true if the mesh had to move
function OceanSurface.Follow(Surface: Surface, ViewerPosition: Vector3): boolean
	local SnapX = math.round(ViewerPosition.X / SNAP_SIZE) * SNAP_SIZE
	local SnapZ = math.round(ViewerPosition.Z / SNAP_SIZE) * SNAP_SIZE
	if SnapX == Surface.SnapX and SnapZ == Surface.SnapZ then
		return false
	end

	Surface.SnapX, Surface.SnapZ = SnapX, SnapZ
	local Center = Vector3.new(SnapX, Ocean.SeaLevel, SnapZ)
	Surface.Part.Position = Center
	if Surface.FoamPart then
		Surface.FoamPart.Position = Center + FOAM_LIFT
	end
	for _, Tile in Surface.FarTiles do
		Tile.Part.Position = Center + Tile.Offset
	end
	return true
end

-- Includes the snap, so the texture stays in place when the mesh moves
function OceanSurface.GetTextureOffset(Surface: Surface, Time: number): Vector2
	local Look = Surface.Look
	return Vector2.new(
		(Surface.SnapX - Look.Drift.X * Time) % Look.TextureSize,
		(Surface.SnapZ - Look.Drift.Y * Time) % Look.TextureSize
	)
end

function OceanSurface.WriteBlock(Surface: Surface, Block: OceanMesh.Block, Turn: number, Moved: boolean)
	local Mesh, Water = Surface.Mesh, Block.Water
	Mesh:BatchSetValues(Block.VertexIds, Water.Positions)
	if not Surface.Faceted then
		Mesh:BatchSetValues(Block.NormalIds, Water.Normals)
	end

	-- Colour and foam change slowly enough to take turns
	local HasFoam = Surface.FoamPalette ~= nil
	local FoamTurn = HasFoam and Turn % 2 == 0
	if Moved or not FoamTurn then
		Mesh:BatchSetValues(Block.ColorIds, Water.Colors)
	end
	if FoamTurn or (Moved and HasFoam) then
		Mesh:BatchSetValues(Block.ColorIds, Water.Foam)
	end
end

function OceanSurface.Update(Surface: Surface, ViewerPosition: Vector3, Time: number)
	debug.profilebegin("OceanUpdate")

	local Moved = OceanSurface.Follow(Surface, ViewerPosition)
	local TextureSize = Surface.Look.TextureSize
	local TextureOffset = OceanSurface.GetTextureOffset(Surface, Time)
	local Phases = Waves.GetPhases(Ocean.Sea, Time)

	OceanMesh.SlideTexture(Surface.FarMesh, Surface.FarBlock, TextureOffset, TextureSize)

	Surface.Frame += 1
	for Index, Block in Surface.Blocks do
		-- Index spreads the slower levels over different frames
		if not Moved and (Surface.Frame + Index) % Block.UpdateEvery ~= 0 then
			continue
		end

		Waves.FillBlock(
			Ocean.Sea,
			Phases,
			Surface.FadeEnds,
			Block.Water,
			Surface.SnapX,
			Surface.SnapZ,
			ViewerPosition.X,
			ViewerPosition.Z,
			Surface.Palette,
			Surface.FoamPalette
		)

		local Turn = Surface.Frame // Block.UpdateEvery
		OceanSurface.WriteBlock(Surface, Block, Turn, Moved)
		if Moved or Index <= SMOOTH_LEVELS or (Turn + Index) % FAR_SLIDE_EVERY == 0 then
			OceanMesh.SlideTexture(Surface.Mesh, Block, TextureOffset, TextureSize)
		end
	end

	debug.profileend()
end

function OceanSurface.Destroy(Surface: Surface)
	Surface.Folder:Destroy()
	Surface.Mesh:Destroy()
	Surface.FarMesh:Destroy()
end

return OceanSurface
