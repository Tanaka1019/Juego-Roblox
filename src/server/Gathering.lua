-- Gathering: puntos de recolección (minar, talar, recoger hierbas),
-- pesca en el lago y cofres repartidos por el mapa.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Achievements = require(script.Parent.Achievements)

local Gathering = {}

local rng = Random.new(77)
local lootRng = Random.new()
local folder: Folder

----------------------------------------------------------------------
-- Ayudas
----------------------------------------------------------------------
local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function near(player: Player, pos: Vector3, dist: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - pos).Magnitude <= dist
end

local function skillName(id: string): string
	for _, s in Config.Skills do
		if s.Id == id then
			return s.Name
		end
	end
	return id
end

----------------------------------------------------------------------
-- Aspecto de cada punto de recolección
----------------------------------------------------------------------
local Looks = {}

function Looks.Roca(m: Model, pos: Vector3, _color: Color3?): BasePart
	local main = part({ Name = "Roca", Size = Vector3.new(5, 3.6, 4.4), CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0.2, rng:NextNumber(0, 6), 0.1), Color = Color3.fromRGB(125, 120, 115), Material = Enum.Material.Slate }, m)
	part({ Name = "Roca", Size = Vector3.new(2.6, 2, 2.4), CFrame = main.CFrame * CFrame.new(2, -0.6, 1) * CFrame.Angles(0.4, 0.5, 0), Color = Color3.fromRGB(105, 100, 98), Material = Enum.Material.Slate }, m)
	return main
end

function Looks.Veta(m: Model, pos: Vector3, color: Color3?): BasePart
	local main = Looks.Roca(m, pos, nil)
	for _ = 1, 6 do
		part({ Name = "Mineral", Size = Vector3.one * rng:NextNumber(0.6, 1.1), CFrame = main.CFrame * CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(0.2, 1.7), rng:NextNumber(-2, 2)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), Color = color or Color3.new(1, 0.6, 0.3), Material = Enum.Material.Metal, Reflectance = 0.3, CanCollide = false }, m)
	end
	return main
end

function Looks.Cristal(m: Model, pos: Vector3, color: Color3?): BasePart
	local base = part({ Name = "Base", Size = Vector3.new(4, 1.2, 4), CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = Color3.fromRGB(70, 65, 70), Material = Enum.Material.Slate }, m)
	local main
	for i = 1, 5 do
		local h = rng:NextNumber(2.5, 5)
		local c = part({ Name = "Cristal", Size = Vector3.new(1, h, 1), CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1.2, 1.2), h / 2, rng:NextNumber(-1.2, 1.2))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), Color = color or Color3.new(0.5, 0.8, 1), Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false }, m)
		if i == 1 then
			main = c
			local light = Instance.new("PointLight")
			light.Color = c.Color
			light.Range = 12
			light.Brightness = 1.5
			light.Parent = c
		end
	end
	local _ = base
	return main
end

function Looks.Arbol(m: Model, pos: Vector3, _color: Color3?): BasePart
	local trunk = part({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(12, 2.4, 2.4), CFrame = CFrame.new(pos + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(115, 78, 50), Material = Enum.Material.Wood }, m)
	for _ = 1, 5 do
		part({ Name = "Hojas", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(6, 8), Position = pos + Vector3.new(rng:NextNumber(-3, 3), 12 + rng:NextNumber(-1, 2), rng:NextNumber(-3, 3)), Color = Color3.fromRGB(100, 175, 70), Material = Enum.Material.LeafyGrass, CanCollide = false }, m)
	end
	-- marca de hacha en el tronco para que se vea que se puede talar
	part({ Name = "Marca", Size = Vector3.new(0.3, 1.2, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, 2.5, -1.15)), Color = Color3.fromRGB(230, 200, 150), Material = Enum.Material.Wood, CanCollide = false }, m)
	return trunk
end

function Looks.Pino(m: Model, pos: Vector3, _color: Color3?): BasePart
	local trunk = part({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(18, 2.2, 2.2), CFrame = CFrame.new(pos + Vector3.new(0, 9, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(75, 50, 35), Material = Enum.Material.Wood }, m)
	for i = 0, 4 do
		local size = 12 - i * 2.2
		part({ Name = "Copa", Size = Vector3.new(size, 3.4, size), CFrame = CFrame.new(pos + Vector3.new(0, 6 + i * 3.4, 0)) * CFrame.Angles(0, math.rad(i * 25), 0), Color = Color3.fromRGB(25, 70, 45), Material = Enum.Material.LeafyGrass, CanCollide = false }, m)
	end
	part({ Name = "Marca", Size = Vector3.new(0.3, 1.2, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, 2.5, -1.05)), Color = Color3.fromRGB(220, 190, 140), Material = Enum.Material.Wood, CanCollide = false }, m)
	return trunk
end

local function plant(m: Model, pos: Vector3, leaf: Color3, top: Color3?, glow: boolean): BasePart
	local main
	for i = 1, 5 do
		local p = part({ Name = "Planta", Size = Vector3.new(0.3, rng:NextNumber(1.2, 2), 0.3), CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-0.8, 0.8), 0.8, rng:NextNumber(-0.8, 0.8))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)), Color = leaf, Material = Enum.Material.Grass, CanCollide = false }, m)
		if top then
			local t = part({ Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Position = p.Position + Vector3.new(0, p.Size.Y / 2, 0), Color = top, Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic, CanCollide = false }, m)
			if glow and i == 1 then
				local light = Instance.new("PointLight")
				light.Color = top
				light.Range = 8
				light.Parent = t
			end
		end
		main = main or p
	end
	return main
end

function Looks.Hierba(m: Model, pos: Vector3, _color: Color3?): BasePart
	return plant(m, pos, Color3.fromRGB(70, 170, 70), Color3.fromRGB(240, 250, 200), false)
end

function Looks.Flor(m: Model, pos: Vector3, color: Color3?): BasePart
	return plant(m, pos, Color3.fromRGB(60, 120, 80), color, true)
end

function Looks.Arbusto(m: Model, pos: Vector3, color: Color3?): BasePart
	local main
	for _ = 1, 4 do
		local b = part({ Name = "Hoja", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(2.6, 3.6), Position = pos + Vector3.new(rng:NextNumber(-1.2, 1.2), 1.2, rng:NextNumber(-1.2, 1.2)), Color = Color3.fromRGB(60, 130, 55), Material = Enum.Material.LeafyGrass, CanCollide = false }, m)
		main = main or b
	end
	for _ = 1, 10 do
		part({ Name = "Baya", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, Position = pos + Vector3.new(rng:NextNumber(-1.8, 1.8), rng:NextNumber(1, 2.8), rng:NextNumber(-1.8, 1.8)), Color = color or Color3.new(0.5, 0.2, 0.8), CanCollide = false }, m)
	end
	return main
end

function Looks.Seta(m: Model, pos: Vector3, color: Color3?): BasePart
	local main
	for _ = 1, 3 do
		local p = pos + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
		local s = rng:NextNumber(0.8, 1.4)
		part({ Name = "Pie", Size = Vector3.new(0.4, 1.2, 0.4) * s, Position = p + Vector3.new(0, 0.6 * s, 0), Color = Color3.fromRGB(230, 230, 210), CanCollide = false }, m)
		local cap = part({ Name = "Sombrero", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6) * s, Position = p + Vector3.new(0, 1.25 * s, 0), Color = color or Color3.new(0.4, 0.8, 1), Material = Enum.Material.Neon, CanCollide = false }, m)
		if not main then
			main = cap
			local light = Instance.new("PointLight")
			light.Color = cap.Color
			light.Range = 9
			light.Parent = cap
		end
	end
	return main
end

----------------------------------------------------------------------
-- Puntos de recolección
----------------------------------------------------------------------
local function setVisible(m: Model, visible: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseTransparency") == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
			end
			d.Transparency = visible and d:GetAttribute("BaseTransparency") or 0.85
		elseif d:IsA("PointLight") then
			d.Enabled = visible
		end
	end
end

local function findSpot(area: any, allowArena: boolean): Vector3?
	for _ = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = math.sqrt(rng:NextNumber()) * area[2]
		local x = area[1].X + math.cos(a) * d
		local z = area[1].Z + math.sin(a) * d
		local p = Vector3.new(x, 0, z)
		if allowArena then
			-- en la guarida solo se evita el centro, donde pelea el jefe
			if (p - area[1]).Magnitude > 12 then
				return Vector3.new(x, World.GroundAt(x, z), z)
			end
		elseif World.IsClear(p) then
			return Vector3.new(x, World.GroundAt(x, z), z)
		end
	end
	return nil
end

local function spawnNode(def: any)
	local pos = findSpot(def.Area, def.Id == "VetaObsidiana")
	if not pos then
		return
	end
	local m = Instance.new("Model")
	m.Name = def.Name
	m.Parent = folder
	local main = Looks[def.Look](m, pos, def.Color)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = def.Action
	prompt.ObjectText = def.Level > 1 and string.format("%s (%s %d)", def.Name, skillName(def.Skill), def.Level) or def.Name
	prompt.HoldDuration = def.Hold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt:SetAttribute("BaseHold", def.Hold)
	prompt:SetAttribute("Skill", def.Skill)
	CollectionService:AddTag(prompt, "Recoleccion") -- el cliente acorta el tiempo según tu oficio
	prompt.Parent = main

	local active = true
	prompt.Triggered:Connect(function(player)
		if not active or not near(player, main.Position, 14) then
			return
		end
		local level = PlayerData.SkillLevel(player, def.Skill)
		if level < def.Level then
			Remotes.Send(player, string.format("Necesitas %s %d.", skillName(def.Skill), def.Level), Color3.fromRGB(255, 150, 150))
			return
		end
		active = false
		prompt.Enabled = false
		-- cada nivel de oficio da un 3 % de cosecha doble
		local double = lootRng:NextNumber() < (level - 1) * 0.03
		for _, drop in def.Drops do
			local n = lootRng:NextInteger(drop[2], drop[3])
			if double then
				n *= 2
			end
			if n > 0 then
				PlayerData.AddItem(player, drop[1], n)
			end
		end
		if double then
			Remotes.Send(player, "¡Cosecha doble!", Color3.fromRGB(255, 230, 120))
		end
		PlayerData.AddSkillXP(player, def.Skill, def.XP)
		Achievements.Add(player, "Recogidos")
		Remotes.Events.GatherFX:FireAllClients(main.Position, def.Color or main.Color)
		setVisible(m, false)
		task.delay(def.Respawn, function()
			active = true
			prompt.Enabled = true
			setVisible(m, true)
		end)
	end)
end

----------------------------------------------------------------------
-- Pesca
----------------------------------------------------------------------
type FishState = { Token: string, BiteAt: number?, Bobber: BasePart, Spot: Vector3 }
local fishing: { [Player]: FishState } = {}

local function endFishing(player: Player)
	local state = fishing[player]
	if state then
		state.Bobber:Destroy()
		fishing[player] = nil
	end
end

local function rollCatch(level: number)
	local pool, total = {}, 0
	for _, c in Config.Fishing.Catches do
		if level >= c.Level then
			table.insert(pool, c)
			total += c.Weight
		end
	end
	local r = lootRng:NextNumber() * total
	for _, c in pool do
		r -= c.Weight
		if r <= 0 then
			return c
		end
	end
	return pool[1]
end

local function startFishing(player: Player, spot: Vector3)
	if fishing[player] or not near(player, spot, 14) then
		return
	end
	local lakeCenter = Vector3.new(150, 0, -170)
	local dir = (Vector3.new(lakeCenter.X, 0, lakeCenter.Z) - Vector3.new(spot.X, 0, spot.Z)).Unit
	local bobberPos = Vector3.new(spot.X, -1.6, spot.Z) + dir * 12
	local bobber = part({ Name = "Corcho", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, Position = bobberPos, Color = Color3.fromRGB(230, 50, 50), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false }, workspace)
	part({ Name = "CorchoBlanco", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, Position = bobberPos + Vector3.new(0, 0.4, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false }, bobber)
	local token = HttpService:GenerateGUID(false)
	local state: FishState = { Token = token, BiteAt = nil, Bobber = bobber, Spot = spot }
	fishing[player] = state
	Remotes.Events.FishBite:FireClient(player, token, "cast", bobberPos)

	local level = PlayerData.SkillLevel(player, "Pesca")
	local wait = lootRng:NextNumber(Config.Fishing.WaitMin, Config.Fishing.WaitMax) * math.max(0.5, 1 - level * 0.025)
	task.delay(wait, function()
		if fishing[player] ~= state then
			return
		end
		state.BiteAt = os.clock()
		bobber.Position = bobberPos - Vector3.new(0, 0.5, 0)
		Remotes.Events.GatherFX:FireAllClients(bobberPos, Color3.fromRGB(200, 230, 255))
		Remotes.Events.FishBite:FireClient(player, token, "bite", bobberPos)
		task.delay(Config.Fishing.ReactTime + 0.6, function()
			if fishing[player] == state then
				Remotes.Send(player, "El pez se ha escapado...", Color3.fromRGB(190, 190, 200))
				Remotes.Events.FishBite:FireClient(player, token, "end")
				endFishing(player)
			end
		end)
	end)
end

local function reel(player: Player, token: any)
	local state = fishing[player]
	if not state or state.Token ~= token then
		return
	end
	if not state.BiteAt then
		Remotes.Send(player, "¡Demasiado pronto! Espera a que pique.", Color3.fromRGB(255, 190, 120))
		Remotes.Events.FishBite:FireClient(player, token, "end")
		endFishing(player)
		return
	end
	-- un poco de margen por el lag
	if os.clock() - state.BiteAt <= Config.Fishing.ReactTime + 0.4 then
		local catch = rollCatch(PlayerData.SkillLevel(player, "Pesca"))
		PlayerData.AddItem(player, catch.Item, 1)
		PlayerData.AddSkillXP(player, "Pesca", catch.XP)
		Achievements.Add(player, "Peces")
		Remotes.Events.GatherFX:FireAllClients(state.Bobber.Position, Color3.fromRGB(120, 200, 255))
	end
	Remotes.Events.FishBite:FireClient(player, token, "end")
	endFishing(player)
end

local function buildFishingSpot(pos: Vector3)
	local ground = Vector3.new(pos.X, math.max(pos.Y, World.GroundAt(pos.X, pos.Z)), pos.Z)
	local post = part({ Name = "PuestoPesca", Size = Vector3.new(0.5, 4, 0.5), Position = ground + Vector3.new(0, 2, 0), Color = Color3.fromRGB(100, 70, 45), Material = Enum.Material.Wood }, folder)
	local sign = part({ Name = "Cartel", Size = Vector3.new(2.4, 1.2, 0.2), Position = ground + Vector3.new(0, 4.2, 0), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks, CanCollide = false }, folder)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "🎣"
	label.TextScaled = true
	label.Parent = gui
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = sign

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pescar"
	prompt.ObjectText = "Lago Espejo"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = post
	prompt.Triggered:Connect(function(player)
		startFishing(player, post.Position)
	end)
end

----------------------------------------------------------------------
-- Cofres
----------------------------------------------------------------------
local chestTimes: { [Player]: { [number]: number } } = {}

local function buildChest(index: number, def: any)
	local pos = Vector3.new(def.Position.X, World.GroundAt(def.Position.X, def.Position.Z), def.Position.Z)
	local m = Instance.new("Model")
	m.Name = "Cofre"
	m.Parent = folder
	local wood = Color3.fromRGB(120, 75, 40)
	local trim = def.Tier >= 3 and Color3.fromRGB(190, 120, 255) or Color3.fromRGB(230, 185, 70)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local body = part({ Name = "Caja", Size = Vector3.new(3.6, 2.2, 2.4), CFrame = cf * CFrame.new(0, 1.1, 0), Color = wood, Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "Tapa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.6, 2.4, 2.4), CFrame = cf * CFrame.new(0, 2.2, 0), Color = wood, Material = Enum.Material.WoodPlanks }, m)
	for _, x in { -1.4, 1.4 } do
		part({ Name = "Refuerzo", Size = Vector3.new(0.3, 2.3, 2.5), CFrame = cf * CFrame.new(x, 1.15, 0), Color = trim, Material = Enum.Material.Metal, Reflectance = 0.3, CanCollide = false }, m)
	end
	local lock = part({ Name = "Cerradura", Size = Vector3.new(0.6, 0.7, 0.2), CFrame = cf * CFrame.new(0, 1.9, -1.25), Color = trim, Material = Enum.Material.Neon, CanCollide = false }, m)
	local light = Instance.new("PointLight")
	light.Color = trim
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = lock
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(trim)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.3, 0)
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Rate = 4
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(60, 60)
	sparkle.Parent = body

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir"
	prompt.ObjectText = "Cofre del tesoro"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = body
	prompt.Triggered:Connect(function(player)
		if not near(player, body.Position, 14) then
			return
		end
		chestTimes[player] = chestTimes[player] or {}
		local last = chestTimes[player][index] or -math.huge
		local left = Config.ChestCooldown - (os.clock() - last)
		if left > 0 then
			Remotes.Send(player, string.format("Ya lo abriste. Vuelve en %d:%02d.", math.floor(left / 60), math.floor(left % 60)), Color3.fromRGB(200, 200, 200))
			return
		end
		chestTimes[player][index] = os.clock()
		Achievements.Add(player, "Cofres")
		local gold = lootRng:NextInteger(def.Gold[1], def.Gold[2])
		PlayerData.AddGold(player, gold)
		Remotes.Send(player, string.format("¡Cofre! +%d oro", gold), Color3.fromRGB(255, 220, 100))
		local gotSomething = false
		for _, loot in Config.ChestLoot[def.Tier] do
			if lootRng:NextNumber() < loot[2] then
				PlayerData.AddItem(player, loot[1], lootRng:NextInteger(loot[3], loot[4]))
				gotSomething = true
			end
		end
		if not gotSomething then
			local first = Config.ChestLoot[def.Tier][1]
			PlayerData.AddItem(player, first[1], first[3])
		end
		Remotes.Events.GatherFX:FireAllClients(body.Position + Vector3.new(0, 2, 0), trim)
	end)
end

----------------------------------------------------------------------
function Gathering.Start()
	folder = Instance.new("Folder")
	folder.Name = "Recoleccion"
	folder.Parent = workspace

	for _, def in Config.Nodes do
		for _ = 1, def.Count do
			spawnNode(def)
		end
	end
	for _, spot in Config.Fishing.Spots do
		buildFishingSpot(spot)
	end
	for i, def in Config.Chests do
		buildChest(i, def)
	end

	Remotes.Events.FishReel.OnServerEvent:Connect(reel)
	Players.PlayerRemoving:Connect(function(player)
		endFishing(player)
		chestTimes[player] = nil
	end)
	local _ = Items
end

return Gathering
