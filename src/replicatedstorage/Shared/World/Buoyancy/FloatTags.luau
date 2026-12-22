--!strict
-- Floating objects are tagged Floater or Boat, with an id attribute that names their definition

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Attribute = require(ReplicatedStorage.Shared.Utils.Attribute)

local FloatTags = {
	Floater = "Floater",
	Boat = "Boat",
	FloatId = Attribute.new("FloatId", "Crate"),
	BoatId = Attribute.new("BoatId", "Motorboat"),
}

function FloatTags.GetRoot(Object: Instance): BasePart?
	if Object:IsA("Model") then
		return Object.PrimaryPart
	end
	return if Object:IsA("BasePart") then Object else nil
end

return FloatTags
