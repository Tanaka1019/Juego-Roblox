-- Cliente: reproduce la pelea entre los dos caballeros una y otra vez.
-- Atributos del workspace para Studio: "PeleaManual" la deja quieta (para revisar poses) y
-- "EsperarSenal" hace que espere a que alguien ponga "Empezar" (para grabarla desde el inicio).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Pelea = require(ReplicatedStorage.Shared.Pelea)

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)
Pelea.Setup()
if workspace:GetAttribute("PeleaManual") then
	return
end
if workspace:GetAttribute("EsperarSenal") then
	repeat
		task.wait(0.05)
	until workspace:GetAttribute("Empezar")
else
	task.wait(1.5)
end
while true do
	local done = false
	Pelea.Play(function()
		done = true
	end)
	repeat
		task.wait(0.2)
	until done
	task.wait(1)
	Pelea.Setup()
	task.wait(0.5)
end
