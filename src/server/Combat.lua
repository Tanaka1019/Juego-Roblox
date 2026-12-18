-- Combat: las armas del jugador (7 tipos), la habilidad especial,
-- la esquiva y comer/beber. Todo se comprueba en el servidor (alcance,
-- tiempos de espera, nivel), así nadie puede hacer trampas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Stats = require(script.Parent.Stats)
local Pets = require(script.Parent.Pets)
local Enemies = require(script.Parent.Enemies)

local Combat = {}

local lastAttack: { [Player]: number } = {}
local comboStep: { [Player]: number } = {} -- golpe del combo en el que va cada jugador
local lastAbility: { [Player]: number } = {}
local lastConsume: { [Player]: number } = {}
local lastDodge: { [Player]: number } = {}
local rng = Random.new()

local WEAPON_TAG = "ArmaAventura"

local function getCharacter(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, root, humanoid
end

local function playSound(parent: Instance, id: string, volume: number, pitch: number?)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = parent
	sound:Play()
	task.delay(3, function()
		sound:Destroy()
	end)
end

local function rollDamage(player: Player, multiplier: number): (number, boolean)
	local s = Stats.Get(player)
	local dmg = s.Damage * s.DamageMult * multiplier * rng:NextNumber(0.9, 1.1)
	local crit = rng:NextNumber() < s.Crit
	if crit then
		dmg *= Config.CritMultiplier
	end
	return math.max(1, math.floor(dmg)), crit
end

----------------------------------------------------------------------
-- Ataques
----------------------------------------------------------------------
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Enemigo más cercano dentro de un cono delante del jugador
local function findTarget(root: BasePart, range: number, minDot: number)
	local look = flat(root.CFrame.LookVector).Unit
	local best, bestScore = nil, math.huge
	for _, enemy in Enemies.GetInRadius(root.Position, range) do
		local offset = flat(enemy.Position - root.Position)
		local dist = offset.Magnitude
		local dot = dist > 0.1 and offset.Unit:Dot(look) or 1
		if dot >= minDot then
			local score = dist * (2 - dot) -- prefiere los que están más centrados
			if score < bestScore then
				best, bestScore = enemy, score
			end
		end
	end
	return best
end

local function shootProjectile(player: Player, root: BasePart, item: any, wt: any)
	local target = findTarget(root, wt.Range, wt.Arc)
	if not target then
		return
	end
	local from = root.Position + root.CFrame.LookVector * 2 + Vector3.new(0, 1.5, 0)
	local to = target.Root.Position
	local speed = wt.Projectile == "Flecha" and 140 or 70
	local travel = (to - from).Magnitude / speed
	Remotes.Events.Projectile:FireAllClients(wt.Projectile, from, to, travel, item.Color)
	task.delay(travel, function()
		if not player.Parent then
			return
		end
		local splash = item.Splash or wt.Splash
		if splash then
			local hits = 0
			for _, enemy in Enemies.GetInRadius(to, splash) do
				local dmg, crit = rollDamage(player, wt.Mult * (if finisher then Items.ComboFinisher else 1))
				Enemies.Damage(enemy, dmg, player, crit)
				hits += 1
				if hits >= wt.Targets then
					break
				end
			end
			Remotes.Events.CameraShake:FireAllClients(to, 0.15)
		elseif not target.Dead then
			local dmg, crit = rollDamage(player, wt.Mult)
			Enemies.Damage(target, dmg, player, crit)
		end
	end)
end

-- Avisa a los clientes de que este personaje hace un movimiento (golpe,
-- habilidad o esquiva) para que lo animen
function Combat.Swing(character: Model, kind: string, combo: number?)
	character:SetAttribute("SwingType", kind)
	character:SetAttribute("Combo", combo or 1)
	character:SetAttribute("Swing", ((character:GetAttribute("Swing") :: number?) or 0) + 1)
end

local function attack(player: Player, tool: Tool)
	local data = PlayerData.Get(player)
	local character, root = getCharacter(player)
	if not data or not character or not root or tool.Parent ~= character then
		return
	end
	local item = Items.Get(data.Equipped.Weapon)
	if not item then
		return
	end
	local wt = Items.WeaponTypes[item.WeaponType]
	local now = os.clock()
	local since = now - (lastAttack[player] or 0)
	if since < wt.Cooldown * 0.95 then
		return
	end
	lastAttack[player] = now
	-- combo: si encadenas golpes a tiempo, el último hace más daño
	local length = Items.ComboLength[item.WeaponType] or 1
	local combo = 1
	if since < wt.Cooldown + Items.ComboWindow then
		combo = (comboStep[player] or 0) % length + 1
	end
	comboStep[player] = combo
	local finisher = length > 1 and combo == length

	-- el cliente anima el golpe según el tipo de arma y el paso del combo (CharacterAnimator)
	Combat.Swing(character, item.WeaponType, combo)
	local handle = tool:FindFirstChild("Handle")
	if handle then
		if wt.Projectile then
			playSound(handle, "rbxasset://sounds/swordlunge.wav", 0.4, wt.Projectile == "Flecha" and 1.6 or 0.8)
		else
			playSound(handle, "rbxasset://sounds/swordslash.wav", 0.6, item.WeaponType == "Martillo" and 0.6 or (item.WeaponType == "Daga" and 1.4 or 1))
		end
	end

	if wt.Projectile then
		shootProjectile(player, root, item, wt)
		return
	end

	local look = flat(root.CFrame.LookVector).Unit
	local hits = 0
	for _, enemy in Enemies.GetInRadius(root.Position, wt.Range) do
		local offset = flat(enemy.Position - root.Position)
		local dot = offset.Magnitude > 0.1 and offset.Unit:Dot(look) or 1
		-- muy pegado al enemigo basta con no estar de espaldas; si no, tiene que estar dentro del arco
		local inArc = wt.Arc < -0.99 or dot > wt.Arc or (offset.Magnitude < enemy.HitRadius + 1 and dot > -0.2)
		if inArc then
			local dmg, crit = rollDamage(player, wt.Mult)
			Enemies.Damage(enemy, dmg, player, crit)
			hits += 1
			if hits >= wt.Targets then
				break
			end
		end
	end
	if wt.Shake then
		Remotes.Events.CameraShake:FireAllClients(root.Position, 0.35)
		-- onda en el suelo del martillo
		local ring = Instance.new("Part")
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = item.Color
		ring.Transparency = 0.4
		ring.Size = Vector3.new(0.3, 2, 2)
		ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace
		task.spawn(function()
			for i = 1, 10 do
				local d = wt.Range * 2 * i / 10
				ring.Size = Vector3.new(0.3, d, d)
				ring.Transparency = 0.4 + i * 0.06
				task.wait(1 / 30)
			end
			ring:Destroy()
		end)
	end
end

----------------------------------------------------------------------
-- Modelos de las armas (hechos con piezas)
----------------------------------------------------------------------
local function buildWeapon(item: any, upgrade: number): Tool
	local wt = Items.WeaponTypes[item.WeaponType]
	local tool = Instance.new("Tool")
	tool.Name = item.Name .. (upgrade > 0 and (" +" .. upgrade) or "")
	tool.ToolTip = string.format("%s · Daño %d", wt.Name, math.floor(item.Damage * (1 + upgrade * Items.UpgradeBonus)))
	tool.CanBeDropped = false
	tool:SetAttribute(WEAPON_TAG, item.Id)
	-- Mismo agarre que la espada clásica de Roblox: la hoja apunta hacia +Z del Handle
	tool.GripPos = Vector3.new(0, 0, -1.6)
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)

	local color = item.Color or Color3.fromRGB(200, 200, 210)
	local material = item.Material or Enum.Material.Metal
	local rarityColor = Items.Rarities[item.Rarity].Color
	local rarityOrder = Items.Rarities[item.Rarity].Order
	local isMetal = material == Enum.Material.Metal
	local wood = Color3.fromRGB(92, 62, 40)
	local leather = Color3.fromRGB(70, 44, 30)
	local gold = Color3.fromRGB(212, 172, 76)
	local iron = Color3.fromRGB(88, 90, 98)
	-- las armas buenas llevan guarnición dorada; las normales, de hierro
	local trim = rarityOrder >= 2 and gold or iron
	-- filo: un tono más claro que la hoja
	local edge = color:Lerp(Color3.new(1, 1, 1), isMetal and 0.45 or 0.2)
	local fuller = color:Lerp(Color3.new(0, 0, 0), 0.25)

	-- El Handle es solo el punto de agarre; todo lo que se ve son piezas soldadas a él
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local function piece(size: Vector3, offset: CFrame, c: Color3, mat: Enum.Material, shape: Enum.PartType?, class: string?): BasePart
		local p = Instance.new(class or "Part") :: BasePart
		p.Name = "Pieza"
		p.Size = size
		p.Color = c
		p.Material = mat
		if shape then
			(p :: Part).Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = handle.CFrame * offset
		if mat == Enum.Material.Metal or mat == Enum.Material.Foil then
			p.Reflectance = 0.08
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		p.Parent = tool
		return p
	end
	-- cilindro a lo largo de Z (del agarre hacia la punta)
	local function rod(z0: number, z1: number, d: number, c: Color3, mat: Enum.Material, y: number?): BasePart
		return piece(Vector3.new(math.abs(z1 - z0), d, d), CFrame.new(0, y or 0, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(90), 0), c, mat, Enum.PartType.Cylinder)
	end
	-- tramo recto entre dos puntos del plano YZ
	local function beam(a: Vector3, b: Vector3, d: number, c: Color3, mat: Enum.Material): BasePart
		local cf = CFrame.lookAt((a + b) / 2, b, Vector3.new(1, 0, 0))
		return piece(Vector3.new((b - a).Magnitude, d, d), cf * CFrame.Angles(0, math.rad(90), 0), c, mat, Enum.PartType.Cylinder)
	end
	-- punta de hoja: dos cuñas que se juntan en z0 + len
	local function tip(z0: number, len: number, width: number, thick: number, c: Color3, mat: Enum.Material, y: number?)
		local yy = y or 0
		piece(Vector3.new(thick, width / 2, len), CFrame.new(0, yy + width / 4, z0 + len / 2) * CFrame.Angles(0, math.pi, 0), c, mat, nil, "WedgePart")
		piece(Vector3.new(thick, width / 2, len), CFrame.new(0, yy - width / 4, z0 + len / 2) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi), c, mat, nil, "WedgePart")
	end
	-- empuñadura forrada con anillos
	local function grip(z0: number, z1: number, d: number)
		rod(z0, z1, d, leather, Enum.Material.Fabric)
		local n = math.max(2, math.floor((z1 - z0) / 0.22))
		for i = 1, n - 1 do
			rod(z0 + (z1 - z0) * i / n - 0.03, z0 + (z1 - z0) * i / n + 0.03, d + 0.05, leather:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
		end
	end
	-- hoja recta con filos claros y acanaladura
	local function blade(z0: number, z1: number, width: number, thick: number)
		piece(Vector3.new(thick, width * 0.7, z1 - z0), CFrame.new(0, 0, (z0 + z1) / 2), color, material)
		for _, s in { -1, 1 } do
			piece(Vector3.new(thick * 0.55, width * 0.16, z1 - z0), CFrame.new(0, s * width * 0.42, (z0 + z1) / 2), edge, material)
		end
		piece(Vector3.new(thick + 0.02, width * 0.14, (z1 - z0) * 0.8), CFrame.new(0, 0, z0 + (z1 - z0) * 0.42), fuller, material)
		tip(z1, width * 1.2, width, thick, color, material)
	end
	local function gem(pos: Vector3, size: number)
		local g = piece(Vector3.one * size, CFrame.new(pos), rarityColor, Enum.Material.Neon, Enum.PartType.Ball)
		if rarityOrder >= 3 then
			local l = Instance.new("PointLight")
			l.Color = rarityColor
			l.Range = 5
			l.Brightness = 0.8
			l.Parent = g
		end
		return g
	end

	local tipZ = 2.3 -- dónde empieza y acaba la estela
	local baseZ = -0.9
	local t = item.WeaponType
	if t == "Espada" then
		grip(-2.75, -1.4, 0.3)
		piece(Vector3.one * 0.48, CFrame.new(0, 0, -2.9), trim, Enum.Material.Metal, Enum.PartType.Ball)
		-- guarda con los extremos curvados hacia la hoja
		piece(Vector3.new(0.32, 1.5, 0.28), CFrame.new(0, 0, -1.28), trim, Enum.Material.Metal)
		for _, s in { -1, 1 } do
			piece(Vector3.new(0.26, 0.45, 0.24), CFrame.new(0, s * 0.85, -1.18) * CFrame.Angles(math.rad(s * -35), 0, 0), trim, Enum.Material.Metal)
			piece(Vector3.one * 0.26, CFrame.new(0, s * 1.02, -1.02), trim, Enum.Material.Metal, Enum.PartType.Ball)
		end
		piece(Vector3.new(0.3, 0.7, 0.4), CFrame.new(0, 0, -1.05), trim, Enum.Material.Metal)
		gem(Vector3.new(0, 0, -1.28), 0.26)
		blade(-0.85, 2.0, 0.62, 0.12)
		tipZ = 2.6
	elseif t == "Daga" then
		tool.GripPos = Vector3.new(0, 0, 0)
		grip(-0.45, 0.4, 0.26)
		piece(Vector3.one * 0.36, CFrame.new(0, 0, -0.58), trim, Enum.Material.Metal, Enum.PartType.Ball)
		for _, s in { -1, 1 } do
			piece(Vector3.new(0.2, 0.55, 0.2), CFrame.new(0, s * 0.3, 0.52) * CFrame.Angles(math.rad(s * 30), 0, 0), trim, Enum.Material.Metal)
		end
		gem(Vector3.new(0, 0, 0.5), 0.2)
		blade(0.6, 1.85, 0.46, 0.1)
		tipZ, baseZ = 2.3, 0.7
	elseif t == "Hacha" then
		rod(-2.6, 2.5, 0.32, wood, Enum.Material.Wood)
		grip(-2.5, -1.3, 0.36)
		rod(2.45, 2.7, 0.42, iron, Enum.Material.Metal)
		-- ojo del hacha y hoja en media luna
		piece(Vector3.new(0.5, 0.75, 0.85), CFrame.new(0, 0.05, 1.8), iron, Enum.Material.Metal)
		piece(Vector3.new(0.18, 0.85, 0.7), CFrame.new(0, 0.7, 1.8), color, material)
		piece(Vector3.new(1.95, 0.14, 0.14), CFrame.new(0, 1.15, 1.8) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
		piece(Vector3.new(0.12, 2.05, 2.05), CFrame.new(0, 1.2, 1.8), edge, material, Enum.PartType.Cylinder)
		piece(Vector3.new(0.16, 1.9, 1.9), CFrame.new(0, 1.15, 1.8), color, material, Enum.PartType.Cylinder)
		-- pico trasero
		piece(Vector3.new(0.22, 0.7, 0.5), CFrame.new(0, -0.6, 1.8) * CFrame.Angles(math.pi, 0, 0), iron, Enum.Material.Metal, nil, "WedgePart")
		gem(Vector3.new(0, 0.05, 1.8), 0.22)
		tipZ, baseZ = 2.6, 1
	elseif t == "Lanza" then
		tool.GripPos = Vector3.new(0, 0, -0.5)
		rod(-4, 4.2, 0.28, wood, Enum.Material.Wood)
		grip(-1.2, 0.3, 0.32)
		rod(-4.15, -3.8, 0.34, iron, Enum.Material.Metal)
		for _, z in { 2.2, 2.8, 3.4 } do
			rod(z, z + 0.08, 0.33, trim, Enum.Material.Metal)
		end
		rod(3.9, 4.45, 0.36, iron, Enum.Material.Metal)
		-- hoja de hoja de laurel
		tip(4.45, 0.45, 0.62, 0.12, color, material)
		piece(Vector3.new(0.12, 0.62, 0.2), CFrame.new(0, 0, 4.95), color, material)
		tip(5.05, 1.1, 0.62, 0.12, color, material)
		piece(Vector3.new(0.14, 0.1, 1.3), CFrame.new(0, 0, 5.3), edge, material)
		-- borla
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			piece(Vector3.new(0.08, 0.08, 0.6), CFrame.new(0, math.cos(a) * 0.16, 3.6) * CFrame.Angles(math.sin(a) * 0.4, 0, 0), rarityColor:Lerp(Color3.fromRGB(150, 30, 30), 0.5), Enum.Material.Fabric)
		end
		tipZ, baseZ = 6, 4.4
	elseif t == "Martillo" then
		rod(-2.6, 2.3, 0.36, wood, Enum.Material.Wood)
		grip(-2.5, -1.2, 0.4)
		piece(Vector3.one * 0.45, CFrame.new(0, 0, -2.7), iron, Enum.Material.Metal, Enum.PartType.Ball)
		-- cabeza: bloque con bandas y caras de golpeo
		piece(Vector3.new(1.3, 1.3, 2.4), CFrame.new(0, 0, 2.6) * CFrame.Angles(0, math.rad(90), 0), color, material)
		for _, s in { -1, 1 } do
			piece(Vector3.new(0.3, 1.5, 1.5), CFrame.new(s * 1.05, 0, 2.6), trim, Enum.Material.Metal)
			piece(Vector3.new(0.2, 1.1, 1.1), CFrame.new(s * 1.3, 0, 2.6), color:Lerp(Color3.new(0, 0, 0), 0.15), material)
		end
		piece(Vector3.new(0.6, 1.38, 1.38), CFrame.new(0, 0, 2.6), trim, Enum.Material.Metal)
		piece(Vector3.new(0.4, 0.4, 0.6), CFrame.new(0, 0, 3.55), iron, Enum.Material.Metal)
		gem(Vector3.new(0, 0.7, 2.6), 0.3)
		gem(Vector3.new(0, -0.7, 2.6), 0.3)
		tipZ, baseZ = 3.4, 1.8
	elseif t == "Arco" then
		tool.GripPos = Vector3.new(0, 0, 0)
		-- brazos curvos hechos por tramos, más finos hacia las puntas
		local N = 7
		local function bowPoint(s: number): Vector3
			return Vector3.new(0, 1.25 * math.abs(s) ^ 1.7, 3.1 * s)
		end
		for i = 0, N - 1 do
			for _, side in { -1, 1 } do
				local a = bowPoint(side * i / N)
				local b = bowPoint(side * (i + 1) / N)
				beam(a, b, 0.3 - i * 0.025, color, material)
			end
		end
		grip(-0.45, 0.45, 0.36)
		for _, side in { -1, 1 } do
			local p = bowPoint(side)
			piece(Vector3.one * 0.2, CFrame.new(p), trim, Enum.Material.Metal, Enum.PartType.Ball)
		end
		local top = bowPoint(-1)
		piece(Vector3.new(0.04, 0.04, 6.2), CFrame.new(0, top.Y, 0), Color3.fromRGB(235, 228, 210), Enum.Material.Fabric)
		gem(Vector3.new(0, -0.22, 0), 0.2)
		tipZ, baseZ = 3, -3
	elseif t == "Baculo" then
		tool.GripPos = Vector3.new(0, 0, -0.5)
		rod(-3, 2.9, 0.28, wood, Enum.Material.Wood)
		grip(-0.9, 0.5, 0.32)
		rod(-3.15, -2.9, 0.32, trim, Enum.Material.Metal)
		-- espiral de metal subiendo hasta la cabeza
		for i = 0, 7 do
			local a = i * 0.9
			piece(Vector3.new(0.1, 0.1, 0.3), CFrame.new(math.cos(a) * 0.16, math.sin(a) * 0.16, 1.6 + i * 0.16) * CFrame.Angles(0, 0, a), trim, Enum.Material.Metal)
		end
		rod(2.8, 3.05, 0.42, trim, Enum.Material.Metal)
		local orb = piece(Vector3.one * 0.85, CFrame.new(0, 0, 3.6), color, Enum.Material.Neon, Enum.PartType.Ball)
		piece(Vector3.one * 1.15, CFrame.new(0, 0, 3.6), color, Enum.Material.Glass, Enum.PartType.Ball).Transparency = 0.6
		for i = 0, 3 do
			local a = i * math.pi / 2
			local dir = Vector3.new(math.cos(a), math.sin(a), 0)
			beam(Vector3.new(0, 0, 3) + dir * 0.15, Vector3.new(0, 0, 3.3) + dir * 0.6, 0.12, trim, Enum.Material.Metal)
			beam(Vector3.new(0, 0, 3.3) + dir * 0.6, Vector3.new(0, 0, 4.05) + dir * 0.4, 0.1, trim, Enum.Material.Metal)
		end
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = orb
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.25, 0)
		sparkle.Lifetime = NumberRange.new(0.5, 1)
		sparkle.Rate = 15
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = orb
		tipZ, baseZ = 3.8, 2.8
	end

	-- brillo de las armas de mejor rareza o muy mejoradas
	local rarity = rarityOrder
	if rarity >= 3 or upgrade >= 3 then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(color, Items.Rarities[item.Rarity].Color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.2, 0)
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Rate = 6 + rarity * 4 + upgrade * 3
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = handle
	end

	-- Estela al moverla (no en arcos ni báculos)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0, baseZ)
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, tipZ)
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.LightEmission = 0.8
	-- la enciende el cliente solo mientras dura el golpe (CharacterAnimator)
	trail.Enabled = false
	trail.Parent = handle
	return tool
end

Combat.BuildWeapon = buildWeapon

-- Da al jugador el arma que tiene equipada (y quita la anterior)
function Combat.GiveWeapon(player: Player)
	local data = PlayerData.Get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	local item = Items.Get(data.Equipped.Weapon)
	if not item then
		return
	end

	local wasEquipped = false
	local character = player.Character
	for _, container in { backpack, character } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute(WEAPON_TAG) then
					if container == character then
						wasEquipped = true
					end
					child:Destroy()
				end
			end
		end
	end

	local tool = buildWeapon(item, data.Upgrades[item.Id] or 0)
	tool.Activated:Connect(function()
		attack(player, tool)
	end)
	tool.Parent = backpack

	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and (wasEquipped or not character:FindFirstChildOfClass("Tool")) then
		humanoid:EquipTool(tool)
	end
end

----------------------------------------------------------------------
-- Habilidades especiales (tecla E): una distinta para cada tipo de arma
----------------------------------------------------------------------
local function fxPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = workspace
	return p
end

-- Anillo de energía que se expande por el suelo
local function shockwave(center: Vector3, radius: number, color: Color3, frames: number?)
	local n = frames or 12
	local ring = fxPart({
		Shape = Enum.PartType.Cylinder,
		Color = color,
		Transparency = 0.3,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
	})
	task.spawn(function()
		for i = 1, n do
			local d = radius * 2 * i / n
			ring.Size = Vector3.new(0.4, d, d)
			ring.Transparency = 0.3 + i * (0.7 / n)
			task.wait(1 / 30)
		end
		ring:Destroy()
	end)
end

local function fadeOut(part: BasePart, time: number)
	task.spawn(function()
		local steps = math.max(1, math.floor(time * 30))
		local start = part.Transparency
		for i = 1, steps do
			part.Transparency = start + (1 - start) * i / steps
			task.wait(1 / 30)
		end
		part:Destroy()
	end)
end

local function hitAll(player: Player, list: { any }, mult: number, max: number?)
	local hits = 0
	for _, enemy in list do
		local dmg, crit = rollDamage(player, mult)
		Enemies.Damage(enemy, dmg, player, crit)
		hits += 1
		if max and hits >= max then
			break
		end
	end
	return hits
end

-- Punto donde caen la lluvia de flechas y el meteoro: el enemigo de delante o 25 studs más allá
local function aimPoint(root: BasePart): Vector3
	local target = findTarget(root, 70, 0.3)
	if target then
		return target.Position
	end
	return root.Position + flat(root.CFrame.LookVector).Unit * 25
end

local Abilities = {}

function Abilities.Espada(player: Player, root: BasePart, item: any)
	shockwave(root.Position - Vector3.new(0, 2.5, 0), 14, Color3.fromRGB(120, 220, 255))
	playSound(root, "rbxasset://sounds/swordlunge.wav", 0.8)
	Remotes.Events.CameraShake:FireAllClients(root.Position, 0.3)
	hitAll(player, Enemies.GetInRadius(root.Position, 14), 1.8)
end

function Abilities.Hacha(player: Player, root: BasePart, item: any)
	local look = flat(root.CFrame.LookVector).Unit
	local list = {}
	for _, enemy in Enemies.GetInRadius(root.Position, 15) do
		local offset = flat(enemy.Position - root.Position)
		if offset.Magnitude < 3 or offset.Unit:Dot(look) > 0.15 then
			table.insert(list, enemy)
		end
	end
	-- media luna de energía
	local arc = fxPart({
		Size = Vector3.new(26, 0.4, 10),
		Color = item.Color or Color3.fromRGB(255, 150, 80),
		Transparency = 0.25,
		CFrame = CFrame.lookAt(root.Position + look * 8 - Vector3.new(0, 1, 0), root.Position + look * 20 - Vector3.new(0, 1, 0)),
	})
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = arc
	fadeOut(arc, 0.35)
	playSound(root, "rbxasset://sounds/swordslash.wav", 1, 0.55)
	Remotes.Events.CameraShake:FireAllClients(root.Position, 0.45)
	hitAll(player, list, 3)
end

function Abilities.Lanza(player: Player, root: BasePart, item: any)
	local look = flat(root.CFrame.LookVector).Unit
	local from = root.Position
	-- no atravesar paredes: mira si hay algo delante
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { root.Parent :: Instance, workspace:FindFirstChild("Enemigos") :: Instance }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(from, look * 18, params)
	local dist = hit and math.max(0, (hit.Position - from).Magnitude - 3) or 18
	local to = from + look * dist
	root.CFrame = CFrame.lookAt(to, to + look)
	local beam = fxPart({
		Size = Vector3.new(1.2, 1.2, dist + 2),
		Color = Color3.fromRGB(255, 240, 140),
		Transparency = 0.2,
		CFrame = CFrame.lookAt((from + to) / 2, to),
	})
	fadeOut(beam, 0.3)
	Stats.SetInvulnerable(player, 0.4)
	playSound(root, "rbxasset://sounds/swordlunge.wav", 0.9, 1.3)
	local list = {}
	for _, enemy in Enemies.GetInRadius((from + to) / 2, dist / 2 + 4) do
		-- distancia del enemigo a la línea recorrida
		local p = flat(enemy.Position - from)
		local along = math.clamp(p:Dot(look), 0, dist)
		if (p - look * along).Magnitude <= enemy.HitRadius + 4 then
			table.insert(list, enemy)
		end
	end
	hitAll(player, list, 2.4)
end

function Abilities.Martillo(player: Player, root: BasePart, item: any)
	local center = root.Position - Vector3.new(0, 2.8, 0)
	shockwave(center, 20, Color3.fromRGB(255, 120, 40), 14)
	task.delay(0.1, function()
		shockwave(center, 14, Color3.fromRGB(255, 200, 80), 10)
	end)
	-- rocas que saltan del suelo
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local rock = fxPart({
			Material = Enum.Material.Slate,
			Color = Color3.fromRGB(110, 95, 80),
			Size = Vector3.new(2, 3, 2) * (0.7 + (i % 3) * 0.3),
			CFrame = CFrame.new(center + Vector3.new(math.cos(a) * 9, 0.5, math.sin(a) * 9)) * CFrame.Angles(0.4, a, 0.3),
		})
		task.delay(1.2, function()
			fadeOut(rock, 0.4)
		end)
	end
	playSound(root, "rbxasset://sounds/swordslash.wav", 1, 0.4)
	Remotes.Events.CameraShake:FireAllClients(root.Position, 0.8)
	local list = Enemies.GetInRadius(root.Position, 20)
	hitAll(player, list, 2.2)
	for _, enemy in list do
		Enemies.Stun(enemy, 2.5)
	end
end

function Abilities.Daga(player: Player, root: BasePart, item: any)
	local target = findTarget(root, 16, -1)
	if not target then
		Remotes.Send(player, "No hay ningún enemigo cerca.", Color3.fromRGB(200, 200, 200))
		return false
	end
	-- aparece detrás del enemigo
	local behind = target.Position + target.Facing * -(target.HitRadius + 3)
	behind = Vector3.new(behind.X, root.Position.Y, behind.Z)
	root.CFrame = CFrame.lookAt(behind, Vector3.new(target.Position.X, behind.Y, target.Position.Z))
	Stats.SetInvulnerable(player, 0.9)
	local smoke = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 5, Color = Color3.fromRGB(60, 30, 90), Transparency = 0.3, Position = behind })
	fadeOut(smoke, 0.4)
	task.spawn(function()
		for _ = 1, 5 do
			if target.Dead or not player.Parent then
				return
			end
			local s = Stats.Get(player)
			local dmg = math.floor(s.Damage * s.DamageMult * 0.9 * Config.CritMultiplier * rng:NextNumber(0.9, 1.1))
			Enemies.Damage(target, math.max(1, dmg), player, true)
			playSound(root, "rbxasset://sounds/swordslash.wav", 0.5, 1.6)
			task.wait(0.12)
		end
	end)
	return true
end

function Abilities.Arco(player: Player, root: BasePart, item: any)
	local point = aimPoint(root)
	local marker = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 28, 28), Color = Color3.fromRGB(255, 230, 120), Transparency = 0.6, CFrame = CFrame.new(point - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	task.delay(1.4, function()
		fadeOut(marker, 0.3)
	end)
	for wave = 0, 2 do
		task.delay(0.35 + wave * 0.4, function()
			for _ = 1, 8 do
				local offset = Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12))
				local to = point + offset
				Remotes.Events.Projectile:FireAllClients("Flecha", to + Vector3.new(rng:NextNumber(-6, 6), 45, rng:NextNumber(-6, 6)), to, 0.3, item.Color)
			end
			task.wait(0.3)
			if player.Parent then
				hitAll(player, Enemies.GetInRadius(point, 14), 0.9)
			end
		end)
	end
	playSound(root, "rbxasset://sounds/swordlunge.wav", 0.6, 1.7)
end

function Abilities.Baculo(player: Player, root: BasePart, item: any)
	local point = aimPoint(root)
	local marker = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 32, 32), Color = Color3.fromRGB(255, 90, 40), Transparency = 0.55, CFrame = CFrame.new(point - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	Remotes.Events.Projectile:FireAllClients("Meteoro", point + Vector3.new(-20, 70, -10), point, 1, Color3.fromRGB(255, 120, 40))
	task.delay(1, function()
		marker:Destroy()
		local ball = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 6, Color = Color3.fromRGB(255, 150, 60), Transparency = 0.1, Position = point })
		task.spawn(function()
			for i = 1, 12 do
				ball.Size = Vector3.one * (6 + i * 2.5)
				ball.Transparency = 0.1 + i * 0.075
				task.wait(1 / 30)
			end
			ball:Destroy()
		end)
		shockwave(point - Vector3.new(0, 2.5, 0), 16, Color3.fromRGB(255, 90, 30))
		Remotes.Events.CameraShake:FireAllClients(point, 1)
		Remotes.Events.GatherFX:FireAllClients(point, Color3.fromRGB(255, 140, 50))
		if player.Parent then
			hitAll(player, Enemies.GetInRadius(point, 16), 3.5)
		end
	end)
end

local function useAbility(player: Player)
	local data = PlayerData.Get(player)
	local character, root = getCharacter(player)
	if not data or not character or not root then
		return
	end
	local unlock = Config.Ability.UnlockLevel
	if data.Level < unlock then
		Remotes.Send(player, string.format("Desbloqueas tu habilidad especial en el nivel %d.", unlock), Color3.fromRGB(200, 200, 200))
		return
	end
	local weaponType = Stats.Get(player).WeaponType
	local ability = Items.Abilities[weaponType] or Items.Abilities.Espada
	local now = os.clock()
	if now - (lastAbility[player] or 0) < ability.Cooldown then
		return
	end
	local fn = Abilities[weaponType] or Abilities.Espada
	if fn(player, root, Items.Get(data.Equipped.Weapon) or {}) == false then
		return -- no se pudo usar (por ejemplo, sin objetivo): no gasta el tiempo de espera
	end
	lastAbility[player] = now
	Combat.Swing(character, "Habilidad")
	player:SetAttribute("AbilityCooldown", ability.Cooldown)
	player:SetAttribute("AbilityReadyAt", workspace:GetServerTimeNow() + ability.Cooldown)
end

----------------------------------------------------------------------
-- Comer y beber
----------------------------------------------------------------------
local function healEffect(root: BasePart, color: Color3)
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(color)
	particles.LightEmission = 1
	particles.Size = NumberSequence.new(0.5, 0)
	particles.Speed = NumberRange.new(3, 6)
	particles.Acceleration = Vector3.new(0, 8, 0)
	particles.Lifetime = NumberRange.new(0.8, 1.2)
	particles.SpreadAngle = Vector2.new(60, 60)
	particles.Rate = 0
	particles.Parent = attachment
	particles:Emit(30)
	task.delay(2, function()
		attachment:Destroy()
	end)
end

function Combat.Consume(player: Player, itemId: string): boolean
	local data = PlayerData.Get(player)
	local item = Items.Get(itemId)
	local character, root, humanoid = getCharacter(player)
	if not data or not item or not character or not root or not humanoid then
		return false
	end
	if item.Category ~= "Food" and item.Category ~= "Potion" then
		return false
	end
	local now = os.clock()
	if now - (lastConsume[player] or 0) < Config.Potion.Cooldown then
		return false
	end
	if PlayerData.Count(player, itemId) < 1 then
		return false
	end
	if not item.Buff and humanoid.Health >= humanoid.MaxHealth then
		Remotes.Send(player, "Ya tienes la vida al máximo.", Color3.fromRGB(200, 200, 200))
		return false
	end
	lastConsume[player] = now
	PlayerData.RemoveItem(player, itemId, 1)
	if (item.Heal or 0) > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + item.Heal)
	end
	if item.Buff then
		Stats.AddBuff(player, item.Buff.Stat, item.Buff.Amount, item.Buff.Duration, item.Name)
		Remotes.Send(player, string.format("%s %s: %s", item.Icon, item.Name, Items.FormatStat(item.Buff.Stat, item.Buff.Amount)), Color3.fromRGB(150, 255, 170))
	end
	healEffect(root, item.Category == "Potion" and Color3.fromRGB(255, 110, 150) or Color3.fromRGB(110, 255, 140))
	return true
end

-- Tecla R: bebe la poción curativa que mejor encaje con la vida que te falta
local function quickPotion(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local _, _, humanoid = getCharacter(player)
	if not humanoid then
		return
	end
	local missing = humanoid.MaxHealth - humanoid.Health
	local best, bestScore = nil, -1
	for id in data.Inventory do
		local item = Items.Get(id)
		if item and item.Category == "Potion" and (item.Heal or 0) > 0 then
			-- la más pequeña que cure lo que falta; si ninguna llega, la más grande
			local heal = item.Heal
			local score = heal >= missing and (100000 - heal) or heal
			if score > bestScore then
				best, bestScore = id, score
			end
		end
	end
	if not best then
		Remotes.Send(player, "No te quedan pociones. Cómpralas a Bruno o haz más en la alquimia.", Color3.fromRGB(255, 150, 150))
		return
	end
	Combat.Consume(player, best)
end

----------------------------------------------------------------------
-- Esquiva (Q): el cliente da el impulso, el servidor da la invulnerabilidad
----------------------------------------------------------------------
local function dodge(player: Player)
	local character, root = getCharacter(player)
	if not character or not root then
		return
	end
	local now = os.clock()
	if now - (lastDodge[player] or 0) < Config.Dodge.Cooldown * 0.9 then
		return
	end
	lastDodge[player] = now
	Stats.SetInvulnerable(player, Config.Dodge.Invulnerable)
	Combat.Swing(character, "Esquiva")
	player:SetAttribute("DodgeReadyAt", workspace:GetServerTimeNow() + Config.Dodge.Cooldown)
end

function Combat.Start()
	Remotes.Events.UseAbility.OnServerEvent:Connect(useAbility)
	Remotes.Events.UsePotion.OnServerEvent:Connect(quickPotion)
	Remotes.Events.UseItem.OnServerEvent:Connect(function(player, itemId)
		if type(itemId) ~= "string" then
			return
		end
		local item = Items.Get(itemId)
		if item and item.Category == "Egg" then
			Pets.Hatch(player, itemId)
		else
			Combat.Consume(player, itemId)
		end
	end)
	Remotes.Events.Dodge.OnServerEvent:Connect(dodge)
	Players.PlayerRemoving:Connect(function(player)
		lastAttack[player] = nil
		comboStep[player] = nil
		lastAbility[player] = nil
		lastConsume[player] = nil
		lastDodge[player] = nil
	end)
end

return Combat
