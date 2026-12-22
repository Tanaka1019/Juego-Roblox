--!strict
-- Versión hecha solo con piezas de Roblox: la usa EspadaCarmesi.lua cuando el cliente no puede crear
-- mallas (EditableMesh), por ejemplo al probar en Studio un sitio sin publicar.
-- Espada Carmesí: espada larga dentada, negra con dientes y filo rojo incandescente
-- (al estilo de las espadas de los juegos de batalla de Roblox).
--   · hoja negra fina con una línea roja en el centro
--   · dientes de sierra rojos a los dos lados, inclinados hacia la punta, cada vez más pequeños
--   · punta roja, guarda negra en forma de V con brasas, puño rojo oscuro con tiras negras
-- EspadaCarmesi.Build() devuelve un Model con PrimaryPart "Handle"; la hoja apunta a +Y.

local Forja = require(script.Parent.Forja)

local Carmesi = {}

local ROJO = Color3.fromRGB(255, 30, 40)

local STYLE = {
	Filo = { Color = Color3.fromRGB(30, 30, 34), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Plano = { Color = Color3.fromRGB(12, 12, 14), Material = Enum.Material.Metal, Reflectance = 0.05 },
	Pared = { Color = Color3.fromRGB(20, 6, 8), Material = Enum.Material.Metal, Reflectance = 0 },
	Nucleo = { Color = ROJO, Material = Enum.Material.Neon, Reflectance = 0 },
	Diente = { Color = ROJO, Material = Enum.Material.Neon, Reflectance = 0 },
	DienteOscuro = { Color = Color3.fromRGB(90, 8, 12), Material = Enum.Material.Metal, Reflectance = 0 },
	Negro = { Color = Color3.fromRGB(16, 16, 18), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Cuero = { Color = Color3.fromRGB(70, 6, 12), Material = Enum.Material.Leather, Reflectance = 0 },
	Tira = { Color = Color3.fromRGB(10, 10, 12), Material = Enum.Material.Leather, Reflectance = 0 },
}

Carmesi.LENGTH = 4.4
local LENGTH = Carmesi.LENGTH

local RINGS: { Forja.Ring } = {
	{ y = 0, w = 0.2, h = 0.06, bevel = 0.06, f = 0.05, d = 0 },
	{ y = 0.15, w = 0.2, h = 0.06, bevel = 0.06, f = 0.05, d = 0.03 },
	{ y = LENGTH * 0.6, w = 0.19, h = 0.055, bevel = 0.06, f = 0.045, d = 0.03 },
	{ y = LENGTH * 0.88, w = 0.15, h = 0.045, bevel = 0.055, f = 0.03, d = 0 },
}

local function buildTeeth(model: Model)
	-- dientes de sierra a cada lado: triángulos que salen del filo y miran a la punta
	local count = 11
	for side = -1, 1, 2 do
		for i = 0, count - 1 do
			local a = i / count
			local y0 = 0.35 + a * (LENGTH * 0.82 - 0.35)
			local len = 0.42 * (1 - a * 0.55)
			local out = 0.16 * (1 - a * 0.5) + (if i % 2 == 0 then 0.05 else 0)
			local edge = 0.095 * (1 - a * 0.25)
			local base1 = Vector3.new(side * edge, y0, 0.03)
			local base2 = Vector3.new(side * edge, y0 + len, 0.03)
			local base3 = Vector3.new(side * edge, y0 + len, -0.03)
			local base4 = Vector3.new(side * edge, y0, -0.03)
			local apex = Vector3.new(side * (edge + out), y0 + len * 1.05, 0)
			Forja.pyramid(model, { base1, base2, base3, base4 }, apex, if i % 3 == 2 then STYLE.DienteOscuro else STYLE.Diente, "Diente")
		end
	end
	-- línea roja central en las dos caras
	for face = -1, 1, 2 do
		local line = Forja.part("Part", model, STYLE.Nucleo, "Linea")
		line.Size = Vector3.new(0.035, LENGTH * 0.8, 0.01)
		line.CFrame = CFrame.new(0, 0.2 + LENGTH * 0.4, face * 0.026)
	end
end

local function buildGuard(model: Model)
	-- guarda en V negra con puntas rojas
	for side = -1, 1, 2 do
		local pts = {}
		for i = 0, 6 do
			local a = i / 6
			table.insert(pts, Vector3.new(side * (0.08 + a * 0.55), -0.02 + a * a * 0.32, 0))
		end
		Forja.curve(model, pts, 0.07, 0.035, STYLE.Negro, "Guarda")
		Forja.ellipsoid(model, pts[#pts] + Vector3.new(side * 0.02, 0.03, 0), Vector3.new(0.09, 0.16, 0.09), STYLE.Nucleo, "PuntaGuarda")
	end
	local center = Forja.part("Part", model, STYLE.Negro, "GuardaCentro")
	center.Size = Vector3.new(0.3, 0.14, 0.16)
	center.CFrame = CFrame.new(0, -0.03, 0)
	Forja.ellipsoid(model, Vector3.new(0, -0.03, 0), Vector3.new(0.12, 0.12, 0.2), STYLE.Nucleo, "Gema")
end

local function buildGrip(model: Model)
	local grip = Forja.rod(model, Vector3.new(0, -0.1, 0), Vector3.new(0, -1.05, 0), 0.07, STYLE.Cuero, "Puno")
	local _ = grip
	for i = 0, 6 do
		local y = -0.18 - i * 0.13
		Forja.collar(model, y, 0.078, 0.035, STYLE.Tira, "Tira", if i % 2 == 0 then 20 else -20)
	end
	Forja.ellipsoid(model, Vector3.new(0, -1.13, 0), Vector3.new(0.17, 0.2, 0.17), STYLE.Negro, "Pomo")
	Forja.pyramid(model, {
		Vector3.new(-0.05, -1.2, -0.05),
		Vector3.new(0.05, -1.2, -0.05),
		Vector3.new(0.05, -1.2, 0.05),
		Vector3.new(-0.05, -1.2, 0.05),
	}, Vector3.new(0, -1.42, 0), STYLE.Diente, "PuntaPomo")
end

function Carmesi.Build(): Model
	local model = Instance.new("Model")
	model.Name = "EspadaCarmesi"
	Forja.blade(model, RINGS, Vector3.new(0, LENGTH, 0), {
		Filo = STYLE.Filo,
		Plano = STYLE.Plano,
		Pared = STYLE.Pared,
		Fondo = STYLE.Nucleo,
		Punta = STYLE.Diente,
	})
	buildTeeth(model)
	buildGuard(model)
	buildGrip(model)
	local handle = Forja.finish(model, -0.12, -1.02)
	local light = Instance.new("PointLight")
	light.Color = ROJO
	light.Range = 5
	light.Brightness = 1
	light.Parent = handle
	return model
end

return Carmesi
