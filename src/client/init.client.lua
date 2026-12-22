-- Cliente: reproduce la pelea entre los dos muñecos una y otra vez.
-- Atributos del workspace para Studio: "CombateManual" la deja quieta (para revisar poses) y
-- "EsperarSenal" hace que espere a que alguien ponga "Empezar" (para grabarla desde el inicio).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Combate = require(ReplicatedStorage.Shared.Combate)

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)
Combate.Setup()
if workspace:GetAttribute("CombateManual") then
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
	Combate.Play(function()
		done = true
	end)
	repeat
		task.wait(0.2)
	until done
	task.wait(1)
	Combate.Setup()
	task.wait(0.5)
end
