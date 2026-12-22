--!strict

return table.freeze({
	MaxSpeed = 50,
	ReverseSpeed = 18,
	TurnRate = 55, -- Degrees per second, from TurnFullSpeed and up
	TurnFullSpeed = 18,
	TurnResponse = 3,
	Float = table.freeze({
		SinkDepth = 4,
		Lift = 2.2, -- Puts the waterline on the red paint
		Damping = 3,
		ForwardDrag = 0.5,
		SideDrag = 2.5,
		TurnDrag = 1.2,
		SelfRight = 120,
	}),
	Wake = table.freeze({
		Stern = Vector3.new(0, -1.5, 10.5),
		MinSpeed = 5,
		FullSpeed = 30,
		HalfWidth = 4,
		Spread = 2,
		Lifetime = 5,
	}),
})
