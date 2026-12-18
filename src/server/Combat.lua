-- Combat: la espada del jugador, la habilidad especial y las pociones.
-- Todo se comprueba en el servidor (alcance, tiempos de espera, nivel),
-- así nadie puede hacer trampas desde su ordenador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Enemies = require(script.Parent.Enemies)

local Combat = {}

local lastAttack: { [Player]: number } = {}
local lastAbility: { [Player]: number } = {}
local lastPotion: { [Player]: number } = {}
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

local function playSound(parent: Instance, id: string, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.Parent = parent
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(3, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function baseDamage(player: Player): number
	local data = PlayerData.Get(player)
	if not data then
		return 0
	end
	local weapon = Config.GetItem(data.Weapon)
	local weaponDamage = weapon and weapon.Damage or 5
	return weaponDamage + (data.Level - 1) * Config.DamagePerLevel
end

local function rollDamage(player: Player, multiplier: number): (number, boolean)
	local dmg = baseDamage(player) * multiplier * rng:NextNumber(0.9, 1.1)
	local crit = rng:NextNumber() < Config.CritChance
	if crit then
		dmg *= Config.CritMultiplier
	end
	return math.max(1, math.floor(dmg)), crit
end

----------------------------------------------------------------------
-- Espada
----------------------------------------------------------------------
local function attack(player: Player, tool: Tool)
	local now = os.clock()
	if now - (lastAttack[player] or 0) < Config.AttackCooldown then
		return
	end
	local character, root = getCharacter(player)
	if not character or not root or tool.Parent ~= character then
		return
	end
	lastAttack[player] = now

	-- animación de tajo de la plantilla de Roblox
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	task.delay(0.3, function()
		anim:Destroy()
	end)
	local handle = tool:FindFirstChild("Handle")
	if handle then
		playSound(handle, "rbxasset://sounds/swordslash.wav", 0.6)
	end

	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local hits = 0
	for _, enemy in Enemies.GetInRadius(root.Position, Config.AttackRange) do
		local offset = Vector3.new(enemy.Position.X - root.Position.X, 0, enemy.Position.Z - root.Position.Z)
		local inFront = offset.Magnitude < enemy.HitRadius + 2 or offset.Unit:Dot(look) > 0.1
		if inFront then
			local dmg, crit = rollDamage(player, 1)
			Enemies.Damage(enemy, dmg, player, crit)
			hits += 1
			if hits >= 3 then
				break
			end
		end
	end
end

local function buildSword(item: any): Tool
	local tool = Instance.new("Tool")
	tool.Name = item.Name
	tool.ToolTip = string.format("Daño %d", item.Damage)
	tool.CanBeDropped = false
	tool:SetAttribute(WEAPON_TAG, item.Id)
	-- Mismo agarre que la espada clásica de Roblox
	tool.GripPos = Vector3.new(0, 0, -1.6)
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.25, 0.7, 4.6)
	handle.Color = item.Color
	handle.Material = item.Id == "EspadaMadera" and Enum.Material.Wood or Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	-- Estela de la espada al moverla
	local a0 = Instance.new("Attachment")
	a0.Name = "EstelaBase"
	a0.Position = Vector3.new(0, 0, -0.9)
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Name = "EstelaPunta"
	a1.Position = Vector3.new(0, 0, 2.3)
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), item.Color)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.LightEmission = 0.8
	trail.Parent = handle

	if item.Id ~= "EspadaMadera" then
		handle.Reflectance = 0.25
	end

	if item.Id == "EspadaCristal" or item.Id == "EspadaDragon" then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(item.Color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.25, 0)
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Rate = item.Id == "EspadaDragon" and 25 or 12
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = handle
		if item.Id == "EspadaDragon" then
			sparkle.Acceleration = Vector3.new(0, 4, 0)
			sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 50, 20))
		end
	end

	if item.Id == "EspadaCristal" or item.Id == "EspadaDragon" then
		handle.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Color = item.Color
		light.Range = 8
		light.Parent = handle
	end

	local function extra(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.Massless = true
		p.CFrame = handle.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		p.Parent = tool
	end
	extra("Guarda", Vector3.new(0.4, 2, 0.35), CFrame.new(0, 0, -1.25), Color3.fromRGB(180, 150, 60), Enum.Material.Metal)
	extra("Empunadura", Vector3.new(0.3, 0.3, 1.3), CFrame.new(0, 0, -2.05), Color3.fromRGB(70, 45, 30), Enum.Material.Fabric)
	return tool
end

-- Da al jugador la espada que tiene equipada (y quita la anterior)
function Combat.GiveWeapon(player: Player)
	local data = PlayerData.Get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	local item = Config.GetItem(data.Weapon)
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

	local tool = buildSword(item)
	tool.Activated:Connect(function()
		attack(player, tool)
	end)
	tool.Parent = backpack

	-- equipada por defecto para que se pueda atacar nada más aparecer
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and (wasEquipped or not character:FindFirstChildOfClass("Tool")) then
		humanoid:EquipTool(tool)
	end
end

----------------------------------------------------------------------
-- Habilidad: golpe giratorio
----------------------------------------------------------------------
local function useAbility(player: Player)
	local data = PlayerData.Get(player)
	local character, root = getCharacter(player)
	if not data or not character or not root then
		return
	end
	local ability = Config.Ability
	if data.Level < ability.UnlockLevel then
		Remotes.Send(player, string.format("Desbloqueas %s en el nivel %d.", ability.Name, ability.UnlockLevel), Color3.fromRGB(200, 200, 200))
		return
	end
	local now = os.clock()
	if now - (lastAbility[player] or 0) < ability.Cooldown then
		return
	end
	lastAbility[player] = now
	player:SetAttribute("AbilityReadyAt", workspace:GetServerTimeNow() + ability.Cooldown)

	-- efecto visual: anillo que se expande
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(120, 220, 255)
	ring.Transparency = 0.3
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	task.spawn(function()
		for i = 1, 12 do
			local d = ability.Radius * 2 * i / 12
			ring.Size = Vector3.new(0.4, d, d)
			ring.Transparency = 0.3 + i * 0.055
			task.wait(1 / 30)
		end
		ring:Destroy()
	end)
	playSound(root, "rbxasset://sounds/swordlunge.wav", 0.8)

	for _, enemy in Enemies.GetInRadius(root.Position, ability.Radius) do
		local dmg, crit = rollDamage(player, ability.DamageMultiplier)
		Enemies.Damage(enemy, dmg, player, crit)
	end
end

----------------------------------------------------------------------
-- Pociones
----------------------------------------------------------------------
local function usePotion(player: Player)
	local data = PlayerData.Get(player)
	local character, root, humanoid = getCharacter(player)
	if not data or not character or not root or not humanoid then
		return
	end
	local now = os.clock()
	if now - (lastPotion[player] or 0) < Config.Potion.Cooldown then
		return
	end
	if data.Potions <= 0 then
		Remotes.Send(player, "No te quedan pociones. Cómpralas a Bruno el Herrero.", Color3.fromRGB(255, 150, 150))
		return
	end
	if humanoid.Health >= humanoid.MaxHealth then
		Remotes.Send(player, "Ya tienes la vida al máximo.", Color3.fromRGB(200, 200, 200))
		return
	end
	lastPotion[player] = now
	data.Potions -= 1
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + Config.Potion.Heal)
	PlayerData.Sync(player)

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(Color3.fromRGB(110, 255, 140))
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

function Combat.Start()
	Remotes.Events.UseAbility.OnServerEvent:Connect(useAbility)
	Remotes.Events.UsePotion.OnServerEvent:Connect(usePotion)
	Players.PlayerRemoving:Connect(function(player)
		lastAttack[player] = nil
		lastAbility[player] = nil
		lastPotion[player] = nil
	end)
end

return Combat
