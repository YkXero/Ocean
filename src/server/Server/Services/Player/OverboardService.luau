--!strict
-- Brings players who sink back to the spawn. Not needed once there is swimming

-- SERVICES
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RESCUE_HEIGHT = -30
local CHECK_INTERVAL = 0.5
local SPAWN_OFFSET = Vector3.new(0, 5, 0)

local OverboardService = {
	SinceCheck = 0,
}

function OverboardService.RescueSinking()
	local Spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if not Spawn then
		return
	end
	for _, Player in Players:GetPlayers() do
		local Character = Player.Character
		if Character and Character:GetPivot().Y < RESCUE_HEIGHT then
			Character:PivotTo(Spawn.CFrame + SPAWN_OFFSET)
		end
	end
end

function OverboardService.Step(DeltaTime: number)
	OverboardService.SinceCheck += DeltaTime
	if OverboardService.SinceCheck >= CHECK_INTERVAL then
		OverboardService.SinceCheck = 0
		OverboardService.RescueSinking()
	end
end

function OverboardService.Start()
	RunService.Heartbeat:Connect(OverboardService.Step)
end

return OverboardService
