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
local G = require(script.Parent.Guion)
local Espada = require(script.Parent.Espada)
local EspadaCarmesi = require(script.Parent.EspadaCarmesi)

local Combate = {}

local ROJO = Color3.fromRGB(255, 35, 40)
local BLANCO = Color3.fromRGB(235, 245, 255)
local AZUL = Color3.fromRGB(120, 200, 255)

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
		cur.ease = k.ease or "inout"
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
			lean = v3(cur.lean),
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
	if style == "linear" then
		return a
	elseif style == "in" then
		return a * a * a
	elseif style == "out" then
		return 1 - (1 - a) ^ 3
	end
	return a * a * (3 - 2 * a)
end

local function nlerp(a: Vector3, b: Vector3, t: number): Vector3
	local v = a:Lerp(b, t)
	if v.Magnitude < 1e-3 then
		return b
	end
	return v.Unit
end

-- Interpolación esférica: gira a velocidad constante (sin saltos aunque los vectores sean casi opuestos)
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

local keys: { [string]: { Key } } = {}

local function findSegment(list: { Key }, t: number): (Key, Key, number)
	local i = 1
	while i < #list and list[i + 1].t <= t do
		i += 1
	end
	local a, b = list[i], list[math.min(i + 1, #list)]
	local alpha = 0
	if b ~= a and b.t > a.t then
		alpha = ease(b.ease, math.clamp((t - a.t) / (b.t - a.t), 0, 1))
	end
	return a, b, alpha
end

-- Distancia recorrida por el suelo (para el ciclo de correr)
local distTable: { [string]: { number } } = {}
local STEP = 1 / 120

local function rawPos(list: { Key }, t: number): (Vector3, boolean)
	local a, b, alpha = findSegment(list, t)
	return a.pos:Lerp(b.pos, alpha), a.air or b.air
end

local function buildDistances(name: string)
	local list = keys[name]
	local d = { 0 }
	local last = rawPos(list, 0)
	local total = 0
	for i = 1, math.ceil(G.Duracion / STEP) + 2 do
		local p = rawPos(list, i * STEP)
		total += (Vector3.new(p.X, 0, p.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude
		d[i + 1] = total
		last = p
	end
	distTable[name] = d
end

local SHOULDER = Vector3.new(1.5, 0.5, 0)

local function rawSample(name: string, t: number): Muneco.Pose
	local list = keys[name]
	local a, b, alpha = findSegment(list, t)
	local pos = a.pos:Lerp(b.pos, alpha)
	local air = a.air or b.air
	local pd = a.pd:Lerp(b.pd, alpha)
	local pi = a.pi:Lerp(b.pi, alpha)
	local lean = a.lean:Lerp(b.lean, alpha)
	local brazoI = Vector3.new(10, 0, 10)
	-- correr: velocidad horizontal por diferencia
	if not air then
		local p2 = rawPos(list, t + 0.03)
		local speed = (Vector3.new(p2.X, 0, p2.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude / 0.03
		if speed > 0.8 and speed < 16 then
			local d = distTable[name]
			local i = math.clamp(math.floor(t / STEP) + 1, 1, #d)
			local phase = d[i] * 0.9
			local amp = math.clamp((speed - 0.8) / 5, 0, 1)
			pd = pd:Lerp(Vector3.new(math.sin(phase) * 45, 0, 4), amp)
			pi = pi:Lerp(Vector3.new(-math.sin(phase) * 45, 0, 4), amp)
			brazoI = Vector3.new(math.sin(phase) * 40, 0, 8)
			lean += Vector3.new(10 * amp, 0, 0)
		end
	end
	local izq = nil
	if a.izq and b.izq then
		izq = a.izq:Lerp(b.izq, alpha)
	elseif (if alpha < 0.5 then a.izq else b.izq) then
		izq = if alpha < 0.5 then a.izq else b.izq
	end
	return {
		Pos = pos,
		Yaw = a.yaw + (b.yaw - a.yaw) * alpha,
		Lean = lean,
		Mano = SHOULDER + slerp((a.mano - SHOULDER).Unit, (b.mano - SHOULDER).Unit, alpha) * 1.85,
		Hoja = slerp(a.hoja, b.hoja, alpha),
		DosManos = if alpha < 0.5 then a.dos else b.dos,
		Izq = izq,
		BrazoI = brazoI,
		PiernaD = pd,
		PiernaI = pi,
		Cabeza = Vector3.new(lean.X * 0.4, -lean.Y * 0.6, 0),
		Suelo = not air,
	}
end

local rigs: { [string]: Muneco.Rig } = {}

----------------------------------------------------------------------
-- Física de la pelea: cada fotograma se corrige lo que diga el guion para que
--   · los cuerpos nunca se metan uno en otro (se separan)
--   · en un choque las hojas se toquen de verdad mientras dura (quien para, apunta su hoja
--     al punto de contacto de la otra)
--   · las hojas no atraviesen cuerpos (se giran lo mínimo); en un golpe solo pueden rozar
--   · fuera de un choque las hojas no se crucen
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
local HIT_DEPTH = 0.3 -- en un golpe la hoja puede entrar esto en el cuerpo (el corte)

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

-- Ventana de un choque: desde un poco antes hasta "hasta" (si la hay) y un poco después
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
	local wOut = math.clamp((t1 - t) / 0.06, 0, 1)
	return math.min(wIn, wOut)
end

-- ¿Está "who" dando un golpe ahora?
local function hitAt(t: number, who: string): boolean
	for _, ev in G.Eventos do
		if ev.tipo == "golpe" and ev.por == who and math.abs(ev.t - t) <= 0.1 then
			return true
		end
	end
	return false
end

local function inWindow(t: number, tipo: string, extra: number): boolean
	for _, ev in G.Eventos do
		if ev.tipo == tipo and math.abs(ev.t - t) <= extra then
			return true
		end
	end
	return false
end

-- Coste de una pose de espada: cuánto atraviesa cuerpos (y la otra hoja, si se pide)
local function swordCost(name: string, pose: Muneco.Pose, other: { [string]: CFrame }, allow: number, otherBlade: { Vector3 }?): number
	local cfs, swordCF = Muneco.Solve(rigs[name], pose)
	local b0, b1 = Muneco.Blade(rigs[name], swordCF)
	local total = 0
	for _, part in OWN do
		total += bladeInside(cfs[part], SIZES[part], b0, b1, 0.06)
	end
	for _, part in BODY do
		total += math.max(0, bladeInside(other[part], SIZES[part], b0, b1, 0.06) - allow)
	end
	if otherBlade then
		local p, q = closestSegments(b0, b1, otherBlade[1], otherBlade[2])
		total += math.max(0, 0.2 - (p - q).Magnitude) * 3
	end
	return total
end

-- Gira la hoja alrededor de la mano lo mínimo para que el coste sea 0
local function deflect(name: string, pose: Muneco.Pose, cost: (Muneco.Pose) -> number, away: Vector3?)
	if cost(pose) <= 0 then
		return
	end
	local base = pose.Hoja
	local perp1 = base:Cross(Vector3.yAxis)
	if perp1.Magnitude < 0.1 then
		perp1 = base:Cross(Vector3.xAxis)
	end
	perp1 = perp1.Unit
	local perp2 = base:Cross(perp1).Unit
	local best, bestDir = math.huge, base
	for _, deg in { 6, 12, 20, 30, 42, 56, 72, 90 } do
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2
			local axis = perp1 * math.cos(a) + perp2 * math.sin(a)
			local dir = (CFrame.fromAxisAngle(axis, math.rad(deg)) * base).Unit
			local test = table.clone(pose)
			test.Hoja = dir
			-- a igual coste, mejor la que se aparta hacia "away" (así el desvío es suave)
			local c = cost(test) - (if away then dir:Dot(away) * 1e-3 else 0)
			if c < best then
				best, bestDir = c, dir
			end
		end
		if best <= 1e-3 then
			break
		end
	end
	pose.Hoja = bestDir
end

export type Frame = {
	poses: { [string]: Muneco.Pose },
	cfs: { [string]: { [string]: CFrame } },
	blade: { [string]: { Vector3 } },
}

function Combate.Giros(): string
	local out = {}
	for name, list in keys do
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			local ang = math.deg(math.acos(math.clamp(a.hoja:Dot(b.hoja), -1, 1)))
			local hand = math.deg(math.acos(math.clamp((a.mano - SHOULDER).Unit:Dot((b.mano - SHOULDER).Unit), -1, 1)))
			local rate = math.max(ang, hand) / (b.t - a.t)
			if rate > 1500 then
				table.insert(out, string.format("%s %.2f->%.2f hoja %.0f mano %.0f (%.0f grados/s)", name, a.t, b.t, ang, hand, rate))
			end
		end
	end
	return table.concat(out, "\n")
end

function Combate.Frame(t: number): Frame
	local poses = { A = rawSample("A", t), B = rawSample("B", t) }
	-- 1) separar los cuerpos si se meten uno en otro (se aparta más el que se está moviendo)
	local function speed(name: string): number
		local p0 = rawPos(keys[name], t)
		local p1 = rawPos(keys[name], t + 0.03)
		return (p1 - p0).Magnitude / 0.03
	end
	local sa, sb = speed("A"), speed("B")
	local wA = if sa + sb > 0.5 then sa / (sa + sb) else 0.5
	local ca = (Muneco.Solve(rigs.A, poses.A))
	local cb = (Muneco.Solve(rigs.B, poses.B))
	for _ = 1, 14 do
		if not bodiesOverlap(ca, cb, 0.04) then
			break
		end
		local d = ca.Torso.Position - cb.Torso.Position
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude < 1e-3 then
			d = Vector3.xAxis
		end
		d = d.Unit * 0.24
		poses.A.Pos += d * wA
		poses.B.Pos -= d * (1 - wA)
		ca = (Muneco.Solve(rigs.A, poses.A))
		cb = (Muneco.Solve(rigs.B, poses.B))
	end
	local cfsOf = { A = ca, B = cb }
	local function bladeOf(name: string): { Vector3 }
		local _, swordCF = Muneco.Solve(rigs[name], poses[name])
		local b0, b1 = Muneco.Blade(rigs[name], swordCF)
		return { b0, b1 }
	end
	-- 2) espadas
	local clash = clashAt(t)
	local order = { "B", "A" }
	if clash then
		local defender = clash.ajusta or "A"
		order = { if defender == "A" then "B" else "A", defender }
	end
	for i, name in order do
		local otherName = if name == "A" then "B" else "A"
		local pose = poses[name]
		local allow = if hitAt(t, name) then HIT_DEPTH else 0
		local isDefender = clash and i == 2
		if isDefender then
			-- apunta la hoja al punto de la otra hoja donde chocan
			-- busca el punto de la otra hoja que puede tocar sin que su propia hoja se meta
			-- en ningún cuerpo, lo más cerca posible de la mitad de las dos hojas
			local ob = bladeOf(otherName)
			local _, swordCF = Muneco.Solve(rigs[name], pose)
			local hand = swordCF.Position
			local rig = rigs[name]
			local len = (rig.BladeTip - rig.BladeBase).Magnitude
			local w = clashWeight(t)
			local bestScore, bestDir = math.huge, nil
			for k = 0, 14 do
				local u = 0.25 + k * 0.05
				local target = ob[1]:Lerp(ob[2], u)
				local to = target - hand
				local along = to.Magnitude - rig.BladeBase.Magnitude
				if along > len * 0.15 and along < len * 0.95 then
					local dir = slerp(pose.Hoja, cfsOf[name].Torso:VectorToObjectSpace(to.Unit), w)
					local test = table.clone(pose)
					test.Hoja = dir
					-- que se crucen en X (no en línea), sin cambiar mucho la postura de quien para
					local worldDir = cfsOf[name].Torso:VectorToWorldSpace(dir)
					local otherDir = (ob[2] - ob[1]).Unit
					local cross = math.max(0, math.abs(worldDir:Dot(otherDir)) - 0.7) * 6
					local change = math.acos(math.clamp(dir:Dot(pose.Hoja), -1, 1))
					local score = swordCost(name, test, cfsOf[otherName], allow, nil) * 10 + math.abs(u - 0.6) * 0.5 + math.abs(along / len - 0.55) * 0.5 + change * 1.2 + cross
					if score < bestScore then
						bestScore, bestDir = score, dir
					end
				end
			end
			if bestDir then
				pose.Hoja = bestDir
			end
			deflect(name, pose, function(p)
				return swordCost(name, p, cfsOf[otherName], allow, nil)
			end)
		else
			local otherBlade = if i == 2 then bladeOf(otherName) else nil
			local away = cfsOf[name].Torso.Position - cfsOf[otherName].Torso.Position
			deflect(name, pose, function(p)
				return swordCost(name, p, cfsOf[otherName], allow, otherBlade)
			end, if away.Magnitude > 0 then cfsOf[name].Torso:VectorToObjectSpace((Vector3.new(0, 0.6, 0) + away.Unit).Unit) else nil)
		end
	end
	return {
		poses = poses,
		cfs = { A = (Muneco.Solve(rigs.A, poses.A)), B = (Muneco.Solve(rigs.B, poses.B)) },
		blade = { A = bladeOf("A"), B = bladeOf("B") },
	}
end

local function sample(name: string, t: number): Muneco.Pose
	return Combate.Frame(t).poses[name]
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

function Combate.Setup(): Model
	local old = workspace:FindFirstChild("Combate")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Combate"
	buildArena(model)
	lightingNormal()
	rigs.A = Muneco.Build("Blanco", {
		Cabeza = Color3.fromRGB(240, 226, 226),
		Torso = Color3.fromRGB(236, 222, 224),
		Brazos = Color3.fromRGB(240, 226, 226),
		Piernas = Color3.fromRGB(214, 200, 204),
	}, Espada, 1.15)
	rigs.B = Muneco.Build("Negro", {
		Cabeza = Color3.fromRGB(28, 28, 32),
		Torso = Color3.fromRGB(22, 22, 26),
		Brazos = Color3.fromRGB(26, 26, 30),
		Piernas = Color3.fromRGB(40, 14, 18),
		Borde = Color3.fromRGB(255, 40, 45),
	}, EspadaCarmesi, 1.0)
	for name, rig in rigs do
		rig.Model.Parent = model
		local base, tip = rig.BladeBase, rig.BladeTip
		trails[name] = Efectos.SwordTrail(rig.Handle, base + (tip - base) * 0.15, tip, if name == "A" then AZUL else ROJO)
	end
	keys.A = prepare(G.A)
	keys.B = prepare(G.B)
	buildDistances("A")
	buildDistances("B")
	Combate.Afinar()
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

function Combate.PoseAt(t: number)
	local f = Combate.Frame(t)
	for name, rig in rigs do
		Muneco.Apply(rig, f.poses[name])
	end
end

local function solved(name: string, t: number): ({ [string]: CFrame }, Vector3, Vector3)
	local f = Combate.Frame(t)
	return f.cfs[name], f.blade[name][1], f.blade[name][2]
end

----------------------------------------------------------------------
-- Afinar: en cada choque mueve un poco la mano y la hoja de quien para el golpe, para que las
-- hojas se crucen de verdad; en cada golpe, la del atacante, para que toque el cuerpo
----------------------------------------------------------------------
local function keyAt(list: { Key }, t: number): Key?
	for _, k in list do
		if math.abs(k.t - t) < 1e-3 then
			return k
		end
	end
	return nil
end

local function optimize(k: Key, cost: () -> number)
	local best = cost()
	for _ = 1, 5 do
		for _, field in { "mano", "hoja" } do
			for axis = 1, 3 do
				for _, step in { 0.4, 0.2, 0.1, 0.05 } do
					for _, sign in { 1, -1 } do
						local old = (k :: any)[field]
						local d = Vector3.new(if axis == 1 then step else 0, if axis == 2 then step else 0, if axis == 3 then step else 0) * sign
						local new = old + d
						if field == "hoja" then
							new = new.Unit
						end
						(k :: any)[field] = new
						local c = cost()
						if c < best - 1e-4 then
							best = c
						else
							(k :: any)[field] = old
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
				local k2 = table.clone(k)
				for i, kk in keys[who] do
					if kk == k then
						keys[who][i] = k2
					end
				end
				optimize(k2, function()
					local _, a0, a1 = solved("A", ev.t)
					local _, b0, b1 = solved("B", ev.t)
					local pa, pb, s, u = closestSegments(a0, a1, b0, b1)
					local c = (pa - pb).Magnitude
					c += 2 * math.max(0, 0.35 - s) + 2 * math.max(0, s - 0.85)
					c += 2 * math.max(0, 0.35 - u) + 2 * math.max(0, u - 0.85)
					return c
				end)
			end
		elseif ev.tipo == "golpe" then
			local k = keyAt(keys[ev.por], ev.t)
			if k then
				local k2 = table.clone(k)
				for i, kk in keys[ev.por] do
					if kk == k then
						keys[ev.por][i] = k2
					end
				end
				optimize(k2, function()
					local victim = solved(ev.victima, ev.t)
					local _, b0, b1 = solved(ev.por, ev.t)
					local torso = victim.Torso
					-- que la hoja roce el torso: el punto más cercano a 0.7 del centro
					local _, q = closestSegments(torso.Position, torso.Position, b0, b1)
					return math.abs((q - torso.Position).Magnitude - 0.7)
				end)
			end
		end
	end
end

----------------------------------------------------------------------
-- Revisar colisiones a lo largo de toda la escena
----------------------------------------------------------------------
function Combate.Revisar(): string
	local problems: { string } = {}
	local lastKind: { [string]: any } = {}
	local function report(kind: string, t: number, detail: string)
		if lastKind[kind] and t - lastKind[kind].t < 0.05 then
			lastKind[kind].t = t
			problems[lastKind[kind].i] = string.format("%.2f-%.2f %s %s", lastKind[kind].t0, t, kind, detail)
			return
		end
		table.insert(problems, string.format("%.2f %s %s", t, kind, detail))
		lastKind[kind] = { t = t, t0 = t, i = #problems }
	end
	local t = 0
	local lastDir: { [string]: Vector3 } = {}
	while t <= G.Duracion do
		local f = Combate.Frame(t)
		local ca, cb = f.cfs.A, f.cfs.B
		local a0, a1 = f.blade.A[1], f.blade.A[2]
		local b0, b1 = f.blade.B[1], f.blade.B[2]
		-- las hojas se cruzan fuera de un choque
		local pa, pb = closestSegments(a0, a1, b0, b1)
		if (pa - pb).Magnitude < 0.12 and not clashAt(t) then
			report("hojas", t, string.format("%.2f", (pa - pb).Magnitude))
		end
		-- en un choque, que las hojas se toquen de verdad
		if clashAt(t) and clashWeight(t) > 0.99 and (pa - pb).Magnitude > 0.15 then
			report("choque_sin_contacto", t, string.format("%.2f", (pa - pb).Magnitude))
		end
		-- hoja dentro del rival (en un golpe se permite rozar)
		for _, pair in { { "A", a0, a1, cb }, { "B", b0, b1, ca } } do
			local allow = if hitAt(t, pair[1]) then HIT_DEPTH + 0.05 else 0.05
			for part, size in SIZES do
				local d = bladeInside(pair[4][part], size, pair[2], pair[3], 0)
				if d > allow then
					report("atraviesa_" .. pair[1], t, part .. string.format(" %.2f", d))
				end
			end
		end
		-- su propia hoja dentro de su cuerpo
		for _, pair in { { "A", a0, a1, ca }, { "B", b0, b1, cb } } do
			for _, part in OWN do
				local d = bladeInside(pair[4][part], SIZES[part], pair[2], pair[3], 0)
				if d > 0.05 then
					report("propia_" .. pair[1], t, part .. string.format(" %.2f", d))
				end
			end
		end
		-- cuerpos metidos uno en otro
		if bodiesOverlap(ca, cb, 0.06) then
			report("cuerpos", t, "")
		end
		-- giros bruscos de la hoja (más de 40 grados en un fotograma a 60 fps)
		for name, bl in f.blade do
			local dir = (bl[2] - bl[1]).Unit
			if lastDir[name] and math.deg(math.acos(math.clamp(dir:Dot(lastDir[name]), -1, 1))) > 40 then
				report("giro_" .. name, t, "")
			end
			lastDir[name] = dir
		end
		t += 1 / 60
	end
	-- choques: distancia entre hojas
	for _, ev in G.Eventos do
		if ev.tipo == "choque" then
			local _, x0, x1 = solved("A", ev.t)
			local _, y0, y1 = solved("B", ev.t)
			local p, q, s, u = closestSegments(x0, x1, y0, y1)
			table.insert(problems, string.format("choque %.2f dist=%.2f (A %.2f, B %.2f)", ev.t, (p - q).Magnitude, s, u))
		elseif ev.tipo == "golpe" then
			local cv = solved(ev.victima, ev.t)
			local _, x0, x1 = solved(ev.por, ev.t)
			local _, q = closestSegments(cv.Torso.Position, cv.Torso.Position, x0, x1)
			table.insert(problems, string.format("golpe %.2f dist=%.2f", ev.t, (q - cv.Torso.Position).Magnitude))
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

	local function fire(ev: any)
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
				Impactos.Fantasma(bodyParts(g.who), if g.who == "A" then AZUL else ROJO, s, 0.3)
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
			if onFinished then
				onFinished()
			end
		end
	end)
end

return Combate
