--!strict
-- Habilidad de la katana Getsuei: «Mangetsu: Issen» (Luna llena: un solo destello).
-- Es un guion para Combate (Combate.Usar(Habilidad)), con sus propios efectos:
--   1. el samurái baja a la guardia waki-gamae (hoja escondida atrás) y cae la noche: sale
--      una luna llena enorme
--   2. carga: la luz de la luna se concentra en la hoja y el suelo se ilumina a su alrededor
--   3. destello: desaparece y cruza junto al rival en un instante, dejando una línea de luz
--   4. mil cortes: el tiempo casi se para; reaparece una y otra vez alrededor del rival y deja
--      cortes de luz suspendidos en el aire
--   5. de espaldas al rival, sacude la sangre de la hoja (chiburi)... clic: todos los cortes
--      estallan a la vez, el suelo se raja, el rival cae y la luna se parte en dos

local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Base = require(script.Parent.Guion)
local Katana = require(script.Parent.Katana)
local EspadaCarmesi = require(script.Parent.EspadaCarmesi)
local Forja = require(script.Parent.Forja)
local Impactos = require(script.Parent.Impactos)
local Efectos = require(script.Parent.Efectos)

local H: any = {}

local LUNA = Color3.fromRGB(150, 220, 255)
local LUNA_BLANCA = Color3.fromRGB(235, 246, 255)
local ROJO = Color3.fromRGB(255, 40, 45)

H.Luchadores = {
	A = {
		nombre = "Samurai",
		colores = {
			Cabeza = Color3.fromRGB(30, 33, 52),
			Torso = Color3.fromRGB(34, 38, 62),
			Brazos = Color3.fromRGB(40, 44, 70),
			Piernas = Color3.fromRGB(24, 24, 32),
			Borde = LUNA,
			SinCara = true,
		},
		espada = Katana,
		escala = 1.05,
		color = LUNA,
	},
	B = {
		nombre = "Negro",
		colores = {
			Cabeza = Color3.fromRGB(28, 28, 32),
			Torso = Color3.fromRGB(22, 22, 26),
			Brazos = Color3.fromRGB(26, 26, 30),
			Piernas = Color3.fromRGB(40, 14, 18),
			Borde = ROJO,
		},
		espada = EspadaCarmesi,
		escala = 1.0,
		color = ROJO,
	},
}

----------------------------------------------------------------------
-- Posturas (mano y hoja en el espacio del torso: X derecha, Y arriba, -Z delante)
----------------------------------------------------------------------
H.Brazos = table.clone(Base.Brazos)
-- katana colgando a un lado, relajado
H.Brazos.reposo = { mano = { 1.6, -1.2, -0.3 }, hoja = { 0.15, -0.55, -1 } }
-- waki-gamae: hoja escondida atrás y abajo, a la derecha; la mano izquierda delante
H.Brazos.waki = { mano = { 1.7, -0.9, 0.35 }, hoja = { 0.3, -0.38, 1 }, izq = { -0.7, 0.1, -1.3 } }
-- final del corte al desenvainar: hoja extendida a la izquierda, a la altura del pecho
H.Brazos.issen = { mano = { -0.9, 0.45, -1.35 }, hoja = { -1, 0.08, -0.25 }, izq = { -1.2, -0.6, 0.6 } }
-- chiburi: la hoja barre hacia abajo y a la derecha para quitar la sangre
H.Brazos.chiburi = { mano = { 1.8, -0.5, -0.7 }, hoja = { 0.45, -0.8, -0.45 }, izq = { -1.0, -0.9, -0.2 } }
-- después: hoja baja y quieta
H.Brazos.calma = { mano = { 1.6, -1.0, -0.6 }, hoja = { 0.25, -0.7, -0.7 }, izq = { -1.0, -1.0, 0 } }
-- cortes alrededor del rival (preparación y final de cada uno)
H.Brazos.c_alto = { mano = { 1.0, 2.1, -0.3 }, hoja = { -0.1, 0.6, 1 }, dos = true }
H.Brazos.c_alto_fin = { mano = { 0.4, -0.5, -1.5 }, hoja = { 0, -0.5, -1 }, dos = true }
H.Brazos.c_der = { mano = { 1.9, 0.6, 0.2 }, hoja = { 0.8, 0.3, 0.6 } }
H.Brazos.c_der_fin = { mano = { -0.8, 0.2, -1.4 }, hoja = { -1, -0.15, -0.3 } }
H.Brazos.c_bajo = { mano = { 1.6, -1.0, 0.2 }, hoja = { 0.6, -0.6, 0.6 } }
H.Brazos.c_bajo_fin = { mano = { -0.4, 1.4, -1.2 }, hoja = { -0.6, 0.8, -0.4 } }
-- rival: guardia, herido y caído
H.Brazos.herido = { mano = { 2.0, 0.9, 0.6 }, hoja = { 0.7, 0.5, 0.5 }, izq = { -1.4, 1.2, 0.2 } }
H.Brazos.caido = { mano = { 2.1, 0.1, 0.6 }, hoja = { 1, -0.1, -0.2 } }

H.Piernas = table.clone(Base.Piernas)
H.Piernas.waki = { { -38, 0, 10 }, { 46, 0, 8 } }
H.Piernas.dash = { { -50, 0, 8 }, { 60, 0, 6 } }
H.Piernas.rodilla = { { 70, 0, 6 }, { -10, 0, 6 } }
H.Piernas.tumbado = { { 6, 0, 8 }, { -4, 0, 8 } }

H.Exagerar = 1.0

----------------------------------------------------------------------
-- Movimiento
----------------------------------------------------------------------
local A0 = -90 -- mira a +X
local BX = 4 -- posición del rival

-- yaw para que alguien en (x, z) mire hacia (tx, tz); "near" evita dar vueltas de más
local function yawTo(x: number, z: number, tx: number, tz: number, near: number): number
	local y = math.deg(math.atan2(-(tx - x), -(tz - z)))
	while y - near > 180 do
		y -= 360
	end
	while y - near < -180 do
		y += 360
	end
	return y
end

local A = {
	{ t = 0, x = -12, z = 0, yaw = A0, brazo = "reposo", piernas = "pie", lean = { 0, 0, 0 } },
	{ t = 0.9, brazo = "reposo", piernas = "pie" },
	-- baja a la guardia
	{ t = 1.45, x = -11.6, brazo = "waki", piernas = "waki", lean = { 14, -22, 0 } },
	{ t = 2.0, x = -11.7, brazo = "waki", piernas = "waki", lean = { 17, -25, 0 } },
	-- destello: cruza junto al rival en un instante
	{ t = 2.06, x = 11.5, z = -3.6, brazo = "issen", piernas = "dash", lean = { 18, 25, 0 }, ease = "out" },
	{ t = 2.6, x = 11.8, z = -3.7, brazo = "issen", piernas = "dash", lean = { 15, 22, 0 } },
}

-- mil cortes: aparece en distintos puntos alrededor del rival
local cuts = {
	{ ang = 200, pre = "c_der", fin = "c_der_fin" },
	{ ang = 320, pre = "c_alto", fin = "c_alto_fin" },
	{ ang = 85, pre = "c_bajo", fin = "c_bajo_fin" },
	{ ang = 250, pre = "c_alto", fin = "c_alto_fin" },
	{ ang = 20, pre = "c_der", fin = "c_der_fin" },
	{ ang = 140, pre = "c_bajo", fin = "c_bajo_fin" },
	{ ang = 290, pre = "c_der", fin = "c_der_fin" },
}
H.Cortes = {}
local CUT0, CUT_DT = 2.7, 0.13
local lastYaw = 25 + A0
local R = 6.4
for i, c in cuts do
	local t0 = CUT0 + (i - 1) * CUT_DT
	local a = math.rad(c.ang)
	local x, z = BX + math.cos(a) * R, math.sin(a) * R
	local yaw = yawTo(x, z, BX, 0, lastYaw)
	lastYaw = yaw
	table.insert(A, { t = t0, x = x, z = z, yaw = yaw, brazo = c.pre, piernas = "estocada", lean = { 12, 0, 0 }, ease = "out" })
	table.insert(A, { t = t0 + 0.07, brazo = c.fin, piernas = "estocada", lean = { 20, 0, 0 }, ease = "in" })
	table.insert(H.Cortes, { t = t0 + 0.06, ang = c.ang, i = i })
end
-- termina de espaldas al rival, detrás de él
local tEnd = CUT0 + #cuts * CUT_DT
local endYaw = yawTo(9.6, 0.4, 20, 0.4, lastYaw)
table.insert(A, { t = tEnd, x = 9.6, z = 0.4, yaw = endYaw, brazo = "issen", piernas = "dash", lean = { 16, 20, 0 }, ease = "out" })
table.insert(A, { t = tEnd + 0.45, brazo = "issen", piernas = "dash", lean = { 12, 18, 0 } })
-- chiburi
table.insert(A, { t = tEnd + 0.62, brazo = "chiburi", piernas = "guardia", lean = { 8, -10, 0 }, ease = "in" })
table.insert(A, { t = tEnd + 1.2, brazo = "chiburi", piernas = "guardia", lean = { 6, -8, 0 } })
-- se endereza; ya no mira atrás
table.insert(A, { t = tEnd + 2.2, brazo = "calma", piernas = "pie", lean = { 2, 0, 0 } })
table.insert(A, { t = tEnd + 4.6, brazo = "calma", piernas = "pie", lean = { 2, 0, 0 } })
H.A = A
H.Clic = tEnd + 1.1

local B0 = 90
H.B = {
	{ t = 0, x = BX, z = 0, yaw = B0, brazo = "guardia", piernas = "guardia", lean = { 4, 0, 0 } },
	{ t = 2.0, brazo = "guardia", piernas = "guardia", lean = { 6, 0, 0 } },
	-- se gira un poco al notar el destello, pero ya es tarde
	{ t = 2.4, brazo = "guardia", piernas = "guardia", yaw = B0 + 20, lean = { 2, 0, 0 } },
	{ t = H.Clic, brazo = "guardia", piernas = "guardia", yaw = B0 + 22, lean = { 2, 0, 0 } },
	-- estallan los cortes
	{ t = H.Clic + 0.12, x = BX - 0.3, brazo = "herido", piernas = "paso", yaw = B0 + 22, lean = { -24, 0, 10 }, ease = "out" },
	{ t = H.Clic + 0.7, x = BX - 0.2, brazo = "herido", piernas = "rodilla", lean = { 10, 0, 6 } },
	-- cae de rodillas y luego de cara
	{ t = H.Clic + 1.0, x = BX - 0.3, y = 2.2, brazo = "caido", piernas = "rodilla", lean = { 24, 0, 4 }, ease = "in" },
	{ t = H.Clic + 1.5, x = BX - 1.2, y = 0.62, brazo = "caido", piernas = "tumbado", lean = { 90, 0, 0 }, ease = "in" },
	{ t = tEnd + 4.6, x = BX - 1.2, y = 0.62, brazo = "caido", piernas = "tumbado", lean = { 90, 0, 0 } },
}

H.Duracion = tEnd + 4.6

----------------------------------------------------------------------
-- Eventos
----------------------------------------------------------------------
local ev = {
	{ t = 0.25, tipo = "noche", dur = 1.4 },
	{ t = 0.4, tipo = "luna" },
	{ t = 1.45, tipo = "carga", dur = 0.6 },
	{ t = 1.45, tipo = "polvo", quien = "A" },
	{ t = 2.0, tipo = "destello" },
	{ t = 2.0, tipo = "fantasma", quien = "A", hasta = 2.07 },
	{ t = 2.0, tipo = "glitch", dur = 0.18, fuerza = 0.5 },
	{ t = 2.06, tipo = "polvo", quien = "A" },
	{ t = 2.06, tipo = "temblor", fuerza = 0.5 },
	{ t = H.Clic - 0.05, tipo = "clic" },
	{ t = H.Clic, tipo = "estallido" },
	{ t = H.Clic, tipo = "luna_corte" },
	{ t = H.Clic, tipo = "impacto", dur = 0.12 },
	{ t = H.Clic, tipo = "temblor", fuerza = 1.4 },
	{ t = H.Clic, tipo = "glitch", dur = 0.22, fuerza = 0.8 },
	{ t = H.Clic + 0.05, tipo = "grietas" },
	{ t = H.Clic + 1.5, tipo = "polvo", quien = "B" },
	{ t = H.Clic + 1.5, tipo = "temblor", fuerza = 0.4 },
	{ t = H.Clic + 0.3, tipo = "brillos" },
}
for _, c in H.Cortes do
	table.insert(ev, { t = c.t, tipo = "tajo", i = c.i, ang = c.ang })
	table.insert(ev, { t = c.t - 0.06, tipo = "fantasma", quien = "A", hasta = c.t - 0.01 })
end
table.insert(ev, { t = tEnd - CUT_DT + 0.08, tipo = "fantasma", quien = "A", hasta = tEnd })
H.Eventos = ev

----------------------------------------------------------------------
-- Cámara
----------------------------------------------------------------------
H.Camara = {
	-- plano general: los dos frente a frente, cae la noche
	{ t = 0, corte = true, pos = { "W", -4, 4.5, 19 }, mira = { "W", -4, 4, 0 }, fov = 50 },
	{ t = 0.85, pos = { "W", -4.5, 4.2, 17.5 }, mira = { "W", -4.5, 5, 0 }, fov = 50 },
	-- de cerca: el samurái baja a la guardia
	{ t = 0.9, corte = true, pos = { "A", 7.5, 3.8, 4.6 }, mira = { "A", 0, 2.9, 0 }, fov = 42 },
	{ t = 1.45, pos = { "A", 6.6, 3.0, 4.8 }, mira = { "A", 0, 2.6, 0 }, fov = 40 },
	-- la hoja escondida carga la luz de la luna
	{ t = 1.46, corte = true, pos = { "A", -2.2, 2.4, 6.2 }, mira = { "A", -0.6, 2.0, 1.4 }, fov = 40 },
	{ t = 1.98, pos = { "A", -3.0, 2.2, 5.6 }, mira = { "A", -0.6, 2.0, 1.4 }, fov = 36 },
	-- plano general: el destello
	{ t = 1.99, corte = true, pos = { "W", 0, 4, 17 }, mira = { "W", 0, 4.5, 0 }, fov = 58 },
	{ t = 2.12, pos = { "W", 0, 4, 16.5 }, mira = { "W", 0, 4.5, 0 }, fov = 58 },
	-- el samurái ya está detrás del rival, que aún no se ha enterado
	{ t = 2.13, corte = true, pos = { "A", 1.2, 2.8, -7.2 }, mira = { "A", -3.2, 3.0, 1.6 }, fov = 50 },
	{ t = 2.65, pos = { "A", 0.6, 2.6, -7.0 }, mira = { "A", -3.2, 3.0, 1.6 }, fov = 48 },
	-- mil cortes: la cámara gira alrededor desde arriba
	{ t = 2.66, corte = true, pos = { "B", -7, 8, 7 }, mira = { "B", 0, 3, 0 }, fov = 62 },
	{ t = tEnd, pos = { "B", 6, 8, 8 }, mira = { "B", 0, 3, 0 }, fov = 62 },
	-- el samurái de espaldas al rival: chiburi
	{ t = tEnd + 0.01, corte = true, pos = { "A", 7.0, 4.0, 2.8 }, mira = { "A", 0, 3.0, 0 }, fov = 42 },
	{ t = H.Clic - 0.02, pos = { "A", 6.2, 3.8, 2.2 }, mira = { "A", 0, 3.1, 0 }, fov = 40 },
	-- clic: estalla todo y la luna se parte
	{ t = H.Clic - 0.01, corte = true, pos = { "W", 7, 4.5, 21 }, mira = { "W", 7, 7.5, 0 }, fov = 62 },
	{ t = H.Clic + 1.6, pos = { "W", 7, 5, 23 }, mira = { "W", 7, 8, 0 }, fov = 62 },
	-- final: detrás del samurái, el rival caído y la luna rota
	{ t = H.Clic + 1.61, corte = true, pos = { "A", 3.5, 2.2, 5.5 }, mira = { "A", -4, 4.5, -2 }, fov = 55 },
	{ t = H.Duracion, pos = { "A", 4.5, 2.6, 7.5 }, mira = { "A", -4, 5, -2 }, fov = 55 },
}

H.Lento = {
	{ t0 = 1.98, t1 = 2.0, vel = 0.3 },
	{ t0 = 2.06, t1 = 2.65, vel = 0.3 },
	{ t0 = 2.65, t1 = tEnd, vel = 0.45 },
	{ t0 = H.Clic, t1 = H.Clic + 0.4, vel = 0.25 },
}

----------------------------------------------------------------------
-- Efectos propios
----------------------------------------------------------------------
local MOON_POS = Vector3.new(6, 42, -95)
local MOON_R = 15
local CUT_ANGLE = math.rad(28) -- inclinación del corte de la luna

local state: any = {}

local function neon(parent: Instance, color: Color3, size: Vector3, cf: CFrame, transparency: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency or 0
	p.Parent = parent
	return p
end

local function tween(obj: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- Luna: disco de triángulos que mira a la escena; dos mitades para poder partirla
local function buildMoon(parent: Instance): (Model, Model, Model)
	local moon = Instance.new("Model")
	moon.Name = "Luna"
	local halves = { Instance.new("Model"), Instance.new("Model") }
	halves[1].Name = "Mitad1"
	halves[2].Name = "Mitad2"
	halves[1].Parent = moon
	halves[2].Parent = moon
	local segs = 36
	local face = Vector3.new(0, 0, 0)
	local style = { Color = LUNA_BLANCA, Material = Enum.Material.Neon, Reflectance = 0 }
	local mare = { Color = Color3.fromRGB(170, 200, 230), Material = Enum.Material.Neon, Reflectance = 0 }
	for i = 0, segs - 1 do
		local a0 = CUT_ANGLE + i / segs * math.pi * 2
		local a1 = CUT_ANGLE + (i + 1) / segs * math.pi * 2
		local p0 = Vector3.new(math.cos(a0) * MOON_R, math.sin(a0) * MOON_R, 0)
		local p1 = Vector3.new(math.cos(a1) * MOON_R, math.sin(a1) * MOON_R, 0)
		local half = if i < segs / 2 then halves[1] else halves[2]
		Forja.triangle(half, face, p0, p1, Vector3.new(0, 0, -1), style, "Luna")
	end
	-- manchas (mares) un poco más oscuras, delante del disco
	local spots = {
		{ Vector3.new(-4, 3, 0), 4.2 },
		{ Vector3.new(3.5, 5, 0), 3 },
		{ Vector3.new(1, -4, 0), 3.6 },
		{ Vector3.new(-6, -3.5, 0), 2.2 },
		{ Vector3.new(6.5, -1, 0), 1.8 },
	}
	local dirCut = Vector3.new(math.cos(CUT_ANGLE), math.sin(CUT_ANGLE), 0)
	for _, sp in spots do
		local c, r = sp[1], sp[2]
		local side = dirCut:Cross(c).Z
		local half = if side > 0 then halves[1] else halves[2]
		local p = neon(half, mare.Color, Vector3.new(0.05, r * 2, r * 2), CFrame.new(c + Vector3.new(0, 0, 0.05)) * CFrame.Angles(0, math.rad(90), 0), 0.35)
		p.Shape = Enum.PartType.Cylinder
	end
	-- halo
	local halo = neon(moon, LUNA, Vector3.new(0.05, MOON_R * 2.6, MOON_R * 2.6), CFrame.new(0, 0, -0.3) * CFrame.Angles(0, math.rad(90), 0), 0.88)
	halo.Shape = Enum.PartType.Cylinder
	halo.Name = "Halo"
	local halo2 = neon(moon, LUNA, Vector3.new(0.05, MOON_R * 3.6, MOON_R * 3.6), CFrame.new(0, 0, -0.4) * CFrame.Angles(0, math.rad(90), 0), 0.95)
	halo2.Shape = Enum.PartType.Cylinder
	halo2.Name = "Halo"
	moon.WorldPivot = CFrame.identity
	moon.Parent = parent
	return moon, halves[1], halves[2]
end

local function placeModel(m: Model, cf: CFrame)
	m:PivotTo(cf)
end

local function moonCF(rise: number): CFrame
	-- mira hacia la escena (hacia +Z)
	local pos = MOON_POS + Vector3.new(0, -26 * (1 - rise), 0)
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)) * CFrame.Angles(0, math.pi, 0)
end

local function setNight(alpha: number)
	-- de la luz normal a la noche azul
	local function lerpC(a: Color3, b: Color3): Color3
		return a:Lerp(b, alpha)
	end
	Lighting.ClockTime = 14.5 + (24 - 14.5 + 0.2) * alpha
	Lighting.Brightness = 2.2 + (2.0 - 2.2) * alpha
	Lighting.Ambient = lerpC(Color3.fromRGB(90, 90, 100), Color3.fromRGB(75, 90, 140))
	Lighting.OutdoorAmbient = lerpC(Color3.fromRGB(128, 128, 140), Color3.fromRGB(110, 130, 185))
	Lighting.ExposureCompensation = 0.6 * alpha
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		atm.Color = lerpC(Color3.fromRGB(200, 215, 235), Color3.fromRGB(40, 60, 110))
		atm.Decay = lerpC(Color3.fromRGB(110, 130, 160), Color3.fromRGB(20, 30, 70))
		atm.Density = 0.25 + 0.15 * alpha
		atm.Glare = 0.6 * alpha
		atm.Haze = 1 + 1.2 * alpha
	end
	local grade = Lighting:FindFirstChild("Grado") :: ColorCorrectionEffect?
	if grade then
		grade.TintColor = lerpC(Color3.new(1, 1, 1), Color3.fromRGB(200, 220, 255))
		grade.Contrast = 0.1 + 0.15 * alpha
	end
	if state.baseplate then
		local base = state.baseplate :: Part
		base.Color = lerpC(Color3.fromRGB(150, 152, 158), Color3.fromRGB(70, 78, 100))
	end
end

-- grieta luminosa en el suelo, de "from" en dirección "dir"
local function crack(parent: Instance, from: Vector3, dir: Vector3, length: number, rng: Random)
	local pts = { from }
	local p = from
	local d = dir.Unit
	local steps = math.floor(length / 0.9)
	for _ = 1, steps do
		d = (CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) * d).Unit
		p += d * rng:NextNumber(0.7, 1.1)
		table.insert(pts, p)
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local w = 0.28 * (1 - i / #pts) + 0.05
		local seg = neon(parent, LUNA, Vector3.new(w, 0.06, (b - a).Magnitude + 0.1), CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, 0.03, 0), 1)
		task.delay(i * 0.012, function()
			seg.Transparency = 0
			tween(seg, 3.5, { Transparency = 1, Color = Color3.fromRGB(40, 90, 160) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		-- borde oscuro de la grieta
		local dark = Instance.new("Part")
		dark.Anchored = true
		dark.CanCollide = false
		dark.Material = Enum.Material.Slate
		dark.Color = Color3.fromRGB(20, 22, 30)
		dark.Size = Vector3.new(w + 0.25, 0.04, (b - a).Magnitude + 0.1)
		dark.CFrame = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, 0.015, 0)
		dark.Parent = parent
	end
end

function H.Empezar(ctx: any)
	state = { cuts = {}, rng = Random.new(7), baseplate = ctx.baseplate }
	local moon, h1, h2 = buildMoon(ctx.scene)
	state.moon, state.h1, state.h2 = moon, h1, h2
	state.moonRise = 0
	state.moonT0 = nil
	placeModel(moon, moonCF(0))
	-- luz de la katana (se enciende con la carga)
	local rigA = ctx.rigs.A
	state.light = rigA.Handle:FindFirstChildOfClass("PointLight")
end

function H.Paso(t: number, ctx: any)
	-- noche que cae
	if state.nightT0 then
		local a = math.clamp((t - state.nightT0) / state.nightDur, 0, 1)
		setNight(a * a * (3 - 2 * a))
	end
	-- la luna sube
	if state.moonT0 and not state.split then
		local a = math.clamp((t - state.moonT0) / 1.6, 0, 1)
		placeModel(state.moon, moonCF(1 - (1 - a) ^ 3))
	end
	-- carga: partículas que se van hacia la hoja
	if state.charge then
		local rigA = ctx.rigs.A
		local base, tip = rigA.BladeBase, rigA.BladeTip
		local center = rigA.Handle.CFrame:PointToWorldSpace(base:Lerp(tip, 0.5))
		for i = #state.charge, 1, -1 do
			local sp = state.charge[i]
			local a = math.clamp((t - sp.t0) / sp.dur, 0, 1)
			if a >= 1 then
				sp.part:Destroy()
				table.remove(state.charge, i)
			else
				local p = sp.from:Lerp(center, a * a)
				sp.part.CFrame = CFrame.new(p)
				sp.part.Size = Vector3.one * (0.18 * (1 - a) + 0.04)
			end
		end
	end
end

function H.Efecto(e: any, ctx: any): boolean
	local s = ctx.scene
	local rigs = ctx.rigs
	local rng = state.rng :: Random
	if e.tipo == "noche" then
		state.nightT0 = e.t
		state.nightDur = e.dur
		return true
	elseif e.tipo == "luna" then
		state.moonT0 = e.t
		return true
	elseif e.tipo == "carga" then
		state.charge = {}
		local rigA = rigs.A
		local center = rigA.Parts.Torso.Position
		for i = 1, 40 do
			local dir = rng:NextUnitVector()
			local from = center + dir * rng:NextNumber(3, 6) + Vector3.new(0, 1, 0)
			local p = neon(s, if i % 3 == 0 then LUNA_BLANCA else LUNA, Vector3.one * 0.18, CFrame.new(from))
			p.Shape = Enum.PartType.Ball
			table.insert(state.charge, { part = p, from = from, t0 = e.t + rng:NextNumber(0, 0.25), dur = rng:NextNumber(0.3, 0.45) })
		end
		-- círculo de luz en el suelo
		local pos = Vector3.new(center.X, 0.05, center.Z)
		local ring = neon(s, LUNA, Vector3.new(0.05, 1, 1), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), 0.2)
		ring.Shape = Enum.PartType.Cylinder
		tween(ring, 0.6, { Size = Vector3.new(0.05, 9, 9), Transparency = 0.75 })
		task.delay(1.6, function()
			tween(ring, 0.5, { Transparency = 1 })
		end)
		local inner = neon(s, LUNA_BLANCA, Vector3.new(0.06, 1, 1), CFrame.new(pos + Vector3.new(0, 0.01, 0)) * CFrame.Angles(0, 0, math.rad(90)), 0.5)
		inner.Shape = Enum.PartType.Cylinder
		tween(inner, 0.6, { Size = Vector3.new(0.06, 3.2, 3.2), Transparency = 0.85 })
		if state.light then
			tween(state.light, 0.6, { Brightness = 6, Range = 10 })
		end
		ctx.destello(LUNA, 0.15)
		return true
	elseif e.tipo == "destello" then
		-- línea de luz por donde cruza
		local from = rigs.A.Parts.Torso.Position
		local to = Vector3.new(11.5, from.Y + 0.3, -3.6)
		local mid = (from + to) / 2
		local line = neon(s, LUNA_BLANCA, Vector3.new(0.18, 0.18, (to - from).Magnitude), CFrame.lookAt(mid, to))
		local glow = neon(s, LUNA, Vector3.new(0.7, 0.7, (to - from).Magnitude), CFrame.lookAt(mid, to), 0.6)
		task.delay(0.9, function()
			tween(line, 0.8, { Size = Vector3.new(0.02, 0.02, line.Size.Z), Transparency = 1 })
			tween(glow, 0.8, { Size = Vector3.new(0.05, 0.05, glow.Size.Z), Transparency = 1 })
		end)
		Efectos.Dust(Vector3.new(from.X, 0.3, from.Z), 1.5, s)
		ctx.destello(LUNA_BLANCA, 0.7)
		ctx.temblor(0.6)
		return true
	elseif e.tipo == "tajo" then
		-- corte de luz suspendido en el aire, a través del rival
		local center = rigs.B.Parts.Torso.Position + Vector3.new(0, 0.3, 0)
		local a = math.rad(e.ang)
		local across = Vector3.new(-math.sin(a), 0, math.cos(a))
		local tilt = rng:NextNumber(-1.2, 1.2)
		local dir = (across * math.cos(tilt) + Vector3.yAxis * math.sin(tilt)).Unit
		local len = rng:NextNumber(7, 10)
		local cf = CFrame.lookAt(center, center + dir) * CFrame.new(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.6, 0.6), 0)
		local cut = neon(s, LUNA_BLANCA, Vector3.new(0.07, 0.07, 0.1), cf)
		local glow = neon(s, LUNA, Vector3.new(0.3, 0.3, 0.1), cf, 0.55)
		tween(cut, 0.07, { Size = Vector3.new(0.07, 0.07, len) }, Enum.EasingStyle.Linear)
		tween(glow, 0.07, { Size = Vector3.new(0.3, 0.3, len) }, Enum.EasingStyle.Linear)
		table.insert(state.cuts, { cut = cut, glow = glow })
		ctx.destello(LUNA_BLANCA, 0.12)
		ctx.temblor(0.25)
		Impactos.Trozos(center, dir:Cross(Vector3.yAxis).Unit, LUNA, 4, s, 0.5)
		return true
	elseif e.tipo == "clic" then
		ctx.destello(LUNA_BLANCA, 0.25)
		return true
	elseif e.tipo == "estallido" then
		local center = rigs.B.Parts.Torso.Position
		for i, c in state.cuts do
			c.cut.Color = Color3.new(1, 1, 1)
			c.glow.Transparency = 0.2
			tween(c.cut, 0.35 + i * 0.03, { Size = Vector3.new(0.5, 0.5, c.cut.Size.Z * 1.4), Transparency = 1 })
			tween(c.glow, 0.45 + i * 0.03, { Size = Vector3.new(2.2, 2.2, c.glow.Size.Z * 1.6), Transparency = 1 })
		end
		Efectos.Clash(center, Vector3.zAxis, LUNA, LUNA_BLANCA, 3, s)
		Efectos.Clash(center, Vector3.xAxis, LUNA, ROJO, 2, s)
		Impactos.Trozos(center, Vector3.yAxis, ROJO, 26, s, 1.2)
		Impactos.Trozos(center, -Vector3.xAxis, LUNA, 20, s, 1.2)
		-- onda expansiva en el suelo
		local ring = neon(s, LUNA, Vector3.new(0.1, 2, 2), CFrame.new(center.X, 0.1, center.Z) * CFrame.Angles(0, 0, math.rad(90)), 0.1)
		ring.Shape = Enum.PartType.Cylinder
		tween(ring, 0.9, { Size = Vector3.new(0.1, 34, 34), Transparency = 1 })
		local sphere = neon(s, LUNA_BLANCA, Vector3.one * 1, CFrame.new(center), 0.1)
		sphere.Shape = Enum.PartType.Ball
		tween(sphere, 0.5, { Size = Vector3.one * 11, Transparency = 1 })
		Efectos.Dust(Vector3.new(center.X, 0.3, center.Z), 3, s)
		Impactos.Crater(Vector3.new(center.X, 0, center.Z), 3.4, s)
		ctx.destello(LUNA_BLANCA, 0.95)
		return true
	elseif e.tipo == "luna_corte" then
		state.split = true
		local moon = state.moon :: Model
		local cf = moon:GetPivot()
		local cutDir = cf:VectorToWorldSpace(Vector3.new(math.cos(CUT_ANGLE), math.sin(CUT_ANGLE), 0))
		local normal = cf:VectorToWorldSpace(Vector3.new(-math.sin(CUT_ANGLE), math.cos(CUT_ANGLE), 0))
		-- línea del corte, enorme
		local center = cf.Position + cf.LookVector * -0.5
		local slash = neon(s, Color3.new(1, 1, 1), Vector3.new(0.6, 0.6, 0.1), CFrame.lookAt(center, center + cutDir) + cf.LookVector * 0.6)
		tween(slash, 0.12, { Size = Vector3.new(0.6, 0.6, MOON_R * 3.2) }, Enum.EasingStyle.Linear)
		task.delay(0.4, function()
			tween(slash, 0.6, { Size = Vector3.new(0.05, 0.05, MOON_R * 3.4), Transparency = 1 })
		end)
		-- las dos mitades se separan y giran un poco
		local h1, h2 = state.h1 :: Model, state.h2 :: Model
		local c = cf.Position
		for i, half in { h1, h2 } do
			local sign = if i == 1 then 1 else -1
			local parts = {}
			for _, p in half:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(parts, { p, p.CFrame })
				end
			end
			local value = Instance.new("NumberValue")
			value.Value = 0
			value.Parent = s
			value.Changed:Connect(function(a: number)
				local off = normal * sign * a * 9 + cutDir * sign * a * 4 - Vector3.new(0, a * 5, 0)
				local delta = CFrame.new(c + off) * CFrame.fromAxisAngle(cf.LookVector, math.rad(sign * a * 14)) * CFrame.new(-c)
				for _, pc in parts do
					pc[1].CFrame = delta * pc[2]
				end
			end)
			tween(value, 2.6, { Value = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		end
		for _, x in moon:GetChildren() do
			if x.Name == "Halo" then
				tween(x, 1.5, { Transparency = 1 })
			end
		end
		return true
	elseif e.tipo == "grietas" then
		local center = rigs.B.Parts.Torso.Position
		local from = Vector3.new(center.X, 0, center.Z)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			crack(s, from + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.5, Vector3.new(math.cos(a), 0, math.sin(a)), rng:NextNumber(6, 14), rng)
		end
		return true
	elseif e.tipo == "brillos" then
		-- motas de luz que flotan en el aire hasta el final
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.Transparency = 1
		holder.Size = Vector3.new(30, 8, 20)
		holder.CFrame = CFrame.new(5, 4, 0)
		holder.Parent = s
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(LUNA_BLANCA, LUNA)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new(0.2)
		pe.Lifetime = NumberRange.new(2, 3.5)
		pe.Rate = 40
		pe.Speed = NumberRange.new(0.3, 1)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Acceleration = Vector3.new(0, 0.6, 0)
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.Parent = holder
		return true
	end
	return false
end

function H.Terminar(_ctx: any)
	if state.charge then
		for _, sp in state.charge do
			sp.part:Destroy()
		end
	end
	state = {}
end

return H
