--!strict
-- A square of small cells surrounded by rings, where each ring has cells twice the size of the last

local OceanGrid = {}

-- TYPES
export type Level = {
	CellSize: number,
	HalfExtent: number,
	RestX: { number },
	RestZ: { number },
	Indices: { number },
}

export type Grid = {
	Levels: { Level },
	Triangles: { { number } },
	PointCount: number,
	PointIndices: { [number]: number },
}

local KEY_STRIDE = 2 ^ 20

function OceanGrid.GetKey(X: number, Z: number): number
	return X * KEY_STRIDE + Z
end

function OceanGrid.GetPoint(Grid: Grid, Level: Level, BaseCell: number, X: number, Z: number): number
	local Key = OceanGrid.GetKey(X, Z)
	local Existing = Grid.PointIndices[Key]
	if Existing then
		return Existing
	end

	Grid.PointCount += 1
	Grid.PointIndices[Key] = Grid.PointCount
	table.insert(Level.RestX, X * BaseCell)
	table.insert(Level.RestZ, Z * BaseCell)
	table.insert(Level.Indices, Grid.PointCount)
	return Grid.PointCount
end

-- CellsPerSide must be a multiple of 4, or the rings don't line up
function OceanGrid.Build(BaseCell: number, LevelCount: number, CellsPerSide: number): Grid
	assert(CellsPerSide % 4 == 0, "CellsPerSide must be a multiple of 4")

	local Grid: Grid = { Levels = {}, Triangles = {}, PointCount = 0, PointIndices = {} }

	for LevelIndex = 0, LevelCount - 1 do
		local Step = 2 ^ LevelIndex
		local Half = CellsPerSide / 2 * Step
		local Hole = if LevelIndex > 0 then Half / 2 else 0
		local Level: Level = {
			CellSize = Step * BaseCell,
			HalfExtent = Half * BaseCell,
			RestX = {},
			RestZ = {},
			Indices = {},
		}
		table.insert(Grid.Levels, Level)

		for X = -Half, Half - Step, Step do
			for Z = -Half, Half - Step, Step do
				if X >= -Hole and X < Hole and Z >= -Hole and Z < Hole then
					continue
				end

				-- Counterclockwise, so the top side is visible
				local Corners = {
					{ X, Z },
					{ X, Z + Step },
					{ X + Step, Z + Step },
					{ X + Step, Z },
				}
				local Points = {}
				for Index, Corner in Corners do
					Points[Index] = OceanGrid.GetPoint(Grid, Level, BaseCell, Corner[1], Corner[2])
				end

				-- A finer ring has an extra point halfway along the shared edge. Without
				-- using it there would be cracks between the rings
				local SplitEdge, Middle
				for Index, Corner in Corners do
					local Next = Corners[Index % 4 + 1]
					local Found =
						Grid.PointIndices[OceanGrid.GetKey((Corner[1] + Next[1]) / 2, (Corner[2] + Next[2]) / 2)]
					if Found then
						SplitEdge, Middle = Index, Found
					end
				end

				if SplitEdge and Middle then
					for Offset = 1, 3 do
						table.insert(Grid.Triangles, {
							Middle,
							Points[(SplitEdge + Offset - 1) % 4 + 1],
							Points[(SplitEdge + Offset) % 4 + 1],
						})
					end
				elseif (X / Step + Z / Step) % 2 == 0 then
					-- Alternate the diagonal to hide the grid
					table.insert(Grid.Triangles, { Points[1], Points[2], Points[3] })
					table.insert(Grid.Triangles, { Points[1], Points[3], Points[4] })
				else
					table.insert(Grid.Triangles, { Points[2], Points[3], Points[4] })
					table.insert(Grid.Triangles, { Points[2], Points[4], Points[1] })
				end
			end
		end
	end

	return Grid
end

return OceanGrid
