-- Arranque del servidor: monta la sala de exposición y hace girar la espada despacio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Exposicion = require(ReplicatedStorage.Shared.Exposicion)

local room = Exposicion.Build()
local sword = room:FindFirstChild("Espada") :: Model
local base = sword:GetPivot()
local t = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	sword:PivotTo(base * CFrame.new(0, math.sin(t * 1.2) * 0.15, 0) * CFrame.Angles(0, t * 0.5, 0))
end)
