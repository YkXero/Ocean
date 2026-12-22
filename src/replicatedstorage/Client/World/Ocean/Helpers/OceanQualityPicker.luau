--!strict
-- Picks a quality from the measured frame cost. Once it had to go down it never goes back up,
-- so it can't keep switching

-- TYPES
export type Picker = {
	Index: number,
	Highest: number,
	Skipped: number,
	Frames: number,
	TotalMs: number,
}

local BUDGET_MS = 2
local RAISE_BELOW_MS = 1.2
-- Building the mesh causes a spike that shouldn't be measured
local SKIP_FRAMES = 60
local MEASURE_FRAMES = 120

local OceanQualityPicker = {}

function OceanQualityPicker.new(Start: number, Count: number): Picker
	return { Index = Start, Highest = Count, Skipped = 0, Frames = 0, TotalMs = 0 }
end

-- Returns true when Index changed
function OceanQualityPicker.Record(Picker: Picker, CostMs: number): boolean
	if Picker.Skipped < SKIP_FRAMES then
		Picker.Skipped += 1
		return false
	end

	Picker.Frames += 1
	Picker.TotalMs += CostMs
	if Picker.Frames < MEASURE_FRAMES then
		return false
	end

	local Average = Picker.TotalMs / Picker.Frames
	Picker.Frames, Picker.TotalMs = 0, 0

	if Average > BUDGET_MS and Picker.Index > 1 then
		Picker.Index -= 1
		Picker.Highest = Picker.Index
	elseif Average < RAISE_BELOW_MS and Picker.Index < Picker.Highest then
		Picker.Index += 1
	else
		return false
	end
	Picker.Skipped = 0
	return true
end

return OceanQualityPicker
