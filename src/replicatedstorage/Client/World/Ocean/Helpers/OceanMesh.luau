--!strict
--!native

-- SERVICES
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local OceanGrid = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanGrid)
local Waves = require(ReplicatedStorage.Shared.World.Ocean.Waves)

-- TYPES
export type TextureBlock = {
	Rest: { vector },
	UVIds: { number },
	UVs: { Vector2 },
}

-- One detail level of the grid
export type Block = TextureBlock & {
	Water: Waves.Block,
	VertexIds: { number },
	NormalIds: { number },
	ColorIds: { number },
	UpdateEvery: number,
}

local OceanMesh = {}

function OceanMesh.Create(Grid: OceanGrid.Grid, Faceted: boolean): (EditableMesh, { number })
	local Mesh = AssetService:CreateEditableMesh()

	local Positions = table.create(Grid.PointCount, Vector3.zero)
	for _, Level in Grid.Levels do
		for Index, Point in Level.Indices do
			Positions[Point] = Vector3.new(Level.RestX[Index], 0, Level.RestZ[Index])
		end
	end
	-- The part keeps the size it's created with, and gets culled if waves go outside of it
	Positions[1] += Vector3.yAxis * Ocean.Sea.MaxHeight
	Positions[2] -= Vector3.yAxis * Ocean.Sea.MaxHeight

	local VertexIds = Mesh:BatchAdd(Enum.MeshAttribute.Vertex, Positions) :: { number }
	local Faces = table.create(#Grid.Triangles)
	for Index, Triangle in Grid.Triangles do
		Faces[Index] = { VertexIds[Triangle[1]], VertexIds[Triangle[2]], VertexIds[Triangle[3]] }
	end
	local FaceIds = Mesh:BatchAdd(Enum.MeshAttribute.Face, Faces) :: { number }

	if Faceted then
		for _, FaceId in FaceIds do
			local NormalId = Mesh:AddNormal()
			Mesh:SetFaceNormals(FaceId, { NormalId, NormalId, NormalId })
		end
	end

	return Mesh, VertexIds
end

function OceanMesh.CreateBlock(
	Mesh: EditableMesh,
	VertexIds: { number },
	Level: OceanGrid.Level,
	UpdateEvery: number,
	Faceted: boolean
): Block
	local PointCount = #Level.RestX
	local Water = Waves.PrepareBlock(Ocean.Sea, Level.RestX, Level.RestZ)
	local Block: Block = {
		Rest = Water.Rest,
		Water = Water,
		VertexIds = table.create(PointCount),
		NormalIds = table.create(PointCount),
		ColorIds = table.create(PointCount),
		UVIds = table.create(PointCount),
		UVs = table.create(PointCount, Vector2.zero),
		UpdateEvery = UpdateEvery,
	}
	for Index, Point in Level.Indices do
		local VertexId = VertexIds[Point]
		Block.VertexIds[Index] = VertexId
		Block.ColorIds[Index] = Mesh:GetVertexColors(VertexId)[1]
		Block.UVIds[Index] = Mesh:GetVertexUVs(VertexId)[1]
		if not Faceted then
			Block.NormalIds[Index] = Mesh:GetVertexNormals(VertexId)[1]
		end
	end
	return Block
end

-- A flat square, shared by all the far tiles
function OceanMesh.CreateFlat(Size: number): (EditableMesh, TextureBlock)
	local Mesh = AssetService:CreateEditableMesh()
	local Half = Size / 2
	local Rest = {
		vector.create(-Half, 0, -Half),
		vector.create(-Half, 0, Half),
		vector.create(Half, 0, Half),
		vector.create(Half, 0, -Half),
	}
	local VertexIds = Mesh:BatchAdd(Enum.MeshAttribute.Vertex, Rest) :: { number }
	Mesh:BatchAdd(Enum.MeshAttribute.Face, {
		{ VertexIds[1], VertexIds[2], VertexIds[3] },
		{ VertexIds[1], VertexIds[3], VertexIds[4] },
	})

	local UVIds = table.create(4)
	for Index, VertexId in VertexIds do
		UVIds[Index] = Mesh:GetVertexUVs(VertexId)[1]
	end
	return Mesh, { Rest = Rest, UVIds = UVIds, UVs = table.create(4, Vector2.zero) }
end

function OceanMesh.SlideTexture(Mesh: EditableMesh, Block: TextureBlock, Offset: Vector2, TextureSize: number)
	local UVs = Block.UVs
	local Scale, U, V = 1 / TextureSize, Offset.X / TextureSize, Offset.Y / TextureSize
	for Index, Rest in Block.Rest do
		UVs[Index] = Vector2.new(Rest.x * Scale + U, Rest.z * Scale + V)
	end
	Mesh:BatchSetValues(Block.UVIds, UVs)
end

return OceanMesh
