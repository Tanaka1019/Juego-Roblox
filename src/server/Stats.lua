-- Stats: calcula las estadísticas finales del jugador sumando nivel,
-- equipo (con sus mejoras), accesorios y mejoras temporales (comida y
-- elixires). También aplica la vida máxima, la velocidad y la regeneración.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Stats = {}

export type PlayerStats = {
	Damage: number, -- daño base del arma (ya con nivel y mejoras)
	DamageMult: number, -- multiplicador (anillos, comida...)
	Defense: number,
	MaxHealth: number,
	Speed: number, -- velocidad extra al andar
	Crit: number, -- probabilidad 0..1
	Regen: number, -- vida por segundo
	XP: number, -- bonus de experiencia (0.2 = +20 %)
	Gold: number, -- bonus de oro
	WeaponType: string,
	Weapon: any,
}

-- buffs[player][stat] = { Amount, Expires (hora del servidor), Name }
local buffs: { [Player]: { [string]: any } } = {}
local invulnerableUntil: { [Player]: number } = {}

local function syncBuffs(player: Player)
	local list = {}
	for stat, b in buffs[player] or {} do
		list[stat] = { a = b.Amount, t = b.Expires, n = b.Name }
	end
	player:SetAttribute("Buffs", HttpService:JSONEncode(list))
end

function Stats.Get(player: Player): PlayerStats
	local data = PlayerData.Get(player)
	local s: PlayerStats = {
		Damage = 5,
		DamageMult = 1,
		Defense = 0,
		MaxHealth = Config.BaseHealth,
		Speed = 0,
		Crit = Config.CritChance,
		Regen = 0,
		XP = 0,
		Gold = 0,
		WeaponType = "Espada",
		Weapon = nil,
	}
	if not data then
		return s
	end
	s.MaxHealth = Config.MaxHealthFor(data.Level)

	local function addBonus(bonus: { [string]: number }?)
		if not bonus then
			return
		end
		for stat, amount in bonus do
			if stat == "Damage" then
				s.DamageMult += amount
			elseif stat == "Defense" then
				s.Defense += amount
			elseif stat == "MaxHealth" then
				s.MaxHealth += amount
			elseif stat == "Speed" then
				s.Speed += amount
			elseif stat == "Crit" then
				s.Crit += amount
			elseif stat == "Regen" then
				s.Regen += amount
			elseif stat == "XP" then
				s.XP += amount
			elseif stat == "Gold" then
				s.Gold += amount
			end
		end
	end

	for slot, id in data.Equipped do
		local item = Items.Get(id)
		if item then
			local up = data.Upgrades[id] or 0
			if slot == "Weapon" then
				local wt = Items.WeaponTypes[item.WeaponType]
				s.Weapon = item
				s.WeaponType = item.WeaponType
				s.Damage = item.Damage * (1 + up * Items.UpgradeBonus) + (data.Level - 1) * Config.DamagePerLevel
				s.Crit += (item.BonusCrit or 0) + (wt.Crit or 0)
			elseif item.Defense then
				s.Defense += item.Defense * (1 + up * Items.UpgradeBonus)
			end
			addBonus(item.Bonus)
		end
	end

	local now = workspace:GetServerTimeNow()
	for stat, b in buffs[player] or {} do
		if b.Expires > now then
			addBonus({ [stat] = b.Amount })
		end
	end
	s.Defense = math.floor(s.Defense)
	s.Crit = math.min(s.Crit, 0.75)
	return s
end

-- Aplica vida máxima y velocidad al personaje y manda las stats a la UI
function Stats.Apply(player: Player, healFull: boolean?)
	local s = Stats.Get(player)
	player:SetAttribute(
		"Stats",
		HttpService:JSONEncode({
			Damage = math.floor(s.Damage * s.DamageMult),
			Defense = s.Defense,
			MaxHealth = s.MaxHealth,
			Speed = s.Speed,
			Crit = s.Crit,
			Regen = s.Regen,
			XP = s.XP,
			Gold = s.Gold,
		})
	)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local ratio = humanoid.MaxHealth > 0 and humanoid.Health / humanoid.MaxHealth or 1
	humanoid.MaxHealth = s.MaxHealth
	if healFull then
		humanoid.Health = s.MaxHealth
	elseif humanoid.Health > 0 then
		humanoid.Health = math.min(s.MaxHealth, ratio * s.MaxHealth)
	end
	humanoid.WalkSpeed = 16 + s.Speed
end

function Stats.AddBuff(player: Player, stat: string, amount: number, duration: number, name: string)
	buffs[player] = buffs[player] or {}
	local now = workspace:GetServerTimeNow()
	local current = buffs[player][stat]
	-- si ya tenía una mejora igual o mayor, solo se alarga el tiempo
	if current and current.Expires > now and current.Amount > amount then
		current.Expires = math.max(current.Expires, now + duration)
	else
		buffs[player][stat] = { Amount = amount, Expires = now + duration, Name = name }
	end
	syncBuffs(player)
	Stats.Apply(player)
end

----------------------------------------------------------------------
-- Invulnerabilidad (esquiva)
----------------------------------------------------------------------
function Stats.SetInvulnerable(player: Player, seconds: number)
	invulnerableUntil[player] = os.clock() + seconds
end

function Stats.IsInvulnerable(player: Player): boolean
	return (invulnerableUntil[player] or 0) > os.clock()
end

-- Daño recibido después de restar la defensa
function Stats.ReduceDamage(player: Player, amount: number): number
	local s = Stats.Get(player)
	-- la defensa resta daño, pero siempre entra al menos un 15 %
	return math.max(math.floor(amount * 0.15), math.floor(amount - s.Defense), 1)
end

function Stats.Start()
	PlayerData.Changed:Connect(function(player, reason)
		Stats.Apply(player, reason == "LevelUp")
	end)

	-- Regeneración y caducidad de mejoras, una vez por segundo
	task.spawn(function()
		while true do
			task.wait(1)
			local now = workspace:GetServerTimeNow()
			for _, player in Players:GetPlayers() do
				local list = buffs[player]
				if list then
					local expired = false
					for stat, b in list do
						if b.Expires <= now then
							list[stat] = nil
							expired = true
							Remotes.Send(player, "Se acabó: " .. b.Name, Color3.fromRGB(190, 190, 200))
						end
					end
					if expired then
						syncBuffs(player)
						Stats.Apply(player)
					end
				end
				local s = Stats.Get(player)
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 and s.Regen > 0 then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + s.Regen)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		buffs[player] = nil
		invulnerableUntil[player] = nil
	end)
end

return Stats
