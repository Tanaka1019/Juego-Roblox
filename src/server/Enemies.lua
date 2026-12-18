-- Enemies: crea, mueve y hace atacar a los enemigos.
-- Los enemigos son piezas ancladas que el servidor mueve cada frame
-- (más fiable que usar Humanoids para monstruos sencillos).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Quests = require(script.Parent.Quests)
local Stats = require(script.Parent.Stats)
local Party = require(script.Parent.Party)
local Achievements = require(script.Parent.Achievements)

local Enemies = {}

export type Enemy = {
	Kind: string,
	Def: any,
	Model: Model,
	Root: BasePart,
	Bar: Frame,
	Health: number,
	MaxHealth: number,
	Home: Vector3,
	SpawnGroup: any,
	Position: Vector3,
	Facing: Vector3,
	GroundOffset: number,
	HitRadius: number,
	Target: Player?,
	LastAttack: number,
	AttackAnim: number,
	LastSpecial: number,
	Damagers: { [Player]: number },
	WanderTo: Vector3?,
	NextWander: number,
	Dead: boolean,
	Moving: boolean,
	Busy: boolean,
	StunUntil: number,
	Elite: boolean,
}

local alive: { Enemy } = {}
local folder: Folder
local rng = Random.new()

local LEASH = 75 -- distancia máxima que se alejan de su sitio
local CREDIT_TIME = 30 -- segundos que dura el "he ayudado a matarlo"

----------------------------------------------------------------------
-- Construcción de modelos
----------------------------------------------------------------------
local function weldPart(root: BasePart, props: { [string]: any }, offset: CFrame, attachTo: BasePart?, anim: string?): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" and k ~= "Mesh" and k ~= "Pivot" then
			(p :: any)[k] = v
		end
	end
	p.CFrame = root.CFrame * offset
	-- Weld (y no WeldConstraint) para que el cliente pueda animar la unión
	local base = attachTo or root
	local weld = Instance.new("Weld")
	weld.Name = "Union"
	weld.Part0 = base
	weld.Part1 = p
	weld.C0 = base.CFrame:Inverse() * p.CFrame
	weld.Parent = p
	if props.Mesh then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = props.Mesh
		mesh.Parent = p
	end
	if anim then
		p:SetAttribute("Anim", anim)
		-- punto de giro (por defecto, la parte de arriba de la pieza)
		p:SetAttribute("Pivot", props.Pivot or Vector3.new(0, p.Size.Y / 2, 0))
	end
	p.Parent = root.Parent
	return p
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
end

local function addParticles(part: BasePart, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	for k, v in props do
		(emitter :: any)[k] = v
	end
	emitter.Parent = part
	return emitter
end

-- Cada constructor devuelve: altura del centro sobre el suelo y radio de golpe
local Builders = {}

function Builders.Slime(root: BasePart, big: boolean): (number, number)
	local s = big and 6 or 3
	local color = big and Color3.fromRGB(40, 190, 110) or Color3.fromRGB(120, 235, 120)
	local dark = big and Color3.fromRGB(20, 110, 60) or Color3.fromRGB(60, 150, 60)
	root.Size = Vector3.new(s, s, s)
	local body = weldPart(root, { Name = "Cuerpo", Size = Vector3.new(s * 1.1, s, s * 1.1), Mesh = Enum.MeshType.Sphere, Color = color, Material = Enum.Material.Glass, Transparency = 0.35, Reflectance = 0.1 }, CFrame.new(), nil, "Squash")
	weldPart(root, { Name = "Nucleo", Size = Vector3.one * s * 0.45, Mesh = Enum.MeshType.Sphere, Color = dark, Material = Enum.Material.SmoothPlastic }, CFrame.new(0, -s * 0.1, 0.1 * s), body)
	weldPart(root, { Name = "Brillo", Size = Vector3.new(s * 0.25, s * 0.12, s * 0.25), Mesh = Enum.MeshType.Sphere, Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Transparency = 0.4 }, CFrame.new(-s * 0.22, s * 0.36, -s * 0.2), body)
	for _, x in { -0.2, 0.2 } do
		local eye = weldPart(root, { Name = "Ojo", Size = Vector3.one * s * 0.2, Mesh = Enum.MeshType.Sphere, Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic }, CFrame.new(x * s, s * 0.12, -s * 0.46), body)
		weldPart(root, { Name = "Pupila", Size = Vector3.one * s * 0.11, Mesh = Enum.MeshType.Sphere, Color = Color3.fromRGB(15, 15, 20) }, CFrame.new(x * s, s * 0.11, -s * 0.54), eye)
		weldPart(root, { Name = "Reflejo", Size = Vector3.one * s * 0.04, Mesh = Enum.MeshType.Sphere, Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon }, CFrame.new(x * s + s * 0.03, s * 0.15, -s * 0.585), eye)
	end
	weldPart(root, { Name = "Boca", Size = Vector3.new(s * 0.18, s * 0.06, s * 0.05), Color = Color3.fromRGB(30, 60, 30) }, CFrame.new(0, -s * 0.04, -s * 0.53), body)
	addParticles(body, {
		Color = ColorSequence.new(color),
		Size = NumberSequence.new(s * 0.08, 0),
		Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(0.6, 1),
		Rate = 3,
		Speed = NumberRange.new(0),
		Acceleration = Vector3.new(0, -8, 0),
		LightEmission = 0.3,
	})
	if big then
		local crown = weldPart(root, { Name = "Corona", Size = Vector3.new(2.6, 0.8, 2.6), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Metal, Reflectance = 0.3 }, CFrame.new(0, s * 0.5 + 0.2, 0), body)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			weldPart(root, { ClassName = "WedgePart", Name = "Pico", Size = Vector3.new(0.4, 1.2, 0.8), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Metal, Reflectance = 0.3 }, CFrame.new(math.cos(a) * 1.05, s * 0.5 + 1.2, math.sin(a) * 1.05) * CFrame.Angles(0, -a + math.pi / 2, 0), crown)
			weldPart(root, { Name = "Gema", Size = Vector3.new(0.35, 0.35, 0.35), Color = Color3.fromRGB(255, 50, 90), Material = Enum.Material.Neon }, CFrame.new(math.cos(a) * 1.32, s * 0.5 + 0.2, math.sin(a) * 1.32), crown)
		end
		addLight(crown, Color3.fromRGB(255, 220, 120), 14, 1)
	end
	return s / 2, s / 2
end

function Builders.Lobo(root: BasePart): (number, number)
	local fur = Color3.fromRGB(78, 80, 92)
	local dark = Color3.fromRGB(42, 42, 52)
	local light = Color3.fromRGB(150, 150, 160)
	local eyeColor = Color3.fromRGB(255, 80, 50)
	local SPH = Enum.MeshType.Sphere
	local FAB = Enum.Material.Fabric
	root.Size = Vector3.new(2, 2, 4.5)
	local body = weldPart(root, { Name = "Cuerpo", Size = Vector3.new(1.9, 1.8, 4.2), Mesh = SPH, Color = fur, Material = FAB }, CFrame.new(0, 0, 0.2))
	weldPart(root, { Name = "Pecho", Size = Vector3.new(2.2, 2.3, 2.2), Mesh = SPH, Color = fur, Material = FAB }, CFrame.new(0, 0.2, -1.4), body)
	weldPart(root, { Name = "Vientre", Size = Vector3.new(1.4, 0.9, 3), Mesh = SPH, Color = light, Material = FAB }, CFrame.new(0, -0.55, -0.4), body)
	for _, x in { -1, 1 } do
		weldPart(root, { Name = "Anca", Size = Vector3.new(0.9, 1.6, 1.5), Mesh = SPH, Color = fur, Material = FAB }, CFrame.new(x * 0.62, -0.15, 1.5), body)
	end
	-- pelo erizado: lomo y collar alrededor del cuello
	for i = 0, 6 do
		weldPart(root, { ClassName = "WedgePart", Name = "Pelo", Size = Vector3.new(0.4, 0.55 - i * 0.04, 0.8), Color = dark, Material = FAB }, CFrame.new(0, 1.05 - i * 0.05, -1.8 + i * 0.55) * CFrame.Angles(math.rad(-10), math.pi, 0), body)
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		weldPart(root, { ClassName = "WedgePart", Name = "Melena", Size = Vector3.new(0.5, 0.5, 0.9), Color = i % 2 == 0 and dark or fur, Material = FAB }, CFrame.new(0, 0.5, -2.2) * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.05, 0) * CFrame.Angles(math.rad(-15), math.pi, 0), body)
	end
	local head = weldPart(root, { Name = "Cabeza", Size = Vector3.new(1.55, 1.45, 1.6), Mesh = SPH, Color = fur, Material = FAB, Pivot = Vector3.new(0, -0.3, 0.8) }, CFrame.new(0, 0.85, -2.85), body, "Head")
	weldPart(root, { Name = "Hocico", Size = Vector3.new(0.78, 0.6, 1.3), Color = fur, Material = FAB }, CFrame.new(0, 0.5, -3.95), head)
	weldPart(root, { ClassName = "WedgePart", Name = "Frente", Size = Vector3.new(0.78, 0.4, 1.3), Color = dark, Material = FAB }, CFrame.new(0, 1, -3.95), head)
	weldPart(root, { Name = "Nariz", Size = Vector3.new(0.34, 0.26, 0.26), Mesh = SPH, Color = Color3.fromRGB(15, 15, 18) }, CFrame.new(0, 0.82, -4.62), head)
	weldPart(root, { Name = "Mandibula", Size = Vector3.new(0.66, 0.22, 1.1), Color = dark, Material = FAB }, CFrame.new(0, 0.1, -3.9), head)
	for _, x in { -0.25, 0.25 } do
		weldPart(root, { ClassName = "WedgePart", Name = "Colmillo", Size = Vector3.new(0.1, 0.28, 0.1), Color = Color3.fromRGB(240, 236, 220) }, CFrame.new(x, 0.12, -4.4) * CFrame.Angles(math.pi, 0, 0), head)
	end
	for _, x in { -1, 1 } do
		weldPart(root, { ClassName = "WedgePart", Name = "Oreja", Size = Vector3.new(0.32, 0.85, 0.45), Color = dark, Material = FAB }, CFrame.new(x * 0.45, 1.85, -2.55) * CFrame.Angles(0, 0, math.rad(-x * 12)), head)
		weldPart(root, { ClassName = "WedgePart", Name = "Mejilla", Size = Vector3.new(0.4, 0.5, 0.7), Color = light, Material = FAB }, CFrame.new(x * 0.72, 0.5, -2.7) * CFrame.Angles(0, x * math.rad(-90), 0), head)
		local eye = weldPart(root, { Name = "Ojo", Size = Vector3.new(0.3, 0.14, 0.1), Color = eyeColor, Material = Enum.Material.Neon }, CFrame.new(x * 0.33, 1.08, -3.58) * CFrame.Angles(0, 0, math.rad(x * 15)), head)
		if x > 0 then
			addLight(eye, eyeColor, 6, 1.5)
		end
	end
	for _, leg in { { -0.6, -1.5, "LegA" }, { 0.6, -1.5, "LegB" }, { -0.62, 1.6, "LegB" }, { 0.62, 1.6, "LegA" } } do
		local l = weldPart(root, { Name = "Pata", Size = Vector3.new(0.55, 2.0, 0.6), Mesh = SPH, Color = fur, Material = FAB }, CFrame.new(leg[1], -1.45, leg[2]), body, leg[3])
		weldPart(root, { Name = "Zarpa", Size = Vector3.new(0.6, 0.3, 0.8), Mesh = SPH, Color = dark, Material = FAB }, CFrame.new(leg[1], -2.28, leg[2] - 0.12), l)
	end
	local tail = weldPart(root, { Name = "Cola", Size = Vector3.new(0.6, 0.6, 2), Mesh = SPH, Color = fur, Material = FAB, Pivot = Vector3.new(0, 0, -1) }, CFrame.new(0, 0.55, 3) * CFrame.Angles(math.rad(35), 0, 0), body, "Tail")
	weldPart(root, { Name = "PuntaCola", Size = Vector3.new(0.45, 0.45, 0.9), Mesh = SPH, Color = light, Material = FAB }, CFrame.new(0, 1.15, 3.85) * CFrame.Angles(math.rad(35), 0, 0), tail)
	return 2.4, 2.4
end

function Builders.Esqueleto(root: BasePart): (number, number)
	local bone = Color3.fromRGB(226, 218, 194)
	local boneDark = Color3.fromRGB(168, 156, 128)
	local iron = Color3.fromRGB(72, 74, 84)
	local eyeColor = Color3.fromRGB(170, 90, 255)
	local SPH = Enum.MeshType.Sphere
	local CORRODED = Enum.Material.CorrodedMetal
	root.Size = Vector3.new(2, 2, 1)
	-- columna de vértebras redondas
	local torso = weldPart(root, { Name = "Columna", Size = Vector3.new(0.34, 2.3, 0.34), Mesh = SPH, Color = boneDark }, CFrame.new(0, 0, 0.25))
	for i = 0, 6 do
		weldPart(root, { Name = "Vertebra", Size = Vector3.new(0.42, 0.24, 0.42), Mesh = SPH, Color = bone }, CFrame.new(0, 1.05 - i * 0.36, 0.3), torso)
	end
	-- caja torácica: costillas curvas hechas de anillos aplastados, más estrechas abajo
	for i = 0, 4 do
		local w = 1.95 - i * 0.18
		local d = 1.15 - i * 0.07
		weldPart(root, { Name = "Costilla", Size = Vector3.new(w, 0.16, d), Mesh = SPH, Color = bone }, CFrame.new(0, 0.95 - i * 0.33, 0.05) * CFrame.Angles(math.rad(-8), 0, 0), torso)
		-- hueco oscuro dentro de cada costilla para que se vea el aro
		weldPart(root, { Name = "HuecoCostilla", Size = Vector3.new(w - 0.35, 0.17, d - 0.3), Mesh = SPH, Color = Color3.fromRGB(28, 22, 32) }, CFrame.new(0, 0.95 - i * 0.33, 0.05) * CFrame.Angles(math.rad(-8), 0, 0), torso)
	end
	weldPart(root, { Name = "Esternon", Size = Vector3.new(0.26, 1.3, 0.16), Mesh = SPH, Color = bone }, CFrame.new(0, 0.45, -0.5), torso)
	for _, x in { -1, 1 } do
		weldPart(root, { Name = "Clavicula", Size = Vector3.new(1.1, 0.18, 0.18), Mesh = SPH, Color = bone }, CFrame.new(x * 0.55, 1.18, -0.15) * CFrame.Angles(0, 0, math.rad(x * 8)), torso)
	end
	weldPart(root, { Name = "Pelvis", Size = Vector3.new(1.5, 0.6, 0.85), Mesh = SPH, Color = bone }, CFrame.new(0, -1.2, 0.05), torso)
	weldPart(root, { Name = "HuecoPelvis", Size = Vector3.new(0.7, 0.62, 0.45), Mesh = SPH, Color = Color3.fromRGB(28, 22, 32) }, CFrame.new(0, -1.25, -0.05), torso)
	-- cinturón con faldón de hierro
	weldPart(root, { Name = "Cinturon", Size = Vector3.new(1.65, 0.22, 1.0), Mesh = SPH, Color = Color3.fromRGB(70, 46, 34), Material = Enum.Material.Leather }, CFrame.new(0, -0.95, 0.05), torso)
	for i = -2, 2 do
		weldPart(root, { ClassName = "WedgePart", Name = "Faldon", Size = Vector3.new(0.3, 0.8, 0.12), Color = iron, Material = CORRODED }, CFrame.new(i * 0.32, -1.45, -0.48) * CFrame.Angles(math.rad(180), 0, 0), torso)
	end

	-- cráneo redondeado con mandíbula, pómulos y cuencas hundidas
	local head = weldPart(root, { Name = "Craneo", Size = Vector3.new(1.25, 1.3, 1.4), Mesh = SPH, Color = bone, Pivot = Vector3.new(0, -0.65, 0) }, CFrame.new(0, 1.9, 0), torso, "Head")
	weldPart(root, { Name = "Cara", Size = Vector3.new(1.0, 0.8, 0.5), Mesh = SPH, Color = bone }, CFrame.new(0, 1.75, -0.52), head)
	weldPart(root, { Name = "Mandibula", Size = Vector3.new(0.95, 0.4, 0.8), Mesh = SPH, Color = boneDark }, CFrame.new(0, 1.28, -0.3), head)
	for i = -2, 2 do
		weldPart(root, { Name = "Diente", Size = Vector3.new(0.1, 0.14, 0.08), Color = Color3.fromRGB(240, 234, 214) }, CFrame.new(i * 0.13, 1.45, -0.72), head)
	end
	weldPart(root, { Name = "Nariz", Size = Vector3.new(0.18, 0.22, 0.1), Mesh = SPH, Color = Color3.fromRGB(28, 22, 32) }, CFrame.new(0, 1.68, -0.78), head)
	for _, x in { -0.27, 0.27 } do
		weldPart(root, { Name = "Pomulo", Size = Vector3.new(0.4, 0.25, 0.4), Mesh = SPH, Color = bone }, CFrame.new(x * 1.6, 1.72, -0.5), head)
		weldPart(root, { Name = "Cuenca", Size = Vector3.new(0.38, 0.36, 0.2), Mesh = SPH, Color = Color3.fromRGB(20, 15, 25) }, CFrame.new(x, 1.95, -0.66), head)
		local eye = weldPart(root, { Name = "Ojo", Size = Vector3.new(0.16, 0.16, 0.16), Mesh = SPH, Color = eyeColor, Material = Enum.Material.Neon }, CFrame.new(x, 1.95, -0.72), head)
		if x > 0 then
			addLight(eye, eyeColor, 8, 2)
		end
	end
	-- yelmo abombado con cresta y cuernos curvos de dos tramos
	weldPart(root, { Name = "Casco", Size = Vector3.new(1.45, 0.85, 1.55), Mesh = SPH, Color = iron, Material = CORRODED }, CFrame.new(0, 2.38, 0.02), head)
	weldPart(root, { Name = "Borde", Size = Vector3.new(1.5, 0.14, 1.6), Mesh = SPH, Color = Color3.fromRGB(52, 54, 62), Material = CORRODED }, CFrame.new(0, 2.2, 0.02), head)
	weldPart(root, { Name = "Cresta", Size = Vector3.new(0.12, 0.35, 1.3), Mesh = SPH, Color = Color3.fromRGB(110, 40, 50), Material = Enum.Material.Fabric }, CFrame.new(0, 2.8, 0.05), head)
	for _, x in { -1, 1 } do
		weldPart(root, { Name = "Cuerno", Size = Vector3.new(0.3, 0.8, 0.3), Mesh = SPH, Color = boneDark }, CFrame.new(x * 0.82, 2.55, 0) * CFrame.Angles(0, 0, math.rad(-x * 55)), head)
		weldPart(root, { Name = "PuntaCuerno", Size = Vector3.new(0.2, 0.7, 0.2), Mesh = SPH, Color = bone }, CFrame.new(x * 1.15, 3.0, -0.05) * CFrame.Angles(math.rad(-10), 0, math.rad(-x * 15)), head)
	end

	-- capa rasgada con jirones
	local cape = weldPart(root, { Name = "Capa", Size = Vector3.new(1.8, 2.8, 0.1), Color = Color3.fromRGB(70, 30, 90), Material = Enum.Material.Fabric, Pivot = Vector3.new(0, 1.4, 0) }, CFrame.new(0, -0.3, 0.6) * CFrame.Angles(math.rad(8), 0, 0), torso, "Cape")
	for i = -2, 2 do
		weldPart(root, { ClassName = "WedgePart", Name = "Jiron", Size = Vector3.new(0.1, 0.5 + (i % 2) * 0.35, 0.34), Color = Color3.fromRGB(62, 26, 80), Material = Enum.Material.Fabric }, CFrame.new(i * 0.36, -1.95 - (i % 2) * 0.15, 0.78) * CFrame.Angles(math.rad(180 + 8), math.rad(90), 0), cape)
	end
	weldPart(root, { Name = "CuelloCapa", Size = Vector3.new(1.9, 0.35, 0.8), Mesh = SPH, Color = Color3.fromRGB(58, 24, 74), Material = Enum.Material.Fabric }, CFrame.new(0, 1.22, 0.3), torso)

	-- piernas: fémur y tibia redondos con rodilla
	for _, leg in { { -0.45, "LegA" }, { 0.45, "LegB" } } do
		local x = leg[1]
		local l = weldPart(root, { Name = "Pierna", Size = Vector3.new(0.3, 1.3, 0.3), Mesh = SPH, Color = bone }, CFrame.new(x, -1.95, 0), torso, leg[2])
		weldPart(root, { Name = "Rodilla", Size = Vector3.new(0.36, 0.36, 0.36), Mesh = SPH, Color = boneDark }, CFrame.new(x, -2.6, -0.05), l)
		weldPart(root, { Name = "Tibia", Size = Vector3.new(0.26, 1.25, 0.26), Mesh = SPH, Color = bone }, CFrame.new(x, -3.2, 0), l)
		weldPart(root, { Name = "Greba", Size = Vector3.new(0.42, 0.6, 0.42), Mesh = SPH, Color = iron, Material = CORRODED }, CFrame.new(x, -3.05, -0.05), l)
		weldPart(root, { Name = "Pie", Size = Vector3.new(0.45, 0.25, 0.85), Mesh = SPH, Color = boneDark }, CFrame.new(x, -3.75, -0.15), l)
	end

	-- brazo del escudo
	local armL = weldPart(root, { Name = "BrazoI", Size = Vector3.new(0.28, 1.2, 0.28), Mesh = SPH, Color = bone }, CFrame.new(-1.2, 0.4, 0), torso, "ArmB")
	weldPart(root, { Name = "Codo", Size = Vector3.new(0.32, 0.32, 0.32), Mesh = SPH, Color = boneDark }, CFrame.new(-1.2, -0.2, 0), armL)
	weldPart(root, { Name = "Antebrazo", Size = Vector3.new(0.24, 1.1, 0.24), Mesh = SPH, Color = bone }, CFrame.new(-1.2, -0.75, 0), armL)
	weldPart(root, { Name = "Hombrera", Size = Vector3.new(0.95, 0.55, 0.95), Mesh = SPH, Color = iron, Material = CORRODED }, CFrame.new(-1.25, 1.0, 0), armL)
	weldPart(root, { Name = "Pincho", Size = Vector3.new(0.14, 0.5, 0.14), Mesh = SPH, Color = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Metal }, CFrame.new(-1.4, 1.35, 0) * CFrame.Angles(0, 0, math.rad(25)), armL)
	-- escudo redondo de madera con borde y tachón
	local shield = weldPart(root, { Name = "Escudo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 2.1, 2.1), Color = Color3.fromRGB(96, 62, 44), Material = Enum.Material.WoodPlanks }, CFrame.new(-1.55, -0.7, -0.2), armL)
	weldPart(root, { Name = "Aro", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.25, 2.25), Color = iron, Material = CORRODED }, CFrame.new(-1.52, -0.7, -0.2), shield)
	weldPart(root, { Name = "Tachon", Size = Vector3.new(0.4, 0.6, 0.6), Mesh = SPH, Color = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Metal }, CFrame.new(-1.7, -0.7, -0.2), shield)

	-- brazo de la espada
	local armR = weldPart(root, { Name = "BrazoD", Size = Vector3.new(0.28, 1.2, 0.28), Mesh = SPH, Color = bone }, CFrame.new(1.2, 0.4, 0), torso, "ArmAttack")
	weldPart(root, { Name = "Codo", Size = Vector3.new(0.32, 0.32, 0.32), Mesh = SPH, Color = boneDark }, CFrame.new(1.2, -0.2, 0), armR)
	weldPart(root, { Name = "Antebrazo", Size = Vector3.new(0.24, 1.1, 0.24), Mesh = SPH, Color = bone }, CFrame.new(1.2, -0.75, 0), armR)
	weldPart(root, { Name = "Mano", Size = Vector3.new(0.34, 0.34, 0.34), Mesh = SPH, Color = boneDark }, CFrame.new(1.2, -1.15, 0), armR)
	weldPart(root, { Name = "Hombrera", Size = Vector3.new(0.95, 0.55, 0.95), Mesh = SPH, Color = iron, Material = CORRODED }, CFrame.new(1.25, 1.0, 0), armR)
	weldPart(root, { Name = "Pincho", Size = Vector3.new(0.14, 0.5, 0.14), Mesh = SPH, Color = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Metal }, CFrame.new(1.4, 1.35, 0) * CFrame.Angles(0, 0, math.rad(-25)), armR)
	-- espada oxidada con punta, guarda curva y pomo
	local sword = weldPart(root, { Name = "Espada", Size = Vector3.new(0.12, 0.42, 3.0), Color = Color3.fromRGB(124, 128, 138), Material = CORRODED }, CFrame.new(1.2, -1.15, -1.75), armR)
	weldPart(root, { ClassName = "WedgePart", Name = "Punta", Size = Vector3.new(0.12, 0.42, 0.6), Color = Color3.fromRGB(124, 128, 138), Material = CORRODED }, CFrame.new(1.2, -1.15, -3.55) * CFrame.Angles(0, 0, 0), sword)
	weldPart(root, { Name = "Guarda", Size = Vector3.new(0.2, 1.1, 0.22), Mesh = SPH, Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal }, CFrame.new(1.2, -1.15, -0.2), sword)
	weldPart(root, { Name = "Pomo", Size = Vector3.new(0.24, 0.24, 0.24), Mesh = SPH, Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal }, CFrame.new(1.2, -1.15, 0.35), sword)
	addParticles(torso, {
		Color = ColorSequence.new(Color3.fromRGB(120, 60, 200)),
		Size = NumberSequence.new(1.2, 2.5),
		Transparency = NumberSequence.new(0.7, 1),
		Lifetime = NumberRange.new(1, 1.6),
		Rate = 6,
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.5,
	})
	return 3.85, 1.6
end

function Builders.Jabali(root: BasePart): (number, number)
	local fur = Color3.fromRGB(104, 72, 50)
	local dark = Color3.fromRGB(58, 40, 28)
	local tusk = Color3.fromRGB(240, 232, 210)
	local SPH = Enum.MeshType.Sphere
	local FAB = Enum.Material.Fabric
	root.Size = Vector3.new(2.4, 2.2, 4)
	local body = weldPart(root, { Name = "Cuerpo", Size = Vector3.new(2.4, 2.2, 4), Mesh = SPH, Color = fur, Material = FAB }, CFrame.new(0, 0, 0.2))
	weldPart(root, { Name = "Joroba", Size = Vector3.new(2.5, 2.6, 2.2), Mesh = SPH, Color = fur:Lerp(dark, 0.3), Material = FAB }, CFrame.new(0, 0.35, -1), body)
	-- cerdas del lomo
	for i = 0, 8 do
		for _, x in { -0.18, 0.18 } do
			weldPart(root, { ClassName = "WedgePart", Name = "Cerda", Size = Vector3.new(0.22, 0.5 - math.abs(i - 3) * 0.04, 0.5), Color = dark, Material = FAB }, CFrame.new(x, 1.45 - math.abs(i - 2.5) * 0.08, -1.8 + i * 0.42) * CFrame.Angles(0, math.pi, math.rad(x * 60)), body)
		end
	end
	local head = weldPart(root, { Name = "Cabeza", Size = Vector3.new(1.7, 1.6, 1.8), Mesh = SPH, Color = fur, Material = FAB, Pivot = Vector3.new(0, 0, 0.8) }, CFrame.new(0, 0.1, -2.4), body, "Head")
	weldPart(root, { Name = "Hocico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.95, 0.95), Color = fur:Lerp(Color3.fromRGB(190, 130, 120), 0.4), Material = FAB }, CFrame.new(0, -0.2, -3.35) * CFrame.Angles(0, math.rad(90), 0), head)
	weldPart(root, { Name = "Morro", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.9, 0.9), Color = Color3.fromRGB(170, 110, 105) }, CFrame.new(0, -0.2, -3.82) * CFrame.Angles(0, math.rad(90), 0), head)
	for _, x in { -1, 1 } do
		weldPart(root, { Name = "Fosa", Size = Vector3.new(0.14, 0.2, 0.05), Color = Color3.fromRGB(60, 30, 30) }, CFrame.new(x * 0.16, -0.18, -3.88), head)
		weldPart(root, { ClassName = "WedgePart", Name = "Colmillo", Size = Vector3.new(0.14, 0.6, 0.22), Color = tusk }, CFrame.new(x * 0.48, -0.15, -3.45) * CFrame.Angles(math.rad(-25), 0, math.rad(x * 15)), head)
		weldPart(root, { Name = "Ojo", Size = Vector3.new(0.18, 0.18, 0.18), Mesh = SPH, Color = Color3.fromRGB(20, 10, 10) }, CFrame.new(x * 0.5, 0.42, -3.05), head)
		weldPart(root, { ClassName = "WedgePart", Name = "Oreja", Size = Vector3.new(0.22, 0.6, 0.5), Color = dark, Material = FAB }, CFrame.new(x * 0.6, 0.95, -2.1) * CFrame.Angles(math.rad(-20), 0, math.rad(x * -25)), head)
	end
	for _, leg in { { -0.7, -1.2, "LegA" }, { 0.7, -1.2, "LegB" }, { -0.7, 1.3, "LegB" }, { 0.7, 1.3, "LegA" } } do
		local l = weldPart(root, { Name = "Pata", Size = Vector3.new(0.6, 1.5, 0.66), Mesh = SPH, Color = dark, Material = FAB }, CFrame.new(leg[1], -1.4, leg[2]), body, leg[3])
		weldPart(root, { Name = "Pezuna", Size = Vector3.new(0.6, 0.32, 0.7), Mesh = SPH, Color = Color3.fromRGB(30, 24, 20) }, CFrame.new(leg[1], -2.0, leg[2] - 0.04), l)
	end
	weldPart(root, { Name = "Cola", Size = Vector3.new(0.15, 0.15, 0.8), Color = dark, Pivot = Vector3.new(0, 0, -0.4) }, CFrame.new(0, 0.6, 2.4) * CFrame.Angles(math.rad(-30), 0, 0), body, "Tail")
	return 2.15, 2.2
end

function Builders.Golem(root: BasePart): (number, number)
	local stone = Color3.fromRGB(108, 103, 98)
	local stoneDark = Color3.fromRGB(72, 68, 66)
	local glow = Color3.fromRGB(255, 120, 30)
	local SPH = Enum.MeshType.Sphere
	local SLATE = Enum.Material.Slate
	local BASALT = Enum.Material.Basalt
	root.Size = Vector3.new(8, 9, 6)
	-- cuerpo de rocas redondeadas apiladas (sin cajas)
	local body = weldPart(root, { Name = "Cuerpo", Size = Vector3.new(8, 8.4, 6.2), Mesh = SPH, Color = stone, Material = SLATE }, CFrame.new())
	weldPart(root, { Name = "Pecho", Size = Vector3.new(10, 4.4, 7), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(0, 2.8, 0), body)
	weldPart(root, { Name = "Cintura", Size = Vector3.new(6.8, 2.6, 5.2), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(0, -3.9, 0), body)
	-- rocas sueltas incrustadas para que no sea liso
	for i = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local y = rng:NextNumber(-3, 4)
		local s = rng:NextNumber(1.2, 2.2)
		weldPart(root, { Name = "Roca", Size = Vector3.new(s * 1.3, s, s * 1.1), Mesh = SPH, Color = (i % 2 == 0 and stone or stoneDark):Lerp(Color3.fromRGB(90, 84, 78), 0.3), Material = i % 2 == 0 and SLATE or BASALT }, CFrame.new(math.cos(a) * 3.8, y, math.sin(a) * 2.8) * CFrame.Angles(0, -a, rng:NextNumber(-0.4, 0.4)), body)
	end
	-- grietas brillantes
	for _, r in { { -2.4, 0.5, 12 }, { 2.4, 0.5, -12 }, { -2.0, -2, -20 }, { 2.0, -2, 20 } } do
		weldPart(root, { Name = "Runa", Size = Vector3.new(0.35, 2.2, 0.2), Color = glow, Material = Enum.Material.Neon }, CFrame.new(r[1], r[2], -3.1) * CFrame.Angles(0, 0, math.rad(r[3])), body, "Pulse")
	end
	-- núcleo rodeado por un marco de piedra
	weldPart(root, { Name = "MarcoNucleo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 3.8, 3.8), Color = stoneDark, Material = BASALT }, CFrame.new(0, 0.6, -2.7) * CFrame.Angles(0, math.rad(90), 0), body)
	local core = weldPart(root, { Name = "Nucleo", Size = Vector3.new(2.6, 2.6, 2.6), Mesh = SPH, Color = glow, Material = Enum.Material.Neon }, CFrame.new(0, 0.6, -3.0), body, "Pulse")
	addLight(core, glow, 30, 4)
	addParticles(core, {
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20)),
		Size = NumberSequence.new(0.5, 0),
		Lifetime = NumberRange.new(1, 2),
		Rate = 25,
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, 6, 0),
		LightEmission = 1,
	})
	-- cabeza pequeña hundida entre los hombros, con ceja de roca y mandíbula
	local head = weldPart(root, { Name = "Cabeza", Size = Vector3.new(3.8, 3.2, 3.8), Mesh = SPH, Color = stone, Material = SLATE, Pivot = Vector3.new(0, -1.6, 0) }, CFrame.new(0, 6.0, -0.9), body, "Head")
	weldPart(root, { Name = "Ceja", Size = Vector3.new(4.4, 1.1, 1.6), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(0, 6.8, -2.4) * CFrame.Angles(math.rad(-10), 0, 0), head)
	weldPart(root, { Name = "Mandibula", Size = Vector3.new(3.2, 1.4, 2.2), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(0, 4.9, -1.9), head)
	for _, x in { -0.9, 0.9 } do
		weldPart(root, { Name = "Cuenca", Size = Vector3.new(1.1, 0.7, 0.4), Mesh = SPH, Color = Color3.fromRGB(25, 18, 15) }, CFrame.new(x, 6.25, -2.55), head)
		weldPart(root, { Name = "Ojo", Size = Vector3.new(0.85, 0.42, 0.3), Mesh = SPH, Color = glow, Material = Enum.Material.Neon }, CFrame.new(x, 6.25, -2.72), head)
	end
	-- cristales en los hombros
	for _, x in { -1, 1 } do
		for i = 0, 2 do
			local c = weldPart(root, { Name = "Cristal", Size = Vector3.new(0.9, 2.6 - i * 0.6, 0.9), Color = Color3.fromRGB(255, 150, 60), Material = Enum.Material.Neon, Transparency = 0.15 }, CFrame.new(x * (4.6 + i * 0.5), 5.7 + (2 - i) * 0.3, -0.5 + i * 0.9) * CFrame.Angles(math.rad(-15 + i * 15), 0, math.rad(-x * (15 + i * 12))), body)
			weldPart(root, { ClassName = "WedgePart", Name = "PuntaCristal", Size = Vector3.new(0.9, 0.8, 0.9), Color = Color3.fromRGB(255, 190, 110), Material = Enum.Material.Neon, Transparency = 0.15 }, root.CFrame:ToObjectSpace(c.CFrame * CFrame.new(0, c.Size.Y / 2 + 0.4, 0)), c)
			if i == 0 then
				addLight(c, glow, 12, 1.5)
			end
		end
	end
	-- brazos enormes: hombro de roca, brazo, antebrazo y puño redondos
	for _, arm in { { -6, "ArmA" }, { 6, "ArmB" } } do
		local x = arm[1]
		local shoulder = weldPart(root, { Name = "Hombro", Size = Vector3.new(4.4, 3.8, 4.4), Mesh = SPH, Color = stoneDark, Material = BASALT, Pivot = Vector3.new(0, 0, 0) }, CFrame.new(x, 3.6, 0), body, arm[2])
		weldPart(root, { Name = "Brazo", Size = Vector3.new(3, 4, 3), Mesh = SPH, Color = stone, Material = SLATE }, CFrame.new(x, 1.0, 0), shoulder)
		weldPart(root, { Name = "Antebrazo", Size = Vector3.new(3.4, 4.2, 3.4), Mesh = SPH, Color = stone, Material = SLATE }, CFrame.new(x, -2.3, -0.2), shoulder)
		weldPart(root, { Name = "Puno", Size = Vector3.new(4.2, 3.6, 4.2), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(x, -5.0, -0.2), shoulder)
		for j = -1, 1 do
			weldPart(root, { Name = "Nudillo", Size = Vector3.new(1.2, 1.1, 1.2), Mesh = SPH, Color = stoneDark:Lerp(stone, 0.3), Material = BASALT }, CFrame.new(x + j * 1.1, -5.2, -2.0), shoulder)
		end
		weldPart(root, { Name = "RunaBrazo", Size = Vector3.new(0.3, 3.2, 0.2), Color = glow, Material = Enum.Material.Neon }, CFrame.new(x, -1.2, -1.75), shoulder, "Pulse")
	end
	-- piernas cortas y robustas
	for _, leg in { { -2.2, "LegA" }, { 2.2, "LegB" } } do
		local l = weldPart(root, { Name = "Pierna", Size = Vector3.new(3.4, 5, 3.4), Mesh = SPH, Color = stone, Material = SLATE }, CFrame.new(leg[1], -7, 0), body, leg[2])
		weldPart(root, { Name = "Rodilla", Size = Vector3.new(2.4, 2, 2.4), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(leg[1], -6.8, -1.2), l)
		weldPart(root, { Name = "Pie", Size = Vector3.new(4, 1.6, 4.8), Mesh = SPH, Color = stoneDark, Material = BASALT }, CFrame.new(leg[1], -8.9, -0.4), l)
	end
	-- musgo y hierba creciendo encima
	for i = 1, 8 do
		weldPart(root, { Name = "Musgo", Size = Vector3.new(rng:NextNumber(1.5, 3), 0.5, rng:NextNumber(1.2, 2.5)), Mesh = SPH, Color = Color3.fromRGB(70, 125, 60), Material = Enum.Material.Grass }, CFrame.new(rng:NextNumber(-3.5, 3.5), 4.9, rng:NextNumber(-2.5, 2.5)) * CFrame.Angles(0, i, 0), body)
	end
	return 9.6, 6
end

-- Modelo quieto de un enemigo (para la vitrina de pruebas de Studio)
function Enemies.BuildDisplay(kind: string, cf: CFrame, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = kind
	local root = Instance.new("Part")
	root.Name = "HitBox"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.CFrame = cf
	root.Parent = m
	m.PrimaryPart = root
	m.Parent = parent
	local offset
	if kind == "Slime" or kind == "SlimeRey" then
		offset = Builders.Slime(root, kind == "SlimeRey")
	else
		offset = Builders[kind](root)
	end
	m:PivotTo(cf + Vector3.new(0, offset, 0))
	return m
end

----------------------------------------------------------------------
-- Barra de vida sobre el enemigo
----------------------------------------------------------------------
local function makeHealthBar(root: BasePart, def: any, offset: number): Frame
	-- estilo SAO: marcador rombo encima, nombre limpio y barra fina por segmentos
	local boss = def.Boss
	local gui = Instance.new("BillboardGui")
	gui.Name = "Vida"
	gui.Size = boss and UDim2.fromOffset(300, 70) or UDim2.fromOffset(170, 52)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offset + 2.4, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = boss and 200 or 70
	gui.Parent = root

	local cursor = Instance.new("TextLabel")
	cursor.Name = "Marcador"
	cursor.Size = UDim2.new(1, 0, 0.32, 0)
	cursor.BackgroundTransparency = 1
	cursor.Text = "◆"
	cursor.TextScaled = true
	cursor.Font = Enum.Font.GothamBold
	cursor.TextColor3 = boss and Color3.fromRGB(255, 70, 50) or (def.Elite and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(235, 60, 70))
	cursor.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	cursor.TextStrokeTransparency = 0.4
	cursor.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0.3, 0)
	label.Position = UDim2.fromScale(0, 0.34)
	label.BackgroundTransparency = 1
	label.Text = string.format("%s   <font size=\"%d\" color=\"#D0D4DC\">Lv %d</font>", def.Name, boss and 14 or 11, def.Level)
	label.RichText = true
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = def.Elite and Color3.fromRGB(255, 215, 90) or Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.fromRGB(20, 22, 28)
	label.TextStrokeTransparency = 0.25
	label.Parent = gui

	local back = Instance.new("Frame")
	back.Name = "Fondo"
	back.Size = UDim2.new(1, 0, 0.17, 0)
	back.Position = UDim2.fromScale(0, 0.7)
	back.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	back.BackgroundTransparency = 0.15
	back.BorderSizePixel = 0
	back.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Color = def.Elite and Color3.fromRGB(255, 210, 90) or Color3.fromRGB(240, 242, 246)
	edge.Thickness = 1.2
	edge.Transparency = 0.25
	edge.Parent = back

	local fill = Instance.new("Frame")
	fill.Name = "Relleno"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(120, 220, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 170))
	shine.Parent = fill
	-- rayas que dividen la barra en segmentos
	local segments = boss and 20 or 10
	for i = 1, segments - 1 do
		local line = Instance.new("Frame")
		line.Size = UDim2.new(0, 1, 1, 0)
		line.Position = UDim2.fromScale(i / segments, 0)
		line.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
		line.BackgroundTransparency = 0.45
		line.BorderSizePixel = 0
		line.ZIndex = 3
		line.Parent = back
	end
	return fill
end

-- Ajusta el largo y el color de la barra (verde → amarillo → rojo)
local function setBar(fill: Frame, fraction: number)
	fraction = math.clamp(fraction, 0, 1)
	fill.Size = UDim2.fromScale(fraction, 1)
	-- la barra de objetivo del cliente (Hud) lee la vida de aquí
	local model = fill:FindFirstAncestorOfClass("Model")
	if model then
		model:SetAttribute("HpFrac", fraction)
	end
	if fraction > 0.5 then
		fill.BackgroundColor3 = Color3.fromRGB(120, 220, 60)
	elseif fraction > 0.2 then
		fill.BackgroundColor3 = Color3.fromRGB(240, 210, 40)
	else
		fill.BackgroundColor3 = Color3.fromRGB(230, 50, 50)
	end
end

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inSafeZone(pos: Vector3): boolean
	return (flat(pos) - Config.SafeZone.Center).Magnitude < Config.SafeZone.Radius
end

local function getRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

local function randomSpawnPoint(group: any): Vector3
	for _ = 1, 20 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * group.Radius
		local p = group.Center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		if not inSafeZone(p) then
			return p
		end
	end
	return group.Center
end

local function damagePlayer(enemy: Enemy, humanoid: Humanoid, player: Player, amount: number)
	-- el enemigo se gira hacia quien ataca
	if enemy.Target == nil then
		enemy.Target = player
	end
	local root = getRoot(player)
	if Stats.IsInvulnerable(player) then
		if root then
			Remotes.Events.DamagePopup:FireAllClients(root.Position + Vector3.new(0, 3, 0), 0, false, true)
		end
		return
	end
	local final = Stats.ReduceDamage(player, amount)
	humanoid:TakeDamage(final)
	if root then
		Remotes.Events.DamagePopup:FireAllClients(root.Position + Vector3.new(0, 3, 0), final, false, true)
	end
	-- el enemigo se gira hacia quien ataca
	if enemy.Target == nil then
		enemy.Target = player
	end
end

----------------------------------------------------------------------
-- Aparecer / morir
----------------------------------------------------------------------
-- Altura del terreno en un punto (por si hay colinas)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local function groundHeight(pos: Vector3): number
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return 0
	end
	groundParams.FilterDescendantsInstances = { terrain }
	local hit = workspace:Raycast(Vector3.new(pos.X, pos.Y + 40, pos.Z), Vector3.new(0, -100, 0), groundParams)
	return hit and hit.Position.Y or pos.Y
end

local function setPose(enemy: Enemy, extraY: number, forward: number?)
	local pos = enemy.Position + Vector3.new(0, enemy.GroundOffset + extraY, 0) + enemy.Facing * (forward or 0)
	enemy.Root.CFrame = CFrame.lookAt(pos, pos + enemy.Facing)
end

local function spawnEnemy(kind: string, group: any)
	local def = Config.Enemies[kind]
	local m = Instance.new("Model")
	m.Name = def.Name

	local root = Instance.new("Part")
	root.Name = "HitBox"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("EnemyKind", kind)

	local home = randomSpawnPoint(group)
	home = Vector3.new(home.X, groundHeight(home), home.Z)
	local facing = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	if facing.Magnitude < 0.1 then
		facing = Vector3.new(0, 0, -1)
	end
	facing = facing.Unit
	root.CFrame = CFrame.lookAt(home, home + facing)

	local groundOffset, hitRadius
	if kind == "Slime" then
		groundOffset, hitRadius = Builders.Slime(root, false)
	elseif kind == "SlimeRey" then
		groundOffset, hitRadius = Builders.Slime(root, true)
	else
		groundOffset, hitRadius = Builders[kind](root)
	end

	-- ¿Sale élite? Dorado, más grande, más fuerte y con mejor botín
	local elite = not def.Boss and rng:NextNumber() < Config.Elite.Chance
	if elite then
		local e = Config.Elite
		local d = table.clone(def)
		d.Name = "⭐ " .. def.Name .. " élite"
		d.Elite = true
		d.Health = def.Health * e.Health
		d.Damage = math.floor(def.Damage * e.Damage)
		d.XP = def.XP * e.Rewards
		d.Gold = { def.Gold[1] * e.Rewards, def.Gold[2] * e.Rewards }
		local drops = table.clone(def.Drops or {})
		table.insert(drops, { "HuevoRaro", e.EggChance, 1, 1 })
		d.Drops = drops
		def = d
		m:ScaleTo(1.35)
		groundOffset *= 1.35
		hitRadius *= 1.35
		local glow = Instance.new("Highlight")
		glow.FillColor = Color3.fromRGB(255, 200, 60)
		glow.FillTransparency = 0.7
		glow.OutlineColor = Color3.fromRGB(255, 230, 120)
		glow.Parent = m
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90))
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.35, 0)
		sparkle.Lifetime = NumberRange.new(0.8, 1.5)
		sparkle.Rate = 12
		sparkle.Speed = NumberRange.new(1, 3)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = root
	end

	m:SetAttribute("EnemyName", def.Name)
	m:SetAttribute("EnemyLevel", def.Level)
	m:SetAttribute("Boss", def.Boss == true)
	m:SetAttribute("Elite", def.Elite == true)
	m:SetAttribute("HpFrac", 1)
	local enemy: Enemy = {
		Kind = kind,
		Def = def,
		Model = m,
		Root = root,
		Bar = makeHealthBar(root, def, root.Size.Y / 2 + (kind == "Golem" and 6 or 1)),
		Health = def.Health,
		MaxHealth = def.Health,
		Home = home,
		SpawnGroup = group,
		Position = home,
		Facing = facing,
		GroundOffset = groundOffset,
		HitRadius = hitRadius,
		Target = nil,
		LastAttack = 0,
		AttackAnim = 0,
		LastSpecial = os.clock(),
		Damagers = {},
		WanderTo = nil,
		NextWander = os.clock() + rng:NextNumber(1, 5),
		Dead = false,
		Moving = false,
		Busy = false,
		StunUntil = 0,
		Elite = elite,
	}
	setPose(enemy, 0)
	m.Parent = folder
	table.insert(alive, enemy)
end

local function giveRewards(enemy: Enemy)
	local now = os.clock()
	local def = enemy.Def
	-- quienes ayudaron + sus compañeros de grupo que estén cerca
	local recipients: { [Player]: boolean } = {}
	for player, t in enemy.Damagers do
		if player.Parent and now - t <= CREDIT_TIME then
			recipients[player] = true
			for _, mate in Party.Nearby(player, enemy.Position) do
				recipients[mate] = true
			end
		end
	end
	for player in recipients do
		local s = Stats.Get(player)
		local mates = #Party.Nearby(player, enemy.Position)
		local gold = math.floor(rng:NextInteger(def.Gold[1], def.Gold[2]) * (1 + s.Gold))
		local xp = math.floor(def.XP * (1 + s.XP) * (1 + mates * Config.Party.BonusPerMember))
		PlayerData.AddGold(player, gold)
		PlayerData.AddXP(player, xp)
		Remotes.Send(player, string.format("+%d XP   +%d oro%s", xp, gold, mates > 0 and "   (bonus de grupo)" or ""), Color3.fromRGB(255, 220, 120))
		-- botín: cada jugador tira sus propios dados
		for _, drop in def.Drops or {} do
			if rng:NextNumber() < drop[2] then
				PlayerData.AddItem(player, drop[1], rng:NextInteger(drop[3], drop[4]))
			end
		end
		Quests.OnKill(player, enemy.Kind)
		Achievements.Add(player, "Kills")
		if def.Boss then
			Achievements.Add(player, "Jefes")
		end
		if enemy.Elite then
			Achievements.Add(player, "Elites")
		end
	end
end

local function kill(enemy: Enemy)
	if enemy.Dead then
		return
	end
	enemy.Dead = true
	enemy.Model:SetAttribute("Dead", true) -- el cliente hace la explosión de partículas
	local index = table.find(alive, enemy)
	if index then
		table.remove(alive, index)
	end
	giveRewards(enemy)

	if enemy.Def.Boss then
		for _, player in Players:GetPlayers() do
			Remotes.Send(player, "¡El Golem Antiguo ha sido derrotado!", Color3.fromRGB(255, 150, 60))
		end
	end

	-- Animación de muerte: se hunde y desaparece
	local gui = enemy.Root:FindFirstChild("Vida")
	if gui then
		gui:Destroy()
	end
	task.spawn(function()
		local start = enemy.Root.CFrame
		for i = 1, 15 do
			local alpha = i / 15
			enemy.Root.CFrame = start * CFrame.new(0, -alpha * enemy.GroundOffset, 0) * CFrame.Angles(0, 0, alpha * 0.6)
			for _, p in enemy.Model:GetDescendants() do
				if p:IsA("BasePart") and p ~= enemy.Root then
					p.Transparency = math.max(p.Transparency, alpha)
				end
			end
			task.wait(1 / 30)
		end
		enemy.Model:Destroy()
	end)

	task.delay(enemy.Def.Respawn, function()
		spawnEnemy(enemy.Kind, enemy.SpawnGroup)
	end)
end

----------------------------------------------------------------------
-- API pública (la usa Combat)
----------------------------------------------------------------------

-- Enemigos cuyo borde está dentro de `radius` de `pos`
function Enemies.GetInRadius(pos: Vector3, radius: number): { Enemy }
	local result = {}
	for _, enemy in alive do
		local d = (flat(enemy.Position) - flat(pos)).Magnitude - enemy.HitRadius
		if d <= radius then
			table.insert(result, enemy)
		end
	end
	return result
end

function Enemies.Damage(enemy: Enemy, amount: number, attacker: Player?, crit: boolean?)
	if enemy.Dead then
		return
	end
	enemy.Health = math.max(0, enemy.Health - amount)
	setBar(enemy.Bar, enemy.Health / enemy.MaxHealth)

	Remotes.Events.DamagePopup:FireAllClients(enemy.Root.Position + Vector3.new(0, enemy.Root.Size.Y / 2 + 1, 0), amount, crit == true, false, attacker and attacker.UserId or 0)

	-- destello blanco al recibir el golpe
	local hl = Instance.new("Highlight")
	hl.FillColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.4
	hl.OutlineTransparency = 1
	hl.Parent = enemy.Model
	task.delay(0.12, function()
		hl:Destroy()
	end)

	if attacker then
		enemy.Damagers[attacker] = os.clock()
		if enemy.Target == nil then
			enemy.Target = attacker
		end
	end
	if enemy.Health <= 0 then
		kill(enemy)
	end
end

-- Deja al enemigo quieto unos segundos (los jefes, la mitad)
function Enemies.Stun(enemy: Enemy, seconds: number)
	if enemy.Dead then
		return
	end
	local t = enemy.Def.Boss and seconds * 0.5 or seconds
	enemy.StunUntil = math.max(enemy.StunUntil, os.clock() + t)
	enemy.Model:SetAttribute("StunUntil", workspace:GetServerTimeNow() + t)
	-- estrellitas sobre la cabeza
	local gui = Instance.new("BillboardGui")
	gui.Name = "Aturdido"
	gui.Size = UDim2.fromOffset(60, 30)
	gui.StudsOffset = Vector3.new(0, enemy.Root.Size.Y / 2 + 2.5, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = "💫💫"
	label.Parent = gui
	gui.Parent = enemy.Root
	task.delay(t, function()
		gui:Destroy()
	end)
end

----------------------------------------------------------------------
-- Ataque especial del jefe: golpe al suelo con aviso
----------------------------------------------------------------------
local function bossSlam(enemy: Enemy)
	enemy.Busy = true
	local center = enemy.Position
	local radius = 18
	local marker = Instance.new("Part")
	marker.Name = "AvisoGolpe"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.3, radius * 2, radius * 2)
	marker.CFrame = CFrame.new(center + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	marker.Color = Color3.fromRGB(255, 40, 40)
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.6
	marker.Parent = workspace
	Remotes.Events.BossWarning:FireAllClients("¡El Golem va a golpear el suelo! ¡Aléjate del círculo rojo!")
	enemy.Model:SetAttribute("SlamAt", workspace:GetServerTimeNow())

	-- salta
	for i = 1, 12 do
		setPose(enemy, math.sin(i / 12 * math.pi) * 6)
		task.wait(1 / 12)
	end
	setPose(enemy, 0)
	marker:Destroy()
	if enemy.Dead then
		enemy.Busy = false
		return
	end

	local shock = Instance.new("Part")
	shock.Anchored = true
	shock.CanCollide = false
	shock.CanQuery = false
	shock.Shape = Enum.PartType.Ball
	shock.Color = Color3.fromRGB(255, 160, 80)
	shock.Material = Enum.Material.Neon
	shock.Transparency = 0.3
	shock.Size = Vector3.one * 4
	shock.Position = center
	shock.Parent = workspace
	task.spawn(function()
		for i = 1, 10 do
			shock.Size = Vector3.one * (4 + i * radius * 0.2)
			shock.Transparency = 0.3 + i * 0.07
			task.wait(1 / 30)
		end
		shock:Destroy()
	end)

	Remotes.Events.CameraShake:FireAllClients(center, 1.2)
	for _, player in Players:GetPlayers() do
		local root, humanoid = getRoot(player)
		if root and humanoid and (flat(root.Position) - flat(center)).Magnitude <= radius then
			damagePlayer(enemy, humanoid, player, enemy.Def.Damage * 1.5)
			root.AssemblyLinearVelocity = (flat(root.Position - center).Unit * 60) + Vector3.new(0, 40, 0)
		end
	end
	enemy.Busy = false
end

----------------------------------------------------------------------
-- Inteligencia artificial (cada frame)
----------------------------------------------------------------------
local function findTarget(enemy: Enemy): Player?
	local best, bestDist = nil, enemy.Def.AggroRange
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		if root and not inSafeZone(root.Position) then
			local d = (flat(root.Position) - flat(enemy.Position)).Magnitude
			if d < bestDist then
				best, bestDist = player, d
			end
		end
	end
	return best
end

local function moveToward(enemy: Enemy, goal: Vector3, speed: number, dt: number, stopDist: number): boolean
	local delta = flat(goal) - flat(enemy.Position)
	local dist = delta.Magnitude
	if dist < 0.05 then
		return true
	end
	enemy.Facing = delta.Unit
	if dist <= stopDist then
		return true
	end
	local step = math.min(speed * dt, dist - stopDist)
	local nextPos = enemy.Position + delta.Unit * step
	enemy.Position = Vector3.new(nextPos.X, groundHeight(nextPos), nextPos.Z)
	enemy.Moving = true
	return false
end

local function update(enemy: Enemy, dt: number, now: number)
	if enemy.Dead or enemy.Busy or now < enemy.StunUntil then
		return
	end
	local def = enemy.Def
	enemy.Moving = false

	-- ¿sigue siendo válido el objetivo?
	local target = enemy.Target
	local targetRoot, targetHumanoid
	if target then
		targetRoot, targetHumanoid = getRoot(target)
		local tooFarFromHome = (flat(enemy.Position) - flat(enemy.Home)).Magnitude > LEASH
		if not targetRoot or not target.Parent or inSafeZone(targetRoot.Position) or tooFarFromHome then
			enemy.Target = nil
			target = nil
		end
	end
	if not target then
		target = findTarget(enemy)
		enemy.Target = target
		if target then
			targetRoot, targetHumanoid = getRoot(target)
		end
	end

	if target and targetRoot and targetHumanoid then
		-- Habilidad del jefe cada 9 segundos
		if def.Boss and now - enemy.LastSpecial > 9 then
			enemy.LastSpecial = now
			task.spawn(bossSlam, enemy)
			return
		end
		local reach = def.AttackRange + enemy.HitRadius * 0.5
		local arrived = moveToward(enemy, targetRoot.Position, def.Speed, dt, reach * 0.8)
		if arrived and now - enemy.LastAttack >= def.AttackCooldown then
			enemy.LastAttack = now
			local dist = (flat(targetRoot.Position) - flat(enemy.Position)).Magnitude
			if dist <= reach + 1 then
				damagePlayer(enemy, targetHumanoid, target, def.Damage)
				enemy.AttackAnim = now -- pequeño salto hacia delante al atacar
				enemy.Model:SetAttribute("AttackAt", workspace:GetServerTimeNow())
			end
		end
	else
		-- Sin objetivo: volver a casa y curarse, o pasear
		local distHome = (flat(enemy.Position) - flat(enemy.Home)).Magnitude
		if distHome > 20 then
			moveToward(enemy, enemy.Home, def.Speed * 1.2, dt, 0)
			enemy.WanderTo = nil
		else
			if enemy.Health < enemy.MaxHealth then
				enemy.Health = math.min(enemy.MaxHealth, enemy.Health + enemy.MaxHealth * 0.1 * dt)
				setBar(enemy.Bar, enemy.Health / enemy.MaxHealth)
			end
			if enemy.WanderTo then
				if moveToward(enemy, enemy.WanderTo, def.Speed * 0.35, dt, 0.5) then
					enemy.WanderTo = nil
					enemy.NextWander = now + rng:NextNumber(3, 8)
				end
			elseif now >= enemy.NextWander and not def.Boss then
				local a = rng:NextNumber(0, math.pi * 2)
				local p = enemy.Home + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(3, 14)
				if not inSafeZone(p) then
					enemy.WanderTo = p
				else
					enemy.NextWander = now + 2
				end
			end
		end
	end

	-- Animación sencilla: los slimes botan, los demás se balancean
	local bob = 0
	if enemy.Moving then
		if enemy.Kind == "Slime" or enemy.Kind == "SlimeRey" then
			bob = math.abs(math.sin(now * 7)) * (enemy.Kind == "SlimeRey" and 1.5 or 1)
		else
			bob = math.abs(math.sin(now * def.Speed * 0.6)) * 0.35
		end
	end
	local forward = 0
	local t = now - enemy.AttackAnim
	if t < 0.25 then
		local lunge = math.sin(t / 0.25 * math.pi)
		bob += lunge * 0.6
		forward = lunge * 1.2
	end
	setPose(enemy, bob, forward)
end

function Enemies.Start()
	folder = Instance.new("Folder")
	folder.Name = "Enemigos"
	folder.Parent = workspace

	for _, group in Config.Spawns do
		for _ = 1, group.Count do
			spawnEnemy(group.Enemy, group)
		end
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		-- copia por si alguno muere durante el recorrido
		for _, enemy in table.clone(alive) do
			update(enemy, dt, now)
		end
	end)

	-- Limpia jugadores que se van de las listas de daño
	Players.PlayerRemoving:Connect(function(player)
		for _, enemy in alive do
			enemy.Damagers[player] = nil
			if enemy.Target == player then
				enemy.Target = nil
			end
		end
	end)
end

return Enemies
