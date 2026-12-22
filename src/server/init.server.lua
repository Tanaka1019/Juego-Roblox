-- Arranque del servidor: monta la sala de exposición y hace girar las espadas despacio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Exposicion = require(ReplicatedStorage.Shared.Exposicion)

local room = Exposicion.Build()
local swords = {}
for _, m in room:GetChildren() do
	if m:IsA("Model") and m:GetAttribute("Girar") then
		table.insert(swords, { Model = m, Base = m:GetPivot() })
	end
end
local t = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	for i, s in swords do
		local phase = i * 1.7
		s.Model:PivotTo(s.Base * CFrame.new(0, math.sin(t * 1.2 + phase) * 0.15, 0) * CFrame.Angles(0, t * 0.5 + phase, 0))
	end
end)
