--!strict
-- Katana "Getsuei" (sombra de luna): katana de un solo filo modelada en Blender
-- (herramientas/blender/katana.py) y reconstruida en el juego con EditableMesh (Malla.lua).
--   · hoja curva (sori) con sección shinogi-zukuri: filo a un lado, lomo (mune) con arista al
--     otro, línea del shinogi y canal (bo-hi)
--   · hamon (la línea ondulada del temple) brillante, color luz de luna, con un halo (nioi)
--   · punta kissaki con la curva del filo y la línea yokote
--   · habaki dorado grabado, seppa, tsuba de hierro con media luna y estrellas caladas y borde
--     dorado
--   · tsuka con piel de raya (samegawa) blanca bajo el trenzado (ito) morado con las ventanas en
--     rombo, menuki dorados, fuchi y kashira
-- Si el cliente no puede crear mallas, usa la versión hecha con piezas (KatanaPiezas.lua).
-- Katana.Build() devuelve un Model con PrimaryPart "Handle"; la hoja apunta a +Y y el filo
-- mira a +X (el lomo a -X).

local Forja = require(script.Parent.Forja)
local Malla = require(script.Parent.Malla)
local Piezas = require(script.Parent.KatanaPiezas)

local Katana = {}

local LUNA = Color3.fromRGB(175, 230, 255)

Katana.LENGTH = 4.3
local GRIP_TOP = -0.15
local GRIP_BOTTOM = -1.42

function Katana.Build(): Model
	local module = script.Parent:FindFirstChild("MallaKatana") :: ModuleScript
	if not Malla.Disponible(module) then
		return Piezas.Build()
	end
	local model = Malla.Model(module, "Katana")
	local handle = Forja.finish(model, GRIP_TOP - 0.1, GRIP_BOTTOM + 0.1)
	local light = Instance.new("PointLight")
	light.Color = LUNA
	light.Range = 4
	light.Brightness = 0.8
	light.Parent = handle
	return model
end

return Katana
