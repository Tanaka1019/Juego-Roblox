-- World: construye el mapa al arrancar el servidor (terreno, villa,
-- pradera, bosque, ruinas, guarida del jefe, NPCs y luces). Así el juego
-- entero vive en código y se puede abrir desde un archivo vacío.
--
-- Las piezas con la etiqueta "Girar" o "Flotar" (CollectionService) las
-- anima el cliente en Ambience.lua, para que se muevan suaves sin gastar red.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Props = require(script.Parent.Props)

local World = {}
World.Stations = {} :: { [string]: ProximityPrompt }

local mapFolder: Folder
local rng = Random.new(2026) -- semilla fija: el mapa siempre sale igual

----------------------------------------------------------------------
-- Paleta
----------------------------------------------------------------------
local C = {
	Wood = Color3.fromRGB(105, 70, 45),
	WoodDark = Color3.fromRGB(70, 45, 30),
	WoodLight = Color3.fromRGB(150, 110, 70),
	Stone = Color3.fromRGB(150, 145, 135),
	StoneDark = Color3.fromRGB(95, 92, 90),
	Marble = Color3.fromRGB(225, 220, 210),
	Leaf = Color3.fromRGB(80, 160, 65),
	LeafLight = Color3.fromRGB(120, 190, 80),
	LeafDark = Color3.fromRGB(35, 85, 45),
	Pine = Color3.fromRGB(30, 75, 50),
	Blossom = Color3.fromRGB(255, 170, 200),
	WarmLight = Color3.fromRGB(255, 200, 130),
	Lava = Color3.fromRGB(255, 110, 30),
	Arcane = Color3.fromRGB(160, 110, 255),
}

----------------------------------------------------------------------
-- Ayudas
----------------------------------------------------------------------
local function part(props: { [string]: any }, parent: Instance?): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent or mapFolder
	return p
end

-- Pieza decorativa que no estorba (sin colisión ni consultas)
local function deco(props: { [string]: any }, parent: Instance?): BasePart
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return part(props, parent)
end

local function cylinder(props: { [string]: any }, parent: Instance?): BasePart
	-- props.Height / props.Diameter, eje vertical
	local h, d = props.Height, props.Diameter
	props.Height = nil
	props.Diameter = nil
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(h, d, d)
	props.CFrame = (props.CFrame or CFrame.new(props.Position)) * CFrame.Angles(0, 0, math.rad(90))
	props.Position = nil
	return part(props, parent)
end

local function model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or mapFolder
	return m
end

local function light(parentPart: BasePart, color: Color3, range: number, brightness: number, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows == true
	l.Parent = parentPart
	return l
end

local function emitter(parentPart: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parentPart
	return e
end

local function tagSpin(p: BasePart, degPerSecond: number, axis: string?)
	p:SetAttribute("Speed", degPerSecond)
	p:SetAttribute("Axis", axis or "Y")
	CollectionService:AddTag(p, "Girar")
end

local function tagFloat(p: BasePart, amplitude: number, speed: number)
	p:SetAttribute("Amplitude", amplitude)
	p:SetAttribute("FloatSpeed", speed)
	CollectionService:AddTag(p, "Flotar")
end

local function signText(parentPart: BasePart, face: Enum.NormalId, text: string, color: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.Parent = parentPart
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Fantasy
	label.TextColor3 = color or Color3.fromRGB(255, 240, 200)
	label.Parent = gui
end

-- Altura del terreno en (x, z)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local function groundAt(x: number, z: number): number
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return 0
	end
	rayParams.FilterDescendantsInstances = { terrain }
	local hit = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), rayParams)
	if hit and hit.Material ~= Enum.Material.Water then
		return hit.Position.Y
	end
	return 0
end

local function onGround(x: number, z: number): Vector3
	return Vector3.new(x, groundAt(x, z), z)
end

-- Zonas donde no se ponen árboles ni rocas (villa, caminos, lago, arena)
local function isClear(pos: Vector3): boolean
	if Vector3.new(pos.X, 0, pos.Z).Magnitude < 72 then
		return false
	end
	if math.abs(pos.Z) < 12 and pos.X > 0 then
		return false -- camino este
	end
	if math.abs(pos.X) < 12 and pos.Z < 0 then
		return false -- camino norte
	end
	if math.abs(pos.Z) < 12 and pos.X < 0 then
		return false -- camino oeste
	end
	if math.abs(pos.X + 230) < 14 and pos.Z < -60 and pos.Z > -190 then
		return false -- camino a la guarida
	end
	if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(150, 0, -170)).Magnitude < 52 then
		return false -- lago
	end
	if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(-230, 0, -235)).Magnitude < 60 then
		return false -- arena del jefe
	end
	return true
end

World.GroundAt = groundAt
World.IsClear = isClear

----------------------------------------------------------------------
-- Terreno: relieve generado con ruido (colinas, montañas, lago)
----------------------------------------------------------------------
-- La altura del suelo se calcula con una fórmula: colinas suaves en todo el
-- mapa, montañas con nieve en los bordes, y zonas aplanadas para la villa,
-- los caminos, el lago y la arena del jefe. El material de cada punto
-- depende de la zona, de la pendiente y de un poco de ruido para que no se
-- vean bordes rectos.

local function clamp01(t: number): number
	return math.clamp(t, 0, 1)
end

local function smooth(t: number): number
	t = clamp01(t)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Distancia de un punto a un segmento (en planta)
local function segDist(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local t = clamp01(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz))
	local cx, cz = ax + dx * t, az + dz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
end

local PATHS = {
	{ 60, 0, 215, 0 }, -- este, a la pradera
	{ 215, 0, 262, 52 }, -- hacia el molino
	{ 0, -60, 0, -200 }, -- norte, al bosque
	{ 60, -40, 128, -118 }, -- al lago
	{ -60, 0, -205, 0 }, -- oeste, a las ruinas
	{ -205, 0, -230, -60 },
	{ -230, -60, -230, -188 }, -- a la guarida
}

local LAKE = Vector3.new(150, 0, -170)
local ARENA = Vector3.new(-230, 0, -235)
local MILL = Vector3.new(300, 0, 70)

local function pathDistance(x: number, z: number): number
	local best = math.huge
	for _, s in PATHS do
		best = math.min(best, segDist(x, z, s[1], s[2], s[3], s[4]))
	end
	return best
end

-- Altura del terreno (sin piedras sueltas) en (x, z)
local function heightAt(x: number, z: number): number
	local h = math.noise(x / 170, z / 170, 1.7) * 15 + math.noise(x / 62, z / 62, 8.3) * 5 + math.noise(x / 23, z / 23, 3.1) * 1.1 + 3

	-- relieve distinto por zona
	if z < -100 and math.abs(x) < 140 then
		h = h * 1.45 + 2 -- bosque: más accidentado
	elseif x < -110 then
		h = h * 0.85
	elseif x > 80 then
		h = h * 0.8 -- pradera: suave
	end

	-- montañas en los bordes
	local edge = 450 - math.max(math.abs(x), math.abs(z))
	if edge < 140 then
		local m = smooth((140 - edge) / 140)
		h += m * m * (75 + math.noise(x / 55, z / 55, 4.4) * 45) + m * math.noise(x / 18, z / 18, 9.9) * 6
	end

	-- caminos: siguen el terreno pero más llanos
	local pd = pathDistance(x, z)
	if pd < 22 then
		h = lerp(h * 0.45, h, smooth((pd - 6) / 16))
	end

	-- villa: plana a altura 0
	local r = math.sqrt(x * x + z * z)
	h = lerp(0, h, smooth((r - 68) / 42))

	-- molino: pequeña explanada
	local dm = math.sqrt((x - MILL.X) ^ 2 + (z - MILL.Z) ^ 2)
	h = lerp(math.max(h * 0.4, 0.5), h, smooth((dm - 16) / 20))

	-- lago: orilla llana y una hondonada con agua
	local dl = math.sqrt((x - LAKE.X) ^ 2 + (z - LAKE.Z) ^ 2)
	h = lerp(0.6, h, smooth((dl - 50) / 34))
	if dl < 46 then
		h = lerp(0.6, -13, smooth((46 - dl) / 24))
	end

	-- arena del jefe: llana
	local da = math.sqrt((x - ARENA.X) ^ 2 + (z - ARENA.Z) ^ 2)
	h = lerp(0, h, smooth((da - 56) / 34))
	return h
end

local function zoneMaterial(x: number, z: number, h: number, slope: number): Enum.Material
	local n = math.noise(x / 26, z / 26, 5.5)
	local n2 = math.noise(x / 9, z / 9, 2.2)
	local r = math.sqrt(x * x + z * z)
	local dl = math.sqrt((x - LAKE.X) ^ 2 + (z - LAKE.Z) ^ 2)
	local da = math.sqrt((x - ARENA.X) ^ 2 + (z - ARENA.Z) ^ 2)
	local pd = pathDistance(x, z)

	if dl < 49 + n * 4 then
		return dl < 44 and Enum.Material.Ground or Enum.Material.Sand
	end
	if da < 60 + n * 5 then
		if da < 46 and n2 > 0.32 then
			return Enum.Material.CrackedLava
		end
		return da < 26 and Enum.Material.Basalt or Enum.Material.Slate
	end
	if r < 63 + n * 2 then
		-- plaza de losas con bordes de empedrado
		return (r > 56 + n2 * 3 or n2 > 0.55) and Enum.Material.Cobblestone or Enum.Material.Pavement
	end
	if pd < 5 + n * 2.2 then
		return (x < -100 and n2 > 0.2) and Enum.Material.Cobblestone or Enum.Material.Ground
	end
	if h > 70 + n * 18 then
		return Enum.Material.Snow
	end
	if slope > 0.95 or h > 42 + n * 10 then
		return slope > 1.6 and Enum.Material.Slate or Enum.Material.Rock
	end
	if slope > 0.62 then
		return Enum.Material.Ground
	end
	if pd < 8 + n2 * 2 then
		return Enum.Material.Mud
	end
	if z < -100 and math.abs(x) < 140 then
		return n > 0.25 and Enum.Material.Grass or Enum.Material.LeafyGrass -- bosque
	end
	if x < -110 then
		return n > 0.3 and Enum.Material.Ground or Enum.Material.Grass -- ruinas
	end
	if n2 > 0.45 then
		return Enum.Material.LeafyGrass
	end
	return Enum.Material.Grass
end

local function buildTerrain()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		part({ Name = "Suelo", Size = Vector3.new(900, 4, 900), Position = Vector3.new(0, -2, 0), Color = Color3.fromRGB(90, 140, 70), Material = Enum.Material.Grass })
		return
	end
	terrain:Clear()

	-- Colores naturales (apagados) de los materiales
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(96, 132, 62))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(78, 104, 56))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(112, 94, 74))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(92, 78, 62))
	terrain:SetMaterialColor(Enum.Material.Cobblestone, Color3.fromRGB(98, 90, 82))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(118, 114, 108))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(86, 84, 86))
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(48, 44, 46))
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(136, 126, 112))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(196, 180, 140))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(235, 240, 245))
	terrain:SetMaterialColor(Enum.Material.CrackedLava, Color3.fromRGB(230, 90, 40))

	local RES = 4
	local MINX, MAXX = -480, 480
	local MINY, MAXY = -28, 156
	local nx = (MAXX - MINX) / RES
	local ny = (MAXY - MINY) / RES
	local WATER = -1.5 -- altura de la superficie del lago

	-- 1) Alturas de toda la cuadrícula (una vez)
	local H = table.create(nx + 1)
	for ix = 0, nx do
		local col = table.create(nx + 1)
		local x = MINX + ix * RES + RES / 2
		for iz = 0, nx do
			col[iz] = heightAt(x, MINX + iz * RES + RES / 2)
		end
		H[ix] = col
		if ix % 40 == 0 then
			task.wait() -- no bloquear el servidor
		end
	end

	-- 2) Escribir los vóxeles por bloques
	local CHUNK = 40
	for cx = 0, nx - 1, CHUNK do
		for cz = 0, nx - 1, CHUNK do
			local sx = math.min(CHUNK, nx - cx)
			local sz = math.min(CHUNK, nx - cz)
			local mats = table.create(sx)
			local occs = table.create(sx)
			for i = 1, sx do
				local ix = cx + i - 1
				local mcol, ocol = table.create(ny), table.create(ny)
				for j = 1, ny do
					mcol[j] = table.create(sz)
					ocol[j] = table.create(sz)
				end
				for k = 1, sz do
					local iz = cz + k - 1
					local h = H[ix][iz]
					local hx = (H[math.min(ix + 1, nx)][iz] - H[math.max(ix - 1, 0)][iz]) / (2 * RES)
					local hz = (H[ix][math.min(iz + 1, nx)] - H[ix][math.max(iz - 1, 0)]) / (2 * RES)
					local slope = math.sqrt(hx * hx + hz * hz)
					local x = MINX + ix * RES + RES / 2
					local z = MINX + iz * RES + RES / 2
					local surface = zoneMaterial(x, z, h, slope)
					local inLake = (x - LAKE.X) ^ 2 + (z - LAKE.Z) ^ 2 < 48 * 48
					for j = 1, ny do
						local y0 = MINY + (j - 1) * RES
						local occ = clamp01((h - y0) / RES)
						local mat = surface
						if h - y0 > 7 then
							mat = Enum.Material.Rock -- roca por dentro
						end
						if occ <= 0.02 then
							-- por encima del suelo: agua si está bajo el nivel del lago
							if inLake and y0 < WATER then
								mat = Enum.Material.Water
								occ = clamp01((WATER - y0) / RES)
							else
								mat = Enum.Material.Air
								occ = 0
							end
						end
						mcol[j][k] = mat
						ocol[j][k] = occ
					end
				end
				mats[i] = mcol
				occs[i] = ocol
			end
			local min = Vector3.new(MINX + cx * RES, MINY, MINX + cz * RES)
			local region = Region3.new(min, min + Vector3.new(sx * RES, ny * RES, sz * RES))
			terrain:WriteVoxels(region, RES, mats, occs)
			task.wait()
		end
	end

	-- Muros invisibles para no salir del mapa
	for _, data in {
		{ Vector3.new(0, 80, -415), Vector3.new(900, 240, 4) },
		{ Vector3.new(0, 80, 415), Vector3.new(900, 240, 4) },
		{ Vector3.new(-415, 80, 0), Vector3.new(4, 240, 900) },
		{ Vector3.new(415, 80, 0), Vector3.new(4, 240, 900) },
	} do
		part({ Name = "Limite", Position = data[1], Size = data[2], Transparency = 1, CanQuery = false })
	end
end

World.HeightAt = heightAt

----------------------------------------------------------------------
-- Vegetación y rocas (los modelos están en Props.lua)
----------------------------------------------------------------------
local function oak(pos: Vector3, scale: number, palette: { Color3 }?, parent: Instance)
	return Props.Oak(parent, pos, scale, palette, rng)
end

local function blossom(pos: Vector3, scale: number, parent: Instance)
	local m = Props.Oak(parent, pos, scale, Props.Palettes.Cerezo, rng)
	local holder = deco({ Name = "Petalos", Size = Vector3.new(10, 1, 10) * scale, Position = pos + Vector3.new(0, 11 * scale, 0), Transparency = 1 }, m)
	emitter(holder, {
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 215), Color3.fromRGB(245, 170, 195)),
		Size = NumberSequence.new(0.22),
		Lifetime = NumberRange.new(5, 8),
		Rate = 3,
		Speed = NumberRange.new(0.5, 1),
		Acceleration = Vector3.new(0.6, -1.2, 0.3),
		RotSpeed = NumberRange.new(-90, 90),
		Rotation = NumberRange.new(0, 360),
		EmissionDirection = Enum.NormalId.Bottom,
		Shape = Enum.ParticleEmitterShape.Box,
	})
end

local function pine(pos: Vector3, scale: number, parent: Instance)
	Props.Pine(parent, pos, scale, rng)
end

local function bush(pos: Vector3, scale: number, palette: { Color3 }?, berries: Color3?, parent: Instance)
	Props.Bush(parent, pos, scale, palette, rng, berries)
end

local function rock(pos: Vector3, size: number, mossy: boolean, _parent: Instance?)
	Props.Boulder(pos, size, rng, Enum.Material.Rock, mossy)
end

local function flower(pos: Vector3, color: Color3, parent: Instance)
	deco({ Name = "Tallo", Size = Vector3.new(0.1, 0.9, 0.1), Position = pos + Vector3.new(0, 0.45, 0), Color = Color3.fromRGB(70, 110, 50) }, parent)
	deco({ Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.45, Position = pos + Vector3.new(0, 0.95, 0), Color = color, Material = Enum.Material.SmoothPlastic }, parent)
end

local function log(pos: Vector3, length: number, parent: Instance)
	local cf = CFrame.new(pos + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local a = (cf * CFrame.new(-length / 2, 0, 0)).Position
	local b = (cf * CFrame.new(length / 2, 0, 0)).Position
	local trunk = Props.Beam(a, b, 1.7, Color3.fromRGB(78, 60, 44), Enum.Material.Wood, parent, true)
	trunk.Name = "TroncoCaido"
	deco({ Name = "Musgo", Size = Vector3.new(length * 0.6, 0.25, 1.1), CFrame = cf * CFrame.new(0, 0.82, 0), Color = Color3.fromRGB(80, 106, 56), Material = Enum.Material.LeafyGrass }, parent)
end

local function glowMushroom(pos: Vector3, color: Color3, scale: number, parent: Instance)
	deco({ Name = "Pie", Size = Vector3.new(0.35, 1.1, 0.35) * scale, Position = pos + Vector3.new(0, 0.55 * scale, 0), Color = Color3.fromRGB(225, 220, 200), Material = Enum.Material.SmoothPlastic }, parent)
	local cap = deco({ Name = "Sombrero", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.5, 1.5) * scale, CFrame = CFrame.new(pos + Vector3.new(0, 1.15 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Neon }, parent)
	light(cap, color, 9 * scale, 0.8)
end

----------------------------------------------------------------------
-- Objetos de ambiente
----------------------------------------------------------------------
local function lamp(pos: Vector3, parent: Instance)
	local m = model("Farol", parent)
	cylinder({ Name = "Base", Height = 0.6, Diameter = 1.6, Position = pos + Vector3.new(0, 0.3, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	part({ Name = "Poste", Size = Vector3.new(0.5, 9, 0.5), Position = pos + Vector3.new(0, 4.5, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	part({ Name = "Brazo", Size = Vector3.new(2.4, 0.3, 0.3), Position = pos + Vector3.new(1, 9, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	deco({ Name = "Techo", Size = Vector3.new(1.6, 0.4, 1.6), Position = pos + Vector3.new(2, 8.6, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	local bulb = deco({ Name = "Luz", Size = Vector3.new(1, 1.2, 1), Position = pos + Vector3.new(2, 7.8, 0), Color = C.WarmLight, Material = Enum.Material.Neon }, m)
	light(bulb, C.WarmLight, 26, 1.6, true)
end

local function torch(pos: Vector3, color: Color3, parent: Instance)
	local m = model("Antorcha", parent)
	part({ Name = "Base", Size = Vector3.new(1, 6, 1), Position = pos + Vector3.new(0, 3, 0), Color = C.StoneDark, Material = Enum.Material.Slate }, m)
	cylinder({ Name = "Cuenco", Height = 0.8, Diameter = 2, Position = pos + Vector3.new(0, 6.3, 0), Color = Color3.fromRGB(50, 45, 45), Material = Enum.Material.Metal }, m)
	local flame = deco({ Name = "Llama", Size = Vector3.new(1, 1, 1), Position = pos + Vector3.new(0, 7, 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.2 }, m)
	local fire = Instance.new("Fire")
	fire.Color = color
	fire.SecondaryColor = Color3.new(1, 1, 0.6)
	fire.Size = 3.5
	fire.Heat = 8
	fire.Parent = flame
	emitter(flame, {
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), color),
		Size = NumberSequence.new(0.2, 0),
		Lifetime = NumberRange.new(1, 2),
		Rate = 8,
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(20, 20),
		LightEmission = 1,
		Acceleration = Vector3.new(0, 2, 0),
	})
	light(flame, color, 22, 2.2, true)
end

local function signpost(pos: Vector3, facing: Vector3, text: string, parent: Instance)
	local m = model("Cartel", parent)
	part({ Name = "Poste", Size = Vector3.new(0.6, 6.5, 0.6), Position = pos + Vector3.new(0, 3.25, 0), Color = C.Wood, Material = Enum.Material.Wood }, m)
	local board = part({ Name = "Tabla", Size = Vector3.new(9, 2.6, 0.4), CFrame = CFrame.lookAt(pos + Vector3.new(0, 5.6, 0), pos + Vector3.new(0, 5.6, 0) + facing), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, m)
	signText(board, Enum.NormalId.Front, text)
	signText(board, Enum.NormalId.Back, text)
end

local function barrel(pos: Vector3, parent: Instance)
	cylinder({ Name = "Barril", Height = 3, Diameter = 2.2, Position = pos + Vector3.new(0, 1.5, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, parent)
	for _, y in { 0.5, 2.5 } do
		cylinder({ Name = "Aro", Height = 0.25, Diameter = 2.3, Position = pos + Vector3.new(0, y, 0), Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal, CanCollide = false }, parent)
	end
end

local function crate(pos: Vector3, size: number, parent: Instance)
	local cf = CFrame.new(pos + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
	part({ Name = "Caja", Size = Vector3.one * size, CFrame = cf, Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, parent)
	deco({ Name = "Listón", Size = Vector3.new(size + 0.1, 0.3, size + 0.1), CFrame = cf, Color = C.WoodDark, Material = Enum.Material.Wood }, parent)
end

local function fence(from: Vector3, to: Vector3, parent: Instance)
	local dir = to - from
	local len = dir.Magnitude
	local n = math.max(1, math.floor(len / 6))
	for i = 0, n do
		local p = from + dir * (i / n)
		part({ Name = "Poste", Size = Vector3.new(0.5, 3.2, 0.5), Position = p + Vector3.new(0, 1.6, 0), Color = C.Wood, Material = Enum.Material.Wood }, parent)
	end
	local mid = (from + to) / 2
	for _, y in { 1.2, 2.5 } do
		part({ Name = "Tabla", Size = Vector3.new(0.25, 0.4, len), CFrame = CFrame.lookAt(mid + Vector3.new(0, y, 0), to + Vector3.new(0, y, 0)), Color = C.WoodLight, Material = Enum.Material.Wood }, parent)
	end
end

local function banner(pos: Vector3, color: Color3, parent: Instance)
	local m = model("Estandarte", parent)
	part({ Name = "Mastil", Size = Vector3.new(0.5, 14, 0.5), Position = pos + Vector3.new(0, 7, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	deco({ Name = "Punta", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, Position = pos + Vector3.new(0, 14.3, 0), Color = Color3.fromRGB(230, 190, 70), Material = Enum.Material.Metal, Reflectance = 0.3 }, m)
	deco({ Name = "Barra", Size = Vector3.new(4, 0.3, 0.3), Position = pos + Vector3.new(0, 13.2, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	deco({ Name = "Tela", Size = Vector3.new(3.6, 6, 0.1), Position = pos + Vector3.new(0, 10, 0), Color = color, Material = Enum.Material.Fabric }, m)
	deco({ Name = "Emblema", Size = Vector3.new(1.4, 1.4, 0.15), CFrame = CFrame.new(pos + Vector3.new(0, 10.5, 0)) * CFrame.Angles(0, 0, math.rad(45)), Color = Color3.fromRGB(255, 215, 90), Material = Enum.Material.Metal }, m)
	deco({ ClassName = "WedgePart", Name = "Pico", Size = Vector3.new(3.6, 1.2, 0.1), CFrame = CFrame.new(pos + Vector3.new(0, 6.4, 0)) * CFrame.Angles(0, math.rad(90), math.rad(180)) * CFrame.Angles(0, math.rad(-90), 0), Color = color, Material = Enum.Material.Fabric }, m)
end

local function bench(pos: Vector3, lookAt: Vector3, parent: Instance)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	part({ Name = "Asiento", Size = Vector3.new(5, 0.4, 1.6), CFrame = cf * CFrame.new(0, 1.5, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, parent)
	part({ Name = "Respaldo", Size = Vector3.new(5, 1.6, 0.3), CFrame = cf * CFrame.new(0, 2.6, 0.75) * CFrame.Angles(math.rad(-10), 0, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, parent)
	for _, x in { -2, 2 } do
		part({ Name = "Pata", Size = Vector3.new(0.4, 1.5, 1.4), CFrame = cf * CFrame.new(x, 0.75, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, parent)
	end
end

----------------------------------------------------------------------
-- Casas: piso bajo de piedra, piso alto de entramado de madera que
-- sobresale, tejado de tejas escalonadas, ventanas con contraventanas,
-- puerta con herrajes, chimenea y farol.
----------------------------------------------------------------------
local TIMBER = Color3.fromRGB(72, 52, 38)
local STONE_WALL = Color3.fromRGB(150, 142, 130)
local GLASS = Color3.fromRGB(255, 208, 140)

-- Ventana en una pared. cf: centro de la ventana sobre la cara exterior,
-- mirando hacia fuera (LookVector = normal de la pared).
local function houseWindow(cf: CFrame, w: number, h: number, shutterColor: Color3?, box: boolean, parent: Instance)
	local out = 0.15
	deco({ Name = "Cristal", Size = Vector3.new(w, h, 0.2), CFrame = cf * CFrame.new(0, 0, -0.02), Color = GLASS, Material = Enum.Material.Glass, Reflectance = 0.15 }, parent)
	-- marco
	deco({ Name = "Marco", Size = Vector3.new(w + 0.7, 0.35, 0.4), CFrame = cf * CFrame.new(0, h / 2 + 0.17, -out), Color = TIMBER, Material = Enum.Material.Wood }, parent)
	deco({ Name = "Alfeizar", Size = Vector3.new(w + 1, 0.3, 0.7), CFrame = cf * CFrame.new(0, -h / 2 - 0.15, -0.3), Color = TIMBER, Material = Enum.Material.Wood }, parent)
	for _, x in { -1, 1 } do
		deco({ Name = "Marco", Size = Vector3.new(0.35, h, 0.4), CFrame = cf * CFrame.new(x * (w / 2 + 0.17), 0, -out), Color = TIMBER, Material = Enum.Material.Wood }, parent)
	end
	-- parteluz en cruz
	deco({ Name = "Parteluz", Size = Vector3.new(0.18, h, 0.3), CFrame = cf * CFrame.new(0, 0, -0.08), Color = TIMBER, Material = Enum.Material.Wood }, parent)
	deco({ Name = "Parteluz", Size = Vector3.new(w, 0.18, 0.3), CFrame = cf * CFrame.new(0, 0, -0.08), Color = TIMBER, Material = Enum.Material.Wood }, parent)
	-- contraventanas abiertas
	if shutterColor then
		for _, x in { -1, 1 } do
			local hinge = cf * CFrame.new(x * (w / 2 + 0.35), 0, -0.2)
			local leaf = hinge * CFrame.Angles(0, x * math.rad(-12), 0) * CFrame.new(x * w / 4, 0, -0.1)
			deco({ Name = "Contraventana", Size = Vector3.new(w / 2, h + 0.2, 0.18), CFrame = leaf, Color = shutterColor, Material = Enum.Material.WoodPlanks }, parent)
			deco({ Name = "Travesano", Size = Vector3.new(w / 2 - 0.2, 0.2, 0.1), CFrame = leaf * CFrame.new(0, h * 0.25, -0.12), Color = shutterColor:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood }, parent)
			deco({ Name = "Travesano", Size = Vector3.new(w / 2 - 0.2, 0.2, 0.1), CFrame = leaf * CFrame.new(0, -h * 0.25, -0.12), Color = shutterColor:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood }, parent)
		end
	end
	-- jardinera con flores
	if box then
		local b = cf * CFrame.new(0, -h / 2 - 0.75, -0.55)
		deco({ Name = "Jardinera", Size = Vector3.new(w + 0.4, 0.7, 0.8), CFrame = b, Color = Color3.fromRGB(96, 66, 46), Material = Enum.Material.WoodPlanks }, parent)
		deco({ Name = "Hojas", Size = Vector3.new(w + 0.2, 0.4, 0.6), CFrame = b * CFrame.new(0, 0.45, 0), Color = Color3.fromRGB(70, 110, 52), Material = Enum.Material.LeafyGrass }, parent)
		local colors = { Color3.fromRGB(220, 70, 90), Color3.fromRGB(240, 200, 80), Color3.fromRGB(170, 110, 220), Color3.fromRGB(245, 245, 240) }
		for i = 0, math.floor(w / 0.8) - 1 do
			local x = -w / 2 + 0.4 + i * 0.8
			deco({ Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.42, CFrame = b * CFrame.new(x, 0.7 + rng:NextNumber(-0.1, 0.15), rng:NextNumber(-0.15, 0.15)), Color = colors[rng:NextInteger(1, #colors)], Material = Enum.Material.SmoothPlastic }, parent)
		end
	end
end

-- Una vertiente del tejado hecha de filas de tejas.
-- eave/ridge: puntos (mundo) del alero y de la cumbrera en el centro de la vertiente
local function roofSide(eave: Vector3, ridge: Vector3, right: Vector3, width: number, color: Color3, parent: Instance)
	local along = ridge - eave
	local len = along.Magnitude
	local u = along.Unit
	local normal = right:Cross(u).Unit
	if normal.Y < 0 then
		normal = -normal
	end
	-- capa de base (sin huecos)
	local base = CFrame.fromMatrix((eave + ridge) / 2 - normal * 0.25, right, normal)
	part({ Name = "Tejado", Size = Vector3.new(width, 0.5, len + 0.6), CFrame = base, Color = color:Lerp(Color3.new(0, 0, 0), 0.35), Material = Enum.Material.Slate }, parent)
	-- filas de tejas, cada una un poco levantada por abajo: se ve el escalón
	local rows = math.max(5, math.floor(len / 1.25))
	local rowLen = len / rows
	for i = 0, rows - 1 do
		local center = eave + u * (rowLen * (i + 0.5)) + normal * 0.18
		local cf = CFrame.fromMatrix(center, right, normal)
		-- en este marco el +Z local apunta hacia el alero
		if cf.LookVector:Dot(u) < 0 then
			cf = CFrame.fromMatrix(center, -right, normal)
		end
		local shade = (i % 2 == 0) and color or color:Lerp(Color3.new(0, 0, 0), 0.12)
		deco({ Name = "Tejas", Size = Vector3.new(width + 0.2, 0.32, rowLen * 1.3), CFrame = cf * CFrame.Angles(math.rad(-5), 0, 0), Color = shade:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.05)), Material = Enum.Material.Slate }, parent)
	end
end

local function house(pos: Vector3, rotY: number, wallColor: Color3, roofColor: Color3, parent: Instance)
	local m = model("Casa", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, math.rad(rotY), 0)
	local w, d = 20, 15 -- planta del piso bajo
	local h1, h2 = 7.5, 6.5 -- altura de cada piso
	local over = 0.9 -- vuelo del piso alto
	local W, D = w + over * 2, d + over * 2
	local floor2 = 1.2 + h1
	local roofY = floor2 + h2
	local rise = 7.5
	local shutter = roofColor:Lerp(Color3.fromRGB(60, 50, 40), 0.35)

	-- Cimientos y piso bajo de piedra
	part({ Name = "Cimientos", Size = Vector3.new(w + 1.4, 2, d + 1.4), CFrame = base * CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(96, 92, 88), Material = Enum.Material.Cobblestone }, m)
	part({ Name = "MuroPiedra", Size = Vector3.new(w, h1, d), CFrame = base * CFrame.new(0, 1.2 + h1 / 2, 0), Color = STONE_WALL, Material = Enum.Material.Cobblestone }, m)
	-- esquinas de sillería
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			for k = 0, 3 do
				local big = k % 2 == 0
				deco({ Name = "Sillar", Size = Vector3.new(big and 2 or 1.3, h1 / 4 - 0.1, big and 1.3 or 2), CFrame = base * CFrame.new(x * (w / 2 - (big and 0.85 or 0.5)), 1.2 + h1 / 8 + k * h1 / 4, z * (d / 2 - (big and 0.5 or 0.85))), Color = Color3.fromRGB(176, 168, 154), Material = Enum.Material.Slate }, m)
			end
			-- tapa exterior de la esquina
			deco({ Name = "Esquina", Size = Vector3.new(1.4, h1, 1.4), CFrame = base * CFrame.new(x * (w / 2 - 0.55), 1.2 + h1 / 2, z * (d / 2 - 0.55)), Color = Color3.fromRGB(170, 162, 148), Material = Enum.Material.Slate }, m)
		end
	end

	-- Piso alto de entramado
	part({ Name = "Paredes", Size = Vector3.new(W, h2, D), CFrame = base * CFrame.new(0, floor2 + h2 / 2, 0), Color = wallColor, Material = Enum.Material.Plaster }, m)
	-- viga de suelo y de techo alrededor
	for _, y in { floor2 + 0.35, roofY - 0.3 } do
		for _, z in { -1, 1 } do
			deco({ Name = "Viga", Size = Vector3.new(W + 0.3, 0.7, 0.4), CFrame = base * CFrame.new(0, y, z * (D / 2 + 0.1)), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
		for _, x in { -1, 1 } do
			deco({ Name = "Viga", Size = Vector3.new(0.4, 0.7, D + 0.3), CFrame = base * CFrame.new(x * (W / 2 + 0.1), y, 0), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
	end
	-- pies derechos y cruces de San Andrés
	local postsX = { -W / 2, -7.5, -2.6, 2.6, 7.5, W / 2 }
	for _, z in { -1, 1 } do
		for _, x in postsX do
			deco({ Name = "Pie", Size = Vector3.new(0.5, h2, 0.4), CFrame = base * CFrame.new(x, floor2 + h2 / 2, z * (D / 2 + 0.1)), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
		for _, side in { -1, 1 } do
			local cx = side * (W / 2 - 1.7)
			for _, ang in { 1, -1 } do
				deco({ Name = "Cruz", Size = Vector3.new(0.35, h2 * 1.1, 0.35), CFrame = base * CFrame.new(cx, floor2 + h2 / 2, z * (D / 2 + 0.12)) * CFrame.Angles(0, 0, ang * math.rad(32)), Color = TIMBER, Material = Enum.Material.Wood }, m)
			end
		end
	end
	for _, x in { -1, 1 } do
		for _, z in { -D / 2 + 3.5, 0, D / 2 - 3.5 } do
			deco({ Name = "Pie", Size = Vector3.new(0.4, h2, 0.5), CFrame = base * CFrame.new(x * (W / 2 + 0.1), floor2 + h2 / 2, z), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
	end
	-- cabezas de viga bajo el vuelo
	for i = 0, 7 do
		local x = -W / 2 + 1.2 + i * (W - 2.4) / 7
		for _, z in { -1, 1 } do
			deco({ Name = "Canecillo", Size = Vector3.new(0.5, 0.5, over + 0.6), CFrame = base * CFrame.new(x, floor2 - 0.2, z * (d / 2 + over / 2 - 0.2)), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
	end

	-- Tejado a dos aguas (cumbrera a lo largo de X)
	local eaveOut = 1.4
	local right = (base * CFrame.Angles(0, 0, 0)).RightVector
	local roofW = W + 2.4
	for _, z in { -1, 1 } do
		local eave = (base * CFrame.new(0, roofY - 0.4, z * (D / 2 + eaveOut))).Position
		local ridge = (base * CFrame.new(0, roofY + rise, 0)).Position
		roofSide(eave, ridge, right, roofW, roofColor, m)
	end
	deco({ Name = "Cumbrera", Size = Vector3.new(roofW + 0.4, 0.8, 1.1), CFrame = base * CFrame.new(0, roofY + rise + 0.2, 0), Color = roofColor:Lerp(Color3.new(0, 0, 0), 0.45), Material = Enum.Material.Slate }, m)
	-- hastiales (triángulos de los lados) con entramado
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local cf = base * CFrame.new(x * W / 2, roofY + rise / 2, z * D / 4)
			if z > 0 then
				cf *= CFrame.Angles(0, math.rad(180), 0)
			end
			part({ ClassName = "WedgePart", Name = "Hastial", Size = Vector3.new(0.5, rise, D / 2), CFrame = cf, Color = wallColor, Material = Enum.Material.Plaster }, m)
		end
		deco({ Name = "Pendolon", Size = Vector3.new(0.45, rise, 0.45), CFrame = base * CFrame.new(x * (W / 2 + 0.12), roofY + rise / 2, 0), Color = TIMBER, Material = Enum.Material.Wood }, m)
		houseWindow(base * CFrame.new(x * (W / 2 + 0.26), roofY + 2.4, 0) * CFrame.Angles(0, x * math.rad(-90), 0), 1.8, 2, nil, false, m)
	end

	-- Chimenea de piedra
	local chim = base * CFrame.new(w / 2 - 3.5, 0, -2.5)
	part({ Name = "Chimenea", Size = Vector3.new(2.6, roofY + rise + 2.5, 2.6), CFrame = chim * CFrame.new(0, (roofY + rise + 2.5) / 2, 0), Color = Color3.fromRGB(122, 112, 104), Material = Enum.Material.Cobblestone }, m)
	deco({ Name = "Remate", Size = Vector3.new(3.2, 0.5, 3.2), CFrame = chim * CFrame.new(0, roofY + rise + 2.6, 0), Color = Color3.fromRGB(90, 86, 82), Material = Enum.Material.Slate }, m)
	local smokeTop = deco({ Name = "SalidaHumo", Size = Vector3.new(1.6, 0.3, 1.6), CFrame = chim * CFrame.new(0, roofY + rise + 2.9, 0), Color = Color3.fromRGB(25, 25, 25) }, m)
	emitter(smokeTop, {
		Color = ColorSequence.new(Color3.fromRGB(190, 190, 195), Color3.fromRGB(140, 140, 150)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(5, 7),
		Rate = 3,
		Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(1.2, 0.4, 0),
		RotSpeed = NumberRange.new(-20, 20),
		Rotation = NumberRange.new(0, 360),
	})

	-- Puerta (fachada +Z) con dintel, herrajes y escalones
	local front = d / 2 + 0.12
	local doorCf = base * CFrame.new(0, 1.2 + 3.1, front) * CFrame.Angles(0, math.rad(180), 0)
	deco({ Name = "Puerta", Size = Vector3.new(3.8, 6.2, 0.3), CFrame = doorCf, Color = Color3.fromRGB(102, 66, 42), Material = Enum.Material.WoodPlanks }, m)
	for _, y in { -2, 0.2, 2.2 } do
		deco({ Name = "Herraje", Size = Vector3.new(3, 0.25, 0.1), CFrame = doorCf * CFrame.new(-0.3, y, -0.2), Color = Color3.fromRGB(40, 38, 38), Material = Enum.Material.Metal }, m)
	end
	deco({ Name = "Aldaba", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, CFrame = doorCf * CFrame.new(1.3, -0.2, -0.3), Color = Color3.fromRGB(200, 160, 70), Material = Enum.Material.Metal }, m)
	deco({ Name = "Dintel", Size = Vector3.new(5.2, 0.9, 0.9), CFrame = base * CFrame.new(0, 1.2 + 6.6, front + 0.2), Color = Color3.fromRGB(170, 162, 148), Material = Enum.Material.Slate }, m)
	for _, x in { -1, 1 } do
		deco({ Name = "Jamba", Size = Vector3.new(0.8, 6.3, 0.8), CFrame = base * CFrame.new(x * 2.4, 1.2 + 3.15, front + 0.2), Color = Color3.fromRGB(170, 162, 148), Material = Enum.Material.Slate }, m)
	end
	part({ Name = "Escalon", Size = Vector3.new(6, 0.6, 2.2), CFrame = base * CFrame.new(0, 0.3, front + 1.3), Color = Color3.fromRGB(150, 144, 136), Material = Enum.Material.Slate }, m)
	-- farol junto a la puerta
	local lampCf = base * CFrame.new(3.6, 1.2 + 5.6, front + 0.6)
	deco({ Name = "Soporte", Size = Vector3.new(0.2, 0.2, 1), CFrame = lampCf * CFrame.new(0, 0.9, -0.3), Color = Color3.fromRGB(35, 35, 38), Material = Enum.Material.Metal }, m)
	deco({ Name = "FarolMarco", Size = Vector3.new(0.9, 1.2, 0.9), CFrame = lampCf, Color = Color3.fromRGB(35, 35, 38), Material = Enum.Material.Metal, Transparency = 0.55 }, m)
	local flame = deco({ Name = "Farolillo", Size = Vector3.new(0.5, 0.7, 0.5), CFrame = lampCf, Color = C.WarmLight, Material = Enum.Material.Neon }, m)
	light(flame, C.WarmLight, 16, 1.1, true)

	-- Ventanas del piso bajo (fachada y laterales)
	for _, x in { -6.2, 6.2 } do
		houseWindow(base * CFrame.new(x, 1.2 + 4, front + 0.05) * CFrame.Angles(0, math.rad(180), 0), 2.6, 2.8, shutter, false, m)
	end
	for _, x in { -1, 1 } do
		houseWindow(base * CFrame.new(x * (w / 2 + 0.17), 1.2 + 4, 0) * CFrame.Angles(0, x * math.rad(-90), 0), 2.4, 2.6, shutter, false, m)
	end
	-- Ventanas del piso alto, con jardineras
	for _, x in { -5, 0, 5 } do
		houseWindow(base * CFrame.new(x, floor2 + h2 / 2 + 0.3, D / 2 + 0.17) * CFrame.Angles(0, math.rad(180), 0), 2.2, 2.4, shutter, true, m)
		houseWindow(base * CFrame.new(x, floor2 + h2 / 2 + 0.3, -D / 2 - 0.17), 2.2, 2.4, shutter, false, m)
	end

	-- Detalles junto a la casa
	barrel((base * CFrame.new(-w / 2 + 1, 0, d / 2 + 2)).Position, m)
	crate((base * CFrame.new(-w / 2 + 3.2, 0, d / 2 + 2.4)).Position, 1.8, m)
	local pile = base * CFrame.new(w / 2 + 1.6, 0, 2)
	for row = 0, 2 do
		for i = 0, 3 - row do
			deco({ Name = "Lena", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 0.8, 0.8), CFrame = pile * CFrame.new(0, 0.4 + row * 0.7, -1.2 + i * 0.8 + row * 0.4) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(120, 88, 60), Material = Enum.Material.Wood }, m)
		end
	end
end

----------------------------------------------------------------------
-- NPCs
----------------------------------------------------------------------
type NpcStyle = {
	Shirt: Color3,
	Pants: Color3,
	Hair: Color3?,
	Hat: Color3?,
	Cape: Color3?,
	Apron: Color3?,
	Beard: Color3?,
	Prop: string?, -- "Espada" o "Martillo"
	Body: string?, -- "Mujer" u "Hombre": cuerpo redondeado de Roblox en vez del de bloques
	HairAsset: number?, -- pelo del catálogo de Roblox (si no carga, se usa el de piezas)
	HairAssets: { number }?, -- varios pelos para probar en orden (el primero que cargue)
	Skirt: Color3?, -- falda o faldón largo (vuelo en forma de campana)
	Slim: boolean?, -- cuerpo más estilizado
	Face: number?,
}

-- Cuerpos de Roblox (paquetes gratuitos "Woman" y "Man"): Torso, brazos y piernas
local BODY_PACKS = {
	Mujer = { Torso = 86500185, LeftArm = 86499666, RightArm = 86499698, LeftLeg = 86499716, RightLeg = 86499753 },
	Hombre = { Torso = 86500008, LeftArm = 86500036, RightArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078 },
}

-- NPC de bloques (solo si falla el cuerpo R15)
local function npcBlocks(name: string, title: string, pos: Vector3, lookAt: Vector3, style: NpcStyle, actionText: string): ProximityPrompt
	local m = model(name, mapFolder)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	local skin = Color3.fromRGB(234, 190, 150)
	local boots = Color3.fromRGB(60, 40, 30)
	for _, x in { -0.5, 0.5 } do
		part({ Name = "Pierna", Size = Vector3.new(0.95, 2, 1), CFrame = cf * CFrame.new(x, 1.2, 0), Color = style.Pants, Material = Enum.Material.Fabric }, m)
		part({ Name = "Bota", Size = Vector3.new(1, 0.8, 1.2), CFrame = cf * CFrame.new(x, 0.4, -0.1), Color = boots, Material = Enum.Material.Fabric }, m)
	end
	local torso = part({ Name = "Torso", Size = Vector3.new(2, 2, 1), CFrame = cf * CFrame.new(0, 3.2, 0), Color = style.Shirt, Material = Enum.Material.Fabric }, m)
	deco({ Name = "Cinturon", Size = Vector3.new(2.05, 0.35, 1.05), CFrame = cf * CFrame.new(0, 2.35, 0), Color = Color3.fromRGB(60, 40, 25), Material = Enum.Material.Fabric }, m)
	deco({ Name = "Hebilla", Size = Vector3.new(0.45, 0.35, 0.1), CFrame = cf * CFrame.new(0, 2.35, -0.55), Color = Color3.fromRGB(230, 190, 80), Material = Enum.Material.Metal }, m)
	for _, x in { -1.5, 1.5 } do
		part({ Name = "Brazo", Size = Vector3.new(1, 2, 1), CFrame = cf * CFrame.new(x, 3.2, 0), Color = style.Shirt, Material = Enum.Material.Fabric }, m)
		deco({ Name = "Mano", Size = Vector3.new(0.9, 0.6, 0.9), CFrame = cf * CFrame.new(x, 1.95, 0), Color = skin }, m)
	end
	local head = part({ Name = "Cabeza", Size = Vector3.new(1.3, 1.3, 1.3), CFrame = cf * CFrame.new(0, 4.85, 0), Color = skin }, m)
	for _, x in { -0.3, 0.3 } do
		deco({ Name = "Ojo", Size = Vector3.new(0.2, 0.22, 0.1), CFrame = cf * CFrame.new(x, 5, -0.66), Color = Color3.fromRGB(30, 30, 40) }, m)
	end
	deco({ Name = "Sonrisa", Size = Vector3.new(0.5, 0.08, 0.1), CFrame = cf * CFrame.new(0, 4.55, -0.66), Color = Color3.fromRGB(150, 70, 60) }, m)
	if style.Hair then
		deco({ Name = "Pelo", Size = Vector3.new(1.4, 0.5, 1.4), CFrame = cf * CFrame.new(0, 5.6, 0.02), Color = style.Hair, Material = Enum.Material.Fabric }, m)
		deco({ Name = "Melena", Size = Vector3.new(1.4, 1.6, 0.4), CFrame = cf * CFrame.new(0, 4.6, 0.6), Color = style.Hair, Material = Enum.Material.Fabric }, m)
	end
	if style.Hat then
		cylinder({ Name = "Ala", Height = 0.2, Diameter = 2.4, CFrame = cf * CFrame.new(0, 5.55, 0), Color = style.Hat, Material = Enum.Material.Fabric, CanCollide = false }, m)
		cylinder({ Name = "Copa", Height = 0.9, Diameter = 1.4, CFrame = cf * CFrame.new(0, 6, 0), Color = style.Hat, Material = Enum.Material.Fabric, CanCollide = false }, m)
	end
	if style.Beard then
		deco({ Name = "Barba", Size = Vector3.new(1.2, 0.9, 0.4), CFrame = cf * CFrame.new(0, 4.3, -0.55), Color = style.Beard, Material = Enum.Material.Fabric }, m)
	end
	if style.Cape then
		deco({ Name = "Capa", Size = Vector3.new(2.2, 3.8, 0.15), CFrame = cf * CFrame.new(0, 2.5, 0.6) * CFrame.Angles(math.rad(6), 0, 0), Color = style.Cape, Material = Enum.Material.Fabric }, m)
		for _, x in { -1, 1 } do
			deco({ Name = "Hombrera", Size = Vector3.new(1.2, 0.5, 1.2), CFrame = cf * CFrame.new(x * 1.5, 4.3, 0), Color = Color3.fromRGB(190, 190, 200), Material = Enum.Material.Metal, Reflectance = 0.2 }, m)
		end
	end
	if style.Skirt then
		-- falda en campana: anillos cada vez más anchos hacia abajo
		for i = 0, 2 do
			ellipsoid(lower, { Name = "Falda", Size = Vector3.new(1.95 + i * 0.22, 0.6, 1.2 + i * 0.16), Color = style.Skirt:Lerp(Color3.new(0, 0, 0), i * 0.05), Material = Enum.Material.Fabric }, CFrame.new(0, -0.25 - i * 0.32, 0.02))
		end
		ellipsoid(lower, { Name = "Ribete", Size = Vector3.new(2.45, 0.16, 1.58), Color = Color3.fromRGB(214, 176, 80), Material = Enum.Material.Metal }, CFrame.new(0, -0.95, 0.02))
	end
	if style.Apron then
		deco({ Name = "Delantal", Size = Vector3.new(1.8, 3, 0.15), CFrame = cf * CFrame.new(0, 2.2, -0.55), Color = style.Apron, Material = Enum.Material.Fabric }, m)
	end
	if style.Prop == "Espada" then
		deco({ Name = "Vaina", Size = Vector3.new(0.3, 3, 0.5), CFrame = cf * CFrame.new(-1.15, 1.6, 0.2) * CFrame.Angles(math.rad(15), 0, 0), Color = Color3.fromRGB(70, 40, 30), Material = Enum.Material.Fabric }, m)
		deco({ Name = "Pomo", Size = Vector3.new(0.3, 0.9, 0.3), CFrame = cf * CFrame.new(-1.15, 3.4, 0.65) * CFrame.Angles(math.rad(15), 0, 0), Color = Color3.fromRGB(230, 190, 80), Material = Enum.Material.Metal }, m)
	elseif style.Prop == "Martillo" then
		deco({ Name = "Mango", Size = Vector3.new(0.3, 2.6, 0.3), CFrame = cf * CFrame.new(1.5, 2.6, -0.6) * CFrame.Angles(math.rad(-30), 0, 0), Color = C.Wood, Material = Enum.Material.Wood }, m)
		deco({ Name = "Cabeza", Size = Vector3.new(0.8, 0.8, 1.4), CFrame = cf * CFrame.new(1.5, 3.7, -1.3) * CFrame.Angles(math.rad(-30), 0, 0), Color = Color3.fromRGB(70, 70, 75), Material = Enum.Material.Metal }, m)
	end
	m.PrimaryPart = torso

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 80
	billboard.Parent = head
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.6, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = name
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextColor3 = Color3.fromRGB(255, 230, 120)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Parent = billboard
	local titleLabel = nameLabel:Clone()
	titleLabel.Size = UDim2.new(1, 0, 0.4, 0)
	titleLabel.Position = UDim2.fromScale(0, 0.6)
	titleLabel.Text = title
	titleLabel.TextColor3 = Color3.fromRGB(230, 230, 230)
	titleLabel.Font = Enum.Font.Gotham
	titleLabel.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = name
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = torso
	return prompt
end

-- NPC con cuerpo R15 de Roblox (articulado, con cara y animación de estar de pie).
-- Los adornos (pelo, barba, capa, delantal, armas) son piezas soldadas al cuerpo.
local NPC_IDLE = "rbxassetid://507766666" -- animación de reposo R15 de Roblox

local function attach(m: Model, bodyPart: BasePart?, props: { [string]: any }, offset: CFrame): BasePart?
	if not bodyPart then
		return nil
	end
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.Massless = true
	local p = part(props, m)
	p.Anchored = false
	p.CFrame = bodyPart.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bodyPart
	weld.Part1 = p
	weld.Parent = p
	return p
end

local function humanoidNpc(name: string, pos: Vector3, lookAt: Vector3, style: NpcStyle): (Model?, BasePart?, BasePart?)
	local skin = Color3.fromRGB(226, 178, 140)
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skin
	desc.TorsoColor = style.Shirt
	desc.LeftArmColor = style.Shirt
	desc.RightArmColor = style.Shirt
	desc.LeftLegColor = style.Pants
	desc.RightLegColor = style.Pants
	desc.HeightScale = 1.02
	desc.DepthScale = 1
	desc.WidthScale = style.Beard and 1.08 or 0.95
	local function create()
		return pcall(function()
			return game:GetService("Players"):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	-- primero con cuerpo redondeado y cara; si algo no carga, cada vez más sencillo
	local pack = style.Body and BODY_PACKS[style.Body]
	if pack then
		for k, v in pack do
			(desc :: any)[k] = v
		end
	end
	if style.Face then
		desc.Face = style.Face
	end
	local ok, m = create()
	if not ok and style.Face then
		warn("[World] Cara del NPC " .. name .. " no cargó: " .. tostring(m))
		desc.Face = 0
		ok, m = create()
	end
	if not ok and pack then
		warn("[World] Cuerpo del NPC " .. name .. " no cargó: " .. tostring(m))
		for k in pack do
			(desc :: any)[k] = 0
		end
		ok, m = create()
	end
	if not ok or not m then
		warn("[World] No se pudo crear el NPC humano " .. name .. ": " .. tostring(m))
		return nil
	end
	local model = m :: Model
	model.Name = name
	-- con las articulaciones nuevas (AnimationConstraint) las uniones son blandas y el
	-- cuerpo de un NPC quieto se desplomaba: se vuelven rígidas como un Motor6D
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			pcall(function()
				(d :: any).IsKinematic = true
			end)
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	-- altura del centro sobre el suelo medida con los pies (HipHeight puede venir a 0
	-- con las articulaciones nuevas y el NPC quedaba medio enterrado)
	local hipHeight = humanoid.HipHeight + root.Size.Y / 2
	local foot = model:FindFirstChild("LeftFoot") :: BasePart?
	if foot then
		local bottom = root.CFrame:PointToObjectSpace(foot.Position).Y - foot.Size.Y / 2
		if -bottom > hipHeight + 0.2 then
			hipHeight = -bottom
		end
	end
	model:PivotTo(CFrame.lookAt(pos + Vector3.new(0, hipHeight, 0), Vector3.new(lookAt.X, pos.Y + hipHeight, lookAt.Z)))
	model.Parent = mapFolder

	local head = model:FindFirstChild("Head") :: BasePart
	local upper = model:FindFirstChild("UpperTorso") :: BasePart
	local lower = model:FindFirstChild("LowerTorso") :: BasePart
	-- botas
	for _, foot in { "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg" } do
		local p = model:FindFirstChild(foot) :: BasePart?
		if p then
			p.Color = Color3.fromRGB(58, 40, 30)
		end
	end
	for _, hand in { "LeftHand", "RightHand" } do
		local p = model:FindFirstChild(hand) :: BasePart?
		if p then
			p.Color = skin
		end
	end
	-- Cuerpo redondeado: las piezas de bloque del R15 se vuelven invisibles y encima se
	-- sueldan elipsoides del mismo color, que siguen a la animación (así no se ve cuadrado)
	local SPH = Enum.MeshType.Sphere
	local function ellipsoid(bodyPart: BasePart?, props: { [string]: any }, offset: CFrame): BasePart?
		local p = attach(model, bodyPart, props, offset)
		if p then
			Instance.new("SpecialMesh", p).MeshType = SPH
		end
		return p
	end
	local slim = style.Slim and 0.9 or 1
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Name ~= "Head" then
			local s = d.Size
			-- el color se saca del estilo: los BodyColors de Roblox aún no se han aplicado aquí
			local n0 = d.Name
			local color = if n0:find("Hand") then skin
				elseif n0:find("Foot") then Color3.fromRGB(58, 40, 30)
				elseif n0:find("Leg") then (if n0:find("Lower") then Color3.fromRGB(58, 40, 30) else style.Pants)
				else style.Shirt
			if n0 == "LowerTorso" then
				color = style.Pants
			end
			local props = { Name = "Forma" .. d.Name, Color = color, Material = Enum.Material.SmoothPlastic }
			local n = d.Name
			if n == "UpperTorso" then
				-- pecho y hombros
				props.Size = Vector3.new(s.X * 0.98 * slim, s.Y * 1.12, s.Z * 1.08)
				ellipsoid(d, props, CFrame.new(0, 0.05, 0))
				ellipsoid(d, { Name = "FormaHombros", Color = style.Shirt, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(s.X * 1.12 * slim, s.Y * 0.5, s.Z * 0.95) }, CFrame.new(0, s.Y * 0.3, 0))
			elseif n == "LowerTorso" then
				props.Size = Vector3.new(s.X * 0.9 * slim, s.Y * 2.6, s.Z * 1.02)
				ellipsoid(d, props, CFrame.new(0, 0.05, 0))
			elseif n:find("Foot") then
				props.Size = Vector3.new(s.X * 0.95, s.Y * 1.7, s.Z * 1.3)
				ellipsoid(d, props, CFrame.new(0, 0.02, -0.1))
			elseif n:find("Hand") then
				props.Size = Vector3.new(s.X * 0.85, s.Y * 1.1, s.Z * 0.85)
				ellipsoid(d, props, CFrame.new())
			else
				-- brazos y piernas: alargados para que se unan sin hueco en codos y rodillas
				props.Size = Vector3.new(s.X * 0.82 * slim, s.Y * 1.3, s.Z * 0.82 * slim)
				ellipsoid(d, props, CFrame.new())
			end
			d.Transparency = 1
		end
	end
	-- la cara del R15 sigue en la cabeza (ya es redonda)

	-- cinturón con hebilla
	attach(model, lower, { Name = "Cinturon", Size = Vector3.new(2.05, 0.3, 1.1), Color = Color3.fromRGB(62, 42, 28), Material = Enum.Material.Fabric }, CFrame.new(0, 0.25, 0))
	attach(model, lower, { Name = "Hebilla", Size = Vector3.new(0.4, 0.3, 0.1), Color = Color3.fromRGB(214, 176, 80), Material = Enum.Material.Metal }, CFrame.new(0, 0.25, -0.58))
	local hasHair = false
	local hairList = style.HairAssets or (style.HairAsset and { style.HairAsset }) or {}
	for _, id in hairList do
		local okHair, asset = pcall(function()
			return game:GetService("InsertService"):LoadAsset(id)
		end)
		local accessory = okHair and asset and asset:FindFirstChildWhichIsA("Accessory", true)
		if accessory then
			humanoid:AddAccessory(accessory)
			hasHair = true
			break
		else
			warn("[World] Pelo " .. id .. " del NPC " .. name .. " no cargó: " .. tostring(asset))
		end
	end
	if style.Hair and not hasHair then
		-- melena larga redondeada: casquete, flequillo de lado, mechones y trenza de bolas
		local hair = style.Hair
		local hairDark = hair:Lerp(Color3.new(0, 0, 0), 0.18)
		local SATIN = Enum.Material.SmoothPlastic
		ellipsoid(head, { Name = "Pelo", Size = Vector3.new(1.42, 1.0, 1.45), Color = hair, Material = SATIN }, CFrame.new(0, 0.3, 0.08))
		ellipsoid(head, { Name = "Flequillo", Size = Vector3.new(1.0, 0.42, 0.5), Color = hair, Material = SATIN }, CFrame.new(-0.18, 0.5, -0.5) * CFrame.Angles(0, 0, math.rad(12)))
		ellipsoid(head, { Name = "Melena", Size = Vector3.new(1.4, 2.0, 0.7), Color = hairDark, Material = SATIN }, CFrame.new(0, -0.45, 0.42))
		for _, x in { -1, 1 } do
			ellipsoid(head, { Name = "Mechon", Size = Vector3.new(0.38, 1.5, 0.55), Color = hair, Material = SATIN }, CFrame.new(x * 0.6, -0.25, -0.08) * CFrame.Angles(0, 0, math.rad(x * 4)))
		end
		for i = 0, 3 do
			ellipsoid(head, { Name = "Trenza", Size = Vector3.new(0.5 - i * 0.06, 0.55, 0.5 - i * 0.06), Color = i % 2 == 0 and hair or hairDark, Material = SATIN }, CFrame.new(0, -1.4 - i * 0.42, 0.62 + i * 0.03))
		end
		ellipsoid(head, { Name = "Lazo", Size = Vector3.new(0.5, 0.22, 0.3), Color = Color3.fromRGB(214, 176, 80), Material = Enum.Material.Metal }, CFrame.new(0, -1.2, 0.6))
	end
	if style.Beard then
		local beard = attach(model, head, { Name = "Barba", Size = Vector3.new(1.15, 1.1, 0.75), Color = style.Beard, Material = Enum.Material.Fabric }, CFrame.new(0, -0.5, -0.35))
		if beard then
			Instance.new("SpecialMesh", beard).MeshType = Enum.MeshType.Sphere
		end
		attach(model, head, { Name = "Bigote", Size = Vector3.new(0.8, 0.2, 0.2), Color = style.Beard, Material = Enum.Material.Fabric }, CFrame.new(0, -0.12, -0.62))
		if not hasHair then
			attach(model, head, { Name = "Pelo", Size = Vector3.new(1.28, 0.3, 1.28), Color = style.Beard, Material = Enum.Material.Fabric }, CFrame.new(0, 0.62, 0.05))
		end
	end
	if style.Cape then
		attach(model, upper, { Name = "Capa", Size = Vector3.new(2.4, 4.2, 0.12), Color = style.Cape, Material = Enum.Material.Fabric }, CFrame.new(0, -1.25, 0.7) * CFrame.Angles(math.rad(9), 0, 0))
		for _, x in { -1, 1 } do
			attach(model, upper, { Name = "PliegueCapa", Size = Vector3.new(0.5, 4.0, 0.16), Color = style.Cape:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Fabric }, CFrame.new(x * 1.05, -1.2, 0.68) * CFrame.Angles(math.rad(9), x * math.rad(-25), 0))
		end
		ellipsoid(upper, { Name = "CuelloPiel", Size = Vector3.new(1.9, 0.38, 1.2), Color = Color3.fromRGB(236, 230, 220), Material = Enum.Material.Fabric }, CFrame.new(0, 0.78, 0.25))
		local steel = Color3.fromRGB(186, 190, 198)
		local gold = Color3.fromRGB(214, 176, 80)
		-- peto redondeado con ribete dorado y emblema
		local chest = attach(model, upper, { Name = "PetoCurvo", Size = Vector3.new(1.7, 1.3, 0.5), Color = steel, Material = Enum.Material.Metal, Reflectance = 0.12 }, CFrame.new(0, 0.2, -0.36))
		if chest then
			Instance.new("SpecialMesh", chest).MeshType = Enum.MeshType.Sphere
		end
		attach(model, upper, { Name = "Emblema", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, 0.5, 0.5), Color = gold, Material = Enum.Material.Metal }, CFrame.new(0, 0.3, -0.62) * CFrame.Angles(0, math.rad(90), 0))
		attach(model, upper, { Name = "Gorguera", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 1.25, 1.25), Color = steel, Material = Enum.Material.Metal }, CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)))
		-- hombreras redondas en capas
		for _, x in { -1, 1 } do
			for i = 0, 1 do
				local p = attach(model, upper, { Name = "Espaldar", Size = Vector3.new(1.0 - i * 0.14, 0.55, 1.1 - i * 0.1), Color = i == 0 and steel or gold, Material = Enum.Material.Metal, Reflectance = 0.12 }, CFrame.new(x * (1.2 + i * 0.1), 0.7 - i * 0.26, 0) * CFrame.Angles(0, 0, x * math.rad(-18 - i * 10)))
				if p then
					Instance.new("SpecialMesh", p).MeshType = Enum.MeshType.Sphere
				end
			end
		end
		-- faldar de láminas y brazales
		for i = 0, 4 do
			local a = math.rad(-60 + i * 30)
			attach(model, lower, { Name = "Faldar", Size = Vector3.new(0.55, 0.9, 0.08), Color = i % 2 == 0 and steel or Color3.fromRGB(30, 50, 120), Material = i % 2 == 0 and Enum.Material.Metal or Enum.Material.Fabric }, CFrame.Angles(0, a, 0) * CFrame.new(0, -0.35, -0.62) * CFrame.Angles(math.rad(-8), 0, 0))
		end
		for _, armName in { "LeftLowerArm", "RightLowerArm" } do
			local arm = model:FindFirstChild(armName) :: BasePart?
			attach(model, arm, { Name = "Brazal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.75, 0.62, 0.62), Color = steel, Material = Enum.Material.Metal }, CFrame.new(0, -0.05, 0) * CFrame.Angles(0, 0, math.rad(90)))
		end
		for _, legName in { "LeftLowerLeg", "RightLowerLeg" } do
			local leg = model:FindFirstChild(legName) :: BasePart?
			attach(model, leg, { Name = "Greba", Size = Vector3.new(0.5, 0.9, 0.2), Color = steel, Material = Enum.Material.Metal }, CFrame.new(0, 0, -0.3))
		end
	end
	if style.Apron then
		attach(model, upper, { Name = "Delantal", Size = Vector3.new(1.7, 3.2, 0.12), Color = style.Apron, Material = Enum.Material.Leather }, CFrame.new(0, -1.1, -0.56))
	end
	if style.Prop == "Espada" then
		attach(model, lower, { Name = "Vaina", Size = Vector3.new(0.3, 3, 0.45), Color = Color3.fromRGB(66, 40, 28), Material = Enum.Material.Leather }, CFrame.new(-1.05, -1, 0.15) * CFrame.Angles(math.rad(18), 0, 0))
		attach(model, lower, { Name = "Pomo", Size = Vector3.new(0.25, 0.9, 0.25), Color = Color3.fromRGB(214, 176, 80), Material = Enum.Material.Metal }, CFrame.new(-1.05, 0.8, -0.45) * CFrame.Angles(math.rad(18), 0, 0))
	elseif style.Prop == "Martillo" then
		local hand = model:FindFirstChild("RightHand") :: BasePart?
		attach(model, hand, { Name = "Mango", Size = Vector3.new(0.25, 2.4, 0.25), Color = C.Wood, Material = Enum.Material.Wood }, CFrame.new(0, -0.2, -0.4) * CFrame.Angles(math.rad(-80), 0, 0))
		attach(model, hand, { Name = "Maza", Size = Vector3.new(0.75, 0.75, 1.3), Color = Color3.fromRGB(70, 70, 75), Material = Enum.Material.Metal }, CFrame.new(0, -0.4, -1.55) * CFrame.Angles(math.rad(-80), 0, 0))
	end

	-- animación de reposo (respira y se mueve un poco)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local anim = Instance.new("Animation")
	anim.AnimationId = NPC_IDLE
	local okAnim, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	if okAnim and track then
		track.Looped = true
		track:Play()
	end
	return model, head, root
end

local function npc(name: string, title: string, pos: Vector3, lookAt: Vector3, style: NpcStyle, actionText: string): ProximityPrompt
	-- se pone sobre el terreno real (en la plaza está algo más alto que la altura dada)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), params)
	if hit and hit.Position.Y > pos.Y then
		pos = Vector3.new(pos.X, hit.Position.Y, pos.Z)
	end
	local m, head, root = humanoidNpc(name, pos, lookAt, style)
	if not m or not head or not root then
		return npcBlocks(name, title, pos, lookAt, style, actionText)
	end
	-- cartel al estilo SAO: rombo verde de NPC, nombre limpio y oficio en naranja
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 64)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 80
	billboard.Parent = head
	local marker = Instance.new("TextLabel")
	marker.Size = UDim2.new(1, 0, 0.26, 0)
	marker.BackgroundTransparency = 1
	marker.Text = "◆"
	marker.TextScaled = true
	marker.Font = Enum.Font.GothamBold
	marker.TextColor3 = Color3.fromRGB(110, 230, 120)
	marker.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	marker.TextStrokeTransparency = 0.4
	marker.Parent = billboard
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.42, 0)
	nameLabel.Position = UDim2.fromScale(0, 0.28)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = name
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextStrokeTransparency = 0.25
	nameLabel.TextStrokeColor3 = Color3.fromRGB(20, 22, 28)
	nameLabel.Parent = billboard
	local titleLabel = nameLabel:Clone()
	titleLabel.Size = UDim2.new(1, 0, 0.26, 0)
	titleLabel.Position = UDim2.fromScale(0, 0.72)
	titleLabel.Text = string.upper(title)
	titleLabel.TextColor3 = Color3.fromRGB(255, 170, 70)
	titleLabel.Font = Enum.Font.Michroma
	titleLabel.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = name
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = root
	return prompt
end

----------------------------------------------------------------------
-- Villa Aurora
----------------------------------------------------------------------
local function stall(pos: Vector3, lookAt: Vector3, colorA: Color3, colorB: Color3, goods: { Color3 }, parent: Instance)
	local m = model("Puesto", parent)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	-- mostrador de tablas con patas
	part({ Name = "Mostrador", Size = Vector3.new(8, 0.4, 3), CFrame = cf * CFrame.new(0, 3, 0), Color = Color3.fromRGB(122, 88, 60), Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "Frente", Size = Vector3.new(8, 2.6, 0.3), CFrame = cf * CFrame.new(0, 1.5, -1.35), Color = Color3.fromRGB(104, 74, 50), Material = Enum.Material.WoodPlanks }, m)
	-- postes y toldo de tela con borde de picos
	for _, x in { -3.8, 3.8 } do
		for _, z in { -1.4, 1.6 } do
			part({ Name = "Poste", Size = Vector3.new(0.45, 8, 0.45), CFrame = cf * CFrame.new(x, 4, z), Color = TIMBER, Material = Enum.Material.Wood }, m)
		end
	end
	local awning = cf * CFrame.new(0, 8, 0.1) * CFrame.Angles(math.rad(-16), 0, 0)
	for i = 0, 5 do
		local stripe = awning * CFrame.new(-3.75 + i * 1.5, 0, 0)
		local color = i % 2 == 0 and colorA or colorB
		deco({ Name = "Toldo", Size = Vector3.new(1.5, 0.15, 4.6), CFrame = stripe, Color = color, Material = Enum.Material.Fabric }, m)
		deco({ ClassName = "WedgePart", Name = "Pico", Size = Vector3.new(0.1, 0.7, 1.5), CFrame = stripe * CFrame.new(0, -0.4, -2.3) * CFrame.Angles(0, math.rad(90), math.rad(180)), Color = color, Material = Enum.Material.Fabric }, m)
	end
	-- cestas con productos (muchas piezas pequeñas)
	for c = 0, 2 do
		local basket = cf * CFrame.new(-2.6 + c * 2.6, 3.55, 0.1)
		deco({ Name = "Cesta", Size = Vector3.new(2.2, 0.7, 1.8), CFrame = basket, Color = Color3.fromRGB(150, 112, 66), Material = Enum.Material.Fabric }, m)
		local color = goods[(c % #goods) + 1]
		for _ = 1, 9 do
			deco({ Name = "Producto", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(0.45, 0.6), CFrame = basket * CFrame.new(rng:NextNumber(-0.8, 0.8), 0.45 + rng:NextNumber(0, 0.25), rng:NextNumber(-0.6, 0.6)), Color = color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2)), Material = Enum.Material.SmoothPlastic }, m)
		end
	end
	-- farolillo colgado del toldo
	local lamp = deco({ Name = "Farolillo", Size = Vector3.new(0.6, 0.8, 0.6), CFrame = cf * CFrame.new(3.4, 6.6, -1.4), Color = C.WarmLight, Material = Enum.Material.Neon }, m)
	light(lamp, C.WarmLight, 12, 0.8)
	crate((cf * CFrame.new(5.5, 0, 0.5)).Position, 2.2, m)
	crate((cf * CFrame.new(5.6, 2.2, 0.4)).Position, 1.4, m)
	barrel((cf * CFrame.new(-5.5, 0, 1)).Position, m)
end

-- Pozo de piedra con tejadillo, polea y cubo
local function well(pos: Vector3, parent: Instance)
	local m = model("Pozo", parent)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		part({ Name = "Brocal", Size = Vector3.new(1.9, 2.6, 1), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2.6, 1.3, math.sin(a) * 2.6)) * CFrame.Angles(0, -a + math.pi / 2, 0), Color = Color3.fromRGB(140, 132, 122):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), Material = Enum.Material.Cobblestone }, m)
	end
	cylinder({ Name = "Agua", Height = 0.1, Diameter = 4.4, Position = pos + Vector3.new(0, 1, 0), Color = Color3.fromRGB(40, 70, 80), Material = Enum.Material.Glass, CanCollide = false }, m)
	for _, x in { -1, 1 } do
		part({ Name = "Poste", Size = Vector3.new(0.5, 6.5, 0.5), Position = pos + Vector3.new(x * 2.6, 3.25, 0), Color = TIMBER, Material = Enum.Material.Wood }, m)
	end
	cylinder({ Name = "Rodillo", Height = 0.6, Diameter = 5.4, CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 80, 56), Material = Enum.Material.Wood, CanCollide = false }, m)
	deco({ Name = "Cuerda", Size = Vector3.new(0.1, 2.4, 0.1), Position = pos + Vector3.new(0, 3.7, 0), Color = Color3.fromRGB(190, 170, 130), Material = Enum.Material.Fabric }, m)
	cylinder({ Name = "Cubo", Height = 1, Diameter = 0.9, Position = pos + Vector3.new(0, 2, 0), Color = Color3.fromRGB(120, 88, 60), Material = Enum.Material.WoodPlanks, CanCollide = false }, m)
	for _, z in { -1, 1 } do
		deco({ Name = "Tejadillo", Size = Vector3.new(7, 0.3, 2.6), CFrame = CFrame.new(pos + Vector3.new(0, 7.2, z * 1.05)) * CFrame.Angles(z * math.rad(-28), 0, 0), Color = Color3.fromRGB(110, 74, 54), Material = Enum.Material.Slate }, m)
	end
end

local function stationPrompt(parentPart: BasePart, action: string, name: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = name
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = parentPart
	return prompt
end

local function stationSign(pos: Vector3, text: string, color: Color3, parent: Instance)
	local holder = deco({ Name = "Rotulo", Size = Vector3.new(1, 1, 1), Position = pos, Transparency = 1 }, parent)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(200, 40)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 60
	billboard.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard
end

-- Hoguera con olla para cocinar
local function buildKitchen(pos: Vector3, parent: Instance): ProximityPrompt
	local m = model("Cocina", parent)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part({ Name = "PiedraHoguera", Size = Vector3.new(1.4, 1, 1.4), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2.4, 0.5, math.sin(a) * 2.4)) * CFrame.Angles(0, a, 0), Color = C.StoneDark, Material = Enum.Material.Slate }, m)
	end
	for i = 0, 2 do
		deco({ Name = "Lena", Size = Vector3.new(0.6, 0.6, 3), CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, i * 1.05, math.rad(10)), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	end
	local fireHolder = deco({ Name = "Fuego", Size = Vector3.new(1.5, 0.5, 1.5), Position = pos + Vector3.new(0, 0.9, 0), Color = C.Lava, Material = Enum.Material.Neon }, m)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 7
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 230, 120)
	fire.Parent = fireHolder
	light(fireHolder, Color3.fromRGB(255, 160, 70), 24, 2.5, true)
	-- trípode y olla
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		deco({ Name = "Tripode", Size = Vector3.new(0.3, 7, 0.3), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2, 3.2, math.sin(a) * 2)) * CFrame.Angles(math.cos(a + math.pi / 2) * 0.3, 0, math.sin(a + math.pi / 2) * 0.3), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	end
	local pot = part({ Name = "Olla", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.2, 2.6), Position = pos + Vector3.new(0, 3, 0), Color = Color3.fromRGB(45, 45, 50), Material = Enum.Material.Metal }, m)
	cylinder({ Name = "Sopa", Height = 0.2, Diameter = 2, Position = pos + Vector3.new(0, 3.9, 0), Color = Color3.fromRGB(200, 130, 60), Material = Enum.Material.SmoothPlastic, CanCollide = false }, m)
	emitter(pot, {
		Color = ColorSequence.new(Color3.fromRGB(240, 240, 240)),
		Size = NumberSequence.new(0.6, 2.5),
		Transparency = NumberSequence.new(0.5, 1),
		Lifetime = NumberRange.new(2, 3),
		Rate = 5,
		Speed = NumberRange.new(1.5, 2.5),
		SpreadAngle = Vector2.new(15, 15),
		EmissionDirection = Enum.NormalId.Top,
	})
	-- mesa con ingredientes
	part({ Name = "Mesa", Size = Vector3.new(5, 0.4, 2.6), Position = pos + Vector3.new(-5.5, 2.6, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, m)
	for _, x in { -2, 2 } do
		part({ Name = "PataMesa", Size = Vector3.new(0.4, 2.4, 2.2), Position = pos + Vector3.new(-5.5 + x, 1.2, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	end
	for i, c in { Color3.fromRGB(200, 60, 60), Color3.fromRGB(90, 60, 180), Color3.fromRGB(240, 200, 90), Color3.fromRGB(120, 200, 80) } do
		deco({ Name = "Ingrediente", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, Position = pos + Vector3.new(-7 + i * 0.8, 3.2, rng:NextNumber(-0.6, 0.6)), Color = c }, m)
	end
	barrel(pos + Vector3.new(3.5, 0, 3.5), m)
	stationSign(pos + Vector3.new(0, 7.5, 0), "🍳 Cocina", Color3.fromRGB(255, 200, 120), m)
	return stationPrompt(pot, "Cocinar", "Hoguera")
end

-- Mesa de alquimia con frascos de colores
local function buildAlchemy(pos: Vector3, parent: Instance): ProximityPrompt
	local m = model("Alquimia", parent)
	local table_ = part({ Name = "Mesa", Size = Vector3.new(7, 0.5, 3.4), Position = pos + Vector3.new(0, 3, 0), Color = Color3.fromRGB(80, 55, 45), Material = Enum.Material.WoodPlanks }, m)
	for _, x in { -3, 3 } do
		for _, z in { -1.3, 1.3 } do
			part({ Name = "Pata", Size = Vector3.new(0.4, 3, 0.4), Position = pos + Vector3.new(x, 1.5, z), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		end
	end
	local colors = { Color3.fromRGB(255, 80, 120), Color3.fromRGB(80, 200, 255), Color3.fromRGB(150, 255, 110), Color3.fromRGB(200, 110, 255), Color3.fromRGB(255, 200, 70) }
	for i, c in colors do
		local x = -2.8 + (i - 1) * 1.3
		local h = rng:NextNumber(0.8, 1.6)
		local bottle = deco({ Name = "Frasco", Size = Vector3.new(0.7, h, 0.7), Position = pos + Vector3.new(x, 3.25 + h / 2, rng:NextNumber(-0.8, 0.8)), Color = c, Material = Enum.Material.Neon, Transparency = 0.25 }, m)
		if i % 2 == 1 then
			light(bottle, c, 7, 1)
		end
	end
	local cauldron = part({ Name = "Caldero", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 3, 3.4), Position = pos + Vector3.new(0, 1.5, -3.5), Color = Color3.fromRGB(35, 35, 40), Material = Enum.Material.Metal }, m)
	local brew = cylinder({ Name = "Pocion", Height = 0.2, Diameter = 2.6, Position = pos + Vector3.new(0, 2.7, -3.5), Color = Color3.fromRGB(160, 90, 255), Material = Enum.Material.Neon, CanCollide = false }, m)
	light(brew, Color3.fromRGB(170, 100, 255), 14, 2)
	emitter(brew, {
		Color = ColorSequence.new(Color3.fromRGB(200, 140, 255), Color3.fromRGB(120, 255, 200)),
		Size = NumberSequence.new(0.4, 0),
		Lifetime = NumberRange.new(1, 2),
		Rate = 12,
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(25, 25),
		LightEmission = 1,
		EmissionDirection = Enum.NormalId.Top,
	})
	part({ Name = "Libro", Size = Vector3.new(1.6, 0.3, 1.2), CFrame = CFrame.new(pos + Vector3.new(2.6, 3.4, 0.5)) * CFrame.Angles(0, 0.4, 0), Color = Color3.fromRGB(120, 40, 40), Material = Enum.Material.Fabric }, m)
	stationSign(pos + Vector3.new(0, 7, 0), "⚗️ Alquimia", Color3.fromRGB(210, 160, 255), m)
	local _ = cauldron
	return stationPrompt(table_, "Preparar", "Mesa de alquimia")
end

local function buildVillage(): (ProximityPrompt, ProximityPrompt)
	local village = model("VillaAurora")

	-- Fuente central de dos pisos con chorro de agua
	cylinder({ Name = "FuenteBase", Height = 1.6, Diameter = 20, Position = Vector3.new(0, 0.8, 0), Color = C.Marble, Material = Enum.Material.Marble }, village)
	cylinder({ Name = "FuenteAgua", Height = 0.2, Diameter = 17.5, Position = Vector3.new(0, 1.55, 0), Color = Color3.fromRGB(70, 150, 210), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false, Reflectance = 0.2 }, village)
	cylinder({ Name = "Pedestal", Height = 4, Diameter = 2.4, Position = Vector3.new(0, 3, 0), Color = C.Marble, Material = Enum.Material.Marble }, village)
	cylinder({ Name = "Cuenco", Height = 1, Diameter = 8, Position = Vector3.new(0, 5, 0), Color = C.Marble, Material = Enum.Material.Marble }, village)
	cylinder({ Name = "AguaCuenco", Height = 0.15, Diameter = 7, Position = Vector3.new(0, 5.55, 0), Color = Color3.fromRGB(70, 150, 210), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false }, village)
	cylinder({ Name = "Columna", Height = 2.5, Diameter = 1.2, Position = Vector3.new(0, 6.6, 0), Color = C.Marble, Material = Enum.Material.Marble }, village)
	local spout = deco({ Name = "Chorro", Size = Vector3.new(0.5, 0.5, 0.5), Position = Vector3.new(0, 7.9, 0), Transparency = 1 }, village)
	emitter(spout, {
		Color = ColorSequence.new(Color3.fromRGB(200, 235, 255)),
		Size = NumberSequence.new(0.35, 0.15),
		Transparency = NumberSequence.new(0.2, 0.8),
		Lifetime = NumberRange.new(0.9, 1.1),
		Rate = 120,
		Speed = NumberRange.new(9, 11),
		SpreadAngle = Vector2.new(18, 18),
		Acceleration = Vector3.new(0, -28, 0),
		LightEmission = 0.3,
	})
	local ring = deco({ Name = "Salpicaduras", Size = Vector3.new(7, 0.2, 7), Position = Vector3.new(0, 5.7, 0), Transparency = 1 }, village)
	emitter(ring, {
		Color = ColorSequence.new(Color3.fromRGB(220, 240, 255)),
		Size = NumberSequence.new(0.2, 0),
		Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(0.4, 0.7),
		Rate = 40,
		Speed = NumberRange.new(2, 4),
		Shape = Enum.ParticleEmitterShape.Box,
		Acceleration = Vector3.new(0, -12, 0),
	})
	-- Cristal de Aurora que flota y gira sobre la fuente
	local crystal = deco({ Name = "CristalAurora", Size = Vector3.new(2, 3.4, 2), CFrame = CFrame.new(0, 11, 0) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(120, 255, 210), Material = Enum.Material.Neon, Transparency = 0.1 }, village)
	light(crystal, Color3.fromRGB(120, 255, 210), 35, 2)
	emitter(crystal, {
		Color = ColorSequence.new(Color3.fromRGB(160, 255, 230), Color3.fromRGB(120, 180, 255)),
		Size = NumberSequence.new(0.3, 0),
		Lifetime = NumberRange.new(1.5, 2.5),
		Rate = 15,
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 1,
	})
	tagSpin(crystal, 40)
	tagFloat(crystal, 0.7, 1.5)

	-- Punto de aparición
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Aparicion"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, 24)
	spawn.Material = Enum.Material.Marble
	spawn.Color = C.Marble
	spawn.Neutral = true
	spawn.Duration = 0 -- sin escudo de aparición
	spawn.Parent = village
	local runeCircle = deco({ Name = "Runa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 8, 8), CFrame = CFrame.new(0, 1.02, 24) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 255, 210), Material = Enum.Material.Neon, Transparency = 0.82 }, village)
	tagSpin(runeCircle, 15, "X")

	-- Casas
	house(Vector3.new(34, 0, 34), 225, Color3.fromRGB(232, 220, 196), Color3.fromRGB(146, 72, 54), village)
	house(Vector3.new(-34, 0, 34), 135, Color3.fromRGB(222, 214, 198), Color3.fromRGB(80, 88, 102), village)
	house(Vector3.new(34, 0, -34), 315, Color3.fromRGB(236, 214, 186), Color3.fromRGB(104, 70, 50), village)
	house(Vector3.new(-34, 0, -34), 45, Color3.fromRGB(228, 222, 206), Color3.fromRGB(132, 84, 60), village)

	-- Farolas, bancos y árboles en flor
	for _, p in { Vector3.new(14, 0, 14), Vector3.new(-14, 0, 14), Vector3.new(14, 0, -14), Vector3.new(-14, 0, -14), Vector3.new(58, 0, 9), Vector3.new(9, 0, -58), Vector3.new(-58, 0, 9) } do
		lamp(p, village)
	end
	for i = 0, 7 do
		local a = math.rad(22.5 + i * 45)
		if i ~= 1 then -- deja libre el lado del punto de aparición
			bench(Vector3.new(math.cos(a) * 15, 0, math.sin(a) * 15), Vector3.zero, village)
		end
	end
	for _, p in { Vector3.new(50, 0, -20), Vector3.new(-50, 0, -20), Vector3.new(22, 0, 50), Vector3.new(-22, 0, 50) } do
		blossom(p, 1.05, village)
	end

	-- Muralla baja alrededor con huecos para los caminos
	for deg = 0, 355, 6 do
		local near = function(target: number)
			local diff = math.abs(((deg - target + 180) % 360) - 180)
			return diff < 9
		end
		if not (near(0) or near(180) or near(270)) then
			local a = math.rad(deg)
			local p = Vector3.new(math.cos(a) * 63, 0, math.sin(a) * 63)
			part({ Name = "Muralla", Size = Vector3.new(7, 3.2, 2), CFrame = CFrame.lookAt(p + Vector3.new(0, 1.6, 0), Vector3.new(0, 1.6, 0)), Color = C.Stone, Material = Enum.Material.Cobblestone }, village)
			if deg % 18 == 0 then
				part({ Name = "Almena", Size = Vector3.new(2, 1.2, 2.3), CFrame = CFrame.lookAt(p + Vector3.new(0, 3.8, 0), Vector3.new(0, 3.8, 0)), Color = C.Stone, Material = Enum.Material.Cobblestone }, village)
			end
		end
	end
	-- Estandartes en las puertas
	for _, g in { { Vector3.new(64, 0, 11), Vector3.new(64, 0, -11) }, { Vector3.new(11, 0, -64), Vector3.new(-11, 0, -64) }, { Vector3.new(-64, 0, 11), Vector3.new(-64, 0, -11) } } do
		banner(g[1], Color3.fromRGB(40, 80, 170), village)
		banner(g[2], Color3.fromRGB(40, 80, 170), village)
	end

	-- Mercado
	stall(Vector3.new(26, 0, 16), Vector3.zero, Color3.fromRGB(170, 58, 50), Color3.fromRGB(232, 222, 200), { Color3.fromRGB(196, 46, 40), Color3.fromRGB(230, 150, 40), Color3.fromRGB(120, 170, 60) }, village)
	well(Vector3.new(44, 0, -12), village)
	stall(Vector3.new(-26, 0, 16), Vector3.zero, Color3.fromRGB(52, 86, 140), Color3.fromRGB(232, 222, 200), { Color3.fromRGB(120, 70, 150), Color3.fromRGB(236, 226, 200), Color3.fromRGB(200, 150, 60) }, village)

	-- Herrería de Bruno: taller abierto con tejado de tejas, forja de piedra,
	-- yunque, armero y barril para templar.
	local smithy = model("Herreria", village)
	part({ Name = "Suelo", Size = Vector3.new(22, 0.4, 14), Position = Vector3.new(-21, 0.2, -9.5), Color = Color3.fromRGB(110, 104, 98), Material = Enum.Material.Slate }, smithy)
	part({ Name = "ParedFondo", Size = Vector3.new(22, 9, 1.2), Position = Vector3.new(-21, 4.5, -16.4), Color = Color3.fromRGB(128, 120, 110), Material = Enum.Material.Cobblestone }, smithy)
	for _, x in { -1, 1 } do
		part({ Name = "ParedLado", Size = Vector3.new(1.2, 4, 7), Position = Vector3.new(-21 + x * 10.4, 2, -13), Color = Color3.fromRGB(128, 120, 110), Material = Enum.Material.Cobblestone }, smithy)
	end
	for _, p in { Vector3.new(-31.4, 0, -2.8), Vector3.new(-10.6, 0, -2.8), Vector3.new(-21, 0, -2.8) } do
		part({ Name = "Poste", Size = Vector3.new(0.9, 9, 0.9), Position = p + Vector3.new(0, 4.5, 0), Color = TIMBER, Material = Enum.Material.Wood }, smithy)
		deco({ Name = "Zapata", Size = Vector3.new(2.4, 0.6, 0.9), Position = p + Vector3.new(0, 8.7, 0), Color = TIMBER, Material = Enum.Material.Wood }, smithy)
	end
	deco({ Name = "Viga", Size = Vector3.new(22, 0.8, 0.9), Position = Vector3.new(-21, 9.2, -2.8), Color = TIMBER, Material = Enum.Material.Wood }, smithy)
	roofSide(Vector3.new(-21, 9.4, -1.2), Vector3.new(-21, 12.2, -17.2), Vector3.new(1, 0, 0), 23.5, Color3.fromRGB(96, 70, 54), smithy)
	-- cartel colgante
	for _, x in { -1.6, 1.6 } do
		deco({ Name = "Cadena", Size = Vector3.new(0.12, 1.2, 0.12), Position = Vector3.new(-21 + x, 8.2, -2.4), Color = Color3.fromRGB(40, 40, 42), Material = Enum.Material.Metal }, smithy)
	end
	local board = deco({ Name = "Cartel", Size = Vector3.new(4.4, 1.5, 0.25), Position = Vector3.new(-21, 7, -2.4), Color = Color3.fromRGB(120, 86, 56), Material = Enum.Material.WoodPlanks }, smithy)
	signText(board, Enum.NormalId.Back, "Herrería", Color3.fromRGB(255, 226, 160))
	signText(board, Enum.NormalId.Front, "Herrería", Color3.fromRGB(255, 226, 160))

	-- forja de piedra con chimenea
	part({ Name = "Forja", Size = Vector3.new(5.5, 3.4, 4.2), Position = Vector3.new(-27.5, 1.9, -13), Color = Color3.fromRGB(104, 96, 90), Material = Enum.Material.Cobblestone }, smithy)
	deco({ Name = "Borde", Size = Vector3.new(6, 0.4, 4.7), Position = Vector3.new(-27.5, 3.7, -13), Color = Color3.fromRGB(80, 74, 70), Material = Enum.Material.Slate }, smithy)
	part({ Name = "Campana", ClassName = "WedgePart", Size = Vector3.new(5, 3, 3), CFrame = CFrame.new(-27.5, 7.4, -14.2) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(110, 70, 56), Material = Enum.Material.Brick }, smithy)
	part({ Name = "Chimenea", Size = Vector3.new(2.6, 9, 2.6), Position = Vector3.new(-27.5, 12.5, -15), Color = Color3.fromRGB(110, 70, 56), Material = Enum.Material.Brick }, smithy)
	local embers = deco({ Name = "Brasas", Size = Vector3.new(3.6, 0.3, 2.6), Position = Vector3.new(-27.5, 3.75, -12.8), Color = C.Lava, Material = Enum.Material.Neon }, smithy)
	for _ = 1, 10 do
		deco({ Name = "Carbon", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(0.4, 0.7), Position = Vector3.new(-27.5 + rng:NextNumber(-1.5, 1.5), 3.95, -12.8 + rng:NextNumber(-1, 1)), Color = Color3.fromRGB(30, 28, 28), Material = Enum.Material.Slate }, smithy)
	end
	local forgeFire = Instance.new("Fire")
	forgeFire.Size = 3.5
	forgeFire.Heat = 8
	forgeFire.Color = C.Lava
	forgeFire.SecondaryColor = Color3.fromRGB(255, 220, 120)
	forgeFire.Parent = embers
	light(embers, Color3.fromRGB(255, 140, 60), 22, 2.6, true)
	emitter(embers, {
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 90, 30)),
		Size = NumberSequence.new(0.15, 0),
		Lifetime = NumberRange.new(0.8, 1.6),
		Rate = 14,
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(30, 30),
		LightEmission = 1,
		Acceleration = Vector3.new(0, 3, 0),
		EmissionDirection = Enum.NormalId.Top,
	})

	-- yunque sobre un tocón
	cylinder({ Name = "Tocon", Height = 2.2, Diameter = 2.2, Position = Vector3.new(-24.6, 1.5, -8.6), Color = Color3.fromRGB(110, 80, 56), Material = Enum.Material.Wood }, smithy)
	part({ Name = "Yunque", Size = Vector3.new(2.6, 0.9, 1.1), Position = Vector3.new(-24.6, 3.4, -8.6), Color = Color3.fromRGB(56, 56, 60), Material = Enum.Material.Metal, Reflectance = 0.15 }, smithy)
	part({ Name = "YunqueBase", Size = Vector3.new(1.4, 0.9, 0.9), Position = Vector3.new(-24.6, 2.7, -8.6), Color = Color3.fromRGB(50, 50, 54), Material = Enum.Material.Metal }, smithy)
	deco({ ClassName = "WedgePart", Name = "Cuerno", Size = Vector3.new(0.9, 0.9, 1.3), CFrame = CFrame.new(-26.5, 3.4, -8.6) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(56, 56, 60), Material = Enum.Material.Metal, Reflectance = 0.15 }, smithy)
	deco({ Name = "Mazo", Size = Vector3.new(0.25, 0.25, 1.8), CFrame = CFrame.new(-24, 3.95, -8.3) * CFrame.Angles(0, 0.6, 0), Color = C.Wood, Material = Enum.Material.Wood }, smithy)

	-- mostrador
	part({ Name = "Mostrador", Size = Vector3.new(8, 3, 2.6), Position = Vector3.new(-18, 1.7, -5.6), Color = Color3.fromRGB(116, 82, 56), Material = Enum.Material.WoodPlanks }, smithy)
	deco({ Name = "Tablero", Size = Vector3.new(8.6, 0.35, 3), Position = Vector3.new(-18, 3.35, -5.6), Color = Color3.fromRGB(92, 64, 44), Material = Enum.Material.Wood }, smithy)
	deco({ Name = "Daga", Size = Vector3.new(0.2, 0.15, 1.6), CFrame = CFrame.new(-20, 3.6, -5.4) * CFrame.Angles(0, 0.4, 0), Color = Color3.fromRGB(190, 192, 198), Material = Enum.Material.Metal, Reflectance = 0.25 }, smithy)
	deco({ Name = "Lingotes", Size = Vector3.new(1.4, 0.4, 0.7), Position = Vector3.new(-16, 3.7, -5.6), Color = Color3.fromRGB(184, 110, 70), Material = Enum.Material.Metal, Reflectance = 0.2 }, smithy)
	deco({ Name = "Lingotes", Size = Vector3.new(1.4, 0.4, 0.7), Position = Vector3.new(-16, 4.1, -5.5), Color = Color3.fromRGB(170, 172, 178), Material = Enum.Material.Metal, Reflectance = 0.2 }, smithy)

	-- armero en la pared del fondo: espadas, hachas y escudos
	deco({ Name = "Armero", Size = Vector3.new(9, 0.4, 0.8), Position = Vector3.new(-16.5, 6.4, -15.5), Color = TIMBER, Material = Enum.Material.Wood }, smithy)
	for i = 0, 4 do
		local x = -20 + i * 1.7
		deco({ Name = "Hoja", Size = Vector3.new(0.3, 3.4, 0.12), Position = Vector3.new(x, 4.3, -15.6), Color = Color3.fromRGB(186, 188, 194), Material = Enum.Material.Metal, Reflectance = 0.3 }, smithy)
		deco({ Name = "Guarda", Size = Vector3.new(1, 0.22, 0.25), Position = Vector3.new(x, 6.1, -15.6), Color = Color3.fromRGB(150, 116, 60), Material = Enum.Material.Metal }, smithy)
		deco({ Name = "Puno", Size = Vector3.new(0.22, 0.9, 0.22), Position = Vector3.new(x, 6.6, -15.6), Color = Color3.fromRGB(70, 46, 32), Material = Enum.Material.Leather }, smithy)
	end
	for i, c in { Color3.fromRGB(140, 40, 40), Color3.fromRGB(40, 70, 130) } do
		local center = Vector3.new(-30 + i * 3.2, 6.2, -15.7)
		cylinder({ Name = "Escudo", Height = 0.3, Diameter = 2.6, CFrame = CFrame.new(center) * CFrame.Angles(math.rad(90), 0, 0), Color = c, Material = Enum.Material.Wood, CanCollide = false }, smithy)
		cylinder({ Name = "Umbo", Height = 0.35, Diameter = 0.9, CFrame = CFrame.new(center + Vector3.new(0, 0, 0.1)) * CFrame.Angles(math.rad(90), 0, 0), Color = Color3.fromRGB(190, 160, 80), Material = Enum.Material.Metal, CanCollide = false }, smithy)
	end
	-- barril para templar, con agua
	barrel(Vector3.new(-13, 0.4, -12.5), smithy)
	cylinder({ Name = "AguaTemple", Height = 0.1, Diameter = 2, Position = Vector3.new(-13, 3.35, -12.5), Color = Color3.fromRGB(60, 90, 100), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false }, smithy)
	crate(Vector3.new(-12.5, 0.4, -9.5), 2, smithy)
	World.Stations.Forja = stationPrompt(embers, "Forjar", "Forja")
	stationSign(Vector3.new(-27.5, 10, -11), "🔨 Forja", Color3.fromRGB(255, 190, 110), smithy)
	World.Stations.Cocina = buildKitchen(Vector3.new(20, 0, -28), village)
	World.Stations.Alquimia = buildAlchemy(Vector3.new(-18, 0, 35), village)

	-- NPCs
	local questPrompt = npc("Capitana Elara", "Misiones", Vector3.new(18, 0, -6), Vector3.new(0, 0, 20), {
		Shirt = Color3.fromRGB(40, 70, 160),
		Pants = Color3.fromRGB(40, 40, 50),
		Hair = Color3.fromRGB(104, 46, 30),
		Cape = Color3.fromRGB(30, 50, 120),
		Skirt = Color3.fromRGB(34, 56, 132),
		Slim = true,
		Prop = "Espada",
		-- pelo propio de piezas redondeadas (los del catálogo salían cortos)
	}, "Hablar")
	local shopPrompt = npc("Bruno el Herrero", "Tienda", Vector3.new(-19, 0.4, -8.8), Vector3.new(-19, 0, 20), {
		Shirt = Color3.fromRGB(150, 110, 80),
		Pants = Color3.fromRGB(60, 50, 40),
		Beard = Color3.fromRGB(90, 55, 30),
		Apron = Color3.fromRGB(80, 50, 35),
		Prop = "Martillo",
		HairAsset = 63690008,
	}, "Comerciar")

	-- Signo de misión flotante sobre la capitana
	local mark = deco({ Name = "MarcaMision", Size = Vector3.new(0.6, 2, 0.6), Position = Vector3.new(18, 13, -6), Color = Color3.fromRGB(255, 215, 40), Material = Enum.Material.Neon }, village)
	local dot = deco({ Name = "MarcaMisionPunto", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Position = Vector3.new(18, 11.4, -6), Color = Color3.fromRGB(255, 215, 40), Material = Enum.Material.Neon }, village)
	light(mark, Color3.fromRGB(255, 215, 40), 8, 1)
	tagFloat(mark, 0.4, 2.5)
	tagFloat(dot, 0.4, 2.5)

	signpost(Vector3.new(52, 0, -12), Vector3.new(-1, 0, 0), "→ Pradera Esmeralda", village)
	signpost(Vector3.new(-12, 0, -52), Vector3.new(0, 0, 1), "↑ Bosque Sombrío", village)
	signpost(Vector3.new(-52, 0, 12), Vector3.new(1, 0, 0), "← Ruinas Olvidadas", village)

	return questPrompt, shopPrompt
end

----------------------------------------------------------------------
-- Pradera Esmeralda
----------------------------------------------------------------------
-- Cono hecho con un anillo de cuñas (tejados de torres)
local function cone(center: Vector3, radius: number, height: number, sides: number, color: Color3, material: Enum.Material, parent: Instance)
	local width = 2 * radius * math.tan(math.pi / sides) * 1.08
	for i = 0, sides - 1 do
		local a = i / sides * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local c = center + out * radius / 2 + Vector3.new(0, height / 2, 0)
		part({ ClassName = "WedgePart", Name = "Cono", Size = Vector3.new(width, height, radius), CFrame = CFrame.lookAt(c, c + out), Color = color:Lerp(Color3.new(0, 0, 0), (i % 2) * 0.07), Material = material }, parent)
	end
end

local function windmill(pos: Vector3, parent: Instance)
	local m = model("Molino", parent)
	cylinder({ Name = "Base", Height = 4, Diameter = 13, Position = pos + Vector3.new(0, 1.2, 0), Color = Color3.fromRGB(110, 104, 98), Material = Enum.Material.Cobblestone }, m)
	local y = 3.2
	for i, seg in { { 11, 7.5 }, { 10, 7 }, { 9.1, 6.5 } } do
		cylinder({ Name = "Torre", Height = seg[2], Diameter = seg[1], Position = pos + Vector3.new(0, y + seg[2] / 2, 0), Color = i == 1 and Color3.fromRGB(150, 142, 130) or Color3.fromRGB(226, 216, 196), Material = i == 1 and Enum.Material.Cobblestone or Enum.Material.Plaster }, m)
		y += seg[2]
		cylinder({ Name = "Cornisa", Height = 0.5, Diameter = seg[1] + 0.5, Position = pos + Vector3.new(0, y, 0), Color = TIMBER, Material = Enum.Material.Wood, CanCollide = false }, m)
	end
	cone(pos + Vector3.new(0, y, 0), 5.8, 8, 12, Color3.fromRGB(92, 66, 52), Enum.Material.Slate, m)
	-- puerta y ventanas
	deco({ Name = "Puerta", Size = Vector3.new(3, 5, 0.6), Position = pos + Vector3.new(0, 5.5, -5.5), Color = Color3.fromRGB(102, 66, 42), Material = Enum.Material.WoodPlanks }, m)
	deco({ Name = "Dintel", Size = Vector3.new(3.8, 0.6, 0.8), Position = pos + Vector3.new(0, 8.2, -5.5), Color = TIMBER, Material = Enum.Material.Wood }, m)
	for _, wy in { 13.5, 19 } do
		houseWindow(CFrame.new(pos + Vector3.new(0, wy, -(wy < 15 and 5.05 or 4.6))) * CFrame.Angles(0, 0, 0), 1.5, 1.9, Color3.fromRGB(110, 70, 50), false, m)
	end
	-- eje y aspas de celosía con lona
	local hubPos = pos + Vector3.new(0, y - 1.5, -5.4)
	local hub = deco({ Name = "Eje", Size = Vector3.new(1.8, 1.8, 2.4), CFrame = CFrame.new(hubPos), Color = TIMBER, Material = Enum.Material.Wood }, m)
	tagSpin(hub, 25, "Z")
	local blades = model("Aspas", m)
	for i = 0, 3 do
		local cf = CFrame.new(hubPos + Vector3.new(0, 0, -1)) * CFrame.Angles(0, 0, i * math.pi / 2)
		deco({ Name = "Brazo", Size = Vector3.new(0.6, 16, 0.5), CFrame = cf * CFrame.new(0, 8, 0), Color = TIMBER, Material = Enum.Material.Wood }, blades)
		for _, x in { 0.6, 3.4 } do
			deco({ Name = "Larguero", Size = Vector3.new(0.18, 12.5, 0.2), CFrame = cf * CFrame.new(x, 9.4, -0.15), Color = Color3.fromRGB(96, 72, 52), Material = Enum.Material.Wood }, blades)
		end
		for k = 0, 8 do
			deco({ Name = "Travesano", Size = Vector3.new(3, 0.16, 0.18), CFrame = cf * CFrame.new(2, 3.4 + k * 1.5, -0.15), Color = Color3.fromRGB(96, 72, 52), Material = Enum.Material.Wood }, blades)
		end
		deco({ Name = "Vela", Size = Vector3.new(2.6, 11.6, 0.08), CFrame = cf * CFrame.new(2, 9.4, -0.05), Color = Color3.fromRGB(232, 224, 204), Material = Enum.Material.Fabric }, blades)
	end
	blades.PrimaryPart = blades:FindFirstChild("Brazo") :: BasePart
	blades:SetAttribute("Pivot", hubPos)
	blades:SetAttribute("Speed", 25)
	CollectionService:AddTag(blades, "GirarModelo")
end

local function buildMeadow()
	local meadow = model("Pradera")
	for _ = 1, 26 do
		local p = onGround(rng:NextNumber(100, 340), rng:NextNumber(-130, 130))
		if isClear(p) and (Vector3.new(p.X, 0, p.Z) - Vector3.new(190, 0, 10)).Magnitude > 28 then
			oak(p, rng:NextNumber(0.85, 1.35), Props.Palettes.Roble, meadow)
		end
	end
	for _ = 1, 30 do
		local p = onGround(rng:NextNumber(95, 340), rng:NextNumber(-130, 130))
		if isClear(p) then
			bush(p, rng:NextNumber(0.8, 1.3), Props.Palettes.Roble, rng:NextNumber() < 0.4 and Color3.fromRGB(170, 40, 60) or nil, meadow)
		end
	end
	local flowerColors = { Color3.fromRGB(255, 110, 160), Color3.fromRGB(255, 230, 90), Color3.fromRGB(180, 140, 255), Color3.new(1, 1, 1), Color3.fromRGB(255, 140, 60) }
	-- flores en grupos
	for _ = 1, 30 do
		local center = Vector3.new(rng:NextNumber(90, 340), 0, rng:NextNumber(-130, 130))
		local color = flowerColors[rng:NextInteger(1, #flowerColors)]
		for _ = 1, 7 do
			local p = onGround(center.X + rng:NextNumber(-4, 4), center.Z + rng:NextNumber(-4, 4))
			if isClear(p) then
				flower(p, color, meadow)
			end
		end
	end
	for _ = 1, 14 do
		local p = onGround(rng:NextNumber(110, 340), rng:NextNumber(-120, 120))
		if isClear(p) then
			rock(p, rng:NextNumber(2.5, 6), rng:NextNumber() < 0.5, meadow)
		end
	end
	windmill(onGround(300, 70), meadow)
	-- Granja: vallas y almiares
	fence(onGround(255, 40), onGround(255, 100), meadow)
	fence(onGround(255, 100), onGround(285, 105), meadow)
	for _, p in { Vector3.new(270, 0, 50), Vector3.new(276, 0, 62), Vector3.new(266, 0, 70) } do
		local g = onGround(p.X, p.Z)
		cylinder({ Name = "Almiar", Height = 3.5, Diameter = 5, Position = g + Vector3.new(0, 1.75, 0), Color = Color3.fromRGB(220, 190, 90), Material = Enum.Material.Grass }, meadow)
		deco({ Name = "AlmiarTapa", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 3, 5), Position = g + Vector3.new(0, 3.5, 0), Color = Color3.fromRGB(225, 195, 95), Material = Enum.Material.Grass }, meadow)
	end
	-- Mariposas y polen (emisores invisibles)
	for _ = 1, 8 do
		local p = onGround(rng:NextNumber(110, 320), rng:NextNumber(-110, 110))
		local holder = deco({ Name = "Mariposas", Size = Vector3.new(30, 4, 30), Position = p + Vector3.new(0, 3, 0), Transparency = 1 }, meadow)
		emitter(holder, {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 80)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 200, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 200)),
			}),
			Size = NumberSequence.new(0.35),
			Lifetime = NumberRange.new(6, 9),
			Rate = 1.5,
			Speed = NumberRange.new(1, 2.5),
			SpreadAngle = Vector2.new(180, 180),
			RotSpeed = NumberRange.new(-200, 200),
			Shape = Enum.ParticleEmitterShape.Box,
			LightEmission = 0.4,
			Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, -1) }),
		})
	end
	-- Muelle en el lago
	local dock = model("Muelle", meadow)
	for i = 0, 6 do
		part({ Name = "Tabla", Size = Vector3.new(5, 0.4, 2), Position = Vector3.new(150, 0.6, -122 - i * 2.1), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, dock)
	end
	for _, x in { 147.8, 152.2 } do
		for _, z in { -122, -128, -134 } do
			cylinder({ Name = "Pilote", Height = 4, Diameter = 0.6, Position = Vector3.new(x, -1, z), Color = C.WoodDark, Material = Enum.Material.Wood }, dock)
		end
	end
	signpost(Vector3.new(145, 0, -118), Vector3.new(0, 0, 1), "Lago Espejo", dock)
end

----------------------------------------------------------------------
-- Bosque Sombrío
----------------------------------------------------------------------
local function buildForest()
	local forest = model("Bosque")
	for _ = 1, 140 do
		local p = onGround(rng:NextNumber(-130, 130), rng:NextNumber(-345, -110))
		if isClear(p) then
			if rng:NextNumber() < 0.6 then
				pine(p, rng:NextNumber(0.9, 1.6), forest)
			else
				oak(p, rng:NextNumber(1, 1.6), Props.Palettes.RobleOscuro, forest)
			end
		end
	end
	for _ = 1, 40 do
		local p = onGround(rng:NextNumber(-125, 125), rng:NextNumber(-340, -115))
		if isClear(p) then
			bush(p, rng:NextNumber(0.9, 1.4), Props.Palettes.RobleOscuro, rng:NextNumber() < 0.3 and Color3.fromRGB(90, 60, 160) or nil, forest)
		end
	end
	for _ = 1, 18 do
		local p = onGround(rng:NextNumber(-120, 120), rng:NextNumber(-335, -120))
		if isClear(p) then
			rock(p, rng:NextNumber(3, 8), true, forest)
		end
	end
	for _ = 1, 10 do
		local p = onGround(rng:NextNumber(-115, 115), rng:NextNumber(-330, -125))
		if isClear(p) then
			log(p, rng:NextNumber(8, 14), forest)
		end
	end
	-- Setas brillantes en corros
	local mushroomColors = { Color3.fromRGB(110, 200, 255), Color3.fromRGB(180, 120, 255), Color3.fromRGB(120, 255, 180) }
	for _ = 1, 22 do
		local center = Vector3.new(rng:NextNumber(-115, 115), 0, rng:NextNumber(-330, -125))
		local color = mushroomColors[rng:NextInteger(1, #mushroomColors)]
		for _ = 1, rng:NextInteger(2, 4) do
			local p = onGround(center.X + rng:NextNumber(-2.5, 2.5), center.Z + rng:NextNumber(-2.5, 2.5))
			if isClear(p) then
				glowMushroom(p, color, rng:NextNumber(0.7, 1.4), forest)
			end
		end
	end
	-- Rayos de luz entre los árboles
	for _ = 1, 10 do
		local p = onGround(rng:NextNumber(-100, 100), rng:NextNumber(-320, -130))
		deco({ Name = "RayoDeLuz", Size = Vector3.new(4, 40, 0.2), CFrame = CFrame.new(p + Vector3.new(0, 18, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.rad(25)), Color = Color3.fromRGB(255, 245, 200), Material = Enum.Material.Neon, Transparency = 0.93 }, forest)
	end
	-- Luciérnagas
	for _ = 1, 12 do
		local p = onGround(rng:NextNumber(-110, 110), rng:NextNumber(-325, -125))
		local holder = deco({ Name = "Luciernagas", Size = Vector3.new(25, 6, 25), Position = p + Vector3.new(0, 4, 0), Transparency = 1 }, forest)
		emitter(holder, {
			Color = ColorSequence.new(Color3.fromRGB(220, 255, 120)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(4, 7),
			Rate = 3,
			Speed = NumberRange.new(0.3, 1),
			SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box,
			LightEmission = 1,
			Brightness = 3,
		})
	end
end

----------------------------------------------------------------------
-- Ruinas Olvidadas y Guarida del Golem
----------------------------------------------------------------------
local function column(pos: Vector3, height: number, fallen: boolean, parent: Instance)
	local m = model("Columna", parent)
	if fallen then
		local cf = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		part({ Name = "Fuste", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, 3, 3), CFrame = cf, Color = Color3.fromRGB(180, 172, 156), Material = Enum.Material.Limestone }, m)
		deco({ Name = "Musgo", Size = Vector3.new(height * 0.5, 0.3, 2), CFrame = cf * CFrame.new(rng:NextNumber(-2, 2), 1.5, 0), Color = Color3.fromRGB(80, 120, 60), Material = Enum.Material.Grass }, m)
		return
	end
	local stone = Color3.fromRGB(196, 188, 170)
	part({ Name = "Basa", Size = Vector3.new(4.2, 1, 4.2), Position = pos + Vector3.new(0, 0.3, 0), Color = stone:Lerp(Color3.new(0, 0, 0), 0.15), Material = Enum.Material.Limestone }, m)
	cylinder({ Name = "Toro", Height = 0.6, Diameter = 3.6, Position = pos + Vector3.new(0, 1.1, 0), Color = stone, Material = Enum.Material.Limestone }, m)
	-- fuste en tambores, cada uno algo girado y de otro tono
	local drums = math.max(1, math.floor(height / 2.6 + 0.5))
	local dh = height / drums
	for i = 0, drums - 1 do
		cylinder({ Name = "Fuste", Height = dh - 0.05, Diameter = 3 - i * 0.04, CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-0.06, 0.06), 1.4 + dh * (i + 0.5), rng:NextNumber(-0.06, 0.06))) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = stone:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18)), Material = Enum.Material.Limestone }, m)
	end
	if height > 10 then
		cylinder({ Name = "Equino", Height = 0.7, Diameter = 3.6, Position = pos + Vector3.new(0, 1.75 + height, 0), Color = stone, Material = Enum.Material.Limestone }, m)
		part({ Name = "Capitel", Size = Vector3.new(4.4, 1, 4.4), Position = pos + Vector3.new(0, 2.6 + height, 0), Color = stone:Lerp(Color3.new(0, 0, 0), 0.1), Material = Enum.Material.Limestone }, m)
	end
	deco({ Name = "Hiedra", Size = Vector3.new(3.1, height * 0.5, 0.3), Position = pos + Vector3.new(0, 1 + height * 0.3, -1.45), Color = Color3.fromRGB(60, 110, 50), Material = Enum.Material.LeafyGrass }, m)
end

local function arcaneCrystal(pos: Vector3, scale: number, color: Color3, parent: Instance)
	local m = model("Cristal", parent)
	for i = 1, 4 do
		local h = rng:NextNumber(3, 6) * scale
		local c = deco({ Name = "Cristal", Size = Vector3.new(1.2 * scale, h, 1.2 * scale), CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1, 1), h / 2 - 0.3, rng:NextNumber(-1, 1))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), Color = color, Material = Enum.Material.Neon, Transparency = 0.15 }, m)
		if i == 1 then
			light(c, color, 16 * scale, 1.6)
		end
	end
end

local function statue(pos: Vector3, lookAt: Vector3, parent: Instance)
	local m = model("Estatua", parent)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	local stone = Color3.fromRGB(165, 160, 150)
	part({ Name = "Pedestal", Size = Vector3.new(8, 4, 8), CFrame = cf * CFrame.new(0, 2, 0), Color = C.StoneDark, Material = Enum.Material.Cobblestone }, m)
	for _, x in { -1, 1 } do
		part({ Name = "Pierna", Size = Vector3.new(1.8, 5, 2), CFrame = cf * CFrame.new(x, 6.5, 0), Color = stone, Material = Enum.Material.Marble }, m)
	end
	part({ Name = "Torso", Size = Vector3.new(4.4, 4.4, 2.4), CFrame = cf * CFrame.new(0, 11.2, 0), Color = stone, Material = Enum.Material.Marble }, m)
	part({ Name = "Cabeza", Size = Vector3.new(2.4, 2.6, 2.4), CFrame = cf * CFrame.new(0, 14.7, 0), Color = stone, Material = Enum.Material.Marble }, m)
	part({ Name = "Yelmo", Size = Vector3.new(2.7, 1.4, 2.7), CFrame = cf * CFrame.new(0, 15.6, 0), Color = stone, Material = Enum.Material.Marble }, m)
	for _, x in { -3, 3 } do
		part({ Name = "Brazo", Size = Vector3.new(1.6, 4.4, 1.8), CFrame = cf * CFrame.new(x, 11, -0.6) * CFrame.Angles(math.rad(-25), 0, 0), Color = stone, Material = Enum.Material.Marble }, m)
	end
	part({ Name = "Espada", Size = Vector3.new(0.6, 11, 1.6), CFrame = cf * CFrame.new(0, 8, -2.8), Color = stone, Material = Enum.Material.Marble }, m)
	part({ Name = "Guarda", Size = Vector3.new(4.5, 0.8, 0.8), CFrame = cf * CFrame.new(0, 13, -2.8), Color = stone, Material = Enum.Material.Marble }, m)
	deco({ Name = "Hiedra", Size = Vector3.new(4.6, 3, 0.3), CFrame = cf * CFrame.new(0, 9, -1.3), Color = Color3.fromRGB(60, 110, 50), Material = Enum.Material.LeafyGrass }, m)
end

-- Pilar de sillares: bloques apilados, cada uno un poco girado y de otro tono
local function masonryPillar(base: Vector3, width: number, height: number, color: Color3, parent: Instance, blockH: number?)
	local bh = blockH or 1.6
	local rows = math.max(1, math.floor(height / bh + 0.5))
	local h = height / rows
	for r = 0, rows - 1 do
		local wj = width + rng:NextNumber(-0.25, 0.1)
		part({
			Name = "Sillar",
			Size = Vector3.new(wj, h - 0.06, wj),
			CFrame = CFrame.new(base + Vector3.new(rng:NextNumber(-0.08, 0.08), h * (r + 0.5), rng:NextNumber(-0.08, 0.08))) * CFrame.Angles(0, math.rad(rng:NextNumber(-3, 3)), 0),
			Color = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.08)):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12)),
			Material = Enum.Material.Slate,
		}, parent)
	end
end

local function buildRuins()
	local ruins = model("Ruinas")
	-- Templo en ruinas: dos filas de columnas
	for i = 0, 5 do
		for _, z in { -30, 30 } do
			local p = onGround(-290 + i * 14, z + 45)
			column(p, rng:NextNumber() < 0.35 and rng:NextNumber(3, 7) or 16, false, ruins)
		end
	end
	for _ = 1, 16 do
		local p = onGround(rng:NextNumber(-320, -140), rng:NextNumber(-100, 100))
		if isClear(p) then
			column(p, rng:NextNumber() < 0.5 and rng:NextNumber(4, 10) or rng:NextNumber(10, 18), rng:NextNumber() < 0.3, ruins)
		end
	end
	-- Muros rotos con musgo
	for _ = 1, 14 do
		local p = onGround(rng:NextNumber(-310, -145), rng:NextNumber(-90, 90))
		if isClear(p) then
			local len = rng:NextNumber(10, 24)
			local h = rng:NextNumber(3, 9)
			local cf = CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3.14), 0)
			part({ Name = "Muro", Size = Vector3.new(len, h, 2.2), CFrame = cf, Color = C.Stone, Material = Enum.Material.Brick }, ruins)
			deco({ Name = "Musgo", Size = Vector3.new(len * 0.7, 0.4, 2.4), CFrame = cf * CFrame.new(rng:NextNumber(-2, 2), h / 2, 0), Color = Color3.fromRGB(80, 120, 60), Material = Enum.Material.Grass }, ruins)
			-- escombros
			for _ = 1, 3 do
				local s = rng:NextNumber(0.8, 2)
				part({ Name = "Escombro", Size = Vector3.new(s, s * 0.7, s), CFrame = CFrame.new(p + Vector3.new(rng:NextNumber(-5, 5), s * 0.3, rng:NextNumber(-3, 3))) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), 0), Color = C.Stone, Material = Enum.Material.Brick }, ruins)
			end
		end
	end
	statue(onGround(-285, 45), Vector3.new(-200, 0, 45), ruins)
	for _ = 1, 9 do
		local p = onGround(rng:NextNumber(-310, -150), rng:NextNumber(-90, 90))
		if isClear(p) then
			arcaneCrystal(p, rng:NextNumber(0.7, 1.3), C.Arcane, ruins)
		end
	end
	for _ = 1, 10 do
		local p = onGround(rng:NextNumber(-300, -150), rng:NextNumber(-85, 85))
		if isClear(p) then
			torch(p, C.Arcane, ruins)
		end
	end
	for _ = 1, 10 do
		local p = onGround(rng:NextNumber(-320, -140), rng:NextNumber(-100, 100))
		if isClear(p) then
			oak(p, rng:NextNumber(0.9, 1.2), Props.Palettes.Ruinas, ruins)
		end
	end

	-- Arco de entrada a la guarida
	local arch = Vector3.new(-230, 0, -170)
	for _, x in { -12, 12 } do
		masonryPillar(arch + Vector3.new(x, -1, 0), 5, 23, Color3.fromRGB(78, 72, 74), ruins, 2)
		part({ Name = "Zocalo", Size = Vector3.new(6.4, 2, 6.4), Position = arch + Vector3.new(x, 0.5, 0), Color = Color3.fromRGB(60, 56, 58), Material = Enum.Material.Basalt }, ruins)
		part({ Name = "Capitel", Size = Vector3.new(6.2, 1.2, 6.2), Position = arch + Vector3.new(x, 21.6, 0), Color = Color3.fromRGB(62, 58, 60), Material = Enum.Material.Basalt }, ruins)
		torch(arch + Vector3.new(x, 0, 4), C.Lava, ruins)
	end
	-- dovelas del dintel
	for i = -7, 7 do
		part({ Name = "Dovela", Size = Vector3.new(2, 4.2, 5.2), CFrame = CFrame.new(arch + Vector3.new(i * 2.05, 24.3 + rng:NextNumber(-0.1, 0.1), 0)), Color = Color3.fromRGB(74, 68, 70):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), Material = Enum.Material.Slate }, ruins)
	end
	part({ Name = "Cornisa", Size = Vector3.new(32, 1, 6), Position = arch + Vector3.new(0, 26.9, 0), Color = Color3.fromRGB(58, 54, 56), Material = Enum.Material.Basalt }, ruins)
	for _, x in { -14, 14 } do
		for k = 0, 1 do
			part({ ClassName = "WedgePart", Name = "Cuerno", Size = Vector3.new(1, 4, 2.2), CFrame = CFrame.new(arch + Vector3.new(x + (k == 0 and -1.2 or 1.2), 29.2, 0)) * CFrame.Angles(0, k == 0 and math.rad(90) or math.rad(-90), 0), Color = Color3.fromRGB(200, 190, 170), Material = Enum.Material.Limestone }, ruins)
		end
	end
	local top = part({ Name = "ArcoArriba", Size = Vector3.new(16, 3.4, 0.4), Position = arch + Vector3.new(0, 24.3, 2.75), Color = Color3.fromRGB(46, 40, 42), Material = Enum.Material.Basalt }, ruins)
	local topBack = part({ Name = "ArcoArribaAtras", Size = Vector3.new(16, 3.4, 0.4), Position = arch + Vector3.new(0, 24.3, -2.75), Color = Color3.fromRGB(46, 40, 42), Material = Enum.Material.Basalt }, ruins)
	signText(top, Enum.NormalId.Back, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 140, 90))
	signText(topBack, Enum.NormalId.Front, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 140, 90))
	signpost(Vector3.new(-215, 0, -140), Vector3.new(0, 0, 1), "¡Peligro! Jefe", ruins)

	-- Arena del jefe
	local center = Vector3.new(-230, 0, -235)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 50, 0, math.sin(a) * 50)
		if math.abs(p.X - center.X) < 10 and p.Z > center.Z then
			continue -- hueco de entrada
		end
		local pillarH = 15 + rng:NextNumber(0, 4)
		masonryPillar(p + Vector3.new(0, -0.5, 0), 4.6, pillarH, Color3.fromRGB(70, 64, 66), ruins, 1.8)
		part({ Name = "Capitel", Size = Vector3.new(5.6, 1, 5.6), Position = p + Vector3.new(0, pillarH, 0), Color = Color3.fromRGB(56, 52, 54), Material = Enum.Material.Basalt }, ruins)
		deco({ Name = "RunaPilar", Size = Vector3.new(0.6, 10, 0.2), CFrame = CFrame.lookAt(p + Vector3.new(0, 9, 0), center + Vector3.new(0, 9, 0)) * CFrame.new(0, 0, -2.4), Color = C.Lava, Material = Enum.Material.Neon }, ruins)
		torch(p + Vector3.new(0, pillarH + 0.5, 0), C.Lava, ruins)
	end
	-- Grietas de lava en el suelo
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(8, 42)
		local p = center + Vector3.new(math.cos(a) * d, 0.08, math.sin(a) * d)
		local crack = deco({ Name = "Grieta", Size = Vector3.new(rng:NextNumber(4, 10), 0.15, rng:NextNumber(0.4, 1)), CFrame = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color = C.Lava, Material = Enum.Material.Neon }, ruins)
		if rng:NextNumber() < 0.3 then
			light(crack, C.Lava, 10, 1.2)
		end
	end
	-- Rocas flotantes alrededor
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * rng:NextNumber(30, 45), rng:NextNumber(16, 28), math.sin(a) * rng:NextNumber(30, 45))
		local s = rng:NextNumber(2, 5)
		local r = deco({ Name = "RocaFlotante", Size = Vector3.new(s, s * 0.8, s), CFrame = CFrame.new(p) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), Color = Color3.fromRGB(60, 55, 58), Material = Enum.Material.Basalt }, ruins)
		tagFloat(r, rng:NextNumber(0.8, 2), rng:NextNumber(0.4, 0.9))
		tagSpin(r, rng:NextNumber(-12, 12))
	end
	-- Huesos
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local p = center + Vector3.new(math.cos(a) * rng:NextNumber(10, 44), 0.3, math.sin(a) * rng:NextNumber(10, 44))
		deco({ Name = "Hueso", Size = Vector3.new(0.4, 0.4, rng:NextNumber(1.5, 3)), CFrame = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = Color3.fromRGB(225, 218, 195) }, ruins)
	end
	-- Ascuas en el aire
	local embers = deco({ Name = "Ascuas", Size = Vector3.new(90, 2, 90), Position = center + Vector3.new(0, 1, 0), Transparency = 1 }, ruins)
	emitter(embers, {
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(4, 7),
		Rate = 30,
		Speed = NumberRange.new(2, 5),
		Shape = Enum.ParticleEmitterShape.Box,
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(25, 25),
		LightEmission = 1,
		Brightness = 2,
	})
end

----------------------------------------------------------------------
-- Iluminación y ciclo día/noche
----------------------------------------------------------------------
local function setupLighting()
	Lighting.ClockTime = 9
	Lighting.Brightness = 2.8
	Lighting.Ambient = Color3.fromRGB(62, 62, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 122, 132)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.GeographicLatitude = 41

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.15
	atmosphere.Haze = 1.7
	atmosphere.Glare = 0.35
	atmosphere.Color = Color3.fromRGB(199, 210, 226)
	atmosphere.Decay = Color3.fromRGB(106, 118, 150)
	atmosphere.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.StarCount = 3000
	sky.Parent = Lighting

	local clouds = workspace:FindFirstChildOfClass("Terrain") and workspace.Terrain:FindFirstChildOfClass("Clouds")
	if workspace:FindFirstChildOfClass("Terrain") and not clouds then
		local c = Instance.new("Clouds")
		c.Cover = 0.55
		c.Density = 0.6
		c.Color = Color3.fromRGB(245, 245, 255)
		c.Parent = workspace.Terrain
	end

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.45
	bloom.Size = 28
	bloom.Threshold = 1.8
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Intensity = 0.08
	rays.Spread = 0.6
	rays.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Saturation = -0.04
	cc.Contrast = 0.12
	cc.Brightness = 0.01
	cc.TintColor = Color3.fromRGB(255, 249, 240)
	cc.Parent = Lighting

	-- Desenfoque muy suave a lo lejos: da sensación de profundidad
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") or Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 30
	dof.InFocusRadius = 90
	dof.NearIntensity = 0
	dof.Parent = Lighting

	-- Un día completo dura 20 minutos
	task.spawn(function()
		while true do
			task.wait(0.5)
			Lighting.ClockTime = (Lighting.ClockTime + 24 / (20 * 60) * 0.5) % 24
		end
	end)
end

----------------------------------------------------------------------
function World.Build()
	local old = workspace:FindFirstChild("Mapa")
	if old then
		old:Destroy()
	end
	-- Quita la Baseplate por defecto si la hay
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Mapa"
	mapFolder.Parent = workspace

	buildTerrain()
	local questPrompt, shopPrompt = buildVillage()
	buildMeadow()
	buildForest()
	buildRuins()
	setupLighting()

	return {
		QuestPrompt = questPrompt,
		ShopPrompt = shopPrompt,
		Stations = World.Stations,
	}
end

return World
