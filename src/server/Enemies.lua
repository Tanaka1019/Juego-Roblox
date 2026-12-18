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
}

local alive: { Enemy } = {}
local folder: Folder
local rng = Random.new()

local LEASH = 75 -- distancia máxima que se alejan de su sitio
local CREDIT_TIME = 30 -- segundos que dura el "he ayudado a matarlo"

----------------------------------------------------------------------
-- Construcción de modelos
----------------------------------------------------------------------
local function weldPart(root: BasePart, props: { [string]: any }, offset: CFrame): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = root.Parent
	return p
end

-- Cada constructor devuelve: altura del centro sobre el suelo y radio de golpe
local Builders = {}

function Builders.Slime(root: BasePart, big: boolean): (number, number)
	local s = big and 6 or 3
	local color = big and Color3.fromRGB(60, 200, 90) or Color3.fromRGB(110, 230, 110)
	root.Size = Vector3.new(s, s, s)
	weldPart(root, { Name = "Cuerpo", Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), Color = color, Material = Enum.Material.SmoothPlastic, Transparency = 0.15 }, CFrame.new())
	for _, x in { -0.22, 0.22 } do
		weldPart(root, { Name = "Ojo", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.18, Color = Color3.new(0.05, 0.05, 0.05) }, CFrame.new(x * s, s * 0.12, -s * 0.44))
	end
	if big then
		weldPart(root, { Name = "Corona", Size = Vector3.new(3, 1, 3), Color = Color3.fromRGB(255, 210, 50), Material = Enum.Material.Neon }, CFrame.new(0, s * 0.5 + 0.3, 0))
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2
			weldPart(root, { Name = "Pico", Size = Vector3.new(0.6, 1, 0.6), Color = Color3.fromRGB(255, 210, 50), Material = Enum.Material.Neon }, CFrame.new(math.cos(a) * 1.2, s * 0.5 + 1.2, math.sin(a) * 1.2))
		end
	end
	return s / 2, s / 2
end

function Builders.Lobo(root: BasePart): (number, number)
	local fur = Color3.fromRGB(70, 70, 85)
	local dark = Color3.fromRGB(45, 45, 55)
	root.Size = Vector3.new(2, 2, 4.5)
	weldPart(root, { Name = "Cuerpo", Size = Vector3.new(2, 2, 4.5), Color = fur, Material = Enum.Material.Fabric }, CFrame.new())
	weldPart(root, { Name = "Cabeza", Size = Vector3.new(1.8, 1.7, 1.8), Color = fur, Material = Enum.Material.Fabric }, CFrame.new(0, 0.7, -2.8))
	weldPart(root, { Name = "Hocico", Size = Vector3.new(1, 0.8, 1.2), Color = dark }, CFrame.new(0, 0.35, -4.1))
	for _, x in { -0.55, 0.55 } do
		weldPart(root, { Name = "Oreja", Size = Vector3.new(0.45, 0.8, 0.3), Color = dark }, CFrame.new(x, 1.85, -2.6))
		weldPart(root, { Name = "Ojo", Size = Vector3.new(0.3, 0.25, 0.1), Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon }, CFrame.new(x * 0.8, 0.95, -3.72))
	end
	for _, x in { -0.7, 0.7 } do
		for _, z in { -1.6, 1.6 } do
			weldPart(root, { Name = "Pata", Size = Vector3.new(0.6, 1.6, 0.6), Color = dark }, CFrame.new(x, -1.6, z))
		end
	end
	weldPart(root, { Name = "Cola", Size = Vector3.new(0.4, 0.4, 2), Color = fur }, CFrame.new(0, 0.6, 2.9) * CFrame.Angles(math.rad(25), 0, 0))
	return 2.4, 2.4
end

function Builders.Esqueleto(root: BasePart): (number, number)
	local bone = Color3.fromRGB(230, 225, 210)
	root.Size = Vector3.new(2, 2, 1)
	weldPart(root, { Name = "Costillas", Size = Vector3.new(2, 2, 1), Color = bone }, CFrame.new())
	weldPart(root, { Name = "Pelvis", Size = Vector3.new(1.6, 0.5, 0.8), Color = bone }, CFrame.new(0, -1.2, 0))
	weldPart(root, { Name = "Cabeza", Size = Vector3.new(1.4, 1.4, 1.4), Color = bone }, CFrame.new(0, 1.8, 0))
	for _, x in { -0.3, 0.3 } do
		weldPart(root, { Name = "Ojo", Size = Vector3.new(0.3, 0.3, 0.1), Color = Color3.fromRGB(255, 50, 50), Material = Enum.Material.Neon }, CFrame.new(x, 1.9, -0.71))
	end
	for _, x in { -0.5, 0.5 } do
		weldPart(root, { Name = "Pierna", Size = Vector3.new(0.5, 2.4, 0.5), Color = bone }, CFrame.new(x, -2.6, 0))
	end
	weldPart(root, { Name = "BrazoI", Size = Vector3.new(0.45, 2.2, 0.45), Color = bone }, CFrame.new(-1.3, -0.1, 0))
	weldPart(root, { Name = "BrazoD", Size = Vector3.new(0.45, 2.2, 0.45), Color = bone }, CFrame.new(1.3, -0.1, -0.4) * CFrame.Angles(math.rad(30), 0, 0))
	weldPart(root, { Name = "Espada", Size = Vector3.new(0.2, 3.2, 0.5), Color = Color3.fromRGB(110, 110, 120), Material = Enum.Material.Metal }, CFrame.new(1.3, -0.4, -2.2) * CFrame.Angles(math.rad(-70), 0, 0))
	weldPart(root, { Name = "Escudo", Size = Vector3.new(0.3, 2, 1.8), Color = Color3.fromRGB(100, 70, 50), Material = Enum.Material.Wood }, CFrame.new(-1.6, 0, -0.3))
	return 3.8, 1.6
end

function Builders.Golem(root: BasePart): (number, number)
	local stone = Color3.fromRGB(110, 105, 100)
	local glow = Color3.fromRGB(255, 120, 30)
	root.Size = Vector3.new(8, 9, 6)
	weldPart(root, { Name = "Cuerpo", Size = Vector3.new(8, 9, 6), Color = stone, Material = Enum.Material.Slate }, CFrame.new())
	weldPart(root, { Name = "Cabeza", Size = Vector3.new(4, 3.5, 4), Color = stone, Material = Enum.Material.Slate }, CFrame.new(0, 6.3, -0.5))
	for _, x in { -0.9, 0.9 } do
		weldPart(root, { Name = "Ojo", Size = Vector3.new(0.9, 0.5, 0.2), Color = glow, Material = Enum.Material.Neon }, CFrame.new(x, 6.5, -2.55))
	end
	local core = weldPart(root, { Name = "Nucleo", Size = Vector3.new(2.5, 2.5, 0.5), Color = glow, Material = Enum.Material.Neon }, CFrame.new(0, 1, -3.1))
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 25
	light.Brightness = 3
	light.Parent = core
	for _, x in { -5.8, 5.8 } do
		weldPart(root, { Name = "Brazo", Size = Vector3.new(3, 8, 3), Color = stone, Material = Enum.Material.Slate }, CFrame.new(x, -1, 0))
		weldPart(root, { Name = "Puno", Size = Vector3.new(3.6, 3, 3.6), Color = Color3.fromRGB(90, 85, 80), Material = Enum.Material.Basalt }, CFrame.new(x, -6, 0))
	end
	for _, x in { -2.2, 2.2 } do
		weldPart(root, { Name = "Pierna", Size = Vector3.new(3.2, 5, 3.2), Color = stone, Material = Enum.Material.Slate }, CFrame.new(x, -7, 0))
	end
	for i = 1, 5 do
		weldPart(root, { Name = "Musgo", Size = Vector3.new(rng:NextNumber(1, 3), 0.4, rng:NextNumber(1, 3)), Color = Color3.fromRGB(70, 120, 60), Material = Enum.Material.Grass }, CFrame.new(rng:NextNumber(-3, 3), 4.6, rng:NextNumber(-2, 2)) * CFrame.Angles(0, i, 0))
	end
	return 9.5, 6
end

----------------------------------------------------------------------
-- Barra de vida sobre el enemigo
----------------------------------------------------------------------
local function makeHealthBar(root: BasePart, def: any, offset: number): Frame
	local gui = Instance.new("BillboardGui")
	gui.Name = "Vida"
	gui.Size = def.Boss and UDim2.fromOffset(260, 46) or UDim2.fromOffset(140, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offset + 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = def.Boss and 200 or 70
	gui.Parent = root

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0.55, 0)
	label.BackgroundTransparency = 1
	label.Text = string.format("%s  Nv %d", def.Name, def.Level)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = def.Boss and Color3.fromRGB(255, 120, 80) or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui

	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0.35, 0)
	back.Position = UDim2.fromScale(0, 0.6)
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = back

	local fill = Instance.new("Frame")
	fill.Name = "Relleno"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
	fill.BorderSizePixel = 0
	fill.Parent = back
	corner:Clone().Parent = fill
	return fill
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
	local data = PlayerData.Get(player)
	local defense = 0
	if data and data.Armor ~= "" then
		local armor = Config.GetItem(data.Armor)
		defense = armor and armor.Defense or 0
	end
	local final = math.max(1, math.floor(amount - defense))
	humanoid:TakeDamage(final)
	local root = getRoot(player)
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
	}
	setPose(enemy, 0)
	m.Parent = folder
	table.insert(alive, enemy)
end

local function giveRewards(enemy: Enemy)
	local now = os.clock()
	local def = enemy.Def
	for player, t in enemy.Damagers do
		if player.Parent and now - t <= CREDIT_TIME then
			local gold = rng:NextInteger(def.Gold[1], def.Gold[2])
			PlayerData.AddGold(player, gold)
			PlayerData.AddXP(player, def.XP)
			Remotes.Send(player, string.format("+%d XP   +%d oro", def.XP, gold), Color3.fromRGB(255, 220, 120))
			if rng:NextNumber() < (def.Boss and 1 or 0.12) then
				local data = PlayerData.Get(player)
				if data then
					local amount = def.Boss and 3 or 1
					data.Potions += amount
					PlayerData.Sync(player)
					Remotes.Send(player, string.format("¡Has encontrado %d poción(es)!", amount), Color3.fromRGB(255, 120, 150))
				end
			end
			Quests.OnKill(player, enemy.Kind)
		end
	end
end

local function kill(enemy: Enemy)
	if enemy.Dead then
		return
	end
	enemy.Dead = true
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
	enemy.Bar.Size = UDim2.fromScale(enemy.Health / enemy.MaxHealth, 1)

	Remotes.Events.DamagePopup:FireAllClients(enemy.Root.Position + Vector3.new(0, enemy.Root.Size.Y / 2 + 1, 0), amount, crit == true, false)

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
	enemy.Position += delta.Unit * step
	enemy.Moving = true
	return false
end

local function update(enemy: Enemy, dt: number, now: number)
	if enemy.Dead or enemy.Busy then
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
				enemy.Bar.Size = UDim2.fromScale(enemy.Health / enemy.MaxHealth, 1)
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
