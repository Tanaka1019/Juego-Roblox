--!strict
-- Pelea: monta la arena con los dos caballeros y reproduce la coreografía (Coreografia.lua)
-- con efectos, cámara de cine, cámara lenta y textos. Se ejecuta en el cliente.
--
--   Pelea.Setup()        crea arena y luchadores
--   Pelea.PoseAt(t)      pone a los dos en el instante t de la escena (para revisar poses)
--   Pelea.Report()       distancia entre las hojas en cada choque (para afinar la coreografía)
--   Pelea.Play()         reproduce la escena completa con efectos y cámara

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Luchador = require(script.Parent.Luchador)
local Efectos = require(script.Parent.Efectos)
local C = require(script.Parent.Coreografia)
local Espada = require(script.Parent.Espada)
local EspadaEclipse = require(script.Parent.EspadaEclipse)

local Pelea = {}

local COLOR_A = Color3.fromRGB(90, 190, 255)
local COLOR_B = Color3.fromRGB(255, 45, 35)

----------------------------------------------------------------------
-- Preparar fotogramas: heredar lo que falta y resolver poses y posturas
----------------------------------------------------------------------
type Key = {
	t: number,
	x: number,
	z: number,
	h: number,
	yaw: number,
	pose: { [string]: { number } },
	feetL: Vector3,
	feetR: Vector3,
	ease: string,
}

local JOINTS = { "Root", "Waist", "Neck", "RS", "RE", "RW", "LS", "LE", "LW" }

local function copy3(v: { number }?): { number }
	return { (v and v[1]) or 0, (v and v[2]) or 0, (v and v[3]) or 0 }
end

local function prepare(raw: { any }): { Key }
	local out: { Key } = {}
	local last: any = {}
	for _, k in raw do
		local cur = {}
		for key, v in last do
			cur[key] = v
		end
		for key, v in k do
			if key ~= "o" then
				cur[key] = v
			end
		end
		cur.ease = k.ease or "inout"
		cur.o = k.o
		last = cur
		local st = C.Posturas[cur.st]
		local up = C.Poses[cur.up]
		local h = if k.h then k.h elseif st.aire then (last.hAir or 5) else st.h
		if st.aire then
			cur.hAir = h
		end
		cur.h = h
		local pose = {}
		for _, j in JOINTS do
			pose[j] = copy3(up[j])
		end
		pose.Root = copy3(st.Root)
		if cur.o then
			for j, v in cur.o do
				pose[j] = copy3(v)
			end
		end
		local yawCF = CFrame.Angles(0, math.rad(cur.yaw), 0)
		local base = Vector3.new(cur.x, 0, cur.z or 0)
		local function foot(v: { number }): Vector3
			local w = base + yawCF:VectorToWorldSpace(Vector3.new(v[1], 0, v[3]))
			return Vector3.new(w.X, if st.aire then h + v[2] - Luchador.D.Ankle else v[2], w.Z)
		end
		table.insert(out, {
			t = cur.t,
			x = cur.x,
			z = cur.z or 0,
			h = h,
			yaw = cur.yaw,
			pose = pose,
			feetL = foot(st.L),
			feetR = foot(st.R),
			ease = cur.ease,
		})
	end
	return out
end

local function ease(style: string, a: number): number
	if style == "linear" then
		return a
	elseif style == "in" then
		return a * a
	elseif style == "out" then
		return 1 - (1 - a) * (1 - a)
	end
	return a * a * (3 - 2 * a)
end

local function sample(keys: { Key }, t: number): Luchador.State
	local i = 1
	while i < #keys and keys[i + 1].t <= t do
		i += 1
	end
	local a, b = keys[i], keys[math.min(i + 1, #keys)]
	local alpha = 0
	if b ~= a and b.t > a.t then
		alpha = ease(b.ease, math.clamp((t - a.t) / (b.t - a.t), 0, 1))
	end
	local function lerp(p: number, q: number): number
		return p + (q - p) * alpha
	end
	local pose = {}
	for _, j in JOINTS do
		local pa, pb = a.pose[j], b.pose[j]
		pose[j] = { lerp(pa[1], pb[1]), lerp(pa[2], pb[2]), lerp(pa[3], pb[3]) }
	end
	-- en los saltos, una pequeña parábola extra entre fotogramas
	return {
		Pos = Vector3.new(lerp(a.x, b.x), lerp(a.h, b.h), lerp(a.z, b.z)),
		Yaw = lerp(a.yaw, b.yaw),
		Pose = pose,
		FootL = a.feetL:Lerp(b.feetL, alpha),
		FootR = a.feetR:Lerp(b.feetR, alpha),
	}
end

----------------------------------------------------------------------
-- Montaje
----------------------------------------------------------------------
local scene: Model? = nil
local fighters: { [string]: Luchador.Fighter } = {}
local keys: { [string]: { Key } } = {}
local trails: { [string]: Trail } = {}

local function buildArena(parent: Model)
	local function part(props: { [string]: any }): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in props do
			(p :: any)[k] = v
		end
		p.Parent = parent
		return p
	end
	part({ Name = "Suelo", Size = Vector3.new(160, 1, 160), CFrame = CFrame.new(0, -0.5, 0), Color = Color3.fromRGB(66, 62, 60), Material = Enum.Material.Cobblestone })
	-- círculo de duelo
	part({
		Name = "Circulo",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 26, 26),
		CFrame = CFrame.new(0, 0.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(92, 88, 84),
		Material = Enum.Material.Slate,
	})
	-- aro de luz alrededor del círculo (segmentos finos)
	for i = 0, 63 do
		local ang = (i + 0.5) / 64 * math.pi * 2
		local r = 13.1
		part({
			Name = "Aro",
			Size = Vector3.new(0.12, 0.04, 2 * math.pi * r / 64 + 0.05),
			CFrame = CFrame.new(math.cos(ang) * r, 0.05, math.sin(ang) * r) * CFrame.Angles(0, -ang, 0),
			Color = Color3.fromRGB(230, 190, 120),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	-- focos que iluminan el círculo desde arriba (luz de luna fría y otra cálida)
	for _, l in { { Vector3.new(0, 22, 14), Color3.fromRGB(200, 215, 255), 3 }, { Vector3.new(-6, 18, -12), Color3.fromRGB(255, 220, 180), 2 } } do
		local holder = part({ Name = "Foco", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CanCollide = false, CFrame = CFrame.lookAt(l[1], Vector3.new(0, 2, 0)) })
		local spot = Instance.new("SpotLight")
		spot.Angle = 60
		spot.Range = 40
		spot.Brightness = l[3]
		spot.Color = l[2]
		spot.Shadows = true
		spot.Parent = holder
	end
	-- columnas rotas alrededor
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local pos = Vector3.new(math.cos(a) * 17, 0, math.sin(a) * 17)
		local height = 6 + (i % 3) * 3
		part({
			Name = "Columna",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, 2.2, 2.2),
			CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(120, 115, 108),
			Material = Enum.Material.Marble,
		})
		part({
			Name = "Basa",
			Size = Vector3.new(3, 0.8, 3),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)),
			Color = Color3.fromRGB(100, 96, 90),
			Material = Enum.Material.Marble,
		})
		-- antorcha
		local fire = part({
			Name = "Antorcha",
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = CFrame.new(pos + Vector3.new(0, height + 0.4, 0)),
			Color = Color3.fromRGB(255, 150, 60),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CastShadow = false,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 70)
		light.Range = 16
		light.Brightness = 2
		light.Parent = fire
		local f = Instance.new("Fire")
		f.Size = 3
		f.Heat = 6
		f.Parent = fire
	end
end

local function lighting()
	Lighting.ClockTime = 20.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(45, 45, 60)
	Lighting.OutdoorAmbient = Color3.fromRGB(95, 100, 130)
	Lighting.GeographicLatitude = 30
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	for _, c in Lighting:GetChildren() do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") then
			c:Destroy()
		end
	end
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.35
	atm.Haze = 2
	atm.Color = Color3.fromRGB(150, 120, 140)
	atm.Decay = Color3.fromRGB(90, 50, 70)
	atm.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.8
	bloom.Size = 22
	bloom.Threshold = 1.1
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Grado"
	cc.Contrast = 0.12
	cc.Saturation = 0.08
	cc.TintColor = Color3.fromRGB(255, 245, 240)
	cc.Parent = Lighting
	local sun = Instance.new("SunRaysEffect")
	sun.Intensity = 0.05
	sun.Parent = Lighting
end

function Pelea.Setup(): Model
	local old = workspace:FindFirstChild("Pelea")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Pelea"
	buildArena(model)
	lighting()
	fighters.A = Luchador.Build("Aurora", Espada, 0.92)
	fighters.B = Luchador.Build("Eclipse", EspadaEclipse, 0.86)
	for name, f in fighters do
		f.Model.Parent = model
		local base, tip = f.BladeBase, f.BladeTip
		trails[name] = Efectos.SwordTrail(f.SwordHandle, base + (tip - base) * 0.2, tip, if name == "A" then COLOR_A else COLOR_B)
	end
	keys.A = prepare(C.A)
	keys.B = prepare(C.B)
	Pelea.AfinarChoques()
	model.Parent = workspace
	scene = model
	Pelea.PoseAt(0)
	return model
end

function Pelea.PoseAt(t: number, dt: number?)
	for name, f in fighters do
		Luchador.Apply(f, sample(keys[name], t), dt)
	end
end

----------------------------------------------------------------------
-- Punto donde se cruzan las dos hojas (lo más cerca que están)
----------------------------------------------------------------------
local function closestSegments(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3): (Vector3, Vector3, number, number)
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	local s, t
	local c = d1:Dot(r)
	local b = d1:Dot(d2)
	local denom = a * e - b * b
	s = if denom > 1e-6 then math.clamp((b * f - c * e) / denom, 0, 1) else 0
	t = (b * s + f) / e
	if t < 0 then
		t = 0
		s = math.clamp(-c / a, 0, 1)
	elseif t > 1 then
		t = 1
		s = math.clamp((b - c) / a, 0, 1)
	end
	return p1 + d1 * s, p2 + d2 * t, s, t
end

----------------------------------------------------------------------
-- Afinar choques: en cada fotograma clave de choque, mueve un poco hombro, codo y muñeca
-- de los dos para que las hojas se toquen de verdad (más o menos por la mitad de la hoja)
----------------------------------------------------------------------
local TUNE = { { "RS", 1 }, { "RS", 2 }, { "RE", 1 }, { "RW", 1 }, { "RW", 2 } }

local function keyAt(list: { Key }, t: number): Key?
	for _, k in list do
		if math.abs(k.t - t) < 1e-3 then
			return k
		end
	end
	return nil
end

local function bladeOf(f: Luchador.Fighter, k: Key): (Vector3, Vector3)
	local cf = Luchador.SwordCF({ Pos = Vector3.new(k.x, k.h, k.z), Yaw = k.yaw, Pose = k.pose, FootL = k.feetL, FootR = k.feetR })
	return cf:PointToWorldSpace(f.BladeBase), cf:PointToWorldSpace(f.BladeTip)
end

local function clashCost(ka: Key, kb: Key): number
	local a0, a1 = bladeOf(fighters.A, ka)
	local b0, b1 = bladeOf(fighters.B, kb)
	local pa, pb, s, t = closestSegments(a0, a1, b0, b1)
	local cost = (pa - pb).Magnitude
	for _, u in { s, t } do
		cost += 2 * math.max(0, 0.3 - u) + 2 * math.max(0, u - 0.8)
	end
	return cost
end

function Pelea.AfinarChoques()
	for _, ev in C.Eventos do
		if ev.tipo == "choque" and not ev.solo then
			local ka, kb = keyAt(keys.A, ev.t), keyAt(keys.B, ev.t)
			if ka and kb then
				-- cada fotograma tiene su propia copia de la pose
				for _, k in { ka, kb } do
					local copy = {}
					for j, v in k.pose do
						copy[j] = { v[1], v[2], v[3] }
					end
					k.pose = copy
				end
				local best = clashCost(ka, kb)
				for _ = 1, 4 do
					for _, k in { ka, kb } do
						for _, param in TUNE do
							local v = k.pose[param[1]]
							for _, step in { 20, 10, 5, 2 } do
								for _, sign in { 1, -1 } do
									local old = v[param[2]]
									v[param[2]] = old + step * sign
									local c = clashCost(ka, kb)
									if c < best - 1e-4 then
										best = c
									else
										v[param[2]] = old
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

local function bladeContact(): (Vector3, number, Vector3)
	local a0, a1 = Luchador.Blade(fighters.A)
	local b0, b1 = Luchador.Blade(fighters.B)
	local pa, pb = closestSegments(a0, a1, b0, b1)
	local normal = (a1 - a0):Cross(b1 - b0)
	if normal.Magnitude < 1e-3 then
		normal = Vector3.zAxis
	end
	return (pa + pb) / 2, (pa - pb).Magnitude, normal.Unit
end

function Pelea.Report(): string
	local lines = {}
	for _, ev in C.Eventos do
		if ev.tipo == "choque" and not ev.solo then
			Pelea.PoseAt(ev.t)
			local pos, dist = bladeContact()
			table.insert(lines, string.format("t=%.2f dist=%.2f en (%.1f, %.1f, %.1f)", ev.t, dist, pos.X, pos.Y, pos.Z))
		end
	end
	return table.concat(lines, "\n")
end

----------------------------------------------------------------------
-- Cámara
----------------------------------------------------------------------
local function midpoint(): Vector3
	local a = (fighters.A.Bones.Pelvis :: BasePart).Position
	local b = (fighters.B.Bones.Pelvis :: BasePart).Position
	return Vector3.new((a.X + b.X) / 2, 0, (a.Z + b.Z) / 2)
end

local function cameraAt(t: number): (Vector3, Vector3, number)
	local list = C.Camara
	local i = 1
	while i < #list and list[i + 1].t <= t do
		i += 1
	end
	local a, b = list[i], list[math.min(i + 1, #list)]
	local alpha = 0
	if b ~= a and b.t > a.t then
		alpha = ease("inout", math.clamp((t - a.t) / (b.t - a.t), 0, 1))
	end
	local function v(x: { number }): Vector3
		return Vector3.new(x[1], x[2], x[3])
	end
	local pos = v(a.pos):Lerp(v(b.pos), alpha)
	local look = v(a.mira):Lerp(v(b.mira), alpha)
	return pos, look, a.fov + (b.fov - a.fov) * alpha
end

-- Cámara del guion en el instante t, en coordenadas del mundo (para capturas)
function Pelea.CameraAt(t: number): (Vector3, Vector3)
	Pelea.PoseAt(t)
	local mid = midpoint()
	local pos, look = cameraAt(t)
	return mid + pos, mid + look
end

local function speedAt(t: number): number
	for _, s in C.Lento do
		if t >= s.t0 and t < s.t1 then
			return s.vel
		end
	end
	return 1
end

----------------------------------------------------------------------
-- Interfaz de cine: franjas negras, título y destello blanco
----------------------------------------------------------------------
local function buildGui(): (ScreenGui, TextLabel, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Cine"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	for _, top in { true, false } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.Size = UDim2.fromScale(1, 0.1)
		bar.Position = if top then UDim2.fromScale(0, 0) else UDim2.fromScale(0, 0.9)
		bar.ZIndex = 5
		bar.Parent = gui
	end
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.14)
	title.Position = UDim2.fromScale(0, 0.72)
	title.Font = Enum.Font.Michroma
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.TextTransparency = 1
	title.TextStrokeColor3 = Color3.new(0, 0, 0)
	title.ZIndex = 6
	title.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, COLOR_A),
		ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, COLOR_B),
	})
	grad.Parent = title
	local white = Instance.new("Frame")
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BackgroundTransparency = 1
	white.BorderSizePixel = 0
	white.Size = UDim2.fromScale(1, 1)
	white.ZIndex = 4
	white.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, title, white
end

----------------------------------------------------------------------
-- Reproducir
----------------------------------------------------------------------
function Pelea.Play(onFinished: (() -> ())?)
	assert(scene, "Llama antes a Pelea.Setup()")
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local gui, title, white = buildGui()
	local fired: { [number]: boolean } = {}
	local stopCharge: { [string]: () -> () } = {}
	local shake = 0
	local whiteAmt = 0
	local titleUntil = -1
	local t = 0
	local lastTips: { [string]: Vector3 } = {}
	local conn: RBXScriptConnection

	local function fire(ev: any)
		local s = scene :: Model
		if ev.tipo == "choque" then
			local pos, _, normal = bladeContact()
			if ev.solo then
				local base, tip = Luchador.Blade(fighters[ev.solo])
				pos = base:Lerp(tip, 0.6)
			end
			Efectos.Clash(pos, normal, COLOR_A, COLOR_B, ev.tam or 1, s)
		elseif ev.tipo == "polvo" then
			local pelvis = (fighters[ev.quien].Bones.Pelvis :: BasePart).Position
			Efectos.Dust(pelvis, 1, s)
		elseif ev.tipo == "carga" then
			stopCharge[ev.quien] = Efectos.Charge(fighters[ev.quien].Sword, if ev.quien == "A" then COLOR_A else COLOR_B, s)
		elseif ev.tipo == "fincarga" then
			local stop = stopCharge[ev.quien]
			if stop then
				stop()
			end
		elseif ev.tipo == "onda" then
			local _, tipB = Luchador.Blade(fighters.B)
			local baseA, tipA = Luchador.Blade(fighters.A)
			local hit = baseA:Lerp(tipA, 0.6)
			Efectos.Wave(Vector3.new(tipB.X, hit.Y, tipB.Z), hit, COLOR_B, ev.dur, s)
		elseif ev.tipo == "temblor" then
			shake = math.max(shake, ev.fuerza)
		elseif ev.tipo == "blanco" then
			whiteAmt = math.max(whiteAmt, ev.fuerza)
		elseif ev.tipo == "titulo" then
			title.Text = ev.texto
			titleUntil = t + ev.dur
		end
	end

	conn = RunService.RenderStepped:Connect(function(realDt)
		local dt = math.min(realDt, 1 / 20) * speedAt(t)
		local prevT = t
		t += dt
		Pelea.PoseAt(t, dt)
		for i, ev in C.Eventos do
			if not fired[i] and ev.t <= t and ev.t > prevT - 1e-6 then
				fired[i] = true
				fire(ev)
			end
		end
		-- estelas solo cuando la punta va rápida
		for name, f in fighters do
			local _, tip = Luchador.Blade(f)
			local last = lastTips[name]
			if last and dt > 0 then
				local speed = (tip - last).Magnitude / dt
				trails[name].Enabled = speed > 16
			end
			lastTips[name] = tip
		end
		-- cámara
		local mid = midpoint()
		local pos, look, fov = cameraAt(t)
		local offset = Vector3.zero
		if shake > 0.01 then
			offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake * 0.6
			shake *= math.exp(-realDt * 7)
		end
		camera.CFrame = CFrame.lookAt(mid + pos + offset, mid + look)
		camera.FieldOfView = fov
		-- destello y título
		white.BackgroundTransparency = 1 - whiteAmt
		whiteAmt *= math.exp(-realDt * 6)
		local titleAlpha = if t < titleUntil then math.clamp((titleUntil - t) / 0.4, 0, 1) else 0
		title.TextTransparency = 1 - titleAlpha
		title.TextStrokeTransparency = 1 - titleAlpha * 0.6
		if t >= C.Duracion then
			conn:Disconnect()
			for _, stop in stopCharge do
				stop()
			end
			gui:Destroy()
			if onFinished then
				onFinished()
			end
		end
	end)
end

return Pelea
