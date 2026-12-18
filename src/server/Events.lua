-- Events: eventos del mundo. Cada pocos minutos cae una estrella en una
-- zona al azar; todos los jugadores pueden ir a extraer sus tesoros.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Achievements = require(script.Parent.Achievements)
local World = require(script.Parent.World)

local Events = {}

local rng = Random.new()

local function zoneById(id: string): any
	for _, zone in Config.Zones do
		if zone.Id == id then
			return zone
		end
	end
	return nil
end

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function findSpot(zone: any): Vector3
	for _ = 1, 15 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(10, zone.Radius * 0.6)
		local p = zone.Center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if World.IsClear(p) then
			return Vector3.new(p.X, World.GroundAt(p.X, p.Z), p.Z)
		end
	end
	return Vector3.new(zone.Center.X, World.GroundAt(zone.Center.X, zone.Center.Z), zone.Center.Z)
end

local function starRain()
	local zoneId = Config.StarEvent.Zones[rng:NextInteger(1, #Config.StarEvent.Zones)]
	local zone = zoneById(zoneId)
	if not zone then
		return
	end
	local pos = findSpot(zone)
	Remotes.Events.WorldEvent:FireAllClients("¡Lluvia de estrellas!", "Ha caído una estrella en " .. zone.Name .. ". ¡Corre a por sus tesoros!")
	-- el meteoro cae del cielo
	Remotes.Events.Projectile:FireAllClients("Meteoro", pos + Vector3.new(-60, 160, 40), pos, 2.2, Color3.fromRGB(150, 230, 255))
	task.wait(2.2)
	Remotes.Events.CameraShake:FireAllClients(pos, 1.2)
	Remotes.Events.GatherFX:FireAllClients(pos + Vector3.new(0, 2, 0), Color3.fromRGB(150, 230, 255))

	local model = Instance.new("Model")
	model.Name = "EstrellaCaida"
	model.Parent = workspace
	-- cráter
	part({ Name = "Crater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 16, 16), CFrame = CFrame.new(pos + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(50, 40, 45), Material = Enum.Material.Basalt, CanCollide = true }, model)
	-- cristal de la estrella
	local core = part({ Name = "Estrella", Size = Vector3.new(4, 6, 4), CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, 0, math.rad(45)), Color = Color3.fromRGB(170, 235, 255), Material = Enum.Material.Neon }, model)
	CollectionService:AddTag(core, "Girar")
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		part({ Name = "Fragmento", Size = Vector3.new(1.4, 3, 1.4), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 4, 1.4, math.sin(a) * 4)) * CFrame.Angles(0.5, a, 0.4), Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Glass, Transparency = 0.2 }, model)
	end
	-- haz de luz visible desde lejos
	part({ Name = "Haz", Size = Vector3.new(3, 300, 3), Position = pos + Vector3.new(0, 150, 0), Color = Color3.fromRGB(160, 230, 255), Material = Enum.Material.Neon, Transparency = 0.6, CanQuery = false }, model)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 220, 255)
	light.Range = 40
	light.Brightness = 4
	light.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Lifetime = NumberRange.new(1, 2.5)
	sparkle.Rate = 25
	sparkle.Speed = NumberRange.new(2, 6)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = core

	local taken: { [Player]: boolean } = {}
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Extraer"
	prompt.ObjectText = "Estrella caída"
	prompt.HoldDuration = 2
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = core
	prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if taken[player] or not root or (root.Position - core.Position).Magnitude > 16 then
			if taken[player] then
				Remotes.Send(player, "Ya has sacado tu parte de esta estrella.", Color3.fromRGB(200, 200, 200))
			end
			return
		end
		taken[player] = true
		local gold = rng:NextInteger(80, 180)
		PlayerData.AddGold(player, gold)
		PlayerData.AddItem(player, "FragmentoAurora", rng:NextInteger(1, 2))
		PlayerData.AddItem(player, "PolvoArcano", rng:NextInteger(2, 4))
		PlayerData.AddItem(player, "Cristal", rng:NextInteger(1, 3))
		if rng:NextNumber() < 0.15 then
			PlayerData.AddItem(player, "HuevoRaro", 1)
		end
		PlayerData.AddXP(player, 150)
		Remotes.Send(player, string.format("🌠 ¡Polvo de estrellas! +%d oro, +150 XP", gold), Color3.fromRGB(170, 230, 255))
		Remotes.Events.GatherFX:FireAllClients(core.Position, Color3.fromRGB(170, 235, 255))
		Achievements.Add(player, "Estrellas")
	end)

	task.wait(Config.StarEvent.Duration)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = 1
		end
	end
	Remotes.Events.GatherFX:FireAllClients(pos + Vector3.new(0, 3, 0), Color3.fromRGB(150, 230, 255))
	model:Destroy()
end

function Events.Start()
	task.spawn(function()
		task.wait(Config.StarEvent.First)
		while true do
			if #Players:GetPlayers() > 0 then
				local ok, err = pcall(starRain)
				if not ok then
					warn("[Events] Error en la lluvia de estrellas:", err)
				end
			end
			task.wait(Config.StarEvent.Every)
		end
	end)
end

return Events
