--!strict
-- Versión hecha solo con piezas de Roblox: la usa Espada.lua cuando el cliente no puede crear
-- mallas (EditableMesh), por ejemplo al probar en Studio un sitio sin publicar.
-- Espada (Aurora): espada larga de fantasía, acero claro y oro con gemas azules.
--   · hoja con filo biselado, caras de acero, acanaladura central y punta en ojiva
--   · guarda dorada con brazos curvados hacia la hoja, remates en bola y gema en cada cara
--   · puño de cuero con tiras en diagonal, anillos dorados y pomo con gema
-- Espada.Build() devuelve un Model con PrimaryPart "Handle" (centro del puño); la hoja
-- apunta hacia +Y. Las piezas básicas salen de Forja.lua.

local Forja = require(script.Parent.Forja)

local Espada = {}

local STYLE = {
	Filo = { Color = Color3.fromRGB(232, 234, 238), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Plano = { Color = Color3.fromRGB(168, 172, 180), Material = Enum.Material.Metal, Reflectance = 0.05 },
	Canal = { Color = Color3.fromRGB(78, 84, 96), Material = Enum.Material.Metal, Reflectance = 0 },
	Oro = { Color = Color3.fromRGB(200, 148, 62), Material = Enum.Material.Metal, Reflectance = 0.05 },
	OroOscuro = { Color = Color3.fromRGB(150, 108, 44), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Cuero = { Color = Color3.fromRGB(52, 33, 24), Material = Enum.Material.Leather, Reflectance = 0 },
	Tira = { Color = Color3.fromRGB(84, 54, 36), Material = Enum.Material.Leather, Reflectance = 0 },
	Gema = { Color = Color3.fromRGB(30, 95, 220), Material = Enum.Material.Glass, Reflectance = 0.3 },
}

local LENGTH = 3.4
local RINGS: { Forja.Ring } = {
	{ y = 0, w = 0.215, h = 0.058, bevel = 0.075, f = 0.062, d = 0 },
	{ y = 0.14, w = 0.21, h = 0.057, bevel = 0.075, f = 0.062, d = 0.03 },
	{ y = LENGTH * 0.62, w = 0.185, h = 0.052, bevel = 0.072, f = 0.055, d = 0.03 },
	{ y = LENGTH * 0.7, w = 0.178, h = 0.05, bevel = 0.07, f = 0.03, d = 0 },
	{ y = LENGTH * 0.86, w = 0.152, h = 0.043, bevel = 0.065, f = 0.025, d = 0 },
	{ y = LENGTH * 0.94, w = 0.09, h = 0.028, bevel = 0.05, f = 0.015, d = 0 },
}

local GUARD_Y = -0.1
local GRIP_TOP = GUARD_Y - 0.12
local GRIP_BOTTOM = GRIP_TOP - 0.9

local function buildGuard(model: Model)
	Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, 0), Vector3.new(0.62, 0.24, 0.26), STYLE.Oro, "Guarda")
	Forja.ellipsoid(model, Vector3.new(0, GUARD_Y - 0.02, 0), Vector3.new(0.34, 0.3, 0.3), STYLE.OroOscuro, "Guarda")
	for _, side in { 1, -1 } do
		Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, side * 0.128), Vector3.new(0.11, 0.11, 0.08), STYLE.Gema, "Gema")
		Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, side * 0.12), Vector3.new(0.17, 0.17, 0.06), STYLE.OroOscuro, "Engaste")
	end
	-- brazos curvados hacia la hoja con remate en bola
	for _, side in { 1, -1 } do
		local pts = { Vector3.new(side * 0.26, GUARD_Y, 0) }
		for i = 1, 12 do
			local t = i / 12
			table.insert(pts, Vector3.new(side * (0.26 + 0.5 * t), GUARD_Y + 0.02 + 0.2 * t ^ 2.2, 0))
		end
		Forja.curve(model, pts, 0.058, 0.038, STYLE.Oro, "Guarda")
		Forja.ellipsoid(model, pts[#pts] + Vector3.new(side * 0.03, 0.03, 0), Vector3.one * 0.13, STYLE.Oro, "Remate")
	end
	-- lengüeta dorada que sube un poco por la hoja
	for _, side in { 1, -1 } do
		local z = side * 0.062
		Forja.triangle(model, Vector3.new(-0.1, 0, z), Vector3.new(0.1, 0, z), Vector3.new(0, 0.3, z * 0.85), Vector3.new(0, 0.1, 0), STYLE.Oro, "Lengueta")
	end
end

local function buildGrip(model: Model)
	local mid = (GRIP_TOP + GRIP_BOTTOM) / 2
	Forja.collar(model, mid, 0.082, 0.5, STYLE.Cuero, "Puno")
	Forja.collar(model, mid + 0.33, 0.076, 0.25, STYLE.Cuero, "Puno")
	Forja.collar(model, mid - 0.33, 0.076, 0.25, STYLE.Cuero, "Puno")
	local count = 9
	for i = 0, count - 1 do
		local y = GRIP_TOP - 0.07 - i * ((GRIP_TOP - GRIP_BOTTOM - 0.14) / (count - 1))
		local r = if math.abs(y - mid) < 0.25 then 0.088 else 0.082
		Forja.collar(model, y, r, 0.035, STYLE.Tira, "Tira", 22)
	end
	Forja.collar(model, GRIP_TOP, 0.1, 0.06, STYLE.Oro, "Anillo")
	Forja.collar(model, GRIP_BOTTOM, 0.1, 0.06, STYLE.Oro, "Anillo")
end

local function buildPommel(model: Model)
	local y = GRIP_BOTTOM - 0.14
	Forja.ellipsoid(model, Vector3.new(0, y, 0), Vector3.new(0.26, 0.24, 0.26), STYLE.Oro, "Pomo")
	Forja.ellipsoid(model, Vector3.new(0, y - 0.13, 0), Vector3.new(0.1, 0.1, 0.1), STYLE.OroOscuro, "Pomo")
	for _, side in { 1, -1 } do
		Forja.ellipsoid(model, Vector3.new(0, y, side * 0.115), Vector3.new(0.08, 0.08, 0.05), STYLE.Gema, "Gema")
	end
end

function Espada.Build(): Model
	local model = Instance.new("Model")
	model.Name = "Espada"
	Forja.blade(model, RINGS, Vector3.new(0, LENGTH, 0), {
		Filo = STYLE.Filo,
		Plano = STYLE.Plano,
		Pared = STYLE.Canal,
		Fondo = STYLE.Canal,
	})
	buildGuard(model)
	buildGrip(model)
	buildPommel(model)
	local handle = Forja.finish(model, GRIP_TOP, GRIP_BOTTOM)
	local light = Instance.new("PointLight")
	light.Color = STYLE.Gema.Color
	light.Range = 3
	light.Brightness = 0.8
	light.Parent = handle
	return model
end

return Espada
