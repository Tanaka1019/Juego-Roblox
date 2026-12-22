--!strict
-- Forja: piezas básicas para construir armas solo con partes de Roblox (sin mallas subidas).
--
--   Forja.triangle   triángulo de verdad hecho con dos WedgePart (truco clásico de Roblox)
--   Forja.pyramid    pirámide (púas, pinchos) a partir de una base de puntos y una punta
--   Forja.blade      hoja completa a partir de "anillos" (secciones a distintas alturas)
--   Forja.ellipsoid  bola o elipsoide (SpecialMesh Sphere)
--   Forja.rod        cilindro entre dos puntos
--   Forja.collar     anillo alrededor del eje Y (puños, virolas)
--   Forja.finish     crea el Handle invisible y lo suelda todo a él
--
-- Un "estilo" es una tabla { Color, Material, Reflectance, Transparency? }.
-- Convenio: el arma se construye con la hoja hacia +Y; Y = 0 es donde la hoja sale de la guarda.

local Forja = {}

local T = 0.01 -- grosor de las cuñas de los triángulos

export type Style = { Color: Color3, Material: Enum.Material, Reflectance: number, Transparency: number? }

function Forja.part(class: string, model: Instance, style: Style, name: string): BasePart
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
	p.Transparency = style.Transparency or 0
	if style.Material == Enum.Material.Neon then
		p.CastShadow = false
	end
	p.Parent = model
	return p
end

-- Triángulo a-b-c. "inside" es un punto del interior del objeto: las cuñas se meten hacia
-- dentro para que la cara de fuera quede justo en el triángulo.
function Forja.triangle(model: Instance, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, style: Style, name: string)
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
		return -- triángulo sin área
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local centroid = (a + b + c) / 3
	local inward = if (inside - centroid):Dot(right) > 0 then right else -right
	local shift = inward * (T / 2)

	local w1 = Forja.part("WedgePart", model, style, name)
	w1.Size = Vector3.new(T, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2 + shift, right, up, back)
	local w2 = Forja.part("WedgePart", model, style, name)
	w2.Size = Vector3.new(T, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back)
end

-- Pirámide: base (lista de puntos en orden alrededor) y punta
function Forja.pyramid(model: Instance, base: { Vector3 }, apex: Vector3, style: Style, name: string)
	local center = Vector3.zero
	for _, p in base do
		center += p
	end
	center /= #base
	local inside = center + (apex - center) * 0.2
	for i = 1, #base do
		Forja.triangle(model, base[i], base[i % #base + 1], apex, inside, style, name)
	end
end

----------------------------------------------------------------------
-- Hoja a partir de anillos. Cada anillo es la sección a una altura, 14 puntos alrededor:
-- filo, bisel, cara plana, acanaladura (ranura central) y lo mismo por el otro lado.
--   w: medio ancho · h: medio grosor · bevel: ancho del bisel · f: medio ancho de la
--   acanaladura · d: profundidad de la acanaladura · x: desplazamiento lateral (opcional)
----------------------------------------------------------------------
export type Ring = { y: number, w: number, h: number, bevel: number, f: number, d: number, x: number? }

-- Qué parte de la sección es cada cara (entre el punto k y el k+1)
Forja.FACE_KIND = {
	"Filo", "Plano", "Pared", "Fondo", "Pared", "Plano", "Filo",
	"Filo", "Plano", "Pared", "Fondo", "Pared", "Plano", "Filo",
}

local function ringPoints(r: Ring): { Vector3 }
	local s = r.w - math.min(r.bevel, r.w * 0.7)
	local g = r.f * 0.55
	local hd = r.h - r.d
	local y = r.y
	local x0 = r.x or 0
	local pts = {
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
	for i, p in pts do
		pts[i] = p + Vector3.new(x0, 0, 0)
	end
	return pts
end

-- styles: { Filo, Plano, Pared, Fondo } (estilo de cada tipo de cara). tip: punta de la hoja.
-- tipStyle: estilos para las caras de la punta (por defecto Filo y Plano).
function Forja.blade(model: Instance, rings: { Ring }, tip: Vector3, styles: { [string]: Style }, name: string?)
	local pts = {}
	for i, r in rings do
		pts[i] = ringPoints(r)
	end
	local n = #pts[1]
	for i = 1, #pts - 1 do
		local lo, hi = pts[i], pts[i + 1]
		local inside = Vector3.new(((rings[i].x or 0) + (rings[i + 1].x or 0)) / 2, (rings[i].y + rings[i + 1].y) / 2, 0)
		for k = 1, n do
			local k2 = k % n + 1
			local style = styles[Forja.FACE_KIND[k]]
			Forja.triangle(model, lo[k], lo[k2], hi[k], inside, style, name or "Hoja")
			Forja.triangle(model, lo[k2], hi[k2], hi[k], inside, style, name or "Hoja")
		end
	end
	local last = pts[#pts]
	local lr = rings[#rings]
	local inside = Vector3.new(((lr.x or 0) + tip.X) / 2, (lr.y + tip.Y) / 2, 0)
	for k = 1, n do
		local kind = Forja.FACE_KIND[k]
		local style = if kind == "Filo" then styles.Filo elseif kind == "Fondo" then (styles.Punta or styles.Plano) else styles.Plano
		Forja.triangle(model, last[k], last[k % n + 1], tip, inside, style, "Punta")
	end
end

----------------------------------------------------------------------
-- Piezas redondas
----------------------------------------------------------------------
function Forja.ellipsoid(model: Instance, center: Vector3, size: Vector3, style: Style, name: string, rot: CFrame?): BasePart
	local p = Forja.part("Part", model, style, name)
	p.Size = size
	p.CFrame = CFrame.new(center) * (rot or CFrame.identity)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Cilindro de "a" a "b" con radio r (el cilindro de Roblox va a lo largo de X)
function Forja.rod(model: Instance, a: Vector3, b: Vector3, r: number, style: Style, name: string): BasePart
	local p = Forja.part("Part", model, style, name)
	p.Shape = Enum.PartType.Cylinder
	local axis = b - a
	local mid = (a + b) / 2
	p.Size = Vector3.new(axis.Magnitude, r * 2, r * 2)
	p.CFrame = CFrame.lookAt(mid, mid + axis) * CFrame.Angles(0, math.rad(90), 0)
	return p
end

-- Tubo curvo: une los puntos con cilindros y juntas redondas; el radio va de r0 a r1
function Forja.curve(model: Instance, points: { Vector3 }, r0: number, r1: number, style: Style, name: string)
	for i = 1, #points - 1 do
		local t = (i - 1) / math.max(1, #points - 2)
		local r = r0 + (r1 - r0) * t
		Forja.rod(model, points[i], points[i + 1], r, style, name)
		if i > 1 then
			Forja.ellipsoid(model, points[i], Vector3.one * r * 2, style, name)
		end
	end
end

-- Anillo alrededor del eje Y (tilt: inclinación en grados, para tiras en diagonal)
function Forja.collar(model: Instance, y: number, r: number, height: number, style: Style, name: string, tilt: number?): BasePart
	local p = Forja.part("Part", model, style, name)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, r * 2, r * 2)
	p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(math.rad(tilt or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

----------------------------------------------------------------------
-- Terminar: Handle invisible en el puño (entre gripTop y gripBottom) y todo soldado a él
----------------------------------------------------------------------
function Forja.finish(model: Model, gripTop: number, gripBottom: number): BasePart
	local handle = Forja.part("Part", model, { Color = Color3.new(), Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, "Handle")
	handle.Size = Vector3.new(0.2, gripTop - gripBottom, 0.2)
	handle.CFrame = CFrame.new(0, (gripTop + gripBottom) / 2, 0)
	handle.Transparency = 1
	model.PrimaryPart = handle
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = p
			weld.Parent = p
		end
	end
	return handle
end

return Forja
