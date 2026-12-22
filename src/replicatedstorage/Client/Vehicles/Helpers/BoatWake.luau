--!strict
-- The foam a boat leaves behind: a strip of mesh that moves with the waves.
-- A Trail stays where it was drawn, so the waves would cut through it

-- SERVICES
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- MODULES
local BoatEngine = require(ReplicatedStorage.Shared.Vehicles.BoatEngine)
local Ocean = require(ReplicatedStorage.Shared.World.Ocean.Ocean)
local OceanPaint = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanPaint)
local OceanSurface = require(ReplicatedStorage.Client.World.Ocean.Helpers.OceanSurface)
local Waves = require(ReplicatedStorage.Shared.World.Ocean.Waves)

-- TYPES
type Row = {
	Rest: Vector3,
	Right: Vector3,
	Strength: number,
	Age: number,
}

export type Wake = {
	Settings: BoatEngine.WakeSettings,
	Mesh: EditableMesh,
	Part: MeshPart, -- Soft white water
	FoamPart: MeshPart, -- The same mesh with the foam texture, if the look has one
	Block: Waves.Block,
	VertexIds: { number },
	NormalIds: { number },
	ColorIds: { number },
	UVIds: { number },
	UVs: { Vector2 },
	Alphas: { number },
	Rows: { Row }, -- Newest first
	Look: OceanPaint.Look?,
	Visible: boolean,
}

export type View = {
	Look: OceanPaint.Look,
	FadeEnds: { number },
	Phases: { number },
	Position: Vector3,
}

local ROW_COUNT = 56
local ROW_SPACING = 5
local MAX_JUMP = 40 -- Further than this in one frame is a teleport

-- From the left edge to the right one: soft borders, bright arms and the churn of the propeller
local COLUMNS = {
	{ Side = -1, Alpha = 0, Fade = 1 },
	{ Side = -0.8, Alpha = 1, Fade = 1.2 },
	{ Side = -0.45, Alpha = 0.35, Fade = 2 },
	{ Side = 0, Alpha = 1, Fade = 2.5 },
	{ Side = 0.45, Alpha = 0.35, Fade = 2 },
	{ Side = 0.8, Alpha = 1, Fade = 1.2 },
	{ Side = 1, Alpha = 0, Fade = 1 },
}

local SOLID = 0.02 -- Vertex alpha is ignored at 0
local UNDER_FOAM = 0.6
local FOAM_TILES = 6 -- Repeats per ocean texture, whose foam is sized for wave crests
local LIFT = Vector3.new(0, 0.15, 0) -- Keeps it above the water between two rows
local FOAM_LIFT = Vector3.new(0, 0.19, 0)

local BoatWake = {}

function BoatWake.new(Settings: BoatEngine.WakeSettings): Wake
	local PointCount = ROW_COUNT * #COLUMNS
	local Mesh = AssetService:CreateEditableMesh()

	-- The part keeps the size it's created with, and gets culled if the wake goes outside of it
	local Corner = Vector3.new(ROW_COUNT * ROW_SPACING, Ocean.Sea.MaxHeight, ROW_COUNT * ROW_SPACING)
	local Positions = table.create(PointCount, Vector3.zero)
	Positions[1], Positions[2] = Corner, -Corner
	local VertexIds = Mesh:BatchAdd(Enum.MeshAttribute.Vertex, Positions) :: { number }

	local Faces = {}
	for Row = 0, ROW_COUNT - 2 do
		for Column = 1, #COLUMNS - 1 do
			local Front = Row * #COLUMNS + Column
			local Back = Front + #COLUMNS
			table.insert(Faces, { VertexIds[Front], VertexIds[Back], VertexIds[Back + 1] })
			table.insert(Faces, { VertexIds[Front], VertexIds[Back + 1], VertexIds[Front + 1] })
		end
	end
	Mesh:BatchAdd(Enum.MeshAttribute.Face, Faces)

	local NormalIds, ColorIds, UVIds = table.create(PointCount), table.create(PointCount), table.create(PointCount)
	for Index, VertexId in VertexIds do
		NormalIds[Index] = Mesh:GetVertexNormals(VertexId)[1]
		ColorIds[Index] = Mesh:GetVertexColors(VertexId)[1]
		UVIds[Index] = Mesh:GetVertexUVs(VertexId)[1]
	end

	local Alphas = table.create(PointCount, 0)
	Mesh:BatchSetValues(ColorIds, Alphas)

	local Part = OceanSurface.CreatePart("BoatWake", Mesh)
	Part.Color = Color3.new(1, 1, 1)
	Part.Parent = Workspace
	local FoamPart = OceanSurface.CreatePart("BoatWakeFoam", Mesh)
	FoamPart.Color = Color3.new(1, 1, 1)
	FoamPart.Transparency = SOLID

	local Zeros = table.create(PointCount, 0)
	return {
		Settings = Settings,
		Mesh = Mesh,
		Part = Part,
		FoamPart = FoamPart,
		Block = Waves.PrepareBlock(Ocean.Sea, Zeros, Zeros),
		VertexIds = VertexIds,
		NormalIds = NormalIds,
		ColorIds = ColorIds,
		UVIds = UVIds,
		UVs = table.create(PointCount, Vector2.zero),
		Alphas = Alphas,
		Rows = {},
		Look = nil,
		Visible = false,
	}
end

function BoatWake.SetLook(Wake: Wake, Look: OceanPaint.Look)
	Wake.Look = Look
	Wake.FoamPart:ClearAllChildren()
	local Material = OceanSurface.GetMaterial(Look, "Foam")
	if Material then
		Material:Clone().Parent = Wake.FoamPart
	end
	Wake.FoamPart.Parent = if Material then Workspace else nil
	Wake.Part.Transparency = if Material then UNDER_FOAM else SOLID
end

function BoatWake.GetStrength(Wake: Wake, Root: BasePart, Stern: Vector3, Phases: { number }): number
	if Ocean.GetSurface(Phases, Stern) < Stern.Y then
		return 0
	end
	local Settings = Wake.Settings
	local Speed = Root.AssemblyLinearVelocity:Dot(Root.CFrame.LookVector)
	return math.clamp((Speed - Settings.MinSpeed) / (Settings.FullSpeed - Settings.MinSpeed), 0, 1)
end

-- The newest row stays on the stern, and is left behind once the boat is far enough from the one before
function BoatWake.AddRows(Wake: Wake, Root: BasePart, Phases: { number }, DeltaTime: number)
	local Rows = Wake.Rows
	for _, Row in Rows do
		Row.Age += DeltaTime
	end

	local Stern = Root.CFrame:PointToWorldSpace(Wake.Settings.Stern)
	-- Rows follow the water they were left on, so they are stored without the push of the waves
	local X, Z = Waves.FindRest(Ocean.Sea, Phases, Stern.X, Stern.Z)
	local Rest = Vector3.new(X, 0, Z)
	local Right = Root.CFrame.RightVector
	local Newest: Row = {
		Rest = Rest,
		Right = Vector3.new(Right.X, 0, Right.Z),
		Strength = BoatWake.GetStrength(Wake, Root, Stern, Phases),
		Age = 0,
	}

	if Rows[1] and (Rest - Rows[1].Rest).Magnitude > MAX_JUMP then
		table.clear(Rows)
	end
	if Rows[2] and (Rest - Rows[2].Rest).Magnitude < ROW_SPACING then
		Rows[1] = Newest
	else
		table.insert(Rows, 1, Newest)
		Rows[ROW_COUNT + 1] = nil
	end
end

-- Returns false when there is nothing left to see
function BoatWake.PlaceRows(Wake: Wake, Origin: Vector3, TextureSize: number): boolean
	local Settings, Rows, Block = Wake.Settings, Wake.Rows, Wake.Block
	local OffsetU, OffsetV = Origin.X % TextureSize, Origin.Z % TextureSize
	local Visible = false
	local Point = 0

	for Index = 1, ROW_COUNT do
		-- Unused rows collapse onto the oldest one
		local Row = Rows[Index] or Rows[#Rows]
		local Left = if Rows[Index] then math.max(0, 1 - Row.Age / Settings.Lifetime) else 0
		local HalfWidth = Settings.HalfWidth + Settings.Spread * math.min(Row.Age, Settings.Lifetime)
		local CenterX, CenterZ = Row.Rest.X - Origin.X, Row.Rest.Z - Origin.Z
		if Row.Strength * Left > 0 then
			Visible = true
		end

		for _, Column in COLUMNS do
			Point += 1
			local Side = Column.Side * HalfWidth
			local X, Z = CenterX + Row.Right.X * Side, CenterZ + Row.Right.Z * Side
			Waves.SetRest(Ocean.Sea, Block, Point, X, Z)
			Wake.UVs[Point] = Vector2.new((X + OffsetU) / TextureSize, (Z + OffsetV) / TextureSize)
			Wake.Alphas[Point] = Column.Alpha * Row.Strength * Left ^ Column.Fade
		end
	end
	return Visible
end

function BoatWake.Step(Wake: Wake, Root: BasePart, View: View, DeltaTime: number)
	BoatWake.AddRows(Wake, Root, View.Phases, DeltaTime)
	if Wake.Look ~= View.Look then
		BoatWake.SetLook(Wake, View.Look)
	end

	local Origin = Vector3.new(math.round(Root.Position.X), Ocean.SeaLevel, math.round(Root.Position.Z))
	local WasVisible = Wake.Visible
	Wake.Visible = BoatWake.PlaceRows(Wake, Origin, View.Look.TextureSize / FOAM_TILES)
	if not Wake.Visible and not WasVisible then
		return
	end

	local Block = Wake.Block
	Waves.FillBlock(
		Ocean.Sea,
		View.Phases,
		View.FadeEnds,
		Block,
		Origin.X,
		Origin.Z,
		View.Position.X,
		View.Position.Z
	)
	Wake.Part.Position = Origin + LIFT
	Wake.FoamPart.Position = Origin + FOAM_LIFT
	Wake.Mesh:BatchSetValues(Wake.VertexIds, Block.Positions)
	Wake.Mesh:BatchSetValues(Wake.NormalIds, Block.Normals)
	Wake.Mesh:BatchSetValues(Wake.UVIds, Wake.UVs)
	Wake.Mesh:BatchSetValues(Wake.ColorIds, Wake.Alphas)
end

function BoatWake.Destroy(Wake: Wake)
	Wake.Part:Destroy()
	Wake.FoamPart:Destroy()
	Wake.Mesh:Destroy()
end

return BoatWake
