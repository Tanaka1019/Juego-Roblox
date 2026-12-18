-- World: construye el mapa al arrancar el servidor (terreno, villa,
-- bosque, ruinas, guarida del jefe, NPCs y luces). Así el juego entero
-- vive en código y se puede abrir desde un archivo vacío.

local Lighting = game:GetService("Lighting")

local World = {}

local mapFolder: Folder

local rng = Random.new(2026) -- semilla fija: el mapa siempre sale igual

----------------------------------------------------------------------
-- Ayudas para crear piezas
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

local function model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or mapFolder
	return m
end

local function signText(parentPart: BasePart, face: Enum.NormalId, text: string, color: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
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

----------------------------------------------------------------------
-- Terreno
----------------------------------------------------------------------
local function buildTerrain()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		-- Plan B por si el lugar no tiene Terrain: un suelo de piezas
		part({ Name = "Suelo", Size = Vector3.new(900, 4, 900), Position = Vector3.new(0, -2, 0), Color = Color3.fromRGB(90, 160, 70), Material = Enum.Material.Grass })
		return
	end
	terrain:Clear()

	-- Suelo base: la superficie queda a altura 0
	terrain:FillBlock(CFrame.new(0, -8, 0), Vector3.new(960, 16, 960), Enum.Material.Grass)

	-- Villa (empedrado)
	terrain:FillCylinder(CFrame.new(0, -2, 0), 4, 58, Enum.Material.Cobblestone)
	-- Bosque (hierba oscura)
	terrain:FillBlock(CFrame.new(0, -2, -230), Vector3.new(240, 4, 220), Enum.Material.LeafyGrass)
	-- Ruinas (tierra) y guarida (pizarra)
	terrain:FillBlock(CFrame.new(-220, -2, 0), Vector3.new(200, 4, 200), Enum.Material.Ground)
	terrain:FillCylinder(CFrame.new(-230, -2, -235), 4, 56, Enum.Material.Slate)

	-- Caminos desde la villa
	terrain:FillBlock(CFrame.new(100, -2, 0), Vector3.new(100, 4, 12), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(0, -2, -95), Vector3.new(12, 4, 80), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(-95, -2, 0), Vector3.new(80, 4, 12), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(-230, -2, -125), Vector3.new(12, 4, 120), Enum.Material.Ground)

	-- Lago
	terrain:FillBlock(CFrame.new(150, -6, -170), Vector3.new(80, 12, 70), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(150, -7, -170), Vector3.new(80, 10, 70), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(150, -13, -170), Vector3.new(80, 2, 70), Enum.Material.Sand)

	-- Montañas alrededor del mapa
	for i = -440, 440, 55 do
		for _, pos in { Vector3.new(i, 0, -440), Vector3.new(i, 0, 440), Vector3.new(-440, 0, i), Vector3.new(440, 0, i) } do
			local r = rng:NextNumber(35, 60)
			terrain:FillBall(pos + Vector3.new(0, rng:NextNumber(-10, 10), 0), r, Enum.Material.Rock)
			terrain:FillBall(pos + Vector3.new(0, r * 0.6, 0), r * 0.45, Enum.Material.Snow)
		end
	end

	-- Muros invisibles para no salir del mapa
	for _, data in {
		{ Vector3.new(0, 50, -420), Vector3.new(900, 120, 4) },
		{ Vector3.new(0, 50, 420), Vector3.new(900, 120, 4) },
		{ Vector3.new(-420, 50, 0), Vector3.new(4, 120, 900) },
		{ Vector3.new(420, 50, 0), Vector3.new(4, 120, 900) },
	} do
		part({ Name = "Limite", Position = data[1], Size = data[2], Transparency = 1, CanQuery = false })
	end
end

----------------------------------------------------------------------
-- Decoración
----------------------------------------------------------------------
local function tree(pos: Vector3, scale: number, leafColor: Color3, parent: Instance)
	local m = model("Arbol", parent)
	local h = 10 * scale
	part({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1.8 * scale, 1.8 * scale), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(105, 70, 45), Material = Enum.Material.Wood }, m)
	for _ = 1, 3 do
		local offset = Vector3.new(rng:NextNumber(-2, 2), h + rng:NextNumber(-1, 2), rng:NextNumber(-2, 2)) * Vector3.new(scale, 1, scale)
		part({ Name = "Hojas", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(6, 8.5) * scale, Position = pos + offset, Color = leafColor, Material = Enum.Material.Grass }, m)
	end
end

local function pineTree(pos: Vector3, scale: number, parent: Instance)
	local m = model("Pino", parent)
	local h = 14 * scale
	part({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1.6 * scale, 1.6 * scale), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(80, 55, 40), Material = Enum.Material.Wood }, m)
	for i = 0, 2 do
		local size = (9 - i * 2.5) * scale
		part({ Name = "Copa", Size = Vector3.new(size, 4 * scale, size), CFrame = CFrame.new(pos + Vector3.new(0, h * 0.45 + i * 3.5 * scale, 0)) * CFrame.Angles(0, math.rad(45 * i), 0), Color = Color3.fromRGB(30, 75, 45), Material = Enum.Material.Grass }, m)
	end
end

local function rock(pos: Vector3, size: number, parent: Instance)
	part({ Name = "Roca", Size = Vector3.new(size, size * 0.7, size * 0.9), CFrame = CFrame.new(pos + Vector3.new(0, size * 0.25, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)), Color = Color3.fromRGB(120, 120, 125), Material = Enum.Material.Slate }, parent)
end

local function lamp(pos: Vector3, parent: Instance)
	local m = model("Farol", parent)
	part({ Name = "Poste", Size = Vector3.new(0.6, 9, 0.6), Position = pos + Vector3.new(0, 4.5, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal }, m)
	local bulb = part({ Name = "Luz", Size = Vector3.new(1.4, 1.4, 1.4), Position = pos + Vector3.new(0, 9.5, 0), Color = Color3.fromRGB(255, 210, 120), Material = Enum.Material.Neon }, m)
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(255, 200, 130)
	light.Parent = bulb
end

local function torch(pos: Vector3, color: Color3, parent: Instance)
	local m = model("Antorcha", parent)
	part({ Name = "Base", Size = Vector3.new(1, 6, 1), Position = pos + Vector3.new(0, 3, 0), Color = Color3.fromRGB(70, 60, 55), Material = Enum.Material.Slate }, m)
	local flame = part({ Name = "Llama", Size = Vector3.new(1.2, 1.2, 1.2), Position = pos + Vector3.new(0, 6.6, 0), Color = color, Material = Enum.Material.Neon, CanCollide = false }, m)
	local fire = Instance.new("Fire")
	fire.Color = color
	fire.SecondaryColor = Color3.new(1, 1, 0.6)
	fire.Size = 3
	fire.Heat = 6
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Color = color
	light.Brightness = 2
	light.Parent = flame
end

local function signpost(pos: Vector3, facing: Vector3, text: string, parent: Instance)
	local m = model("Cartel", parent)
	part({ Name = "Poste", Size = Vector3.new(0.6, 6, 0.6), Position = pos + Vector3.new(0, 3, 0), Color = Color3.fromRGB(100, 70, 45), Material = Enum.Material.Wood }, m)
	local board = part({ Name = "Tabla", Size = Vector3.new(8, 2.6, 0.4), CFrame = CFrame.lookAt(pos + Vector3.new(0, 5.5, 0), pos + Vector3.new(0, 5.5, 0) + facing), Color = Color3.fromRGB(140, 100, 60), Material = Enum.Material.Wood }, m)
	signText(board, Enum.NormalId.Front, text)
	signText(board, Enum.NormalId.Back, text)
end

local function house(pos: Vector3, rotY: number, wallColor: Color3, roofColor: Color3, parent: Instance)
	local m = model("Casa", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, math.rad(rotY), 0)
	local w, h, d = 18, 11, 14
	part({ Name = "Paredes", Size = Vector3.new(w, h, d), CFrame = base * CFrame.new(0, h / 2, 0), Color = wallColor, Material = Enum.Material.Plaster }, m)
	-- Tejado de dos aguas
	-- (la cara alta de un WedgePart está en su +Z local, así que ambas miran al centro)
	part({ ClassName = "WedgePart", Name = "Tejado", Size = Vector3.new(w + 2, 6, d / 2 + 1), CFrame = base * CFrame.new(0, h + 3, -(d / 4 + 0.5)), Color = roofColor, Material = Enum.Material.WoodPlanks }, m)
	part({ ClassName = "WedgePart", Name = "Tejado", Size = Vector3.new(w + 2, 6, d / 2 + 1), CFrame = base * CFrame.new(0, h + 3, d / 4 + 0.5) * CFrame.Angles(0, math.rad(180), 0), Color = roofColor, Material = Enum.Material.WoodPlanks }, m)
	-- Puerta y ventanas (en la cara frontal, +Z local)
	part({ Name = "Puerta", Size = Vector3.new(4, 7, 0.4), CFrame = base * CFrame.new(0, 3.5, d / 2 + 0.1), Color = Color3.fromRGB(90, 55, 35), Material = Enum.Material.Wood }, m)
	for _, x in { -5.5, 5.5 } do
		local win = part({ Name = "Ventana", Size = Vector3.new(3, 3, 0.4), CFrame = base * CFrame.new(x, 6.5, d / 2 + 0.1), Color = Color3.fromRGB(255, 220, 140), Material = Enum.Material.Neon }, m)
		local light = Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 0.6
		light.Color = Color3.fromRGB(255, 210, 140)
		light.Parent = win
	end
end

----------------------------------------------------------------------
-- NPCs
----------------------------------------------------------------------
local function npc(name: string, title: string, pos: Vector3, lookAt: Vector3, shirt: Color3, pants: Color3, hat: Color3, actionText: string): ProximityPrompt
	local m = model(name, mapFolder)
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z))
	local skin = Color3.fromRGB(234, 190, 150)
	part({ Name = "PiernaI", Size = Vector3.new(1, 2, 1), CFrame = cf * CFrame.new(-0.5, 1, 0), Color = pants }, m)
	part({ Name = "PiernaD", Size = Vector3.new(1, 2, 1), CFrame = cf * CFrame.new(0.5, 1, 0), Color = pants }, m)
	local torso = part({ Name = "Torso", Size = Vector3.new(2, 2, 1), CFrame = cf * CFrame.new(0, 3, 0), Color = shirt }, m)
	part({ Name = "BrazoI", Size = Vector3.new(1, 2, 1), CFrame = cf * CFrame.new(-1.5, 3, 0), Color = skin }, m)
	part({ Name = "BrazoD", Size = Vector3.new(1, 2, 1), CFrame = cf * CFrame.new(1.5, 3, 0), Color = skin }, m)
	local head = part({ Name = "Cabeza", Size = Vector3.new(1.3, 1.3, 1.3), CFrame = cf * CFrame.new(0, 4.65, 0), Color = skin }, m)
	part({ Name = "Sombrero", Size = Vector3.new(1.6, 0.5, 1.6), CFrame = cf * CFrame.new(0, 5.5, 0), Color = hat }, m)
	part({ Name = "Ojo", Size = Vector3.new(0.2, 0.2, 0.1), CFrame = cf * CFrame.new(-0.3, 4.8, -0.66), Color = Color3.new(0, 0, 0) }, m)
	part({ Name = "Ojo", Size = Vector3.new(0.2, 0.2, 0.1), CFrame = cf * CFrame.new(0.3, 4.8, -0.66), Color = Color3.new(0, 0, 0) }, m)
	m.PrimaryPart = torso

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, 2.6, 0)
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
-- Zonas
----------------------------------------------------------------------
local function buildVillage(): (ProximityPrompt, ProximityPrompt)
	local village = model("VillaAurora")

	-- Fuente central
	part({ Name = "FuenteBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 18, 18), CFrame = CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(190, 185, 175), Material = Enum.Material.Marble }, village)
	part({ Name = "FuenteAgua", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 15, 15), CFrame = CFrame.new(0, 1.55, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(80, 160, 230), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false }, village)
	part({ Name = "FuenteColumna", Size = Vector3.new(2, 6, 2), Position = Vector3.new(0, 3, 0), Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Marble }, village)
	local crystal = part({ Name = "CristalAurora", Size = Vector3.new(2, 3, 2), CFrame = CFrame.new(0, 8, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)), Color = Color3.fromRGB(120, 255, 200), Material = Enum.Material.Neon }, village)
	local glow = Instance.new("PointLight")
	glow.Range = 30
	glow.Color = Color3.fromRGB(120, 255, 200)
	glow.Parent = crystal
	task.spawn(function()
		local angle = 0
		while crystal.Parent do
			angle += 0.03
			crystal.CFrame = CFrame.new(0, 8 + math.sin(angle * 2) * 0.5, 0) * CFrame.Angles(0, angle, math.rad(45))
			task.wait(1 / 20)
		end
	end)

	-- Punto de aparición
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Aparicion"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, 22)
	spawn.Material = Enum.Material.Marble
	spawn.Color = Color3.fromRGB(210, 205, 195)
	spawn.Neutral = true
	spawn.Duration = 0 -- sin escudo de aparición
	spawn.Parent = village
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- Casas en las diagonales (los caminos van por los ejes)
	house(Vector3.new(36, 0, 36), 225, Color3.fromRGB(235, 220, 190), Color3.fromRGB(170, 60, 50), village)
	house(Vector3.new(-36, 0, 36), 135, Color3.fromRGB(220, 230, 240), Color3.fromRGB(60, 90, 150), village)
	house(Vector3.new(36, 0, -36), 315, Color3.fromRGB(240, 210, 200), Color3.fromRGB(80, 120, 60), village)
	house(Vector3.new(-36, 0, -36), 45, Color3.fromRGB(230, 225, 200), Color3.fromRGB(130, 80, 50), village)

	for _, p in { Vector3.new(14, 0, 14), Vector3.new(-14, 0, 14), Vector3.new(14, 0, -14), Vector3.new(-14, 0, -14), Vector3.new(55, 0, 8), Vector3.new(8, 0, -55), Vector3.new(-55, 0, 8) } do
		lamp(p, village)
	end

	-- Puesto del herrero
	part({ Name = "Mostrador", Size = Vector3.new(8, 3, 3), Position = Vector3.new(-20, 1.5, -6), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.WoodPlanks }, village)
	part({ Name = "Yunque", Size = Vector3.new(2, 1.2, 1), Position = Vector3.new(-22, 3.6, -6), Color = Color3.fromRGB(50, 50, 55), Material = Enum.Material.Metal }, village)
	part({ Name = "Toldo", Size = Vector3.new(10, 0.4, 8), CFrame = CFrame.new(-20, 8, -8) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(200, 60, 60), Material = Enum.Material.Fabric }, village)
	for _, x in { -24.5, -15.5 } do
		part({ Name = "PosteToldo", Size = Vector3.new(0.5, 8, 0.5), Position = Vector3.new(x, 4, -4.5), Color = Color3.fromRGB(100, 70, 45), Material = Enum.Material.Wood }, village)
	end

	local questPrompt = npc("Capitana Elara", "Misiones", Vector3.new(18, 0, -6), Vector3.new(0, 0, 20), Color3.fromRGB(40, 70, 160), Color3.fromRGB(40, 40, 50), Color3.fromRGB(200, 170, 60), "Hablar")
	local shopPrompt = npc("Bruno el Herrero", "Tienda", Vector3.new(-20, 0, -9.5), Vector3.new(-20, 0, 20), Color3.fromRGB(120, 60, 40), Color3.fromRGB(60, 50, 40), Color3.fromRGB(60, 60, 60), "Comerciar")

	-- Signo de misión flotante sobre la capitana
	part({ Name = "MarcaMision", Size = Vector3.new(0.6, 2, 0.6), Position = Vector3.new(18, 9.2, -6), Color = Color3.fromRGB(255, 220, 40), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false }, village)
	part({ Name = "MarcaMisionPunto", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Position = Vector3.new(18, 7.6, -6), Color = Color3.fromRGB(255, 220, 40), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false }, village)

	signpost(Vector3.new(50, 0, -8), Vector3.new(-1, 0, 0), "→ Pradera Esmeralda", village)
	signpost(Vector3.new(-8, 0, -50), Vector3.new(0, 0, 1), "↑ Bosque Sombrío", village)
	signpost(Vector3.new(-50, 0, 8), Vector3.new(1, 0, 0), "← Ruinas Olvidadas", village)

	return questPrompt, shopPrompt
end

local function farFromPath(pos: Vector3): boolean
	-- evita poner árboles encima de los caminos y de la villa
	if pos.Magnitude < 70 then
		return false
	end
	if math.abs(pos.Z) < 10 or math.abs(pos.X) < 10 then
		return false
	end
	return true
end

local function buildMeadow()
	local meadow = model("Pradera")
	for _ = 1, 18 do
		local pos = Vector3.new(rng:NextNumber(110, 320), 0, rng:NextNumber(-110, 110))
		if farFromPath(pos) and (pos - Vector3.new(190, 0, 10)).Magnitude > 25 then
			tree(pos, rng:NextNumber(0.8, 1.3), Color3.fromRGB(85, 170, 70), meadow)
		end
	end
	local flowerColors = { Color3.fromRGB(255, 120, 160), Color3.fromRGB(255, 230, 90), Color3.fromRGB(180, 140, 255), Color3.new(1, 1, 1) }
	for _ = 1, 120 do
		local pos = Vector3.new(rng:NextNumber(100, 320), 0.3, rng:NextNumber(-110, 110))
		part({ Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Position = pos, Color = flowerColors[rng:NextInteger(1, #flowerColors)], Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false }, meadow)
	end
	for _ = 1, 10 do
		rock(Vector3.new(rng:NextNumber(110, 320), 0, rng:NextNumber(-110, 110)), rng:NextNumber(2, 5), meadow)
	end
end

local function buildForest()
	local forest = model("Bosque")
	for _ = 1, 90 do
		local pos = Vector3.new(rng:NextNumber(-115, 115), 0, rng:NextNumber(-335, -125))
		if farFromPath(pos) then
			if rng:NextNumber() < 0.6 then
				pineTree(pos, rng:NextNumber(0.9, 1.5), forest)
			else
				tree(pos, rng:NextNumber(1, 1.5), Color3.fromRGB(40, 95, 50), forest)
			end
		end
	end
	for _ = 1, 15 do
		rock(Vector3.new(rng:NextNumber(-110, 110), 0, rng:NextNumber(-330, -130)), rng:NextNumber(3, 7), forest)
	end
	-- Setas brillantes
	for _ = 1, 25 do
		local pos = Vector3.new(rng:NextNumber(-110, 110), 0, rng:NextNumber(-330, -130))
		part({ Name = "Pie", Size = Vector3.new(0.4, 1, 0.4), Position = pos + Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(230, 230, 210), CanCollide = false }, forest)
		local cap = part({ Name = "Seta", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 0.8, 1.4), Position = pos + Vector3.new(0, 1.1, 0), Color = Color3.fromRGB(110, 200, 255), Material = Enum.Material.Neon, CanCollide = false }, forest)
		local light = Instance.new("PointLight")
		light.Range = 8
		light.Brightness = 0.8
		light.Color = cap.Color
		light.Parent = cap
	end
end

local function buildRuins()
	local ruins = model("Ruinas")
	local stone = Color3.fromRGB(150, 145, 135)
	-- Columnas rotas
	for _ = 1, 22 do
		local pos = Vector3.new(rng:NextNumber(-310, -130), 0, rng:NextNumber(-90, 90))
		if farFromPath(pos) then
			local h = rng:NextNumber(4, 16)
			part({ Name = "Columna", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 3, 3), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = stone, Material = Enum.Material.Cobblestone }, ruins)
		end
	end
	-- Muros
	for _ = 1, 12 do
		local pos = Vector3.new(rng:NextNumber(-300, -140), 0, rng:NextNumber(-85, 85))
		if farFromPath(pos) then
			local len = rng:NextNumber(10, 24)
			local h = rng:NextNumber(3, 9)
			part({ Name = "Muro", Size = Vector3.new(len, h, 2), CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3.14), 0), Color = stone, Material = Enum.Material.Brick }, ruins)
		end
	end
	for _ = 1, 10 do
		torch(Vector3.new(rng:NextNumber(-300, -140), 0, rng:NextNumber(-85, 85)), Color3.fromRGB(150, 120, 255), ruins)
	end
	-- Arco de entrada a la guarida
	local arch = Vector3.new(-230, 0, -170)
	part({ Name = "ArcoI", Size = Vector3.new(4, 20, 4), Position = arch + Vector3.new(-12, 10, 0), Color = Color3.fromRGB(70, 65, 70), Material = Enum.Material.Basalt }, ruins)
	part({ Name = "ArcoD", Size = Vector3.new(4, 20, 4), Position = arch + Vector3.new(12, 10, 0), Color = Color3.fromRGB(70, 65, 70), Material = Enum.Material.Basalt }, ruins)
	local top = part({ Name = "ArcoArriba", Size = Vector3.new(28, 4, 4), Position = arch + Vector3.new(0, 22, 0), Color = Color3.fromRGB(70, 65, 70), Material = Enum.Material.Basalt }, ruins)
	signText(top, Enum.NormalId.Back, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 120, 90))
	signText(top, Enum.NormalId.Front, "GUARIDA DEL GOLEM", Color3.fromRGB(255, 120, 90))
	signpost(Vector3.new(-215, 0, -140), Vector3.new(0, 0, 1), "¡Peligro! Jefe", ruins)

	-- Arena del jefe: anillo de pilares con fuego
	local center = Vector3.new(-230, 0, -235)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 48, 0, math.sin(a) * 48)
		if math.abs(p.X - center.X) < 10 and p.Z > center.Z then
			continue -- hueco de entrada
		end
		part({ Name = "Pilar", Size = Vector3.new(5, 18, 5), Position = p + Vector3.new(0, 9, 0), Color = Color3.fromRGB(60, 55, 60), Material = Enum.Material.Basalt }, ruins)
		torch(p + Vector3.new(0, 18, 0), Color3.fromRGB(255, 110, 40), ruins)
	end
end

----------------------------------------------------------------------
-- Iluminación y ciclo día/noche
----------------------------------------------------------------------
local function setupLighting()
	Lighting.ClockTime = 9
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(70, 70, 90)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 140)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Haze = 1.2
	atmosphere.Color = Color3.fromRGB(200, 215, 240)
	atmosphere.Decay = Color3.fromRGB(110, 120, 160)
	atmosphere.Parent = Lighting

	if not Lighting:FindFirstChildOfClass("Sky") then
		Instance.new("Sky").Parent = Lighting
	end

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.15
	cc.Contrast = 0.05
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
	}
end

return World
