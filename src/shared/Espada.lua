--!strict
-- Espada (Aurora): espada larga de fantasía, acero claro y oro con gemas azules, modelada en
-- Blender (herramientas/blender/espada.py) y reconstruida en el juego con EditableMesh (Malla.lua).
--   · hoja de doble filo con bisel, acanaladura redonda y runas de luz azul dentro
--   · punta en ojiva
--   · guarda dorada con brazos que se curvan hacia la hoja, remates en bola, gema tallada en
--     cada cara y lengüetas en hoja de laurel que suben por la hoja
--   · puño de cuero con tiras cruzadas en espiral, anillos dorados y pomo con gemas
-- Si el cliente no puede crear mallas, usa la versión hecha con piezas (EspadaPiezas.lua).
-- Espada.Build() devuelve un Model con PrimaryPart "Handle" (centro del puño); la hoja
-- apunta hacia +Y.

local Forja = require(script.Parent.Forja)
local Malla = require(script.Parent.Malla)
local Piezas = require(script.Parent.EspadaPiezas)

local Espada = {}

local GUARD_Y = -0.1
local GRIP_TOP = GUARD_Y - 0.12
local GRIP_BOTTOM = GRIP_TOP - 0.9

function Espada.Build(): Model
	local module = script.Parent:FindFirstChild("MallaEspada") :: ModuleScript
	if not Malla.Disponible(module) then
		return Piezas.Build()
	end
	local model = Malla.Model(module, "Espada")
	local handle = Forja.finish(model, GRIP_TOP, GRIP_BOTTOM)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(60, 140, 255)
	light.Range = 3
	light.Brightness = 0.8
	light.Parent = handle
	return model
end

return Espada
