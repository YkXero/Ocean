--!strict
-- Wave height is Wavelength * Steepness / (2 * pi). The steepness of all waves together must stay below 1

return table.freeze({
	Gravity = 35, -- Waves move too fast with the real Workspace.Gravity
	Waves = {
		{ Wavelength = 240, Steepness = 0.11, DirectionDegrees = 0 },
		{ Wavelength = 150, Steepness = 0.11, DirectionDegrees = 34 },
		{ Wavelength = 90, Steepness = 0.12, DirectionDegrees = -27 },
		{ Wavelength = 55, Steepness = 0.12, DirectionDegrees = 61 },
		{ Wavelength = 32, Steepness = 0.10, DirectionDegrees = -52 },
	},
})
