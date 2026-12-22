--!strict

local Registry = {}

-- Requires every module in Folder and returns them by name
function Registry.new(Folder: Instance): { [string]: any }
	local Entries = {}
	for _, Module in Folder:GetChildren() do
		if Module:IsA("ModuleScript") then
			Entries[Module.Name] = (require :: any)(Module)
		end
	end
	return table.freeze(Entries)
end

return Registry
