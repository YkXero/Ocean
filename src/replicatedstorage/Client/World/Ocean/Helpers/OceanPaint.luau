--!strict
-- Colours and foam from trough to crest, mixed once so the update loop only looks them up

-- TYPES
export type Look = {
	Trough: Color3,
	Flat: Color3,
	Crest: Color3,
	FoamStart: number,
	FoamFull: number,
	Materials: string,
	TextureSize: number,
	Drift: Vector2,
}

local PALETTE_SIZE = 65

local OceanPaint = {}

-- -1 is the bottom of a trough, 1 the sharpest crest
function OceanPaint.GetShape(Index: number): number
	return (Index - 1) / (PALETTE_SIZE - 1) * 2 - 1
end

function OceanPaint.CreatePalette(Look: Look): { Color3 }
	local Palette = table.create(PALETTE_SIZE)
	for Index = 1, PALETTE_SIZE do
		local Shape = OceanPaint.GetShape(Index)
		Palette[Index] = if Shape < 0
			then Look.Flat:Lerp(Look.Trough, math.min(1, -Shape * 1.5))
			else Look.Flat:Lerp(Look.Crest, math.min(1, Shape * 1.5))
	end
	return Palette
end

function OceanPaint.CreateFoamPalette(Look: Look): { number }
	local Palette = table.create(PALETTE_SIZE)
	for Index = 1, PALETTE_SIZE do
		local Part = (OceanPaint.GetShape(Index) - Look.FoamStart) / (Look.FoamFull - Look.FoamStart)
		local Foam = math.clamp(Part, 0, 1)
		Palette[Index] = Foam * Foam * (3 - 2 * Foam)
	end
	return Palette
end

return OceanPaint
