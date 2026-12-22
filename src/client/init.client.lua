-- Cliente: reproduce las escenas una y otra vez: la pelea y la habilidad de la katana.
-- Atributos del workspace para Studio:
--   "CombateManual" deja la escena quieta (para revisar poses)
--   "EsperarSenal" hace que espere a que alguien ponga "Empezar" (para grabarla desde el inicio)
--   "Escena" = "Pelea" o "Habilidad" reproduce solo esa
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage.Shared
local Combate = require(Shared.Combate)
local Escenas = {
	Pelea = require(Shared.Guion),
	Habilidad = require(Shared.Habilidad),
}

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

local only = workspace:GetAttribute("Escena")
local order = if only and Escenas[only] then { only } else { "Pelea", "Habilidad" }

Combate.Usar(Escenas[order[1]])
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
local i = 1
while true do
	local done = false
	Combate.Play(function()
		done = true
	end)
	repeat
		task.wait(0.2)
	until done
	task.wait(1)
	i = i % #order + 1
	Combate.Usar(Escenas[order[i]])
	Combate.Setup()
	task.wait(0.5)
end
