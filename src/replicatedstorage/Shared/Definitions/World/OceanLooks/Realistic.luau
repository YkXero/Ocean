--!strict

return table.freeze({
	Trough = Color3.fromRGB(1, 22, 46),
	Flat = Color3.fromRGB(3, 44, 74),
	Crest = Color3.fromRGB(16, 122, 132),
	-- From -1 (trough) to 1 (sharpest crest)
	FoamStart = 0.12,
	FoamFull = 0.62,
	Materials = "Realistic", -- Folder in Assets.Ocean
	TextureSize = 1024 / 10, -- 1024 must be a multiple of this
	Drift = Vector2.new(2.2, 0.7),
})
