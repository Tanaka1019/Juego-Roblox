--!strict
-- Combate: monta la baseplate con los dos muñecos R6 y reproduce el guion (Guion.lua) con
-- efectos al estilo de los vídeos de batallas de Roblox.
--
--   Combate.Setup()     arena y muñecos (también vale en Studio sin jugar)
--   Combate.PoseAt(t)   pone a los dos en el instante t
--   Combate.Revisar()   busca espadas que se atraviesan, cuerpos que se meten uno en otro, etc.
--   Combate.Play(fin)   reproduce la escena con efectos y cámara (cliente)

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Muneco = require(script.Parent.Muneco)
local Efectos = require(script.Parent.Efectos)
local Impactos = require(script.Parent.Impactos)
local G: any = require(script.Parent.Guion)
local Espada = require(script.Parent.Espada)
local EspadaCarmesi = require(script.Parent.EspadaCarmesi)

local Combate = {}

local ROJO = Color3.fromRGB(255, 35, 40)
local BLANCO = Color3.fromRGB(235, 245, 255)
local AZUL = Color3.fromRGB(120, 200, 255)

local rigs: { [string]: Muneco.Rig } = {}
local DEFAULT_FIGHTERS: any
local colorOf: (string) -> Color3
-- Escena calculada de antemano (poses a 120 fotogramas por segundo)
local baked: { [string]: { Muneco.Pose } } = {}

----------------------------------------------------------------------
-- Fotogramas clave
----------------------------------------------------------------------
type Key = {
	t: number,
	pos: Vector3,
	air: boolean,
	yaw: number,
	lean: Vector3,
	mano: Vector3,
	hoja: Vector3,
	dos: boolean,
	izq: Vector3?,
	pd: Vector3,
	pi: Vector3,
	ease: string,
}

local SHOULDER = Vector3.new(1.5, 0.5, 0)
local ARM = 1.85
local DEFAULT_IZQ = Vector3.new(-1.2, -1.0, -0.6)

local function v3(t: { number }?): Vector3
	if not t then
		return Vector3.zero
	end
	return Vector3.new(t[1], t[2], t[3])
end

local function prepare(raw: { any }): { Key }
	local out: { Key } = {}
	local last: any = {}
	for _, k in raw do
		local cur = table.clone(last)
		for key, v in k do
			cur[key] = v
		end
		-- la altura en el aire solo vale para su fotograma
		cur.y = k.y
		cur.ease = k.ease or "suave"
		cur.mano = k.mano
		cur.hoja = k.hoja
		last = cur
		local brazo = G.Brazos[cur.brazo]
		local piernas = G.Piernas[cur.piernas]
		table.insert(out, {
			t = cur.t,
			pos = Vector3.new(cur.x, cur.y or 3, cur.z or 0),
			air = cur.y ~= nil,
			yaw = cur.yaw,
			lean = v3(cur.lean) * (G.Exagerar or 1),
			mano = v3(cur.mano or brazo.mano),
			hoja = v3(cur.hoja or brazo.hoja).Unit,
			dos = brazo.dos == true,
			izq = if brazo.izq then v3(brazo.izq) else nil,
			pd = v3(piernas[1]),
			pi = v3(piernas[2]),
			ease = cur.ease,
		})
	end
	return out
end

local function ease(style: string, a: number): number
	-- aceleración progresiva (no cúbica: así el golpe no se concentra en el último instante)
	if style == "in" then
		return a * a
	elseif style == "out" then
		return 1 - (1 - a) * (1 - a)
	end
	return a
end

local function nlerp(a: Vector3, b: Vector3, t: number): Vector3
	local v = a:Lerp(b, t)
	if v.Magnitude < 1e-3 then
		return b
	end
	return v.Unit
end

-- Interpolación esférica: gira a velocidad constante
local function slerp(a: Vector3, b: Vector3, t: number): Vector3
	local ang = math.acos(math.clamp(a:Dot(b), -1, 1))
	if ang < 1e-4 then
		return b
	end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then
		axis = a:Cross(Vector3.yAxis)
		if axis.Magnitude < 1e-4 then
			axis = a:Cross(Vector3.xAxis)
		end
	end
	return (CFrame.fromAxisAngle(axis.Unit, ang * t) * a).Unit
end

local function angleBetween(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

local keys: { [string]: { Key } } = {}

-- Parte los tramos en los que la mano o la hoja giran mucho (más de 75 grados), para que la
-- curva no pase por el centro y dé un salto
local function densify(list: { Key }): { Key }
	local out = { list[1] }
	for i = 2, #list do
		local a, b = out[#out], list[i]
		local da, db = (a.mano - SHOULDER).Unit, (b.mano - SHOULDER).Unit
		local ang = math.max(angleBetween(a.hoja, b.hoja), angleBetween(da, db))
		local parts = math.ceil(math.deg(ang) / 75)
		for p = 1, parts - 1 do
			local f = p / parts
			-- tiempo en el que la curva con su aceleración llega a esa fracción
			local tf = f
			if b.ease == "in" then
				tf = math.sqrt(f)
			elseif b.ease == "out" then
				tf = 1 - math.sqrt(1 - f)
			end
			table.insert(out, {
				t = a.t + (b.t - a.t) * tf,
				pos = a.pos:Lerp(b.pos, f),
				air = a.air or b.air,
				yaw = a.yaw + (b.yaw - a.yaw) * f,
				lean = a.lean:Lerp(b.lean, f),
				mano = SHOULDER + slerp(da, db, f) * ARM,
				hoja = slerp(a.hoja, b.hoja, f),
				dos = if f < 0.5 then a.dos else b.dos,
				izq = if a.izq and b.izq then a.izq:Lerp(b.izq, f) elseif f < 0.5 then a.izq else b.izq,
				pd = a.pd:Lerp(b.pd, f),
				pi = a.pi:Lerp(b.pi, f),
				ease = "suave",
			})
		end
		local copy = table.clone(b)
		if parts > 1 then
			copy.ease = "suave"
		end
		table.insert(out, copy)
	end
	return out
end

----------------------------------------------------------------------
-- Curvas suaves entre fotogramas (Hermite monótona: sin pasarse ni dar tirones; la velocidad
-- cambia de forma continua de un fotograma al siguiente)
----------------------------------------------------------------------
type Track = { t: { number }, v: { [string]: { Vector3 } }, m: { [string]: { Vector3 } } }

local CHANNELS: { [string]: (Key) -> Vector3 } = {
	pos = function(k)
		return k.pos
	end,
	yaw = function(k)
		return Vector3.new(k.yaw, 0, 0)
	end,
	lean = function(k)
		return k.lean
	end,
	mano = function(k)
		return (k.mano - SHOULDER).Unit
	end,
	hoja = function(k)
		return k.hoja
	end,
	pd = function(k)
		return k.pd
	end,
	pi = function(k)
		return k.pi
	end,
	izq = function(k)
		return k.izq or DEFAULT_IZQ
	end,
}

local tracks: { [string]: Track } = {}

local function harmonic(a: number, b: number): number
	if a * b <= 0 then
		return 0
	end
	return 2 / (1 / a + 1 / b)
end

local function buildTrack(name: string)
	local list = keys[name]
	local tr: Track = { t = {}, v = {}, m = {} }
	for i, k in list do
		tr.t[i] = k.t
	end
	for ch, get in CHANNELS do
		local vs, ms = {}, {}
		for i, k in list do
			vs[i] = get(k)
		end
		for i = 1, #list do
			if i == 1 or i == #list then
				ms[i] = Vector3.zero
			else
				local d0 = (vs[i] - vs[i - 1]) / math.max(tr.t[i] - tr.t[i - 1], 1e-3)
				local d1 = (vs[i + 1] - vs[i]) / math.max(tr.t[i + 1] - tr.t[i], 1e-3)
				ms[i] = Vector3.new(harmonic(d0.X, d1.X), harmonic(d0.Y, d1.Y), harmonic(d0.Z, d1.Z))
			end
		end
		tr.v[ch] = vs
		tr.m[ch] = ms
	end
	tracks[name] = tr
end

local function segmentOf(name: string, t: number): (number, number)
	local tr = tracks[name]
	local n = #tr.t
	if t <= tr.t[1] then
		return 1, 0
	elseif t >= tr.t[n] then
		return n - 1, 1
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if tr.t[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	return lo, (t - tr.t[lo]) / (tr.t[lo + 1] - tr.t[lo])
end

local function evalChannel(name: string, ch: string, i: number, s: number): Vector3
	local tr = tracks[name]
	local list = keys[name]
	local h = tr.t[i + 1] - tr.t[i]
	local style = list[i + 1].ease
	local p0, p1 = tr.v[ch][i], tr.v[ch][i + 1]
	if style == "in" or style == "out" then
		-- golpes: aceleración marcada hacia el impacto (o frenada al salir)
		return p0:Lerp(p1, ease(style, s))
	end
	local m0, m1 = tr.m[ch][i] * h, tr.m[ch][i + 1] * h
	local s2, s3 = s * s, s * s * s
	return p0 * (2 * s3 - 3 * s2 + 1) + m0 * (s3 - 2 * s2 + s) + p1 * (-2 * s3 + 3 * s2) + m1 * (s3 - s2)
end

local function rawPos(name: string, t: number): Vector3
	local i, s = segmentOf(name, t)
	return evalChannel(name, "pos", i, s)
end

-- Distancia recorrida por el suelo (para el ciclo de pasos)
local distTable: { [string]: { number } } = {}
local STEP = 1 / 120

local function buildDistances(name: string)
	local d = { 0 }
	local last = rawPos(name, 0)
	local total = 0
	for i = 1, math.ceil(G.Duracion / STEP) + 2 do
		local p = rawPos(name, i * STEP)
		total += (Vector3.new(p.X, 0, p.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude
		d[i + 1] = total
		last = p
	end
	distTable[name] = d
end

local function rawSample(name: string, t: number): Muneco.Pose
	local list = keys[name]
	local i, s = segmentOf(name, t)
	local a, b = list[i], list[i + 1]
	local pos = evalChannel(name, "pos", i, s)
	local air = a.air or b.air
	local pd = evalChannel(name, "pd", i, s)
	local pi = evalChannel(name, "pi", i, s)
	local lean = evalChannel(name, "lean", i, s)
	local manoDir = evalChannel(name, "mano", i, s)
	manoDir = if manoDir.Magnitude > 1e-3 then manoDir.Unit else (a.mano - SHOULDER).Unit
	local hoja = evalChannel(name, "hoja", i, s)
	hoja = if hoja.Magnitude > 1e-3 then hoja.Unit else a.hoja
	local brazoI = Vector3.new(10, 0, 10)
	-- pasos: si se desplaza por el suelo, las piernas y el brazo libre se mueven al ritmo
	if not air then
		local p2 = rawPos(name, t + 0.03)
		local speed = (Vector3.new(p2.X, 0, p2.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude / 0.03
		local d = distTable[name]
		if d and speed > 0.8 and speed < 16 then
			local idx = math.clamp(math.floor(t / STEP) + 1, 1, #d)
			local phase = d[idx] * 0.9
			local amp = math.clamp((speed - 0.8) / 5, 0, 1)
			pd = pd:Lerp(Vector3.new(math.sin(phase) * 40, 0, 4), amp)
			pi = pi:Lerp(Vector3.new(-math.sin(phase) * 40, 0, 4), amp)
			brazoI = Vector3.new(math.sin(phase) * 35, 0, 8)
			lean += Vector3.new(8 * amp, 0, 0)
		end
	end
	-- el torso acompaña al brazo de la espada (gira hacia donde va la mano)
	-- (continuo: depende solo de cuánto va la mano a un lado, sin ángulos que den la vuelta)
	lean += Vector3.new(0, -(manoDir.X - 0.45) * 26, 0)
	local izq = nil
	if a.izq and b.izq then
		izq = evalChannel(name, "izq", i, s)
	elseif (if s < 0.5 then a.izq else b.izq) then
		izq = if s < 0.5 then a.izq else b.izq
	end
	return {
		Pos = pos,
		Yaw = evalChannel(name, "yaw", i, s).X,
		Lean = lean,
		Mano = SHOULDER + manoDir * ARM,
		Hoja = hoja,
		DosManos = if s < 0.5 then a.dos else b.dos,
		Izq = izq,
		BrazoI = brazoI,
		PiernaD = pd,
		PiernaI = pi,
		-- la cabeza compensa un poco la inclinación (mira al frente)
		Cabeza = Vector3.new(math.clamp(lean.X, -12, 25) * 0.4, -math.clamp(lean.Y, -35, 35) * 0.5, -math.clamp(lean.Z, -12, 12) * 0.4),
		Suelo = not air,
		SobreSuelo = air,
	}
end

-- En los fotogramas en el suelo, la altura real del torso (para que los saltos empiecen y
-- terminen sin saltos de altura)
local function groundKeys(name: string)
	for _, k in keys[name] do
		if not k.air then
			local pose: Muneco.Pose = {
				Pos = k.pos,
				Yaw = k.yaw,
				Lean = k.lean,
				Mano = k.mano,
				Hoja = k.hoja,
				DosManos = k.dos,
				Izq = k.izq,
				BrazoI = Vector3.new(10, 0, 10),
				PiernaD = k.pd,
				PiernaI = k.pi,
				Cabeza = Vector3.zero,
				Suelo = true,
			}
			local cfs = Muneco.Solve(rigs[name], pose)
			k.pos = Vector3.new(k.pos.X, (cfs.Torso * CFrame.new(0, -1, 0)).Position.Y + 1, k.pos.Z)
		end
	end
end

----------------------------------------------------------------------
-- Escena
----------------------------------------------------------------------
local scene: Model? = nil
local cameraAt: (number) -> (Vector3, Vector3, number)
local trails: { [string]: Trail } = {}
local baseplate: Part? = nil

local function lightingNormal()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(90, 90, 100)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 140)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GeographicLatitude = 35
	Lighting.ExposureCompensation = 0
	for _, c in Lighting:GetChildren() do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") then
			c:Destroy()
		end
	end
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Offset = 0.1
	atm.Color = Color3.fromRGB(200, 215, 235)
	atm.Decay = Color3.fromRGB(110, 130, 160)
	atm.Glare = 0
	atm.Haze = 1
	atm.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 20
	bloom.Threshold = 1.2
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Grado"
	cc.Contrast = 0.1
	cc.Saturation = 0.12
	cc.Parent = Lighting
	local imp = Instance.new("ColorCorrectionEffect")
	imp.Name = "Impacto"
	imp.Enabled = false
	imp.Saturation = -1
	imp.Contrast = 6
	imp.Brightness = 0.15
	imp.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "Desenfoque"
	blur.Size = 0
	blur.Parent = Lighting
end

local function buildArena(model: Model)
	local base = Instance.new("Part")
	base.Name = "Baseplate"
	base.Anchored = true
	base.Size = Vector3.new(512, 1, 512)
	base.CFrame = CFrame.new(0, -0.5, 0)
	base.Color = Color3.fromRGB(150, 152, 158)
	base.Material = Enum.Material.Plastic
	base.TopSurface = Enum.SurfaceType.Smooth
	base.Parent = model
	local tex = Instance.new("Texture")
	tex.Texture = "rbxassetid://6372755229"
	tex.Face = Enum.NormalId.Top
	tex.StudsPerTileU = 8
	tex.StudsPerTileV = 8
	tex.Color3 = Color3.new(0, 0, 0)
	tex.Transparency = 0.82
	tex.Parent = base
	baseplate = base
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.new(1, 1, 1)
	clouds.Parent = workspace.Terrain
end

-- Luchadores por defecto (los del guion de la pelea)
DEFAULT_FIGHTERS = {
	A = {
		nombre = "Blanco",
		colores = {
			Cabeza = Color3.fromRGB(240, 226, 226),
			Torso = Color3.fromRGB(236, 222, 224),
			Brazos = Color3.fromRGB(240, 226, 226),
			Piernas = Color3.fromRGB(214, 200, 204),
		},
		espada = Espada,
		escala = 1.15,
		color = AZUL,
	},
	B = {
		nombre = "Negro",
		colores = {
			Cabeza = Color3.fromRGB(28, 28, 32),
			Torso = Color3.fromRGB(22, 22, 26),
			Brazos = Color3.fromRGB(26, 26, 30),
			Piernas = Color3.fromRGB(40, 14, 18),
			Borde = Color3.fromRGB(255, 40, 45),
		},
		espada = EspadaCarmesi,
		escala = 1.0,
		color = ROJO,
	},
}

function colorOf(name: string): Color3
	local f = (G.Luchadores or DEFAULT_FIGHTERS)[name]
	return f.color or (if name == "A" then AZUL else ROJO)
end

-- Cambia de guion (pelea, habilidad...). Lo calculado de cada guion se guarda y se reutiliza.
local cache: { [any]: any } = {}
function Combate.Usar(guion: any)
	cache[G] = { keys = keys, tracks = tracks, distTable = distTable, baked = baked }
	G = guion
	local c = cache[guion]
	if c then
		keys, tracks, distTable, baked = c.keys, c.tracks, c.distTable, c.baked
	else
		keys, tracks, distTable, baked = {}, {}, {}, {}
	end
end

function Combate.Rigs(): { [string]: Muneco.Rig }
	return rigs
end

function Combate.Guion(): any
	return G
end

function Combate.Setup(): Model
	local old = workspace:FindFirstChild("Combate")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Combate"
	buildArena(model)
	lightingNormal()
	local fighters = G.Luchadores or DEFAULT_FIGHTERS
	for _, name in { "A", "B" } do
		local f = fighters[name]
		rigs[name] = Muneco.Build(f.nombre, f.colores, f.espada, f.escala)
	end
	for name, rig in rigs do
		rig.Model.Parent = model
		local base, tip = rig.BladeBase, rig.BladeTip
		trails[name] = Efectos.SwordTrail(rig.Handle, base + (tip - base) * 0.15, tip, colorOf(name))
	end
	-- la escena se calcula una sola vez (las siguientes veces se reutiliza)
	if not baked.A then
		for _, name in { "A", "B" } do
			keys[name] = prepare(G[name])
			groundKeys(name)
			keys[name] = densify(keys[name])
			buildTrack(name)
		end
		Combate.Afinar()
		for _, name in { "A", "B" } do
			buildDistances(name)
		end
		Combate.Bake()
	end
	model.Parent = workspace
	scene = model
	Combate.PoseAt(0)
	if RunService:IsClient() and RunService:IsRunning() then
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		local p, l, f = cameraAt(0)
		cam.CFrame = CFrame.lookAt(p, l)
		cam.FieldOfView = f
	end
	return model
end


----------------------------------------------------------------------
-- Física: cuerpos y espadas sólidos
--   La escena entera se calcula de antemano (120 fotogramas por segundo), uno detrás de otro,
--   recordando el anterior. Así:
--   · los cuerpos no se meten uno en otro (se separan)
--   · las hojas son sólidas: se tocan por la superficie y nunca pasa una a través de la otra
--     (se recuerda a qué lado de la otra está cada hoja)
--   · en un choque, quien se adapta lleva su hoja hasta tocar la otra y se queda ahí
--   · las hojas no atraviesan cuerpos; en un golpe solo entran un poco (el corte)
--   · las correcciones cambian poco a poco, sin saltos
----------------------------------------------------------------------
local SIZES = {
	Torso = Vector3.new(2, 2, 1),
	Head = Vector3.new(1.25, 1.25, 1.25),
	RightArm = Vector3.new(1, 2, 1),
	LeftArm = Vector3.new(1, 2, 1),
	RightLeg = Vector3.new(1, 2, 1),
	LeftLeg = Vector3.new(1, 2, 1),
}
local OWN = { "Torso", "Head", "RightLeg", "LeftLeg" }
local BODY = { "Torso", "Head", "RightArm", "LeftArm", "RightLeg", "LeftLeg" }
local HIT_DEPTH = 0.15
local BLADE_R = { A = 0.07, B = 0.08 } -- medio grosor de cada hoja
local CONTACT = BLADE_R.A + BLADE_R.B
local BAKE_DT = 1 / 120

local function closestSegments(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3): (Vector3, Vector3, number, number)
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	local c = d1:Dot(r)
	local b = d1:Dot(d2)
	local denom = a * e - b * b
	local s = if denom > 1e-6 then math.clamp((b * f - c * e) / denom, 0, 1) else 0
	local t = (b * s + f) / e
	if t < 0 then
		t = 0
		s = math.clamp(-c / a, 0, 1)
	elseif t > 1 then
		t = 1
		s = math.clamp((b - c) / a, 0, 1)
	end
	return p1 + d1 * s, p2 + d2 * t, s, t
end

-- ¿Cuánto se mete la hoja dentro de una pieza? (0 si no la toca)
local function bladeInside(cf: CFrame, size: Vector3, b0: Vector3, b1: Vector3, margin: number): number
	local deepest = 0
	for i = 0, 16 do
		local p = cf:PointToObjectSpace(b0:Lerp(b1, i / 16))
		local dx = size.X / 2 + margin - math.abs(p.X)
		local dy = size.Y / 2 + margin - math.abs(p.Y)
		local dz = size.Z / 2 + margin - math.abs(p.Z)
		if dx > 0 and dy > 0 and dz > 0 then
			deepest = math.max(deepest, math.min(dx, dy, dz))
		end
	end
	return deepest
end

-- Choque entre dos cajas orientadas (teorema del eje separador)
local function obbOverlap(c1: CFrame, s1: Vector3, c2: CFrame, s2: Vector3): boolean
	local d = c2.Position - c1.Position
	if d.Magnitude > (s1.Magnitude + s2.Magnitude) / 2 then
		return false
	end
	local a = { c1.RightVector, c1.UpVector, c1.LookVector }
	local b = { c2.RightVector, c2.UpVector, c2.LookVector }
	local ea = { s1.X / 2, s1.Y / 2, s1.Z / 2 }
	local eb = { s2.X / 2, s2.Y / 2, s2.Z / 2 }
	local function separated(axis: Vector3): boolean
		if axis.Magnitude < 1e-5 then
			return false
		end
		axis = axis.Unit
		local ra = ea[1] * math.abs(a[1]:Dot(axis)) + ea[2] * math.abs(a[2]:Dot(axis)) + ea[3] * math.abs(a[3]:Dot(axis))
		local rb = eb[1] * math.abs(b[1]:Dot(axis)) + eb[2] * math.abs(b[2]:Dot(axis)) + eb[3] * math.abs(b[3]:Dot(axis))
		return math.abs(d:Dot(axis)) > ra + rb
	end
	for i = 1, 3 do
		if separated(a[i]) or separated(b[i]) then
			return false
		end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			if separated(a[i]:Cross(b[j])) then
				return false
			end
		end
	end
	return true
end

local function bodiesOverlap(ca: { [string]: CFrame }, cb: { [string]: CFrame }, shrink: number): boolean
	for _, p in BODY do
		for _, q in BODY do
			if obbOverlap(ca[p], SIZES[p] - Vector3.one * shrink, cb[q], SIZES[q] - Vector3.one * shrink) then
				return true
			end
		end
	end
	return false
end

local function clashAt(t: number): any?
	for _, ev in G.Eventos do
		if ev.tipo == "choque" then
			local t0 = ev.t - (ev.antes or 0.1)
			local t1 = (ev.hasta or ev.t) + (ev.despues or 0.1)
			if t >= t0 and t <= t1 then
				return ev
			end
		end
	end
	return nil
end

local function clashWeight(t: number): number
	local ev = clashAt(t)
	if not ev then
		return 0
	end
	local t0 = ev.t - (ev.antes or 0.1)
	local t1 = (ev.hasta or ev.t) + (ev.despues or 0.1)
	local wIn = math.clamp((t - t0) / math.max(ev.t - t0, 1e-3), 0, 1)
	local wOut = math.clamp((t1 - t) / math.max(ev.despues or 0.08, 0.08), 0, 1)
	local w = math.min(wIn, wOut)
	return w * w * (3 - 2 * w)
end

local function hitAt(t: number, who: string): boolean
	for _, ev in G.Eventos do
		if ev.tipo == "golpe" and ev.por == who and math.abs(ev.t - t) <= 0.1 then
			return true
		end
	end
	return false
end

-- Lado en que está una hoja respecto a la otra (cambia de signo solo si se cruzan)
local function sideOf(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3): number
	local v = (b0 - a0):Dot((a1 - a0):Cross(b1 - b0))
	return if v >= 0 then 1 else -1
end

-- Contacto entre dos hojas: penetración (0 si no se tocan) y si se han cruzado de lado
local function bladePair(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, side: number?): (number, boolean, number)
	local p, q, s, u = closestSegments(a0, a1, b0, b1)
	local dist = (p - q).Magnitude
	local pen = math.max(0, CONTACT - dist)
	local crossed = false
	if side and s > 0.01 and s < 0.99 and u > 0.01 and u < 0.99 then
		crossed = sideOf(a0, a1, b0, b1) ~= side
	end
	return pen, crossed, dist
end

type Ctx = {
	name: string,
	other: { [string]: CFrame },
	allow: number,
	otherBlade: { Vector3 }?,
	side: number?, -- lado recordado respecto a la otra hoja (desde esta hoja)
	prev: Vector3?, -- dirección de la hoja (en el torso) en el fotograma anterior
	lock: { u: number? }?, -- punto de la otra hoja donde se apoya (se mueve poco a poco)
	maxStep: number?, -- giro máximo respecto al fotograma anterior (para que no dé saltos)
}

-- Penaliza girar más de lo que permite un fotograma
local function stepPenalty(ctx: Ctx, dir: Vector3): number
	if not ctx.prev or not ctx.maxStep then
		return 0
	end
	return math.max(0, angleBetween(dir, ctx.prev) - ctx.maxStep) * 60
end

local function bladeWorld(name: string, pose: Muneco.Pose): (Vector3, Vector3, { [string]: CFrame })
	local cfs, swordCF = Muneco.Solve(rigs[name], pose)
	local b0, b1 = Muneco.Blade(rigs[name], swordCF)
	return b0, b1, cfs
end

-- Coste de colisión de la espada de una pose (0 = todo correcto)
local function swordCost(ctx: Ctx, pose: Muneco.Pose): number
	local b0, b1, cfs = bladeWorld(ctx.name, pose)
	local total = 0
	for _, part in OWN do
		total += bladeInside(cfs[part], SIZES[part], b0, b1, 0.06)
	end
	for _, part in BODY do
		total += math.max(0, bladeInside(ctx.other[part], SIZES[part], b0, b1, 0.06) - ctx.allow)
	end
	if ctx.otherBlade then
		local pen, crossed = bladePair(b0, b1, ctx.otherBlade[1], ctx.otherBlade[2], ctx.side)
		total += pen * 4 + (if crossed then 3 else 0)
	end
	return total
end

-- Busca la dirección de hoja más parecida a la deseada (y a la del fotograma anterior) que
-- no choque con nada
local function resolveSword(ctx: Ctx, pose: Muneco.Pose)
	local want = pose.Hoja
	if swordCost(ctx, pose) <= 0 then
		return
	end
	local bestCost = math.huge
	local function score(dir: Vector3): (number, number)
		local test = table.clone(pose)
		test.Hoja = dir
		local c = swordCost(ctx, test)
		local s = c * 100 + angleBetween(dir, want) + stepPenalty(ctx, dir)
		if ctx.prev then
			s += angleBetween(dir, ctx.prev) * 0.6
		end
		return s, c
	end
	local best, bestDir = math.huge, want
	local centers = { want }
	if ctx.prev then
		table.insert(centers, ctx.prev)
	end
	for _, center in centers do
		local perp1 = center:Cross(Vector3.yAxis)
		if perp1.Magnitude < 0.1 then
			perp1 = center:Cross(Vector3.xAxis)
		end
		perp1 = perp1.Unit
		local perp2 = center:Cross(perp1).Unit
		local sc, cc = score(center)
		if sc < best then
			best, bestDir, bestCost = sc, center, cc
		end
		for _, deg in { 3, 6, 10, 15, 22, 30, 40, 52, 66, 82, 100 } do
			for i = 0, 15 do
				local a = i / 16 * math.pi * 2
				local axis = perp1 * math.cos(a) + perp2 * math.sin(a)
				local dir = (CFrame.fromAxisAngle(axis, math.rad(deg)) * center).Unit
				local s, c = score(dir)
				if s < best then
					best, bestDir, bestCost = s, dir, c
				end
			end
			-- si ya hay una sin choque y los anillos siguientes solo pueden ser peores, parar
			if bestCost <= 0 and math.rad(deg) > best then
				break
			end
		end
	end
	pose.Hoja = bestDir
end

-- Lleva la hoja de "name" a tocar la otra hoja (por su lado), cerca de la mitad de las dos
local function contactSword(ctx: Ctx, pose: Muneco.Pose, w: number): number?
	local ob = ctx.otherBlade :: { Vector3 }
	local _, _, cfs = bladeWorld(ctx.name, pose)
	local _, swordCF = Muneco.Solve(rigs[ctx.name], pose)
	local hand = swordCF.Position
	local rig = rigs[ctx.name]
	local len = (rig.BladeTip - rig.BladeBase).Magnitude
	local baseOff = rig.BladeBase.Magnitude
	local otherDir = (ob[2] - ob[1]).Unit
	-- punto de esta hoja (en el fotograma anterior) más cercano a la otra: marca de qué lado está
	local refPoint = hand
	do
		local test = table.clone(pose)
		if ctx.prev then
			test.Hoja = ctx.prev
		end
		local r0, r1 = bladeWorld(ctx.name, test)
		local q = closestSegments(r0, r1, ob[1], ob[2])
		local _, pOther = closestSegments(q, q, ob[1], ob[2])
		if (q - pOther).Magnitude > 0.02 then
			refPoint = q
		end
	end
	local bestScore, bestDir = math.huge, nil
	local lockU = ctx.lock and ctx.lock.u
	local bestU = nil
	for k = 0, 16 do
		local u = 0.2 + k * 0.045
		if lockU then
			u = lockU + (k - 8) * 0.008
		end
		local p = ob[1]:Lerp(ob[2], u)
		-- el punto de contacto queda del lado en que estaba esta hoja (nunca la atraviesa), a la
		-- distancia de los dos grosores
		local away = refPoint - p
		away -= otherDir * away:Dot(otherDir)
		if away.Magnitude > 1e-3 then
			local target = p + away.Unit * CONTACT * 1.02
			local to = target - hand
			local along = to.Magnitude - baseOff
			if along > len * 0.12 and along < len * 0.95 then
				local dirLocal = cfs.Torso:VectorToObjectSpace(to.Unit)
				local dir = slerp(pose.Hoja, dirLocal, w)
				local test = table.clone(pose)
				test.Hoja = dir
				local cost = swordCost(ctx, test)
				local cross = math.max(0, math.abs(to.Unit:Dot(otherDir)) - 0.7) * 6
				local sc = cost * 10 + math.abs(u - 0.6) * 1.5 + math.abs(along / len - 0.55) * 1.5 + angleBetween(dir, pose.Hoja) * 1.2 + cross
				if ctx.prev then
					sc += angleBetween(dir, ctx.prev) * 0.8
				end
				sc += stepPenalty(ctx, dir)
				if sc < bestScore then
					bestScore, bestDir, bestU = sc, dir, u
				end
			end
		end
	end
	if bestDir then
		pose.Hoja = bestDir
	end
	return bestU
end


local function finalPose(name: string, pose: Muneco.Pose): Muneco.Pose
	-- guarda la posición real del torso (ya apoyado en el suelo) para reproducir sin recalcular
	local cfs = Muneco.Solve(rigs[name], pose)
	local p = table.clone(pose)
	p.Pos = (cfs.Torso * CFrame.new(0, -1, 0)).Position + Vector3.new(0, 1, 0) -- cadera + 1 (así la recalcula Solve)
	p.Suelo = false
	p.SobreSuelo = false
	return p
end

-- Giro (como vector eje*ángulo) que lleva a hasta b
local function rotVec(a: Vector3, b: Vector3): Vector3
	local ang = angleBetween(a, b)
	if ang < 1e-5 then
		return Vector3.zero
	end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		axis = a:Cross(Vector3.yAxis)
		if axis.Magnitude < 1e-5 then
			axis = a:Cross(Vector3.xAxis)
		end
	end
	return axis.Unit * ang
end

local function applyRot(v: Vector3, r: Vector3): Vector3
	if r.Magnitude < 1e-5 then
		return v
	end
	return (CFrame.fromAxisAngle(r.Unit, r.Magnitude) * v).Unit
end

-- Una pasada por toda la escena. "fix" decide la hoja de cada uno en cada fotograma.
local function bakePass(contact: boolean, corrections: { [string]: { Vector3 } }?): ({ [string]: { Muneco.Pose } }, { [string]: { Vector3 } })
	local out = { A = {}, B = {} }
	local corr = { A = {}, B = {} }
	local prev: { [string]: Vector3 } = {}
	local side: number? = nil
	local lock: { u: number? } = {}
	local lockClash = nil
	local prevRaw: { [string]: Vector3 } = {}
	local n = math.ceil(G.Duracion / BAKE_DT)
	for f = 0, n do
		if f % 30 == 0 and RunService:IsRunning() then
			task.wait()
		end
		local t = f * BAKE_DT
		local poses = { A = rawSample("A", t), B = rawSample("B", t) }
		local rawHoja = { A = poses.A.Hoja, B = poses.B.Hoja }
		if corrections then
			for _, name in { "A", "B" } do
				poses[name].Hoja = applyRot(rawHoja[name], corrections[name][f + 1])
			end
		end
		-- 1) cuerpos: se separan si se tocan (se aparta más el que se mueve)
		local function speed(name: string): number
			return (rawPos(name, t + 0.03) - rawPos(name, t)).Magnitude / 0.03
		end
		local sa, sb = speed("A"), speed("B")
		local wA = if sa + sb > 0.5 then sa / (sa + sb) else 0.5
		local ca = (Muneco.Solve(rigs.A, poses.A))
		local cb = (Muneco.Solve(rigs.B, poses.B))
		for _ = 1, 40 do
			if not bodiesOverlap(ca, cb, 0.04) then
				break
			end
			local d = ca.Torso.Position - cb.Torso.Position
			d = Vector3.new(d.X, 0, d.Z)
			if d.Magnitude < 1e-3 then
				d = Vector3.xAxis
			end
			d = d.Unit * 0.12
			poses.A.Pos += d * wA
			poses.B.Pos -= d * (1 - wA)
			ca = (Muneco.Solve(rigs.A, poses.A))
			cb = (Muneco.Solve(rigs.B, poses.B))
		end
		local cfsOf = { A = ca, B = cb }
		-- 2) espadas
		local clash = clashAt(t)
		local first, second = "B", "A"
		if clash then
			second = clash.ajusta or "A"
			first = if second == "A" then "B" else "A"
		end
		local function ctxFor(name: string, withBlade: boolean): Ctx
			local otherName = if name == "A" then "B" else "A"
			local ob = nil
			if withBlade then
				local o0, o1 = bladeWorld(otherName, poses[otherName])
				ob = { o0, o1 }
			end
			return {
				name = name,
				other = cfsOf[otherName],
				allow = if hitAt(t, name) then HIT_DEPTH else 0,
				otherBlade = ob,
				side = side, -- el signo es el mismo visto desde las dos hojas
				prev = prev[name],
				maxStep = if prevRaw[name] then angleBetween(prevRaw[name], poses[name].Hoja) + math.rad(4) else nil,
			}
		end
		resolveSword(ctxFor(first, false), poses[first])
		local ctx2 = ctxFor(second, true)
		if clash ~= lockClash then
			lock = {}
			lockClash = clash
		end
		if clash and contact then
			ctx2.lock = lock
			local u = contactSword(ctx2, poses[second], clashWeight(t))
			if u then
				lock.u = u
			end
		end
		resolveSword(ctx2, poses[second])
		do
			local a0, a1 = bladeWorld("A", poses.A)
			local b0, b1 = bladeWorld("B", poses.B)
			local pen, crossed = bladePair(a0, a1, b0, b1, side)
			if pen > 0.01 or crossed then
				resolveSword(ctxFor(first, true), poses[first])
			end
		end
		-- 3) recordar el lado de las hojas mientras están cerca
		do
			local a0, a1 = bladeWorld("A", poses.A)
			local b0, b1 = bladeWorld("B", poses.B)
			local _, _, dist = bladePair(a0, a1, b0, b1, nil)
			if dist < 2.6 then
				if not side then
					side = sideOf(a0, a1, b0, b1)
				end
			elseif dist > 3.2 then
				side = nil
			end
		end
		for _, name in { "A", "B" } do
			prev[name] = poses[name].Hoja
			prevRaw[name] = if corrections then applyRot(rawHoja[name], corrections[name][f + 1]) else rawHoja[name]
			corr[name][f + 1] = rotVec(rawHoja[name], poses[name].Hoja)
			out[name][f + 1] = finalPose(name, poses[name])
		end
	end
	return out, corr
end

-- Suaviza las correcciones en el tiempo (así se apartan o se buscan poco a poco, sin saltos)
local function smoothCorrections(corr: { [string]: { Vector3 } }): { [string]: { Vector3 } }
	local out = {}
	local R, SIGMA = 14, 5
	for name, list in corr do
		local res = {}
		for i = 1, #list do
			local sum, wsum = Vector3.zero, 0
			-- toma la corrección más fuerte de alrededor (para no quedarse corto) suavizada
			local strongest = list[i]
			for k = -R, R do
				local j = i + k
				if j >= 1 and j <= #list then
					local w = math.exp(-(k * k) / (2 * SIGMA * SIGMA))
					sum += list[j] * w
					wsum += w
					if list[j].Magnitude * w > strongest.Magnitude then
						strongest = list[j] * w
					end
				end
			end
			local avg = sum / wsum
			-- si la media se queda más corta que la más fuerte cercana, acercarla
			if strongest.Magnitude > avg.Magnitude then
				avg = avg:Lerp(strongest, 0.5)
			end
			res[i] = avg
		end
		out[name] = res
	end
	return out
end

function Combate.Bake()
	local _, corr = bakePass(true, nil)
	local smooth = smoothCorrections(corr)
	local _, corr2 = bakePass(true, smooth)
	smooth = smoothCorrections(corr2)
	baked = bakePass(true, smooth)
	-- pulido: suavizar el giro y volver a comprobar choques, varias veces, hasta que quede
	-- suave y sin atravesar nada (salvo justo al chocar, donde la hoja se para en seco)
	local function nearHit(t: number): boolean
		for _, ev in G.Eventos do
			if (ev.tipo == "choque" or ev.tipo == "golpe") and math.abs(ev.t - t) < 0.025 then
				return true
			end
		end
		return false
	end
	local function polish(list: { Muneco.Pose }, smoothIt: boolean)
		for _ = 1, 2 do
			for f = 2, #list - 1 do
				local a, b, c = list[f - 1].Hoja, list[f].Hoja, list[f + 1].Hoja
				local ac = angleBetween(a, c)
				if angleBetween(a, b) > math.max(ac * 2, math.rad(8)) and angleBetween(b, c) > math.max(ac * 2, math.rad(8)) then
					list[f].Hoja = slerp(a, c, 0.5)
				end
			end
		end
		if not smoothIt then
			return
		end
		local orig = table.create(#list)
		for f = 1, #list do
			orig[f] = list[f].Hoja
		end
		for f = 1, #list do
			if not nearHit((f - 1) * BAKE_DT) then
				local sum = Vector3.zero
				for k = -4, 4 do
					local j = math.clamp(f + k, 1, #list)
					sum += orig[j] * math.exp(-(k * k) / (2 * 1.6 * 1.6))
				end
				list[f].Hoja = sum.Unit
			end
		end
	end
	for _ = 1, 3 do
		local corr = { A = {}, B = {} }
		for _, name in { "A", "B" } do
			polish(baked[name], true)
			for f, p in baked[name] do
				corr[name][f] = rotVec(rawSample(name, (f - 1) * BAKE_DT).Hoja, p.Hoja)
			end
		end
		baked = bakePass(true, corr)
	end
	for _, name in { "A", "B" } do
		polish(baked[name], false)
	end
end

local function bakedPose(name: string, t: number): Muneco.Pose
	local list = baked[name]
	local x = math.clamp(t / BAKE_DT, 0, #list - 1)
	local i = math.floor(x)
	local s = x - i
	local a, b = list[i + 1], list[math.min(i + 2, #list)]
	return {
		Pos = a.Pos:Lerp(b.Pos, s),
		Yaw = a.Yaw + (b.Yaw - a.Yaw) * s,
		Lean = a.Lean:Lerp(b.Lean, s),
		Mano = a.Mano:Lerp(b.Mano, s),
		Hoja = nlerp(a.Hoja, b.Hoja, s),
		DosManos = if s < 0.5 then a.DosManos else b.DosManos,
		Izq = if a.Izq and b.Izq then a.Izq:Lerp(b.Izq, s) elseif s < 0.5 then a.Izq else b.Izq,
		BrazoI = a.BrazoI:Lerp(b.BrazoI, s),
		PiernaD = a.PiernaD:Lerp(b.PiernaD, s),
		PiernaI = a.PiernaI:Lerp(b.PiernaI, s),
		Cabeza = a.Cabeza:Lerp(b.Cabeza, s),
		Suelo = false,
	}
end

export type Frame = {
	poses: { [string]: Muneco.Pose },
	cfs: { [string]: { [string]: CFrame } },
	blade: { [string]: { Vector3 } },
}

function Combate.Frame(t: number): Frame
	local poses = { A = bakedPose("A", t), B = bakedPose("B", t) }
	local out: Frame = { poses = poses, cfs = {}, blade = {} }
	for name, pose in poses do
		local b0, b1, cfs = bladeWorld(name, pose)
		out.cfs[name] = cfs
		out.blade[name] = { b0, b1 }
	end
	return out
end

function Combate.PoseAt(t: number)
	for name, rig in rigs do
		Muneco.Apply(rig, bakedPose(name, t))
	end
end

----------------------------------------------------------------------
-- Afinar: antes de calcular la escena, acerca las hojas en los choques y en los golpes
-- (sobre las curvas del guion, sin física)
----------------------------------------------------------------------
local function rawBlade(name: string, t: number): ({ [string]: CFrame }, Vector3, Vector3)
	local b0, b1, cfs = bladeWorld(name, rawSample(name, t))
	return cfs, b0, b1
end

local function keyAt(list: { Key }, t: number): Key?
	for _, k in list do
		if math.abs(k.t - t) < 1e-3 then
			return k
		end
	end
	return nil
end

local function optimize(name: string, k: Key, cost: () -> number)
	local best = cost()
	for _ = 1, 4 do
		for _, field in { "mano", "hoja" } do
			for axis = 1, 3 do
				for _, step in { 0.3, 0.12, 0.05 } do
					for _, sign in { 1, -1 } do
						local old = (k :: any)[field]
						local d = Vector3.new(if axis == 1 then step else 0, if axis == 2 then step else 0, if axis == 3 then step else 0) * sign
						local new = old + d
						if field == "hoja" then
							new = new.Unit
						end
						(k :: any)[field] = new
						buildTrack(name)
						local c = cost()
						if c < best - 1e-4 then
							best = c
						else
							(k :: any)[field] = old
							buildTrack(name)
						end
					end
				end
			end
		end
	end
	return best
end

function Combate.Afinar()
	for _, ev in G.Eventos do
		if ev.tipo == "choque" then
			local who = ev.ajusta or "A"
			local k = keyAt(keys[who], ev.t)
			if k then
				optimize(who, k, function()
					local _, a0, a1 = rawBlade("A", ev.t)
					local _, b0, b1 = rawBlade("B", ev.t)
					local pa, pb, s, u = closestSegments(a0, a1, b0, b1)
					local c = math.abs((pa - pb).Magnitude - CONTACT)
					c += 2 * math.max(0, 0.35 - s) + 2 * math.max(0, s - 0.85)
					c += 2 * math.max(0, 0.35 - u) + 2 * math.max(0, u - 0.85)
					return c
				end)
			end
		elseif ev.tipo == "golpe" then
			local k = keyAt(keys[ev.por], ev.t)
			if k then
				optimize(ev.por, k, function()
					local victim = rawBlade(ev.victima, ev.t)
					local _, b0, b1 = rawBlade(ev.por, ev.t)
					local torso = victim.Torso
					-- que la hoja llegue justo a la superficie del torso
					local _, q = closestSegments(torso.Position, torso.Position, b0, b1)
					return math.abs((q - torso.Position).Magnitude - 0.85)
				end)
			end
		end
	end
end

----------------------------------------------------------------------
-- Revisar la escena calculada a 120 fps
----------------------------------------------------------------------
local function nearImpact(t: number): boolean
	-- al chocar con algo la hoja se para de golpe: eso es normal
	for _, ev in G.Eventos do
		if (ev.tipo == "choque" or ev.tipo == "golpe") and math.abs(ev.t - t) < 0.04 then
			return true
		end
	end
	return false
end

function Combate.Revisar(): string
	local problems: { string } = {}
	local lastKind: { [string]: any } = {}
	local function report(kind: string, t: number, detail: string)
		if lastKind[kind] and t - lastKind[kind].t < 0.05 then
			lastKind[kind].t = t
			problems[lastKind[kind].i] = string.format("%.3f-%.3f %s %s", lastKind[kind].t0, t, kind, detail)
			return
		end
		table.insert(problems, string.format("%.3f %s %s", t, kind, detail))
		lastKind[kind] = { t = t, t0 = t, i = #problems }
	end
	local side = nil
	local lastDir: { [string]: Vector3 } = {}
	local lastW: { [string]: number } = {}
	local maxW, maxJerk = 0, 0
	local n = #baked.A
	for f = 1, n do
		local t = (f - 1) * BAKE_DT
		local fr = Combate.Frame(t)
		local ca, cb = fr.cfs.A, fr.cfs.B
		local a0, a1 = fr.blade.A[1], fr.blade.A[2]
		local b0, b1 = fr.blade.B[1], fr.blade.B[2]
		local pen, crossed, dist = bladePair(a0, a1, b0, b1, side)
		if pen > 0.03 then
			report("hojas_se_meten", t, string.format("%.2f", pen))
		end
		if crossed then
			report("hojas_se_atraviesan", t, "")
		end
		if dist < 2.6 then
			side = side or sideOf(a0, a1, b0, b1)
			if crossed then
				side = sideOf(a0, a1, b0, b1)
			end
		elseif dist > 3.2 then
			side = nil
		end
		local ev = clashAt(t)
		if ev and clashWeight(t) > 0.99 and dist > CONTACT + 0.08 then
			report("choque_sin_contacto", t, string.format("%.2f", dist))
		end
		for _, pair in { { "A", a0, a1, cb }, { "B", b0, b1, ca } } do
			local allow = if hitAt(t, pair[1]) then HIT_DEPTH + 0.05 else 0.05
			for part, size in SIZES do
				local d = bladeInside(pair[4][part], size, pair[2], pair[3], 0)
				if d > allow then
					report("atraviesa_" .. pair[1], t, part .. string.format(" %.2f", d))
				end
			end
		end
		for _, pair in { { "A", a0, a1, ca }, { "B", b0, b1, cb } } do
			for _, part in OWN do
				local d = bladeInside(pair[4][part], SIZES[part], pair[2], pair[3], 0)
				if d > 0.05 then
					report("propia_" .. pair[1], t, part .. string.format(" %.2f", d))
				end
			end
		end
		if bodiesOverlap(ca, cb, 0.06) then
			report("cuerpos", t, "")
		end
		-- fluidez: velocidad de giro de la hoja y cambios bruscos de esa velocidad
		for name, bl in fr.blade do
			local dir = (bl[2] - bl[1]).Unit
			if lastDir[name] then
				local w = math.deg(angleBetween(dir, lastDir[name])) / BAKE_DT
				maxW = math.max(maxW, w)
				if w > 2500 then
					report("rapido_" .. name, t, string.format("%.0f", w))
				end
				if lastW[name] then
					local jerk = math.abs(w - lastW[name])
					maxJerk = math.max(maxJerk, jerk)
					if jerk > 400 and not nearImpact(t) then
						report("tiron_" .. name, t, string.format("%.0f", jerk))
					end
				end
				lastW[name] = w
			end
			lastDir[name] = dir
		end
	end
	table.insert(problems, string.format("giro max %.0f grados/s, cambio max %.0f grados/s por fotograma", maxW, maxJerk))
	for _, e in G.Eventos do
		if e.tipo == "choque" then
			local fr = Combate.Frame(e.t)
			local p, q, s, u = closestSegments(fr.blade.A[1], fr.blade.A[2], fr.blade.B[1], fr.blade.B[2])
			table.insert(problems, string.format("choque %.2f dist=%.2f (A %.2f, B %.2f)", e.t, (p - q).Magnitude, s, u))
		end
	end
	return table.concat(problems, "\n")
end

----------------------------------------------------------------------
-- Cámara
----------------------------------------------------------------------
local function refPoint(ref: { any }): Vector3
	local base = Vector3.zero
	local who = ref[1]
	if who == "A" or who == "B" then
		local p = rigs[who].Parts.Torso.Position
		base = Vector3.new(p.X, 0, p.Z)
	elseif who == "M" then
		local a, b = rigs.A.Parts.Torso.Position, rigs.B.Parts.Torso.Position
		base = Vector3.new((a.X + b.X) / 2, 0, (a.Z + b.Z) / 2)
	end
	return base + Vector3.new(ref[2], ref[3], ref[4])
end

function cameraAt(t: number): (Vector3, Vector3, number)
	local list = G.Camara
	local i = 1
	while i < #list and list[i + 1].t <= t do
		i += 1
	end
	local a, b = list[i], list[math.min(i + 1, #list)]
	local alpha = 0
	if b ~= a and not b.corte and b.t > a.t then
		alpha = ease("inout", math.clamp((t - a.t) / (b.t - a.t), 0, 1))
	end
	local pos = refPoint(a.pos):Lerp(refPoint(b.pos), alpha)
	local look = refPoint(a.mira):Lerp(refPoint(b.mira), alpha)
	return pos, look, a.fov + (b.fov - a.fov) * alpha
end

function Combate.CameraAt(t: number): (Vector3, Vector3)
	Combate.PoseAt(t)
	local p, l = cameraAt(t)
	return p, l
end

local function speedAt(t: number): number
	for _, s in G.Lento do
		if t >= s.t0 and t < s.t1 then
			return s.vel
		end
	end
	return 1
end

----------------------------------------------------------------------
-- Dominio: el mundo se vuelve rojo
----------------------------------------------------------------------
local domainStuff: { Instance } = {}

local function setDomain(on: boolean)
	local s = scene :: Model
	for _, x in domainStuff do
		x:Destroy()
	end
	table.clear(domainStuff)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") :: Atmosphere
	local grade = Lighting:FindFirstChild("Grado") :: ColorCorrectionEffect
	local base = baseplate :: Part
	local tex = base:FindFirstChildOfClass("Texture") :: Texture
	if on then
		atm.Density = 0.62
		atm.Offset = 0
		atm.Color = Color3.fromRGB(200, 30, 30)
		atm.Decay = Color3.fromRGB(70, 0, 5)
		atm.Glare = 0.4
		atm.Haze = 2.6
		grade.TintColor = Color3.fromRGB(255, 160, 160)
		grade.Contrast = 0.28
		grade.Saturation = 0.25
		Lighting.Ambient = Color3.fromRGB(120, 30, 30)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 40, 40)
		base.Material = Enum.Material.CrackedLava
		base.Color = Color3.fromRGB(45, 8, 10)
		tex.Transparency = 1
		local center = Vector3.new(0, 0, 0)
		table.insert(domainStuff, Impactos.Pinchos(center, 26, 34, s))
		table.insert(domainStuff, Impactos.Rocas(center, s))
		-- humo rojo
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.Transparency = 1
		holder.Size = Vector3.new(70, 6, 70)
		holder.CFrame = CFrame.new(0, 14, 0)
		holder.Parent = s
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(150, 10, 15), Color3.fromRGB(40, 0, 0))
		smoke.Size = NumberSequence.new(12, 22)
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(3, 5)
		smoke.Rate = 30
		smoke.Speed = NumberRange.new(1, 3)
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-20, 20)
		smoke.LightInfluence = 0.3
		smoke.Shape = Enum.ParticleEmitterShape.Box
		smoke.Parent = holder
		smoke:Emit(60)
		table.insert(domainStuff, holder)
	else
		lightingNormal()
		base.Material = Enum.Material.Plastic
		base.Color = Color3.fromRGB(150, 152, 158)
		tex.Transparency = 0.82
	end
end

----------------------------------------------------------------------
-- Interfaz: rayas de glitch y destellos
----------------------------------------------------------------------
local function buildGui(): (ScreenGui, { Frame }, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Combate"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	local bars = {}
	for i = 1, 18 do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.Visible = false
		f.ZIndex = 3
		f.Parent = gui
		bars[i] = f
	end
	local flash = Instance.new("Frame")
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 2
	flash.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, bars, flash
end

----------------------------------------------------------------------
-- Reproducir
----------------------------------------------------------------------
function Combate.Play(onFinished: (() -> ())?)
	assert(scene, "Llama antes a Combate.Setup()")
	local s = scene :: Model
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local gui, bars, flash = buildGui()
	local blur = Lighting:FindFirstChild("Desenfoque") :: BlurEffect
	local fired: { [number]: boolean } = {}
	local shake, flashAmt, glitchUntil, glitchPower = 0, 0, -1, 0
	local impactUntil = -1
	local ghosts: { { who: string, untilT: number, next: number } } = {}
	local chains: { any } = {}
	local t = 0
	local lastTips: { [string]: Vector3 } = {}
	local rng = Random.new()
	local conn: RBXScriptConnection

	local function bodyParts(who: string): { BasePart }
		local list = {}
		for _, p in rigs[who].Parts do
			table.insert(list, p)
		end
		return list
	end

	-- lo que necesita un guion para sus propios efectos
	local ctx = {
		scene = s,
		rigs = rigs,
		camera = camera,
		temblor = function(f: number)
			shake = math.max(shake, f)
		end,
		destello = function(color: Color3, amount: number)
			flash.BackgroundColor3 = color
			flashAmt = amount
		end,
		glitch = function(dur: number, power: number)
			glitchUntil = os.clock() + dur
			glitchPower = power
		end,
		impacto = function(dur: number)
			impactUntil = os.clock() + dur
		end,
		baseplate = baseplate,
	}
	if G.Empezar then
		G.Empezar(ctx)
	end

	local function fire(ev: any)
		if G.Efecto and G.Efecto(ev, ctx) then
			return
		end
		if ev.tipo == "choque" then
			local a0, a1 = Muneco.Blade(rigs.A)
			local b0, b1 = Muneco.Blade(rigs.B)
			local pa, pb = closestSegments(a0, a1, b0, b1)
			local pos = (pa + pb) / 2
			local normal = (a1 - a0):Cross(b1 - b0)
			if normal.Magnitude < 1e-3 then
				normal = Vector3.zAxis
			end
			Efectos.Clash(pos, normal.Unit, AZUL, ROJO, ev.tam, s)
			Impactos.Trozos(pos, normal.Unit, ROJO, math.floor(6 * ev.tam), s, 0.6)
			Impactos.Trozos(pos, -normal.Unit, Color3.fromRGB(255, 240, 200), math.floor(5 * ev.tam), s, 0.6)
		elseif ev.tipo == "golpe" then
			local torso = rigs[ev.victima].Parts.Torso
			local b0, b1 = Muneco.Blade(rigs[ev.por])
			local _, q = closestSegments(torso.Position, torso.Position, b0, b1)
			local dir = (b1 - b0):Cross(Vector3.yAxis)
			if dir.Magnitude < 1e-3 then
				dir = Vector3.xAxis
			end
			Impactos.Trozos(q, dir.Unit, ROJO, math.floor(14 * ev.tam), s)
			Impactos.Trozos(q, -dir.Unit, Color3.fromRGB(255, 90, 90), math.floor(8 * ev.tam), s)
			Efectos.Clash(q, dir.Unit, ROJO, Color3.fromRGB(255, 255, 255), ev.tam * 0.8, s)
		elseif ev.tipo == "polvo" then
			local p = rigs[ev.quien].Parts.Torso.Position
			Efectos.Dust(Vector3.new(p.X, 0.3, p.Z), 1, s)
		elseif ev.tipo == "fantasma" then
			table.insert(ghosts, { who = ev.quien, untilT = ev.hasta, next = 0 })
		elseif ev.tipo == "crater" then
			local p = rigs[ev.quien].Parts.Torso.Position
			Impactos.Crater(Vector3.new(p.X, 0, p.Z), ev.r, s)
			Efectos.Dust(Vector3.new(p.X, 0.3, p.Z), 2, s)
		elseif ev.tipo == "temblor" then
			shake = math.max(shake, ev.fuerza)
		elseif ev.tipo == "glitch" then
			glitchUntil = os.clock() + ev.dur
			glitchPower = ev.fuerza
		elseif ev.tipo == "flash" then
			flash.BackgroundColor3 = Color3.fromRGB(ev.color[1], ev.color[2], ev.color[3])
			flashAmt = ev.fuerza
		elseif ev.tipo == "impacto" then
			impactUntil = os.clock() + ev.dur
		elseif ev.tipo == "dominio" then
			setDomain(ev.activo)
			if not ev.activo then
				for _, c in chains do
					c.destroy()
				end
				table.clear(chains)
			end
		elseif ev.tipo == "cadenas" then
			local target = rigs[ev.quien].Parts.Torso.Position + Vector3.new(0, 3.2, 0)
			for i = 0, 5 do
				local a = i / 6 * math.pi * 2 + 0.3
				local from = target + Vector3.new(math.cos(a) * 16, if i % 2 == 0 then 18 else -3, math.sin(a) * 16)
				if from.Y < 0.2 then
					from = Vector3.new(from.X, 0.2, from.Z)
				end
				local show, destroy = Impactos.Cadena(from, target, s)
				table.insert(chains, { show = show, destroy = destroy, t0 = ev.t, dur = ev.dur })
			end
		elseif ev.tipo == "arco" then
			local p = rigs[ev.quien].Parts.Torso.Position
			local g = ev.giro
			local cf = CFrame.new(p) * CFrame.Angles(math.rad(g[1]), math.rad(g[2]), math.rad(g[3]))
			Impactos.Arco(cf, 4.2, BLANCO, s, 0.4)
		end
	end

	conn = RunService.RenderStepped:Connect(function(realDt)
		local dt = math.min(realDt, 1 / 20) * speedAt(t)
		local prevT = t
		t += dt
		Combate.PoseAt(t)
		if G.Paso then
			G.Paso(t, ctx)
		end
		for i, ev in G.Eventos do
			if not fired[i] and ev.t <= t and ev.t > prevT - 1e-6 then
				fired[i] = true
				fire(ev)
			end
		end
		-- fantasmas durante los dash
		for i = #ghosts, 1, -1 do
			local g = ghosts[i]
			if t > g.untilT then
				table.remove(ghosts, i)
			elseif t >= g.next then
				Impactos.Fantasma(bodyParts(g.who), colorOf(g.who), s, 0.3)
				g.next = t + 0.035
			end
		end
		-- cadenas que se alargan y siguen atadas
		for _, c in chains do
			c.show(math.clamp((t - c.t0) / c.dur, 0, 1))
		end
		-- estelas según la velocidad de la punta
		local fastest = 0
		for name, rig in rigs do
			local _, tip = Muneco.Blade(rig)
			local last = lastTips[name]
			if last and dt > 0 then
				local speed = (tip - last).Magnitude / dt
				trails[name].Enabled = speed > 22
				fastest = math.max(fastest, speed)
			end
			lastTips[name] = tip
		end
		-- cámara con temblor y un poco de movimiento de mano
		local pos, look, fov = cameraAt(t)
		local offset = Vector3.new(math.noise(t * 1.3, 0.5) * 0.12, math.noise(t * 1.1, 4.5) * 0.12, 0)
		if shake > 0.01 then
			offset += rng:NextUnitVector() * shake * 0.5
			shake *= math.exp(-realDt * 9)
		end
		camera.CFrame = CFrame.lookAt(pos + offset, look)
		camera.FieldOfView = fov + shake * 4
		blur.Size = math.clamp(shake * 10, 0, 8)
		-- destello
		flash.BackgroundTransparency = 1 - flashAmt
		flashAmt *= math.exp(-realDt * 7)
		-- fotograma de impacto en blanco y negro
		local imp = Lighting:FindFirstChild("Impacto") :: ColorCorrectionEffect
		imp.Enabled = os.clock() < impactUntil
		-- rayas de glitch
		local glitch = os.clock() < glitchUntil
		for i, f in bars do
			if glitch and rng:NextNumber() < 0.75 * glitchPower then
				f.Visible = true
				local h = rng:NextInteger(2, 14)
				f.Size = UDim2.new(rng:NextNumber(0.15, 1), 0, 0, h)
				f.Position = UDim2.fromScale(rng:NextNumber(-0.2, 0.6), rng:NextNumber(0, 1))
				f.BackgroundColor3 = if rng:NextNumber() < 0.7 then ROJO else Color3.new(1, 1, 1)
				f.BackgroundTransparency = rng:NextNumber(0, 0.4)
			else
				f.Visible = false
			end
			local _ = i
		end
		if t >= G.Duracion then
			conn:Disconnect()
			gui:Destroy()
			imp.Enabled = false
			blur.Size = 0
			for _, c in chains do
				c.destroy()
			end
			if G.Terminar then
				G.Terminar(ctx)
			end
			if onFinished then
				onFinished()
			end
		end
	end)
end

return Combate
