--!strict
-- Espada: construye una espada larga de fantasía solo con piezas de Roblox (sin mallas subidas).
--
-- La hoja es una malla de triángulos de verdad: cada triángulo se hace con dos WedgeParts
-- (truco clásico de Roblox). Así la hoja tiene sección de rombo achatado con:
--   · filo biselado brillante a cada lado,
--   · caras planas de acero,
--   · acanaladura central (la ranura que recorre la hoja) más oscura,
--   · punta afilada en ojiva.
-- La guarda, el puño y el pomo usan bolas y cilindros con SpecialMesh (formas que ya trae
-- Roblox): guarda dorada curvada con remates en bola, gema azul en el centro, puño de cuero
-- con tiras en diagonal, anillos dorados y pomo con gema.
--
-- Espada.Build() devuelve un Model con PrimaryPart "Handle" (el centro del puño). La hoja
-- apunta hacia +Y del Handle. Todas las piezas van soldadas al Handle.

local Espada = {}

local T = 0.01 -- grosor de las cuñas de la hoja

----------------------------------------------------------------------
-- Colores y materiales
----------------------------------------------------------------------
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

local function newPart(class: string, model: Model, style: any, name: string): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = style.Color
	p.Material = style.Material
	p.Reflectance = style.Reflectance
	p.Parent = model
	return p
end

----------------------------------------------------------------------
-- Un triángulo con dos cuñas. "inside" es un punto del interior del objeto: las cuñas
-- se meten hacia dentro para que la cara de fuera quede justo en el triángulo.
----------------------------------------------------------------------
local function triangle(model: Model, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, style: any, name: string)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-6 then
		return -- triángulo sin área (por ejemplo donde la acanaladura se acaba)
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local centroid = (a + b + c) / 3
	local inward = if (inside - centroid):Dot(right) > 0 then right else -right
	local shift = inward * (T / 2)

	local w1 = newPart("WedgePart", model, style, name)
	w1.Size = Vector3.new(T, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2 + shift, right, up, back)
	local w2 = newPart("WedgePart", model, style, name)
	w2.Size = Vector3.new(T, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back)
end

----------------------------------------------------------------------
-- Hoja. Y = 0 es donde la hoja sale de la guarda; la punta está en Y = LENGTH.
-- Cada "anillo" es la sección de la hoja a una altura: 14 puntos alrededor.
----------------------------------------------------------------------
local LENGTH = 3.4

type Ring = { y: number, w: number, h: number, bevel: number, f: number, d: number }

-- w: medio ancho · h: medio grosor · bevel: ancho del bisel del filo
-- f: medio ancho de la acanaladura · d: profundidad de la acanaladura
local RINGS: { Ring } = {
	{ y = 0, w = 0.215, h = 0.058, bevel = 0.075, f = 0.062, d = 0 },
	{ y = 0.14, w = 0.21, h = 0.057, bevel = 0.075, f = 0.062, d = 0.03 },
	{ y = LENGTH * 0.62, w = 0.185, h = 0.052, bevel = 0.072, f = 0.055, d = 0.03 },
	{ y = LENGTH * 0.7, w = 0.178, h = 0.05, bevel = 0.07, f = 0.03, d = 0 },
	{ y = LENGTH * 0.86, w = 0.152, h = 0.043, bevel = 0.065, f = 0.025, d = 0 },
	{ y = LENGTH * 0.94, w = 0.09, h = 0.028, bevel = 0.05, f = 0.015, d = 0 },
}

-- Clase de cada cara entre el punto i y el i+1 (para darle su color)
local FACE_STYLE = {
	"Filo", "Plano", "Canal", "Canal", "Canal", "Plano", "Filo",
	"Filo", "Plano", "Canal", "Canal", "Canal", "Plano", "Filo",
}

local function ringPoints(r: Ring): { Vector3 }
	local s = r.w - math.min(r.bevel, r.w * 0.7)
	local g = r.f * 0.55
	local hd = r.h - r.d
	local y = r.y
	return {
		Vector3.new(r.w, y, 0),
		Vector3.new(s, y, r.h),
		Vector3.new(r.f, y, r.h),
		Vector3.new(g, y, hd),
		Vector3.new(-g, y, hd),
		Vector3.new(-r.f, y, r.h),
		Vector3.new(-s, y, r.h),
		Vector3.new(-r.w, y, 0),
		Vector3.new(-s, y, -r.h),
		Vector3.new(-r.f, y, -r.h),
		Vector3.new(-g, y, -hd),
		Vector3.new(g, y, -hd),
		Vector3.new(r.f, y, -r.h),
		Vector3.new(s, y, -r.h),
	}
end

local function buildBlade(model: Model)
	local rings = {}
	for i, r in RINGS do
		rings[i] = ringPoints(r)
	end
	local n = #rings[1]
	for i = 1, #rings - 1 do
		local lo, hi = rings[i], rings[i + 1]
		local inside = Vector3.new(0, (RINGS[i].y + RINGS[i + 1].y) / 2, 0)
		for k = 1, n do
			local k2 = k % n + 1
			local style = STYLE[FACE_STYLE[k]]
			triangle(model, lo[k], lo[k2], hi[k], inside, style, "Hoja")
			triangle(model, lo[k2], hi[k2], hi[k], inside, style, "Hoja")
		end
	end
	-- punta: todos los puntos del último anillo van a la punta
	local last = rings[#rings]
	local tip = Vector3.new(0, LENGTH, 0)
	local inside = Vector3.new(0, (RINGS[#RINGS].y + LENGTH) / 2, 0)
	for k = 1, n do
		local k2 = k % n + 1
		-- en la punta solo hay filo y plano
		local style = if FACE_STYLE[k] == "Filo" then STYLE.Filo else STYLE.Plano
		triangle(model, last[k], last[k2], tip, inside, style, "Punta")
	end
end

----------------------------------------------------------------------
-- Piezas redondas (SpecialMesh: no necesitan subir nada)
----------------------------------------------------------------------
local function ellipsoid(model: Model, center: Vector3, size: Vector3, style: any, name: string, rot: CFrame?): BasePart
	local p = newPart("Part", model, style, name)
	p.Size = size
	p.CFrame = CFrame.new(center) * (rot or CFrame.identity)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Cilindro de "a" a "b" con radio r (el cilindro de Roblox va a lo largo de X)
local function rod(model: Model, a: Vector3, b: Vector3, r: number, style: any, name: string): BasePart
	local p = newPart("Part", model, style, name)
	p.Shape = Enum.PartType.Cylinder
	local axis = b - a
	local mid = (a + b) / 2
	p.Size = Vector3.new(axis.Magnitude, r * 2, r * 2)
	p.CFrame = CFrame.lookAt(mid, mid + axis) * CFrame.Angles(0, math.rad(90), 0)
	return p
end

-- Anillo (cilindro corto alrededor del eje Y)
local function collar(model: Model, y: number, r: number, height: number, style: any, name: string, tilt: number?): BasePart
	local p = newPart("Part", model, style, name)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, r * 2, r * 2)
	p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(math.rad(tilt or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

----------------------------------------------------------------------
-- Guarda, puño y pomo
----------------------------------------------------------------------
local GUARD_Y = -0.1

local function buildGuard(model: Model)
	-- cuerpo central de la guarda
	ellipsoid(model, Vector3.new(0, GUARD_Y, 0), Vector3.new(0.62, 0.24, 0.26), STYLE.Oro, "Guarda")
	ellipsoid(model, Vector3.new(0, GUARD_Y - 0.02, 0), Vector3.new(0.34, 0.3, 0.3), STYLE.OroOscuro, "Guarda")
	-- gemas a los dos lados
	for _, side in { 1, -1 } do
		local gem = ellipsoid(model, Vector3.new(0, GUARD_Y, side * 0.128), Vector3.new(0.11, 0.11, 0.08), STYLE.Gema, "Gema")
		gem.Transparency = 0.05
		ellipsoid(model, Vector3.new(0, GUARD_Y, side * 0.12), Vector3.new(0.17, 0.17, 0.06), STYLE.OroOscuro, "Engaste")
	end
	-- brazos curvados hacia la hoja, cada vez más finos, con remate en bola
	for _, side in { 1, -1 } do
		local prev = Vector3.new(side * 0.26, GUARD_Y, 0)
		local steps = 12
		for i = 1, steps do
			local t = i / steps
			local x = side * (0.26 + 0.5 * t)
			local y = GUARD_Y + 0.02 + 0.2 * t ^ 2.2
			local p = Vector3.new(x, y, 0)
			local r = 0.058 - 0.02 * t
			rod(model, prev, p, r, STYLE.Oro, "Guarda")
			ellipsoid(model, p, Vector3.one * r * 2, STYLE.Oro, "Guarda") -- junta redonda
			prev = p
		end
		ellipsoid(model, prev + Vector3.new(side * 0.03, 0.03, 0), Vector3.one * 0.13, STYLE.Oro, "Remate")
	end
	-- lengüeta dorada que sube un poco por la hoja (una a cada lado)
	for _, side in { 1, -1 } do
		local z = side * 0.062
		local inside = Vector3.new(0, 0.1, 0)
		triangle(model, Vector3.new(-0.1, 0.0, z), Vector3.new(0.1, 0.0, z), Vector3.new(0, 0.3, z * 0.85), inside, STYLE.Oro, "Lengueta")
	end
end

local GRIP_TOP = GUARD_Y - 0.12
local GRIP_BOTTOM = GRIP_TOP - 0.9

local function buildGrip(model: Model)
	-- puño de cuero algo abombado
	local mid = (GRIP_TOP + GRIP_BOTTOM) / 2
	collar(model, mid, 0.082, 0.5, STYLE.Cuero, "Puno")
	collar(model, mid + 0.33, 0.076, 0.25, STYLE.Cuero, "Puno")
	collar(model, mid - 0.33, 0.076, 0.25, STYLE.Cuero, "Puno")
	-- tiras de cuero en diagonal
	local count = 9
	for i = 0, count - 1 do
		local y = GRIP_TOP - 0.07 - i * ((GRIP_TOP - GRIP_BOTTOM - 0.14) / (count - 1))
		local r = if math.abs(y - mid) < 0.25 then 0.088 else 0.082
		collar(model, y, r, 0.035, STYLE.Tira, "Tira", 22)
	end
	-- anillos dorados arriba y abajo
	collar(model, GRIP_TOP, 0.1, 0.06, STYLE.Oro, "Anillo")
	collar(model, GRIP_BOTTOM, 0.1, 0.06, STYLE.Oro, "Anillo")
end

local function buildPommel(model: Model)
	local y = GRIP_BOTTOM - 0.14
	ellipsoid(model, Vector3.new(0, y, 0), Vector3.new(0.26, 0.24, 0.26), STYLE.Oro, "Pomo")
	ellipsoid(model, Vector3.new(0, y - 0.13, 0), Vector3.new(0.1, 0.1, 0.1), STYLE.OroOscuro, "Pomo")
	for _, side in { 1, -1 } do
		ellipsoid(model, Vector3.new(0, y, side * 0.115), Vector3.new(0.08, 0.08, 0.05), STYLE.Gema, "Gema")
	end
end

----------------------------------------------------------------------
-- Construir
----------------------------------------------------------------------
function Espada.Build(): Model
	local model = Instance.new("Model")
	model.Name = "Espada"

	buildBlade(model)
	buildGuard(model)
	buildGrip(model)
	buildPommel(model)

	-- pieza invisible del puño: es la que se coge con la mano
	local handle = newPart("Part", model, STYLE.Cuero, "Handle")
	handle.Size = Vector3.new(0.2, GRIP_TOP - GRIP_BOTTOM, 0.2)
	handle.CFrame = CFrame.new(0, (GRIP_TOP + GRIP_BOTTOM) / 2, 0)
	handle.Transparency = 1
	model.PrimaryPart = handle

	-- brillo suave de las gemas
	local light = Instance.new("PointLight")
	light.Color = STYLE.Gema.Color
	light.Range = 3
	light.Brightness = 0.8
	light.Parent = handle

	-- todo soldado al puño, para poder moverla o llevarla en la mano
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = p
			weld.Parent = p
		end
	end
	return model
end

return Espada
