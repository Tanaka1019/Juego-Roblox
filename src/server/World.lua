-- World: construye el mapa al arrancar el servidor (terreno, villa,
-- pradera, bosque, ruinas, guarida del jefe, NPCs y luces). Así el juego
-- entero vive en código y se puede abrir desde un archivo vacío.
--
-- Las piezas con la etiqueta "Girar" o "Flotar" (CollectionService) las
-- anima el cliente en Ambience.lua, para que se muevan suaves sin gastar red.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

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
-- Terreno
----------------------------------------------------------------------
local function buildTerrain()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		part({ Name = "Suelo", Size = Vector3.new(900, 4, 900), Position = Vector3.new(0, -2, 0), Color = Color3.fromRGB(90, 160, 70), Material = Enum.Material.Grass })
		return
	end
	terrain:Clear()

	-- Colores de los materiales del terreno
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(95, 165, 70))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(55, 105, 55))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(120, 95, 70))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(85, 70, 55))
	terrain:SetMaterialColor(Enum.Material.Cobblestone, Color3.fromRGB(150, 140, 130))
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(110, 105, 100))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(60, 55, 58))
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(40, 36, 38))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(215, 195, 150))

	-- Suelo base: la superficie queda a altura 0
	terrain:FillBlock(CFrame.new(0, -8, 0), Vector3.new(960, 16, 960), Enum.Material.Grass)

	-- Colinas suaves (fuera de la villa y los caminos)
	for _, hill in {
		{ Vector3.new(320, -30, 100), 42 },
		{ Vector3.new(120, -32, 110), 40 },
		{ Vector3.new(330, -30, -90), 40 },
		{ Vector3.new(100, -34, -90), 42 },
		{ Vector3.new(-110, -30, -320), 45 },
		{ Vector3.new(110, -30, -330), 44 },
		{ Vector3.new(-320, -30, 110), 44 },
		{ Vector3.new(-120, -32, 120), 40 },
		{ Vector3.new(-330, -30, -100), 40 },
		{ Vector3.new(60, -34, 150), 42 },
		{ Vector3.new(-60, -34, 150), 42 },
	} do
		terrain:FillBall(hill[1], hill[2], Enum.Material.Grass)
	end
	-- Hierba más oscura en el bosque y tierra en las ruinas (encima de las colinas)
	terrain:ReplaceMaterial(Region3.new(Vector3.new(-125, -20, -345), Vector3.new(125, 30, -115)):ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.LeafyGrass)
	terrain:ReplaceMaterial(Region3.new(Vector3.new(-340, -20, -110), Vector3.new(-120, 30, 110)):ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.Ground)

	-- Villa (empedrado) y plaza
	terrain:FillCylinder(CFrame.new(0, -2, 0), 4, 62, Enum.Material.Cobblestone)
	-- Guarida (roca oscura con zonas de basalto)
	terrain:FillCylinder(CFrame.new(-230, -2, -235), 4, 58, Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(-230, -2, -235), 4, 24, Enum.Material.Basalt)

	-- Caminos desde la villa
	terrain:FillBlock(CFrame.new(130, -2, 0), Vector3.new(150, 4, 10), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(0, -2, -120), Vector3.new(10, 4, 130), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(-130, -2, 0), Vector3.new(150, 4, 10), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(-230, -2, -125), Vector3.new(10, 4, 120), Enum.Material.Ground)
	-- Bordes de barro para que los caminos se vean gastados
	for _, b in {
		{ CFrame.new(130, -2, 6), Vector3.new(150, 4, 3) },
		{ CFrame.new(130, -2, -6), Vector3.new(150, 4, 3) },
		{ CFrame.new(6, -2, -120), Vector3.new(3, 4, 130) },
		{ CFrame.new(-6, -2, -120), Vector3.new(3, 4, 130) },
		{ CFrame.new(-130, -2, 6), Vector3.new(150, 4, 3) },
		{ CFrame.new(-130, -2, -6), Vector3.new(150, 4, 3) },
	} do
		terrain:FillBlock(b[1], b[2], Enum.Material.Mud)
	end

	-- Lago con playa
	terrain:FillCylinder(CFrame.new(150, -2, -170), 4, 50, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(150, -8, -170), 16, 42, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(150, -9, -170), 14, 42, Enum.Material.Water)
	terrain:FillCylinder(CFrame.new(150, -17, -170), 2, 42, Enum.Material.Sand)

	-- Montañas alrededor del mapa con nieve
	for i = -440, 440, 45 do
		for _, pos in { Vector3.new(i, 0, -440), Vector3.new(i, 0, 440), Vector3.new(-440, 0, i), Vector3.new(440, 0, i) } do
			local r = rng:NextNumber(40, 70)
			local center = pos + Vector3.new(rng:NextNumber(-15, 15), rng:NextNumber(-12, 6), rng:NextNumber(-15, 15))
			terrain:FillBall(center, r, Enum.Material.Rock)
			terrain:FillBall(center + Vector3.new(0, r * 0.62, 0), r * 0.42, Enum.Material.Snow)
			terrain:FillBall(center + Vector3.new(0, -r * 0.3, 0), r * 1.05, Enum.Material.Ground)
		end
	end

	-- Muros invisibles para no salir del mapa
	for _, data in {
		{ Vector3.new(0, 50, -415), Vector3.new(900, 140, 4) },
		{ Vector3.new(0, 50, 415), Vector3.new(900, 140, 4) },
		{ Vector3.new(-415, 50, 0), Vector3.new(4, 140, 900) },
		{ Vector3.new(415, 50, 0), Vector3.new(4, 140, 900) },
	} do
		part({ Name = "Limite", Position = data[1], Size = data[2], Transparency = 1, CanQuery = false })
	end
end

----------------------------------------------------------------------
-- Vegetación y rocas
----------------------------------------------------------------------
local function oak(pos: Vector3, scale: number, leafColor: Color3, parent: Instance)
	local m = model("Arbol", parent)
	local h = 11 * scale
	local lean = CFrame.Angles(rng:NextNumber(-0.06, 0.06), rng:NextNumber(0, 6.28), rng:NextNumber(-0.06, 0.06))
	local base = CFrame.new(pos) * lean
	cylinder({ Name = "Tronco", Height = h, Diameter = 2 * scale, CFrame = base * CFrame.new(0, h / 2, 0), Color = C.Wood, Material = Enum.Material.Wood }, m)
	cylinder({ Name = "Raiz", Height = 1.2 * scale, Diameter = 3.2 * scale, CFrame = base * CFrame.new(0, 0.4, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	-- ramas
	for i = 1, 3 do
		local a = i * 2.1
		part({ Name = "Rama", Size = Vector3.new(0.7 * scale, 4 * scale, 0.7 * scale), CFrame = base * CFrame.new(0, h * 0.7, 0) * CFrame.Angles(0, a, math.rad(40)) * CFrame.new(0, 2 * scale, 0), Color = C.Wood, Material = Enum.Material.Wood, CanCollide = false }, m)
	end
	local top = (base * CFrame.new(0, h, 0)).Position
	local darker = leafColor:Lerp(Color3.new(0, 0, 0), 0.25)
	local lighter = leafColor:Lerp(Color3.new(1, 1, 0.6), 0.15)
	for i = 1, 6 do
		local offset = Vector3.new(rng:NextNumber(-3.5, 3.5), rng:NextNumber(-1.5, 2.5), rng:NextNumber(-3.5, 3.5)) * scale
		local size = rng:NextNumber(5.5, 8) * scale
		local color = i % 3 == 0 and lighter or (i % 3 == 1 and leafColor or darker)
		deco({ Name = "Hojas", Shape = Enum.PartType.Ball, Size = Vector3.one * size, Position = top + offset, Color = color, Material = Enum.Material.LeafyGrass }, m)
	end
	return m
end

local function blossom(pos: Vector3, scale: number, parent: Instance)
	local m = oak(pos, scale, C.Blossom, parent)
	local holder = deco({ Name = "Petalos", Size = Vector3.new(8, 1, 8) * scale, Position = pos + Vector3.new(0, 11 * scale, 0), Transparency = 1 }, m)
	emitter(holder, {
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 215), Color3.fromRGB(255, 150, 190)),
		Size = NumberSequence.new(0.25),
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
	local m = model("Pino", parent)
	local h = 16 * scale
	cylinder({ Name = "Tronco", Height = h, Diameter = 1.7 * scale, Position = pos + Vector3.new(0, h / 2, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	local spin = rng:NextNumber(0, 6.28)
	for i = 0, 4 do
		local size = (11 - i * 2.1) * scale
		local y = h * 0.3 + i * 3.2 * scale
		local color = i % 2 == 0 and C.Pine or C.Pine:Lerp(Color3.new(0, 0.2, 0.1), 0.2)
		-- dos bloques girados dan forma de estrella
		for _, a in { 0, 45 } do
			deco({ Name = "Copa", Size = Vector3.new(size, 3.2 * scale, size), CFrame = CFrame.new(pos + Vector3.new(0, y, 0)) * CFrame.Angles(0, spin + math.rad(a + i * 20), 0), Color = color, Material = Enum.Material.LeafyGrass }, m)
		end
	end
	deco({ Name = "Punta", Size = Vector3.new(1.4, 3, 1.4) * scale, CFrame = CFrame.new(pos + Vector3.new(0, h * 0.3 + 15.5 * scale, 0)) * CFrame.Angles(0, spin, 0), Color = C.Pine, Material = Enum.Material.LeafyGrass }, m)
end

local function bush(pos: Vector3, scale: number, color: Color3, berries: Color3?, parent: Instance)
	local m = model("Arbusto", parent)
	for _ = 1, 4 do
		deco({ Name = "Hoja", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(2.5, 3.8) * scale, Position = pos + Vector3.new(rng:NextNumber(-1.4, 1.4), 1 * scale, rng:NextNumber(-1.4, 1.4)) * Vector3.new(1, 1, 1), Color = color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2)), Material = Enum.Material.LeafyGrass }, m)
	end
	if berries then
		for _ = 1, 6 do
			deco({ Name = "Baya", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.45, Position = pos + Vector3.new(rng:NextNumber(-1.8, 1.8), rng:NextNumber(1, 2.6) * scale, rng:NextNumber(-1.8, 1.8)), Color = berries, Material = Enum.Material.SmoothPlastic }, m)
		end
	end
end

local function rock(pos: Vector3, size: number, mossy: boolean, parent: Instance)
	local m = model("Roca", parent)
	local cf = CFrame.new(pos + Vector3.new(0, size * 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
	part({ Name = "Roca", Size = Vector3.new(size, size * 0.7, size * 0.9), CFrame = cf, Color = C.StoneDark:Lerp(C.Stone, rng:NextNumber()), Material = Enum.Material.Slate }, m)
	part({ Name = "Roca", Size = Vector3.new(size * 0.6, size * 0.5, size * 0.6), CFrame = cf * CFrame.new(size * 0.45, -size * 0.1, size * 0.2) * CFrame.Angles(0.3, 0.6, 0.2), Color = C.StoneDark, Material = Enum.Material.Slate }, m)
	if mossy then
		deco({ Name = "Musgo", Size = Vector3.new(size * 0.8, 0.3, size * 0.7), CFrame = cf * CFrame.new(0, size * 0.36, 0), Color = Color3.fromRGB(70, 120, 55), Material = Enum.Material.Grass }, m)
	end
end

local function flower(pos: Vector3, color: Color3, parent: Instance)
	deco({ Name = "Tallo", Size = Vector3.new(0.12, 1, 0.12), Position = pos + Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(60, 130, 50) }, parent)
	deco({ Name = "Flor", Size = Vector3.new(0.7, 0.25, 0.7), CFrame = CFrame.new(pos + Vector3.new(0, 1.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = color, Material = Enum.Material.SmoothPlastic }, parent)
	deco({ Name = "Centro", Size = Vector3.new(0.25, 0.3, 0.25), Position = pos + Vector3.new(0, 1.1, 0), Color = Color3.fromRGB(255, 220, 80), Material = Enum.Material.SmoothPlastic }, parent)
end

local function log(pos: Vector3, length: number, parent: Instance)
	local cf = CFrame.new(pos + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	part({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, 1.8, 1.8), CFrame = cf, Color = C.WoodDark, Material = Enum.Material.Wood }, parent)
	deco({ Name = "Musgo", Size = Vector3.new(length * 0.7, 0.3, 1.2), CFrame = cf * CFrame.new(0, 0.9, 0), Color = Color3.fromRGB(70, 120, 55), Material = Enum.Material.Grass }, parent)
end

local function glowMushroom(pos: Vector3, color: Color3, scale: number, parent: Instance)
	deco({ Name = "Pie", Size = Vector3.new(0.4, 1.2, 0.4) * scale, Position = pos + Vector3.new(0, 0.6 * scale, 0), Color = Color3.fromRGB(230, 230, 210), Material = Enum.Material.SmoothPlastic }, parent)
	local cap = deco({ Name = "Sombrero", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6) * scale, Position = pos + Vector3.new(0, 1.25 * scale, 0), Color = color, Material = Enum.Material.Neon }, parent)
	light(cap, color, 9 * scale, 0.9)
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
-- Casas
----------------------------------------------------------------------
local function house(pos: Vector3, rotY: number, wallColor: Color3, roofColor: Color3, parent: Instance)
	local m = model("Casa", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, math.rad(rotY), 0)
	local w, h, d = 18, 11, 14

	part({ Name = "Cimientos", Size = Vector3.new(w + 1.2, 1.2, d + 1.2), CFrame = base * CFrame.new(0, 0.6, 0), Color = C.StoneDark, Material = Enum.Material.Cobblestone }, m)
	part({ Name = "Paredes", Size = Vector3.new(w, h, d), CFrame = base * CFrame.new(0, 1.2 + h / 2, 0), Color = wallColor, Material = Enum.Material.Plaster }, m)

	-- Entramado de madera
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			deco({ Name = "Viga", Size = Vector3.new(0.9, h, 0.9), CFrame = base * CFrame.new(x, 1.2 + h / 2, z), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		end
	end
	for _, z in { -d / 2 - 0.05, d / 2 + 0.05 } do
		deco({ Name = "VigaH", Size = Vector3.new(w, 0.7, 0.3), CFrame = base * CFrame.new(0, 1.2 + h * 0.55, z), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		deco({ Name = "VigaH", Size = Vector3.new(w, 0.7, 0.3), CFrame = base * CFrame.new(0, 1.2 + h - 0.35, z), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	end
	for _, x in { -w / 2 - 0.05, w / 2 + 0.05 } do
		deco({ Name = "Diagonal", Size = Vector3.new(0.3, 0.6, d * 0.7), CFrame = base * CFrame.new(x, 1.2 + h * 0.78, 0) * CFrame.Angles(math.rad(20), 0, 0), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	end

	-- Tejado de dos aguas con alero (la cara alta de un WedgePart está en su +Z local)
	local roofY = 1.2 + h + 3
	part({ ClassName = "WedgePart", Name = "Tejado", Size = Vector3.new(w + 3, 6, d / 2 + 2), CFrame = base * CFrame.new(0, roofY, -(d / 4 + 1)), Color = roofColor, Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "Tejado", Size = Vector3.new(w + 3, 6, d / 2 + 2), CFrame = base * CFrame.new(0, roofY, d / 4 + 1) * CFrame.Angles(0, math.rad(180), 0), Color = roofColor, Material = Enum.Material.Slate }, m)
	deco({ Name = "Cumbrera", Size = Vector3.new(w + 3.4, 0.7, 0.9), CFrame = base * CFrame.new(0, roofY + 3.1, 0), Color = roofColor:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood }, m)
	for _, x in { -w / 2 - 0.05, w / 2 + 0.05 } do
		part({ ClassName = "WedgePart", Name = "Hastial", Size = Vector3.new(0.4, 6, d / 2), CFrame = base * CFrame.new(x, roofY, -d / 4), Color = wallColor, Material = Enum.Material.Plaster }, m)
		part({ ClassName = "WedgePart", Name = "Hastial", Size = Vector3.new(0.4, 6, d / 2), CFrame = base * CFrame.new(x, roofY, d / 4) * CFrame.Angles(0, math.rad(180), 0), Color = wallColor, Material = Enum.Material.Plaster }, m)
	end

	-- Chimenea con humo
	part({ Name = "Chimenea", Size = Vector3.new(2.4, 9, 2.4), CFrame = base * CFrame.new(w / 2 - 3, roofY + 2, -2), Color = Color3.fromRGB(140, 80, 65), Material = Enum.Material.Brick }, m)
	local smokeTop = deco({ Name = "SalidaHumo", Size = Vector3.new(2, 0.4, 2), CFrame = base * CFrame.new(w / 2 - 3, roofY + 6.6, -2), Color = Color3.fromRGB(30, 30, 30) }, m)
	emitter(smokeTop, {
		Color = ColorSequence.new(Color3.fromRGB(200, 200, 205), Color3.fromRGB(150, 150, 160)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(4, 6),
		Rate = 4,
		Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(1.5, 0.5, 0),
		RotSpeed = NumberRange.new(-20, 20),
		Rotation = NumberRange.new(0, 360),
	})

	-- Puerta (cara frontal, +Z local)
	local front = d / 2 + 0.15
	deco({ Name = "MarcoPuerta", Size = Vector3.new(5, 8, 0.3), CFrame = base * CFrame.new(0, 1.2 + 4, front), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	deco({ Name = "Puerta", Size = Vector3.new(4, 7.2, 0.35), CFrame = base * CFrame.new(0, 1.2 + 3.6, front + 0.05), Color = Color3.fromRGB(110, 60, 35), Material = Enum.Material.WoodPlanks }, m)
	deco({ Name = "Pomo", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = base * CFrame.new(1.4, 1.2 + 3.4, front + 0.3), Color = Color3.fromRGB(230, 190, 80), Material = Enum.Material.Metal }, m)
	part({ Name = "Escalon", Size = Vector3.new(6, 0.6, 2), CFrame = base * CFrame.new(0, 0.3, front + 1.2), Color = C.Stone, Material = Enum.Material.Cobblestone }, m)
	local doorLamp = deco({ Name = "Farolillo", Size = Vector3.new(0.7, 1, 0.7), CFrame = base * CFrame.new(3.4, 1.2 + 6.5, front + 0.5), Color = C.WarmLight, Material = Enum.Material.Neon }, m)
	light(doorLamp, C.WarmLight, 14, 1.2)

	-- Ventanas con marco, cristal iluminado y jardinera
	local flowerColors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 90), Color3.fromRGB(190, 120, 255) }
	for _, x in { -5.8, 5.8 } do
		deco({ Name = "Marco", Size = Vector3.new(3.6, 3.6, 0.3), CFrame = base * CFrame.new(x, 1.2 + 6.5, front), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		local win = deco({ Name = "Ventana", Size = Vector3.new(2.8, 2.8, 0.35), CFrame = base * CFrame.new(x, 1.2 + 6.5, front + 0.02), Color = Color3.fromRGB(255, 215, 140), Material = Enum.Material.Neon, Transparency = 0.25 }, m)
		deco({ Name = "Cruz", Size = Vector3.new(0.25, 2.8, 0.4), CFrame = base * CFrame.new(x, 1.2 + 6.5, front + 0.05), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		deco({ Name = "Cruz", Size = Vector3.new(2.8, 0.25, 0.4), CFrame = base * CFrame.new(x, 1.2 + 6.5, front + 0.05), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		light(win, C.WarmLight, 12, 0.8)
		deco({ Name = "Jardinera", Size = Vector3.new(3.8, 0.8, 1), CFrame = base * CFrame.new(x, 1.2 + 4.4, front + 0.6), Color = C.Wood, Material = Enum.Material.WoodPlanks }, m)
		for i = -1, 1 do
			deco({ Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = base * CFrame.new(x + i * 1.1, 1.2 + 5, front + 0.6), Color = flowerColors[i + 2], Material = Enum.Material.SmoothPlastic }, m)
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
}

local function npc(name: string, title: string, pos: Vector3, lookAt: Vector3, style: NpcStyle, actionText: string): ProximityPrompt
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

----------------------------------------------------------------------
-- Villa Aurora
----------------------------------------------------------------------
local function stall(pos: Vector3, lookAt: Vector3, colorA: Color3, colorB: Color3, goods: { Color3 }, parent: Instance)
	local m = model("Puesto", parent)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	part({ Name = "Mostrador", Size = Vector3.new(8, 3, 3), CFrame = cf * CFrame.new(0, 1.5, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, m)
	for _, x in { -3.8, 3.8 } do
		for _, z in { -1.4, 3 } do
			part({ Name = "Poste", Size = Vector3.new(0.4, 8, 0.4), CFrame = cf * CFrame.new(x, 4, z), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
		end
	end
	for i = 0, 5 do
		deco({ Name = "Toldo", Size = Vector3.new(1.45, 0.25, 6.2), CFrame = cf * CFrame.new(-3.6 + i * 1.44, 8.1, 0.8) * CFrame.Angles(math.rad(-14), 0, 0), Color = i % 2 == 0 and colorA or colorB, Material = Enum.Material.Fabric }, m)
	end
	for i, color in goods do
		deco({ Name = "Producto", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = cf * CFrame.new(-3 + (i - 1) * 1.2, 3.45, rng:NextNumber(-0.6, 0.6)), Color = color, Material = Enum.Material.SmoothPlastic }, m)
	end
	crate(pos + (cf.RightVector * 5.5), 2.2, m)
	barrel((cf * CFrame.new(-5.5, 0, 1)).Position, m)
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
	local runeCircle = deco({ Name = "Runa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 8, 8), CFrame = CFrame.new(0, 1.02, 24) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 255, 210), Material = Enum.Material.Neon, Transparency = 0.6 }, village)
	tagSpin(runeCircle, 15, "X")

	-- Casas
	house(Vector3.new(34, 0, 34), 225, Color3.fromRGB(240, 225, 195), Color3.fromRGB(165, 60, 50), village)
	house(Vector3.new(-34, 0, 34), 135, Color3.fromRGB(225, 232, 240), Color3.fromRGB(55, 85, 145), village)
	house(Vector3.new(34, 0, -34), 315, Color3.fromRGB(242, 215, 200), Color3.fromRGB(75, 115, 60), village)
	house(Vector3.new(-34, 0, -34), 45, Color3.fromRGB(235, 228, 205), Color3.fromRGB(125, 75, 45), village)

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
	stall(Vector3.new(26, 0, 16), Vector3.zero, Color3.fromRGB(230, 70, 70), Color3.fromRGB(250, 240, 220), { Color3.fromRGB(230, 50, 50), Color3.fromRGB(255, 170, 40), Color3.fromRGB(120, 200, 60), Color3.fromRGB(230, 50, 50), Color3.fromRGB(255, 220, 70) }, village)
	stall(Vector3.new(-26, 0, 16), Vector3.zero, Color3.fromRGB(60, 120, 220), Color3.fromRGB(250, 240, 220), { Color3.fromRGB(150, 90, 200), Color3.fromRGB(150, 90, 200), Color3.fromRGB(240, 240, 240), Color3.fromRGB(90, 200, 160) }, village)

	-- Herrería de Bruno: mostrador, forja con fuego, yunque y armas
	part({ Name = "Mostrador", Size = Vector3.new(8, 3, 3), Position = Vector3.new(-20, 1.5, -6), Color = C.WoodLight, Material = Enum.Material.WoodPlanks }, village)
	part({ Name = "Yunque", Size = Vector3.new(2.2, 1, 1), Position = Vector3.new(-22, 3.5, -6), Color = Color3.fromRGB(50, 50, 55), Material = Enum.Material.Metal, Reflectance = 0.2 }, village)
	for i = 0, 6 do
		deco({ Name = "Toldo", Size = Vector3.new(1.5, 0.25, 9), CFrame = CFrame.new(-24.5 + i * 1.5, 8.5, -9) * CFrame.Angles(math.rad(14), 0, 0), Color = i % 2 == 0 and Color3.fromRGB(190, 50, 50) or Color3.fromRGB(60, 50, 45), Material = Enum.Material.Fabric }, village)
	end
	for _, x in { -25, -15 } do
		part({ Name = "PosteToldo", Size = Vector3.new(0.5, 9, 0.5), Position = Vector3.new(x, 4.5, -4.5), Color = C.WoodDark, Material = Enum.Material.Wood }, village)
	end
	part({ Name = "Forja", Size = Vector3.new(5, 3.5, 4), Position = Vector3.new(-28, 1.75, -12), Color = Color3.fromRGB(110, 60, 50), Material = Enum.Material.Brick }, village)
	local embers = deco({ Name = "Brasas", Size = Vector3.new(3.5, 0.3, 2.5), Position = Vector3.new(-28, 3.6, -12), Color = C.Lava, Material = Enum.Material.Neon }, village)
	local forgeFire = Instance.new("Fire")
	forgeFire.Size = 4
	forgeFire.Heat = 9
	forgeFire.Color = C.Lava
	forgeFire.SecondaryColor = Color3.fromRGB(255, 230, 120)
	forgeFire.Parent = embers
	light(embers, C.Lava, 20, 2.5, true)
	part({ Name = "Chimenea", Size = Vector3.new(2.5, 10, 2.5), Position = Vector3.new(-28, 8, -13.5), Color = Color3.fromRGB(110, 60, 50), Material = Enum.Material.Brick }, village)
	-- armero con espadas
	part({ Name = "Armero", Size = Vector3.new(6, 0.5, 1), Position = Vector3.new(-13, 4.5, -11), Color = C.WoodDark, Material = Enum.Material.Wood }, village)
	for i = 0, 3 do
		local colors = { Color3.fromRGB(150, 100, 60), Color3.fromRGB(200, 200, 210), Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 80, 40) }
		local blade = deco({ Name = "EspadaExpuesta", Size = Vector3.new(0.25, 4, 0.6), CFrame = CFrame.new(-15.2 + i * 1.5, 3.2, -10.7) * CFrame.Angles(0, 0, math.rad(6)), Color = colors[i + 1], Material = i >= 2 and Enum.Material.Neon or Enum.Material.Metal, Reflectance = 0.2 }, village)
		if i >= 2 then
			light(blade, colors[i + 1], 6, 0.8)
		end
	end
	barrel(Vector3.new(-12, 0, -4), village)
	crate(Vector3.new(-12, 0, -1), 2, village)
	World.Stations.Forja = stationPrompt(embers, "Forjar", "Forja")
	stationSign(Vector3.new(-28, 9, -9), "🔨 Forja", Color3.fromRGB(255, 190, 110), village)
	World.Stations.Cocina = buildKitchen(Vector3.new(20, 0, -28), village)
	World.Stations.Alquimia = buildAlchemy(Vector3.new(-18, 0, 35), village)

	-- NPCs
	local questPrompt = npc("Capitana Elara", "Misiones", Vector3.new(18, 0, -6), Vector3.new(0, 0, 20), {
		Shirt = Color3.fromRGB(40, 70, 160),
		Pants = Color3.fromRGB(40, 40, 50),
		Hair = Color3.fromRGB(150, 70, 40),
		Cape = Color3.fromRGB(30, 50, 120),
		Prop = "Espada",
	}, "Hablar")
	local shopPrompt = npc("Bruno el Herrero", "Tienda", Vector3.new(-20, 0, -9.5), Vector3.new(-20, 0, 20), {
		Shirt = Color3.fromRGB(150, 110, 80),
		Pants = Color3.fromRGB(60, 50, 40),
		Beard = Color3.fromRGB(90, 55, 30),
		Apron = Color3.fromRGB(80, 50, 35),
		Prop = "Martillo",
	}, "Comerciar")

	-- Signo de misión flotante sobre la capitana
	local mark = deco({ Name = "MarcaMision", Size = Vector3.new(0.6, 2, 0.6), Position = Vector3.new(18, 10, -6), Color = Color3.fromRGB(255, 215, 40), Material = Enum.Material.Neon }, village)
	local dot = deco({ Name = "MarcaMisionPunto", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Position = Vector3.new(18, 8.4, -6), Color = Color3.fromRGB(255, 215, 40), Material = Enum.Material.Neon }, village)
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
local function windmill(pos: Vector3, parent: Instance)
	local m = model("Molino", parent)
	cylinder({ Name = "Torre", Height = 22, Diameter = 10, Position = pos + Vector3.new(0, 11, 0), Color = Color3.fromRGB(230, 220, 200), Material = Enum.Material.Plaster }, m)
	cylinder({ Name = "Base", Height = 3, Diameter = 11.5, Position = pos + Vector3.new(0, 1.5, 0), Color = C.StoneDark, Material = Enum.Material.Cobblestone }, m)
	part({ Name = "Tejado", Shape = Enum.PartType.Ball, Size = Vector3.new(11, 11, 11), Position = pos + Vector3.new(0, 22, 0), Color = Color3.fromRGB(150, 60, 45), Material = Enum.Material.Slate }, m)
	deco({ Name = "Puerta", Size = Vector3.new(3, 5, 0.5), Position = pos + Vector3.new(0, 2.5 + 2, -5), Color = C.WoodDark, Material = Enum.Material.WoodPlanks }, m)
	local hub = deco({ Name = "Eje", Size = Vector3.new(1.6, 1.6, 2), Position = pos + Vector3.new(0, 20, -6), Color = C.WoodDark, Material = Enum.Material.Wood }, m)
	tagSpin(hub, 25, "Z")
	-- las aspas son hijas del eje: el cliente gira todo el modelo de aspas
	local blades = model("Aspas", m)
	for i = 0, 3 do
		local a = i * math.pi / 2
		local cf = CFrame.new(hub.Position) * CFrame.Angles(0, 0, a)
		deco({ Name = "Brazo", Size = Vector3.new(0.6, 14, 0.4), CFrame = cf * CFrame.new(0, 7, -0.3), Color = C.WoodDark, Material = Enum.Material.Wood }, blades)
		deco({ Name = "Vela", Size = Vector3.new(3, 11, 0.15), CFrame = cf * CFrame.new(1.8, 8, -0.4), Color = Color3.fromRGB(240, 235, 220), Material = Enum.Material.Fabric }, blades)
	end
	blades.PrimaryPart = blades:FindFirstChild("Brazo") :: BasePart
	blades:SetAttribute("Pivot", hub.Position)
	blades:SetAttribute("Speed", 25)
	CollectionService:AddTag(blades, "GirarModelo")
end

local function buildMeadow()
	local meadow = model("Pradera")
	for _ = 1, 26 do
		local p = onGround(rng:NextNumber(100, 340), rng:NextNumber(-130, 130))
		if isClear(p) and (Vector3.new(p.X, 0, p.Z) - Vector3.new(190, 0, 10)).Magnitude > 28 then
			oak(p, rng:NextNumber(0.85, 1.35), C.Leaf, meadow)
		end
	end
	for _ = 1, 30 do
		local p = onGround(rng:NextNumber(95, 340), rng:NextNumber(-130, 130))
		if isClear(p) then
			bush(p, rng:NextNumber(0.8, 1.3), C.LeafLight, rng:NextNumber() < 0.4 and Color3.fromRGB(220, 40, 70) or nil, meadow)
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
				oak(p, rng:NextNumber(1, 1.6), C.LeafDark, forest)
			end
		end
	end
	for _ = 1, 40 do
		local p = onGround(rng:NextNumber(-125, 125), rng:NextNumber(-340, -115))
		if isClear(p) then
			bush(p, rng:NextNumber(0.9, 1.4), C.LeafDark, rng:NextNumber() < 0.3 and Color3.fromRGB(90, 60, 200) or nil, forest)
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
		part({ Name = "Fuste", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, 3, 3), CFrame = cf, Color = C.Marble:Lerp(C.Stone, 0.5), Material = Enum.Material.Marble }, m)
		deco({ Name = "Musgo", Size = Vector3.new(height * 0.5, 0.3, 2), CFrame = cf * CFrame.new(rng:NextNumber(-2, 2), 1.5, 0), Color = Color3.fromRGB(80, 120, 60), Material = Enum.Material.Grass }, m)
		return
	end
	part({ Name = "Basa", Size = Vector3.new(4, 1, 4), Position = pos + Vector3.new(0, 0.5, 0), Color = C.Stone, Material = Enum.Material.Marble }, m)
	cylinder({ Name = "Fuste", Height = height, Diameter = 3, Position = pos + Vector3.new(0, 1 + height / 2, 0), Color = C.Marble:Lerp(C.Stone, 0.5), Material = Enum.Material.Marble }, m)
	if height > 10 then
		part({ Name = "Capitel", Size = Vector3.new(4, 1.2, 4), Position = pos + Vector3.new(0, 1.6 + height, 0), Color = C.Stone, Material = Enum.Material.Marble }, m)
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
			oak(p, rng:NextNumber(0.9, 1.2), Color3.fromRGB(110, 120, 60), ruins)
		end
	end

	-- Arco de entrada a la guarida
	local arch = Vector3.new(-230, 0, -170)
	for _, x in { -12, 12 } do
		part({ Name = "ArcoPilar", Size = Vector3.new(4.5, 22, 4.5), Position = arch + Vector3.new(x, 11, 0), Color = Color3.fromRGB(60, 55, 60), Material = Enum.Material.Basalt }, ruins)
		torch(arch + Vector3.new(x, 0, 4), C.Lava, ruins)
	end
	local top = part({ Name = "ArcoArriba", Size = Vector3.new(30, 4.5, 5), Position = arch + Vector3.new(0, 24, 0), Color = Color3.fromRGB(60, 55, 60), Material = Enum.Material.Basalt }, ruins)
	signText(top, Enum.NormalId.Back, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 120, 90))
	signText(top, Enum.NormalId.Front, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 120, 90))
	signpost(Vector3.new(-215, 0, -140), Vector3.new(0, 0, 1), "¡Peligro! Jefe", ruins)

	-- Arena del jefe
	local center = Vector3.new(-230, 0, -235)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 50, 0, math.sin(a) * 50)
		if math.abs(p.X - center.X) < 10 and p.Z > center.Z then
			continue -- hueco de entrada
		end
		part({ Name = "Pilar", Size = Vector3.new(5, 18, 5), Position = p + Vector3.new(0, 9, 0), Color = Color3.fromRGB(55, 50, 55), Material = Enum.Material.Basalt }, ruins)
		deco({ Name = "RunaPilar", Size = Vector3.new(0.6, 10, 0.2), CFrame = CFrame.lookAt(p + Vector3.new(0, 9, 0), center + Vector3.new(0, 9, 0)) * CFrame.new(0, 0, -2.55), Color = C.Lava, Material = Enum.Material.Neon }, ruins)
		torch(p + Vector3.new(0, 18, 0), C.Lava, ruins)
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
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(60, 60, 80)
	Lighting.OutdoorAmbient = Color3.fromRGB(115, 115, 135)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.15
	Lighting.GeographicLatitude = 35

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.2
	atmosphere.Haze = 1.4
	atmosphere.Glare = 0.6
	atmosphere.Color = Color3.fromRGB(200, 215, 240)
	atmosphere.Decay = Color3.fromRGB(110, 120, 170)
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
	bloom.Intensity = 0.7
	bloom.Size = 32
	bloom.Threshold = 1.4
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	rays.Intensity = 0.08
	rays.Spread = 0.6
	rays.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.18
	cc.Contrast = 0.08
	cc.Brightness = 0.02
	cc.Parent = Lighting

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
