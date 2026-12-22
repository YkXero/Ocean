--!strict
-- Loads Services and Controllers. Every Init runs before any Start, and Init must not yield.

local HELPERS_FOLDER = "Helpers"

local Lifecycle = {}

-- TYPES
export type LifecycleModule = {
	Priority: number?,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

type Entry = { Name: string, Priority: number, Module: LifecycleModule }

function Lifecycle.Collect(Root: Instance, Entries: { Entry })
	for _, Child in Root:GetChildren() do
		if Child:IsA("ModuleScript") then
			local Module = (require :: any)(Child) :: LifecycleModule
			table.insert(Entries, { Name = Child.Name, Priority = Module.Priority or 0, Module = Module })
		elseif Child:IsA("Folder") and Child.Name ~= HELPERS_FOLDER then
			Lifecycle.Collect(Child, Entries)
		end
	end
end

function Lifecycle.Run(Roots: { Instance })
	local Entries: { Entry } = {}
	for _, Root in Roots do
		Lifecycle.Collect(Root, Entries)
	end

	table.sort(Entries, function(A, B)
		if A.Priority ~= B.Priority then
			return A.Priority < B.Priority
		end
		return A.Name < B.Name
	end)

	for _, Entry in Entries do
		if Entry.Module.Init then
			Entry.Module.Init()
		end
	end

	for _, Entry in Entries do
		if Entry.Module.Start then
			task.spawn(Entry.Module.Start)
		end
	end
end

return Lifecycle
