-- PlayerData: carga, guarda y modifica los datos de cada jugador.
-- Los datos se copian a Attributes del jugador para que el cliente
-- (la interfaz) pueda leerlos sin poder cambiarlos.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)

local PlayerData = {}

local profiles: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event -- se dispara con (player) al cargar

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStore no disponible (¿juego sin publicar?):", result)
	end
end

local function defaultData()
	return {
		Version = 1,
		Level = 1,
		XP = 0,
		Gold = Config.StartingGold,
		Potions = Config.StartingPotions,
		Weapon = "EspadaMadera",
		Armor = "",
		Owned = { EspadaMadera = true },
		QuestIndex = 1,
		QuestProgress = 0,
		QuestAccepted = false,
		Kills = 0,
	}
end

-- Rellena campos que falten (por si en el futuro se añaden más)
local function reconcile(data)
	local base = defaultData()
	for key, value in base do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data
end

local function key(player: Player): string
	return "Player_" .. player.UserId
end

----------------------------------------------------------------------
-- Sincronizar atributos y tabla de clasificación
----------------------------------------------------------------------
function PlayerData.Sync(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("XPNext", Config.XPToNext(data.Level))
	player:SetAttribute("Gold", data.Gold)
	player:SetAttribute("Potions", data.Potions)
	player:SetAttribute("Weapon", data.Weapon)
	player:SetAttribute("Armor", data.Armor)
	player:SetAttribute("Owned", HttpService:JSONEncode(data.Owned))
	player:SetAttribute("QuestIndex", data.QuestIndex)
	player:SetAttribute("QuestProgress", data.QuestProgress)
	player:SetAttribute("QuestAccepted", data.QuestAccepted)

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Nivel") :: IntValue).Value = data.Level;
		(stats:FindFirstChild("Oro") :: IntValue).Value = data.Gold
	end
end

-- Aplica vida máxima según nivel al personaje actual
function PlayerData.ApplyStats(player: Player, healFull: boolean?)
	local data = profiles[player]
	local character = player.Character
	if not data or not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.MaxHealth = Config.MaxHealthFor(data.Level)
	if healFull then
		humanoid.Health = humanoid.MaxHealth
	end
end

function PlayerData.Get(player: Player)
	return profiles[player]
end

----------------------------------------------------------------------
-- Cambios de datos
----------------------------------------------------------------------
local function levelUpEffect(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90))
	particles.LightEmission = 1
	particles.Size = NumberSequence.new(0.6, 0)
	particles.Speed = NumberRange.new(8, 14)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Lifetime = NumberRange.new(0.6, 1)
	particles.Rate = 0
	particles.Parent = attachment
	particles:Emit(60)
	-- columna de luz dorada
	local pillar = Instance.new("Part")
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Material = Enum.Material.Neon
	pillar.Color = Color3.fromRGB(255, 220, 90)
	pillar.Transparency = 0.3
	pillar.Size = Vector3.new(40, 4, 4)
	pillar.CFrame = CFrame.new(root.Position + Vector3.new(0, 17, 0)) * CFrame.Angles(0, 0, math.rad(90))
	pillar.Parent = workspace
	task.spawn(function()
		for i = 1, 20 do
			pillar.Size = Vector3.new(40, 4 + i * 0.3, 4 + i * 0.3)
			pillar.Transparency = 0.3 + i * 0.035
			task.wait(1 / 30)
		end
		pillar:Destroy()
	end)
	task.delay(2, function()
		attachment:Destroy()
	end)
end

function PlayerData.AddXP(player: Player, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.XP += amount
	local leveled = false
	while data.Level < Config.MaxLevel and data.XP >= Config.XPToNext(data.Level) do
		data.XP -= Config.XPToNext(data.Level)
		data.Level += 1
		leveled = true
	end
	if data.Level >= Config.MaxLevel then
		data.XP = math.min(data.XP, Config.XPToNext(data.Level))
	end
	if leveled then
		Remotes.Send(player, "¡Subes a nivel " .. data.Level .. "!", Color3.fromRGB(255, 225, 80))
		if data.Level == Config.Ability.UnlockLevel then
			Remotes.Send(player, "Nueva habilidad: " .. Config.Ability.Name .. " (tecla E)", Color3.fromRGB(120, 220, 255))
		end
		PlayerData.ApplyStats(player, true)
		levelUpEffect(player)
	end
	PlayerData.Sync(player)
end

function PlayerData.AddGold(player: Player, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.Gold = math.max(0, data.Gold + amount)
	PlayerData.Sync(player)
end

----------------------------------------------------------------------
-- Cargar y guardar
----------------------------------------------------------------------
local function withRetries(fn: () -> any): (boolean, any)
	local lastErr
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		if attempt < 3 then
			task.wait(attempt * 0.5)
		end
	end
	return false, lastErr
end

function PlayerData.Load(player: Player)
	local data = nil
	canSave[player] = false

	if store then
		local ok, result = withRetries(function()
			return (store :: DataStore):GetAsync(key(player))
		end)
		if ok then
			canSave[player] = true
			if type(result) == "table" then
				data = result
			end
		else
			warn("[PlayerData] No se pudieron cargar los datos de", player.Name, result)
		end
	end

	if not player.Parent then
		return -- se fue mientras cargaba
	end

	profiles[player] = reconcile(data or defaultData())

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local level = Instance.new("IntValue")
	level.Name = "Nivel"
	level.Parent = stats
	local gold = Instance.new("IntValue")
	gold.Name = "Oro"
	gold.Parent = stats
	stats.Parent = player

	PlayerData.Sync(player)
	player:SetAttribute("DataLoaded", true)

	if not canSave[player] then
		task.delay(3, function()
			Remotes.Send(
				player,
				"Aviso: el progreso no se guardará en esta partida (activa el acceso a API en Studio o publica el juego).",
				Color3.fromRGB(255, 150, 80)
			)
		end)
	end

	loadedEvent:Fire(player)
end

function PlayerData.Save(player: Player)
	local data = profiles[player]
	if not data or not store or not canSave[player] then
		return
	end
	local ok, err = withRetries(function()
		return (store :: DataStore):UpdateAsync(key(player), function()
			return data
		end)
	end)
	if not ok then
		warn("[PlayerData] Error al guardar", player.Name, err)
	end
end

function PlayerData.Release(player: Player)
	PlayerData.Save(player)
	profiles[player] = nil
	canSave[player] = nil
end

function PlayerData.Start()
	Players.PlayerAdded:Connect(PlayerData.Load)
	for _, player in Players:GetPlayers() do
		task.spawn(PlayerData.Load, player)
	end
	Players.PlayerRemoving:Connect(PlayerData.Release)

	-- Autoguardado
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveInterval)
			for _, player in Players:GetPlayers() do
				task.spawn(PlayerData.Save, player)
			end
		end
	end)

	-- Guardar todo al cerrar el servidor
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				PlayerData.Save(player)
				pending -= 1
			end)
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.2)
		end
	end)
end

return PlayerData
