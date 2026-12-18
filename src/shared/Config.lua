-- Config: todos los datos del juego en un solo sitio.
-- Cambia los números aquí para equilibrar el juego (daño, precios, XP...).

local Config = {}

----------------------------------------------------------------------
-- Progresión del jugador
----------------------------------------------------------------------
Config.MaxLevel = 30
Config.BaseHealth = 100
Config.HealthPerLevel = 20
Config.DamagePerLevel = 2
Config.StartingGold = 20
Config.StartingPotions = 3

-- XP necesaria para pasar del nivel `level` al siguiente
function Config.XPToNext(level: number): number
	return math.floor(50 * level ^ 1.5)
end

function Config.MaxHealthFor(level: number): number
	return Config.BaseHealth + Config.HealthPerLevel * (level - 1)
end

----------------------------------------------------------------------
-- Combate
----------------------------------------------------------------------
Config.AttackCooldown = 0.45 -- segundos entre golpes de espada
Config.AttackRange = 9 -- distancia de alcance de la espada
Config.CritChance = 0.1
Config.CritMultiplier = 2

Config.Ability = {
	Name = "Golpe giratorio",
	UnlockLevel = 3,
	Cooldown = 6,
	Radius = 14,
	DamageMultiplier = 1.8,
}

Config.Potion = {
	Heal = 60,
	Cooldown = 2,
}

----------------------------------------------------------------------
-- Objetos de la tienda
----------------------------------------------------------------------
-- Kind: "Weapon" (daño), "Armor" (defensa, reduce el daño recibido), "Potion"
Config.Items = {
	{ Id = "EspadaMadera", Name = "Espada de madera", Kind = "Weapon", Damage = 10, Price = 0, Level = 1, Color = Color3.fromRGB(150, 100, 60) },
	{ Id = "EspadaHierro", Name = "Espada de hierro", Kind = "Weapon", Damage = 20, Price = 100, Level = 3, Color = Color3.fromRGB(200, 200, 210) },
	{ Id = "EspadaCristal", Name = "Espada de cristal", Kind = "Weapon", Damage = 35, Price = 350, Level = 6, Color = Color3.fromRGB(120, 220, 255) },
	{ Id = "EspadaDragon", Name = "Espada del Dragón", Kind = "Weapon", Damage = 60, Price = 1000, Level = 10, Color = Color3.fromRGB(255, 80, 40) },
	{ Id = "ArmaduraCuero", Name = "Armadura de cuero", Kind = "Armor", Defense = 3, Price = 80, Level = 2, Color = Color3.fromRGB(120, 80, 50) },
	{ Id = "ArmaduraHierro", Name = "Armadura de hierro", Kind = "Armor", Defense = 8, Price = 300, Level = 5, Color = Color3.fromRGB(160, 160, 170) },
	{ Id = "ArmaduraMithril", Name = "Armadura de mithril", Kind = "Armor", Defense = 15, Price = 900, Level = 9, Color = Color3.fromRGB(180, 240, 255) },
	{ Id = "Pocion", Name = "Poción de vida", Kind = "Potion", Price = 15, Level = 1, Color = Color3.fromRGB(230, 50, 80) },
}

function Config.GetItem(id: string)
	for _, item in Config.Items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

----------------------------------------------------------------------
-- Zonas del mapa (centro y radio). El cliente las usa para mostrar
-- el nombre de la zona al entrar.
----------------------------------------------------------------------
Config.Zones = {
	{ Id = "Villa", Name = "Villa Aurora", Sub = "Zona segura", Center = Vector3.new(0, 0, 0), Radius = 60, Safe = true },
	{ Id = "Pradera", Name = "Pradera Esmeralda", Sub = "Nivel 1-3", Center = Vector3.new(200, 0, 0), Radius = 95 },
	{ Id = "Bosque", Name = "Bosque Sombrío", Sub = "Nivel 4-6", Center = Vector3.new(0, 0, -220), Radius = 100 },
	{ Id = "Ruinas", Name = "Ruinas Olvidadas", Sub = "Nivel 7-9", Center = Vector3.new(-220, 0, 0), Radius = 95 },
	{ Id = "Arena", Name = "Guarida del Golem", Sub = "¡Jefe! Nivel 12", Center = Vector3.new(-230, 0, -230), Radius = 55 },
}

Config.SafeZone = Config.Zones[1]

----------------------------------------------------------------------
-- Enemigos
----------------------------------------------------------------------
Config.Enemies = {
	Slime = {
		Name = "Slime",
		Where = "Pradera Esmeralda (al este)",
		Level = 1,
		Health = 40,
		Damage = 6,
		Speed = 9,
		AggroRange = 18,
		AttackRange = 4,
		AttackCooldown = 1.4,
		XP = 12,
		Gold = { 3, 6 },
		Respawn = 8,
		Height = 3,
	},
	SlimeRey = {
		Name = "Slime Rey",
		Where = "Pradera Esmeralda (al este)",
		Level = 3,
		Health = 160,
		Damage = 12,
		Speed = 8,
		AggroRange = 22,
		AttackRange = 6,
		AttackCooldown = 1.6,
		XP = 45,
		Gold = { 15, 25 },
		Respawn = 30,
		Height = 6,
	},
	Lobo = {
		Name = "Lobo sombrío",
		Where = "Bosque Sombrío (al norte)",
		Level = 5,
		Health = 120,
		Damage = 14,
		Speed = 17,
		AggroRange = 34,
		AttackRange = 5,
		AttackCooldown = 1.1,
		XP = 35,
		Gold = { 8, 14 },
		Respawn = 10,
		Height = 3,
	},
	Esqueleto = {
		Name = "Esqueleto",
		Where = "Ruinas Olvidadas (al oeste)",
		Level = 8,
		Health = 260,
		Damage = 24,
		Speed = 13,
		AggroRange = 32,
		AttackRange = 5,
		AttackCooldown = 1.3,
		XP = 70,
		Gold = { 18, 30 },
		Respawn = 12,
		Height = 5,
	},
	Golem = {
		Name = "Golem Antiguo",
		Where = "Guarida del Golem (noroeste)",
		Level = 12,
		Health = 3000,
		Damage = 45,
		Speed = 10,
		AggroRange = 45,
		AttackRange = 11,
		AttackCooldown = 2.2,
		XP = 900,
		Gold = { 400, 600 },
		Respawn = 90,
		Height = 14,
		Boss = true,
	},
}

-- Dónde aparecen los enemigos: tipo, centro del grupo, cantidad y radio
Config.Spawns = {
	{ Enemy = "Slime", Center = Vector3.new(190, 0, 10), Count = 10, Radius = 60 },
	{ Enemy = "SlimeRey", Center = Vector3.new(250, 0, -20), Count = 1, Radius = 8 },
	{ Enemy = "Lobo", Center = Vector3.new(0, 0, -230), Count = 8, Radius = 65 },
	{ Enemy = "Esqueleto", Center = Vector3.new(-220, 0, 15), Count = 8, Radius = 60 },
	{ Enemy = "Golem", Center = Vector3.new(-230, 0, -235), Count = 1, Radius = 1 },
}

----------------------------------------------------------------------
-- Misiones (se hacen en orden; las da la Capitana Elara en la villa)
----------------------------------------------------------------------
Config.Quests = {
	{
		Name = "Limpieza de la pradera",
		Intro = "¡Bienvenido, aventurero! Los slimes están invadiendo la Pradera Esmeralda, al este. Derrota 5 y vuelve.",
		Target = "Slime",
		Count = 5,
		XP = 60,
		Gold = 30,
	},
	{
		Name = "El rey de los slimes",
		Intro = "Dicen que un Slime Rey gobierna la pradera. Es grande y pega fuerte. ¡Acaba con él!",
		Target = "SlimeRey",
		Count = 1,
		XP = 120,
		Gold = 60,
	},
	{
		Name = "Aullidos en el bosque",
		Intro = "Los lobos del Bosque Sombrío, al norte, atacan a los viajeros. Derrota 6. Te recomiendo comprar mejor equipo a Bruno.",
		Target = "Lobo",
		Count = 6,
		XP = 250,
		Gold = 100,
	},
	{
		Name = "Huesos inquietos",
		Intro = "En las Ruinas Olvidadas, al oeste, los esqueletos han despertado. Derrota 8.",
		Target = "Esqueleto",
		Count = 8,
		XP = 500,
		Gold = 200,
	},
	{
		Name = "El Golem Antiguo",
		Intro = "El origen de todo es el Golem Antiguo, en su guarida al noroeste de las ruinas. Ve con amigos si puedes... ¡y muchas pociones!",
		Target = "Golem",
		Count = 1,
		XP = 1500,
		Gold = 800,
	},
}

-- Al terminar todas, la capitana da cacerías que se repiten
Config.RepeatQuests = {
	{ Name = "Cacería de lobos", Target = "Lobo", Count = 10, XP = 400, Gold = 150 },
	{ Name = "Cacería de esqueletos", Target = "Esqueleto", Count = 10, XP = 800, Gold = 250 },
	{ Name = "Revancha contra el Golem", Target = "Golem", Count = 1, XP = 1500, Gold = 800 },
}

-- Devuelve la misión que corresponde a un índice (1..N normales, luego se repiten)
function Config.GetQuest(index: number)
	if index <= #Config.Quests then
		return Config.Quests[index]
	end
	local r = (index - #Config.Quests - 1) % #Config.RepeatQuests + 1
	return Config.RepeatQuests[r]
end

----------------------------------------------------------------------
-- Guardado
----------------------------------------------------------------------
Config.DataStoreName = "AventuraMMO_v1"
Config.AutosaveInterval = 90

return Config
