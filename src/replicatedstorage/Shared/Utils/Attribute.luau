--!strict
-- Typed attribute, so its name and default are only written once

local Attribute = {}
Attribute.__index = Attribute

-- TYPES
export type Attribute<T> = {
	Name: string,
	Default: T,
	Get: (self: Attribute<T>, Target: Instance) -> T,
	Set: (self: Attribute<T>, Target: Instance, Value: T) -> (),
	Observe: (self: Attribute<T>, Target: Instance, Callback: (Value: T) -> ()) -> RBXScriptConnection,
}

function Attribute.new<T>(Name: string, Default: T): Attribute<T>
	return setmetatable({ Name = Name, Default = Default }, Attribute) :: any
end

function Attribute.Get(self: any, Target: Instance): any
	local Value = Target:GetAttribute(self.Name)
	if typeof(Value) ~= typeof(self.Default) then
		return self.Default
	end
	return Value
end

function Attribute.Set(self: any, Target: Instance, Value: any)
	Target:SetAttribute(self.Name, Value)
end

function Attribute.Observe(self: any, Target: Instance, Callback: (Value: any) -> ()): RBXScriptConnection
	return Target:GetAttributeChangedSignal(self.Name):Connect(function()
		Callback(self:Get(Target))
	end)
end

return Attribute
