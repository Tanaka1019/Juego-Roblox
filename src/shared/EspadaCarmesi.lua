--!strict
-- Espada Carmesí: espada larga dentada, negra con dientes y núcleo rojo incandescente (al
-- estilo de las espadas de los juegos de batalla de Roblox), modelada en Blender
-- (herramientas/blender/carmesi.py) y reconstruida en el juego con EditableMesh (Malla.lua).
--   · hoja negra con un canal central que brilla en rojo, con halo
--   · dientes curvos en gancho a los dos lados, inclinados hacia la punta, cada vez más pequeños
--   · punta roja, guarda en V negra con púas, remates rojos en lágrima y gema tallada
--   · puño de cuero rojo oscuro con tiras negras cruzadas y pomo con púa roja
-- Si el cliente no puede crear mallas, usa la versión hecha con piezas (EspadaCarmesiPiezas.lua).
-- EspadaCarmesi.Build() devuelve un Model con PrimaryPart "Handle"; la hoja apunta a +Y.

local Forja = require(script.Parent.Forja)
local Malla = require(script.Parent.Malla)
local Piezas = require(script.Parent.EspadaCarmesiPiezas)

local Carmesi = {}

local ROJO = Color3.fromRGB(255, 30, 40)

Carmesi.LENGTH = 4.4

function Carmesi.Build(): Model
	local module = script.Parent:FindFirstChild("MallaCarmesi") :: ModuleScript
	if not Malla.Disponible(module) then
		return Piezas.Build()
	end
	local model = Malla.Model(module, "EspadaCarmesi")
	local handle = Forja.finish(model, -0.12, -1.02)
	local light = Instance.new("PointLight")
	light.Color = ROJO
	light.Range = 5
	light.Brightness = 1
	light.Parent = handle
	return model
end

return Carmesi
