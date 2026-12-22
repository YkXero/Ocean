--!strict
--!native
--!optimize 2
-- Gerstner waves. Points move sideways as well as up, so finding the height at a position takes a search

local Waves = {}

-- TYPES
export type WaveDefinition = {
	Wavelength: number,
	Steepness: number,
	DirectionDegrees: number,
}

export type SeaState = {
	Gravity: number,
	Waves: { WaveDefinition },
}

export type Wave = {
	Wavelength: number,
	Steepness: number,
	Amplitude: number,
	DirectionX: number,
	DirectionZ: number,
	WaveNumberX: number,
	WaveNumberZ: number,
	Frequency: number,
	Offset: number,
}

export type Sea = {
	Waves: { Wave },
	MaxHeight: number,
	TotalSteepness: number,
}

-- Points that are calculated together
export type Block = {
	Rest: { vector },
	Positions: { vector },
	Normals: { vector },
	-- One value per wave per point
	Sines: { number },
	Cosines: { number },
	-- Only filled when FillBlock gets the palettes
	Colors: { any },
	Foam: { number },
}

local TAU = 2 * math.pi
local SEARCH_STEPS = 6

function Waves.Compile(State: SeaState): Sea
	local Compiled: { Wave } = {}
	local MaxHeight = 0
	local TotalSteepness = 0

	for Index, Definition in State.Waves do
		local WaveNumber = TAU / Definition.Wavelength
		local Angle = math.rad(Definition.DirectionDegrees)
		local DirectionX, DirectionZ = math.cos(Angle), math.sin(Angle)
		local Amplitude = Definition.Steepness / WaveNumber

		MaxHeight += Amplitude
		TotalSteepness += Definition.Steepness

		table.insert(Compiled, {
			Wavelength = Definition.Wavelength,
			Steepness = Definition.Steepness,
			Amplitude = Amplitude,
			DirectionX = DirectionX,
			DirectionZ = DirectionZ,
			WaveNumberX = WaveNumber * DirectionX,
			WaveNumberZ = WaveNumber * DirectionZ,
			-- Deep water rule: long waves travel faster than short ones
			Frequency = math.sqrt(State.Gravity * WaveNumber),
			-- Keeps the crests from all meeting at 0, 0
			Offset = Index * 2.399,
		})
	end

	assert(TotalSteepness < 1, "Total wave steepness must be below 1, or the surface folds over itself")

	table.sort(Compiled, function(A, B)
		return A.Wavelength > B.Wavelength
	end)

	return { Waves = Compiled, MaxHeight = MaxHeight, TotalSteepness = TotalSteepness }
end

function Waves.GetPhases(Sea: Sea, Time: number): { number }
	local Phases = table.create(#Sea.Waves)
	for Index, Wave in Sea.Waves do
		Phases[Index] = (Wave.Offset - Wave.Frequency * Time) % TAU
	end
	return Phases
end

-- The point that ends up at X, Z after the waves push it sideways
function Waves.FindRest(Sea: Sea, Phases: { number }, X: number, Z: number): (number, number)
	local RestX, RestZ = X, Z
	for _ = 1, SEARCH_STEPS do
		local OffsetX, OffsetZ = 0, 0
		for Index, Wave in Sea.Waves do
			local Push = Wave.Amplitude
				* math.cos(Wave.WaveNumberX * RestX + Wave.WaveNumberZ * RestZ + Phases[Index])
			OffsetX += Wave.DirectionX * Push
			OffsetZ += Wave.DirectionZ * Push
		end
		RestX, RestZ = X - OffsetX, Z - OffsetZ
	end
	return RestX, RestZ
end

-- Returns the height and how fast the water is rising
function Waves.GetHeight(Sea: Sea, Phases: { number }, X: number, Z: number): (number, number)
	local RestX, RestZ = Waves.FindRest(Sea, Phases, X, Z)
	local Height, RiseSpeed = 0, 0
	for Index, Wave in Sea.Waves do
		local Angle = Wave.WaveNumberX * RestX + Wave.WaveNumberZ * RestZ + Phases[Index]
		Height += Wave.Amplitude * math.sin(Angle)
		RiseSpeed -= Wave.Amplitude * Wave.Frequency * math.cos(Angle)
	end
	return Height, RiseSpeed
end

-- sin(a + b) = sin(a)cos(b) + cos(a)sin(b), so the part that depends on the point is only calculated once
function Waves.SetRest(Sea: Sea, Block: Block, PointIndex: number, X: number, Z: number)
	Block.Rest[PointIndex] = vector.create(X, 0, Z)
	local FirstSlot = (PointIndex - 1) * #Sea.Waves
	for Index, Wave in Sea.Waves do
		local Angle = Wave.WaveNumberX * X + Wave.WaveNumberZ * Z
		Block.Sines[FirstSlot + Index] = math.sin(Angle)
		Block.Cosines[FirstSlot + Index] = math.cos(Angle)
	end
end

function Waves.PrepareBlock(Sea: Sea, RestX: { number }, RestZ: { number }): Block
	local PointCount = #RestX
	local Block: Block = {
		Rest = table.create(PointCount, vector.zero),
		Sines = table.create(PointCount * #Sea.Waves, 0),
		Cosines = table.create(PointCount * #Sea.Waves, 0),
		Positions = table.create(PointCount, vector.zero),
		Normals = table.create(PointCount, vector.zero),
		Colors = {},
		Foam = {},
	}
	for PointIndex = 1, PointCount do
		Waves.SetRest(Sea, Block, PointIndex, RestX[PointIndex], RestZ[PointIndex])
	end
	return Block
end

-- Fills Positions and Normals relative to the origin. FadeEnds[i] is the distance where wave i is gone.
-- Waves are sorted from longest to shortest, so the loop can stop at the first faded one
function Waves.FillBlock(
	Sea: Sea,
	Phases: { number },
	FadeEnds: { number },
	Block: Block,
	OriginX: number,
	OriginZ: number,
	ViewerX: number,
	ViewerZ: number,
	Palette: { any }?,
	FoamPalette: { number }?
)
	local WaveCount = #Sea.Waves
	local MoveBySine, MoveByCosine = table.create(WaveCount, vector.zero), table.create(WaveCount, vector.zero)
	local TiltBySine, TiltByCosine = table.create(WaveCount, vector.zero), table.create(WaveCount, vector.zero)

	for Index, Wave in Sea.Waves do
		local Shared = Wave.WaveNumberX * OriginX + Wave.WaveNumberZ * OriginZ + Phases[Index]
		local Sine, Cosine = math.sin(Shared), math.cos(Shared)
		-- Sideways movement follows the cosine of the full angle, height the sine
		local BySine = vector.create(-Wave.DirectionX * Sine, Cosine, -Wave.DirectionZ * Sine)
		local ByCosine = vector.create(Wave.DirectionX * Cosine, Sine, Wave.DirectionZ * Cosine)
		MoveBySine[Index], MoveByCosine[Index] = BySine * Wave.Amplitude, ByCosine * Wave.Amplitude
		TiltBySine[Index], TiltByCosine[Index] = BySine * Wave.Steepness, ByCosine * Wave.Steepness
	end

	local Viewer = vector.create(ViewerX - OriginX, 0, ViewerZ - OriginZ)
	local Up = vector.create(0, 1, 0)
	local Sines, Cosines = Block.Sines, Block.Cosines
	local Positions, Normals = Block.Positions, Block.Normals
	local Colors, Foam = Block.Colors, Block.Foam
	local PaletteMiddle = if Palette then (#Palette + 1) / 2 else 0
	local PaletteScale = if Palette then (#Palette - 1) / 2 / Sea.TotalSteepness else 0

	for PointIndex, Rest in Block.Rest do
		local Distance = vector.magnitude(Rest - Viewer)
		local Position, Normal = Rest, Up
		local FirstSlot = (PointIndex - 1) * WaveCount

		for Index, FadeEnd in FadeEnds do
			if Distance >= FadeEnd then
				break
			end
			local Sine, Cosine = Sines[FirstSlot + Index], Cosines[FirstSlot + Index]
			if Distance * 2 > FadeEnd then
				local Fade = 2 - 2 * Distance / FadeEnd
				Sine *= Fade
				Cosine *= Fade
			end
			Position += MoveBySine[Index] * Sine + MoveByCosine[Index] * Cosine
			Normal -= TiltBySine[Index] * Sine + TiltByCosine[Index] * Cosine
		end

		Positions[PointIndex] = Position
		Normals[PointIndex] = vector.normalize(Normal)
		if Palette then
			-- Y shrinks where the water bunches up, which is where crests are
			local Shade = (PaletteMiddle + (1 - Normal.y) * PaletteScale + 0.5) // 1
			Colors[PointIndex] = Palette[Shade]
			if FoamPalette then
				Foam[PointIndex] = FoamPalette[Shade]
			end
		end
	end
end

return Waves
