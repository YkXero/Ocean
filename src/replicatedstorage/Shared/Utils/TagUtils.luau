--!strict

-- SERVICES
local CollectionService = game:GetService("CollectionService")

local TagUtils = {}

-- Runs OnAdded for everything that has the tag now or gets it later
function TagUtils.Observe(Tag: string, OnAdded: (Instance) -> (), OnRemoved: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(Tag):Connect(OnAdded)
	CollectionService:GetInstanceRemovedSignal(Tag):Connect(OnRemoved)
	for _, Object in CollectionService:GetTagged(Tag) do
		task.spawn(OnAdded, Object)
	end
end

return TagUtils
