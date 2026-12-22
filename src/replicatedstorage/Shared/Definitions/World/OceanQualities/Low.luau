--!strict
-- BaseCell * 2 ^ (LevelCount - 1) * CellsPerSide / 2 must be 256

return table.freeze({
	BaseCell = 4,
	LevelCount = 4,
	CellsPerSide = 16,
	UpdateEvery = { 1, 1, 2, 4 }, -- Frames between updates, per level
	Foam = false,
})
