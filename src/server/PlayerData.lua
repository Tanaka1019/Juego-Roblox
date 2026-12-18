-- PlayerData: carga, guarda y modifica los datos de cada jugador
-- (nivel, oro, mochila, equipo, mejoras, oficios y misiones).
-- Los datos se copian a Attributes del jugador para que la interfaz
-- los pueda leer sin poder cambiarlos.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)

local PlayerData = {}

local profiles: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event -- (player) al cargar
local changedEvent = Instance.new("BindableEvent")
PlayerData.Changed = changedEvent.Event -- (player, motivo) cuando cambia el equipo o el nivel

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

local DATA_VERSION = 2

local function defaultData()
	return {
		Version = DATA_VERSION,
		Level = 1,
		XP = 0,
		Gold = Config.StartingGold,
		Inventory = { EspadaMadera = 1, PocionMenor = Config.StartingPotions, Bayas = 3 },
		Equipped = { Weapon = "EspadaMadera", Head = "", Body = "", Ring = "", Amulet = "", Pet = "" },
		Upgrades = {},
		Skills = {},
		QuestIndex = 1,
		QuestProgress = 0,
		QuestAccepted = false,
		Kills = 0,
		Counters = {}, -- para los logros: Kills, Jefes, Fabricados...
		Achievements = {}, -- logros conseguidos { Id = true }
		Title = "", -- título que se ve sobre la cabeza
		Daily = { Last = 0, Streak = 0 },
	}
end

-- Objetos de la versión 1 que cambiaron de nombre
local OLD_IDS = {
	EspadaDragon = "EspadaObsidiana",
	ArmaduraCuero = "TunicaCobre",
	ArmaduraHierro = "CorazaHierro",
	ArmaduraMithril = "CorazaCristal",
	Pocion = "PocionMenor",
}

local function migrate(data)
	if (data.Version or 1) < 2 then
		data.Inventory = {}
		for id, owned in data.Owned or {} do
			if owned then
				local newId = OLD_IDS[id] or id
				if Items.Get(newId) then
					data.Inventory[newId] = 1
				end
			end
		end
		if (data.Potions or 0) > 0 then
			data.Inventory.PocionMenor = data.Potions
		end
		local weapon = OLD_IDS[data.Weapon or ""] or data.Weapon or "EspadaMadera"
		local armor = OLD_IDS[data.Armor or ""] or data.Armor or ""
		data.Equipped = { Weapon = weapon, Head = "", Body = armor, Ring = "", Amulet = "" }
		data.Owned, data.Potions, data.Weapon, data.Armor = nil, nil, nil, nil
		data.Version = 2
	end
	return data
end

-- Rellena campos que falten (por si en el futuro se añaden más)
local function reconcile(data)
	local base = defaultData()
	for k, value in base do
		if data[k] == nil then
			data[k] = value
		end
	end
	for slot, value in base.Equipped do
		if data.Equipped[slot] == nil then
			data.Equipped[slot] = value
		end
	end
	-- nunca sin arma
	if not Items.Get(data.Equipped.Weapon) then
		data.Equipped.Weapon = "EspadaMadera"
	end
	if (data.Inventory[data.Equipped.Weapon] or 0) < 1 then
		data.Inventory[data.Equipped.Weapon] = 1
	end
	return data
end

local function key(player: Player): string
	return "Player_" .. player.UserId
end

----------------------------------------------------------------------
-- Sincronizar atributos y tabla de clasificación
----------------------------------------------------------------------
local function healingPotions(data): number
	local total = 0
	for id, count in data.Inventory do
		local item = Items.Get(id)
		if item and item.Category == "Potion" and (item.Heal or 0) > 0 then
			total += count
		end
	end
	return total
end

function PlayerData.Sync(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("XPNext", Config.XPToNext(data.Level))
	player:SetAttribute("Gold", data.Gold)
	player:SetAttribute("Potions", healingPotions(data))
	player:SetAttribute("Inventory", HttpService:JSONEncode(data.Inventory))
	player:SetAttribute("Equipped", HttpService:JSONEncode(data.Equipped))
	player:SetAttribute("Upgrades", HttpService:JSONEncode(data.Upgrades))
	player:SetAttribute("Skills", HttpService:JSONEncode(data.Skills))
	player:SetAttribute("Weapon", data.Equipped.Weapon)
	player:SetAttribute("QuestIndex", data.QuestIndex)
	player:SetAttribute("QuestProgress", data.QuestProgress)
	player:SetAttribute("QuestAccepted", data.QuestAccepted)
	player:SetAttribute("Counters", HttpService:JSONEncode(data.Counters))
	player:SetAttribute("Achievements", HttpService:JSONEncode(data.Achievements))
	player:SetAttribute("Title", data.Title)

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Nivel") :: IntValue).Value = data.Level;
		(stats:FindFirstChild("Oro") :: IntValue).Value = data.Gold
	end
end

function PlayerData.Get(player: Player)
	return profiles[player]
end

function PlayerData.FireChanged(player: Player, reason: string)
	changedEvent:Fire(player, reason)
end

----------------------------------------------------------------------
-- Experiencia y oro
----------------------------------------------------------------------
local function levelUpEffect(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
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
	data.XP += math.floor(amount)
	local startLevel = data.Level
	local leveled = false
	while data.Level < Config.MaxLevel and data.XP >= Config.XPToNext(data.Level) do
		data.XP -= Config.XPToNext(data.Level)
		data.Level += 1
		leveled = true
	end
	if data.Level >= Config.MaxLevel then
		data.XP = math.min(data.XP, Config.XPToNext(data.Level))
	end
	PlayerData.Sync(player)
	if leveled then
		Remotes.Send(player, "¡Subes a nivel " .. data.Level .. "!", Color3.fromRGB(255, 225, 80))
		if startLevel < Config.Ability.UnlockLevel and data.Level >= Config.Ability.UnlockLevel then
			Remotes.Send(player, "Nueva habilidad: " .. Config.Ability.Name .. " (tecla E)", Color3.fromRGB(120, 220, 255))
		end
		changedEvent:Fire(player, "LevelUp")
		levelUpEffect(player)
	end
end

function PlayerData.AddGold(player: Player, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.Gold = math.max(0, data.Gold + math.floor(amount))
	PlayerData.Sync(player)
end

----------------------------------------------------------------------
-- Mochila
----------------------------------------------------------------------
function PlayerData.Count(player: Player, itemId: string): number
	local data = profiles[player]
	return data and (data.Inventory[itemId] or 0) or 0
end

-- Añade objetos. notify = false para no mostrar el aviso de "has conseguido..."
function PlayerData.AddItem(player: Player, itemId: string, amount: number, notify: boolean?)
	local data = profiles[player]
	local item = Items.Get(itemId)
	if not data or not item or amount <= 0 then
		return
	end
	data.Inventory[itemId] = (data.Inventory[itemId] or 0) + amount
	PlayerData.Sync(player)
	if notify ~= false then
		Remotes.Events.ItemGained:FireClient(player, itemId, amount)
	end
end

-- Quita objetos. Devuelve false si no había suficientes.
function PlayerData.RemoveItem(player: Player, itemId: string, amount: number): boolean
	local data = profiles[player]
	if not data or amount <= 0 then
		return false
	end
	local have = data.Inventory[itemId] or 0
	if have < amount then
		return false
	end
	if have == amount then
		data.Inventory[itemId] = nil
	else
		data.Inventory[itemId] = have - amount
	end
	PlayerData.Sync(player)
	return true
end

function PlayerData.HasMats(player: Player, mats: { [string]: number }): boolean
	for id, n in mats do
		if PlayerData.Count(player, id) < n then
			return false
		end
	end
	return true
end

function PlayerData.TakeMats(player: Player, mats: { [string]: number }): boolean
	if not PlayerData.HasMats(player, mats) then
		return false
	end
	for id, n in mats do
		PlayerData.RemoveItem(player, id, n)
	end
	return true
end

-- ¿Cuántas unidades de este objeto lleva puestas el jugador?
function PlayerData.EquippedCount(player: Player, itemId: string): number
	local data = profiles[player]
	if not data then
		return 0
	end
	local n = 0
	for _, id in data.Equipped do
		if id == itemId then
			n += 1
		end
	end
	return n
end

----------------------------------------------------------------------
-- Oficios
----------------------------------------------------------------------
function PlayerData.SkillLevel(player: Player, skill: string): number
	local data = profiles[player]
	if not data then
		return 1
	end
	return (Config.SkillLevel(data.Skills[skill] or 0))
end

function PlayerData.AddSkillXP(player: Player, skill: string, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	local before = Config.SkillLevel(data.Skills[skill] or 0)
	data.Skills[skill] = (data.Skills[skill] or 0) + amount
	local after = Config.SkillLevel(data.Skills[skill])
	PlayerData.Sync(player)
	if after > before then
		local name = skill
		for _, s in Config.Skills do
			if s.Id == skill then
				name = s.Icon .. " " .. s.Name
			end
		end
		Remotes.Send(player, string.format("¡%s sube a nivel %d!", name, after), Color3.fromRGB(140, 230, 255))
	end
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

local loading: { [Player]: boolean } = {}

function PlayerData.Load(player: Player)
	-- evita cargar dos veces al mismo jugador (PlayerAdded + lista inicial)
	if loading[player] or profiles[player] then
		return
	end
	loading[player] = true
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

	loading[player] = nil
	if not player.Parent then
		canSave[player] = nil
		return -- se fue mientras cargaba
	end

	profiles[player] = reconcile(migrate(data or defaultData()))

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
