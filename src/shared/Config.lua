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
	Cooldown = 2, -- segundos entre pociones / comidas
}

-- Esquiva (tecla Q): un salto rápido en el que no recibes daño
Config.Dodge = {
	Cooldown = 1.6,
	Invulnerable = 0.45,
	Power = 70,
}

----------------------------------------------------------------------
-- Tienda de Bruno (lo que vende). Los precios están en Items.lua (Price).
-- Bruno compra cualquier objeto por su precio de venta (Sell).
----------------------------------------------------------------------
Config.ShopStock = {
	"PocionMenor",
	"PocionMayor",
	"HuevoComun",
	"ArcoMadera",
	"VaraAprendiz",
	"EspadaCobre",
	"HachaCobre",
	"LanzaCobre",
	"MartilloCobre",
	"DagaCobre",
	"ArcoCobre",
	"BaculoCobre",
	"CascoCobre",
	"CorazaCobre",
	"CapuchaCobre",
	"TunicaCobre",
}

----------------------------------------------------------------------
-- Oficios: suben de nivel al usarlos
----------------------------------------------------------------------
Config.Skills = {
	{ Id = "Mineria", Name = "Minería", Icon = "⛏️" },
	{ Id = "Tala", Name = "Tala", Icon = "🪓" },
	{ Id = "Herboristeria", Name = "Herboristería", Icon = "🌿" },
	{ Id = "Pesca", Name = "Pesca", Icon = "🎣" },
	{ Id = "Herreria", Name = "Herrería", Icon = "🔨" },
	{ Id = "Cocina", Name = "Cocina", Icon = "🍳" },
	{ Id = "Alquimia", Name = "Alquimia", Icon = "⚗️" },
}
Config.SkillMaxLevel = 20

function Config.SkillXPToNext(level: number): number
	return math.floor(30 * level ^ 1.4)
end

-- Devuelve nivel, xp dentro del nivel y xp necesaria a partir de la xp total
function Config.SkillLevel(totalXP: number): (number, number, number)
	local level = 1
	local xp = totalXP
	while level < Config.SkillMaxLevel and xp >= Config.SkillXPToNext(level) do
		xp -= Config.SkillXPToNext(level)
		level += 1
	end
	return level, xp, Config.SkillXPToNext(level)
end

----------------------------------------------------------------------
-- Puntos de recolección del mapa (Gathering.lua los coloca)
-- Area = { centro, radio }. Hold = segundos manteniendo la tecla.
----------------------------------------------------------------------
Config.Nodes = {
	{ Id = "Roca", Name = "Roca", Action = "Picar", Skill = "Mineria", Level = 1, Drops = { { "Piedra", 1, 3 } }, Hold = 1.2, Respawn = 25, XP = 4, Count = 14, Area = { Vector3.new(200, 0, 0), 120 }, Look = "Roca" },
	{ Id = "VetaCobre", Name = "Veta de cobre", Action = "Picar", Skill = "Mineria", Level = 1, Drops = { { "MenaCobre", 1, 2 }, { "Piedra", 0, 1 } }, Hold = 1.6, Respawn = 35, XP = 8, Count = 10, Area = { Vector3.new(200, 0, 0), 120 }, Look = "Veta", Color = Color3.fromRGB(215, 120, 60) },
	{ Id = "VetaHierro", Name = "Veta de hierro", Action = "Picar", Skill = "Mineria", Level = 3, Drops = { { "MenaHierro", 1, 2 }, { "Piedra", 0, 1 } }, Hold = 2, Respawn = 45, XP = 15, Count = 10, Area = { Vector3.new(0, 0, -230), 110 }, Look = "Veta", Color = Color3.fromRGB(170, 175, 190) },
	{ Id = "VetaCristal", Name = "Cristal arcano", Action = "Picar", Skill = "Mineria", Level = 6, Drops = { { "Cristal", 1, 2 }, { "PolvoArcano", 0, 1 } }, Hold = 2.4, Respawn = 60, XP = 28, Count = 8, Area = { Vector3.new(-225, 0, 0), 100 }, Look = "Cristal", Color = Color3.fromRGB(110, 200, 255) },
	{ Id = "VetaObsidiana", Name = "Obsidiana", Action = "Picar", Skill = "Mineria", Level = 9, Drops = { { "Obsidiana", 1, 2 } }, Hold = 2.8, Respawn = 80, XP = 45, Count = 6, Area = { Vector3.new(-230, 0, -235), 48 }, Look = "Cristal", Color = Color3.fromRGB(90, 40, 140) },
	{ Id = "Roble", Name = "Roble", Action = "Talar", Skill = "Tala", Level = 1, Drops = { { "Madera", 2, 3 } }, Hold = 1.6, Respawn = 40, XP = 6, Count = 12, Area = { Vector3.new(200, 0, 0), 125 }, Look = "Arbol" },
	{ Id = "PinoViejo", Name = "Pino viejo", Action = "Talar", Skill = "Tala", Level = 3, Drops = { { "MaderaOscura", 1, 3 } }, Hold = 2, Respawn = 50, XP = 14, Count = 10, Area = { Vector3.new(0, 0, -230), 110 }, Look = "Pino" },
	{ Id = "Hierbas", Name = "Hierbas curativas", Action = "Recoger", Skill = "Herboristeria", Level = 1, Drops = { { "HierbaCurativa", 1, 3 } }, Hold = 0.8, Respawn = 30, XP = 5, Count = 16, Area = { Vector3.new(200, 0, 0), 125 }, Look = "Hierba", Color = Color3.fromRGB(90, 200, 90) },
	{ Id = "Arbusto", Name = "Arbusto de bayas", Action = "Recoger", Skill = "Herboristeria", Level = 1, Drops = { { "Bayas", 2, 4 } }, Hold = 0.8, Respawn = 30, XP = 5, Count = 14, Area = { Vector3.new(120, 0, -60), 160 }, Look = "Arbusto", Color = Color3.fromRGB(110, 60, 200) },
	{ Id = "Setas", Name = "Setas luminosas", Action = "Recoger", Skill = "Herboristeria", Level = 3, Drops = { { "SetaLuminosa", 1, 2 } }, Hold = 1, Respawn = 40, XP = 12, Count = 12, Area = { Vector3.new(0, 0, -230), 110 }, Look = "Seta", Color = Color3.fromRGB(110, 200, 255) },
	{ Id = "FlorArcana", Name = "Flor arcana", Action = "Recoger", Skill = "Herboristeria", Level = 6, Drops = { { "FlorArcana", 1, 2 } }, Hold = 1.2, Respawn = 60, XP = 25, Count = 8, Area = { Vector3.new(-225, 0, 0), 100 }, Look = "Flor", Color = Color3.fromRGB(255, 120, 220) },
}

----------------------------------------------------------------------
-- Pesca (en el muelle y la orilla del Lago Espejo)
-- Weight = probabilidad relativa; Level = nivel de pesca necesario
----------------------------------------------------------------------
Config.Fishing = {
	Spots = {
		Vector3.new(150, 0.6, -135),
		Vector3.new(120, 0, -150),
		Vector3.new(180, 0, -150),
		Vector3.new(150, 0, -205),
	},
	WaitMin = 2,
	WaitMax = 6,
	ReactTime = 1.3, -- segundos para pulsar cuando pica
	Catches = {
		{ Item = "PezComun", Weight = 60, Level = 1, XP = 6 },
		{ Item = "Trucha", Weight = 25, Level = 3, XP = 14 },
		{ Item = "PezDorado", Weight = 10, Level = 6, XP = 30 },
		{ Item = "PezLuna", Weight = 3, Level = 10, XP = 70 },
		{ Item = "FragmentoAurora", Weight = 0.5, Level = 12, XP = 120 },
	},
}

----------------------------------------------------------------------
-- Cofres del mapa: se abren con F, una vez cada X minutos por jugador
----------------------------------------------------------------------
Config.Chests = {
	{ Position = Vector3.new(330, 0, -20), Tier = 1, Gold = { 20, 40 } },
	{ Position = Vector3.new(240, 0, 120), Tier = 1, Gold = { 20, 40 } },
	{ Position = Vector3.new(-90, 0, -300), Tier = 2, Gold = { 50, 90 } },
	{ Position = Vector3.new(100, 0, -280), Tier = 2, Gold = { 50, 90 } },
	{ Position = Vector3.new(-300, 0, -60), Tier = 3, Gold = { 100, 180 } },
	{ Position = Vector3.new(-260, 0, 90), Tier = 3, Gold = { 100, 180 } },
	{ Position = Vector3.new(-230, 0, -270), Tier = 4, Gold = { 250, 400 } },
}
Config.ChestCooldown = 300 -- segundos

-- Botín posible de los cofres según su nivel: { objeto, probabilidad, mín, máx }
Config.ChestLoot = {
	[1] = { { "PocionMenor", 0.8, 1, 2 }, { "MenaCobre", 0.6, 2, 4 }, { "Bayas", 0.5, 2, 5 }, { "AnilloCobre", 0.08, 1, 1 }, { "HierbaCurativa", 0.5, 2, 4 } },
	[2] = { { "PocionMayor", 0.6, 1, 2 }, { "MenaHierro", 0.6, 2, 4 }, { "SetaLuminosa", 0.5, 1, 3 }, { "AnilloRapidez", 0.06, 1, 1 }, { "AmuletoRegeneracion", 0.06, 1, 1 } },
	[3] = { { "PocionMayor", 0.7, 1, 3 }, { "Cristal", 0.6, 1, 3 }, { "PolvoArcano", 0.5, 1, 3 }, { "AnilloCritico", 0.05, 1, 1 }, { "ElixirFuerza", 0.25, 1, 1 } },
	[4] = { { "PocionSuprema", 0.6, 1, 2 }, { "Obsidiana", 0.6, 2, 4 }, { "FragmentoAurora", 0.15, 1, 1 }, { "AmuletoGuardian", 0.05, 1, 1 }, { "ElixirSabio", 0.3, 1, 1 }, { "HuevoRaro", 0.1, 1, 1 } },
}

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
		Drops = { { "Gel", 0.7, 1, 2 }, { "HierbaCurativa", 0.15, 1, 1 } },
	},
	Jabali = {
		Name = "Jabalí",
		Where = "Pradera Esmeralda (al este)",
		Level = 2,
		Health = 70,
		Damage = 9,
		Speed = 13,
		AggroRange = 10,
		AttackRange = 4,
		AttackCooldown = 1.3,
		XP = 18,
		Gold = { 3, 7 },
		Respawn = 10,
		Height = 3,
		Drops = { { "CarneCruda", 0.75, 1, 2 }, { "Cuero", 0.6, 1, 2 } },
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
		Drops = { { "GelReal", 1, 1, 2 }, { "Gel", 1, 3, 5 }, { "CetroGelatinoso", 0.12, 1, 1 } },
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
		Drops = { { "PielLobo", 0.55, 1, 2 }, { "Colmillo", 0.35, 1, 1 }, { "CarneCruda", 0.5, 1, 2 }, { "ColmilloLunar", 0.012, 1, 1 }, { "AmuletoLunar", 0.01, 1, 1 } },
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
		Drops = { { "Hueso", 0.6, 1, 3 }, { "PolvoArcano", 0.3, 1, 2 }, { "ArcoEspectral", 0.015, 1, 1 } },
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
		Drops = { { "NucleoGolem", 1, 1, 1 }, { "Obsidiana", 1, 3, 6 }, { "FragmentoAurora", 0.5, 1, 2 }, { "Rompemontanas", 0.2, 1, 1 }, { "AnilloAurora", 0.15, 1, 1 }, { "PocionMayor", 1, 2, 3 }, { "MascotaGolem", 0.05, 1, 1 }, { "HuevoDragon", 0.12, 1, 1 } },
	},
}

-- Dónde aparecen los enemigos: tipo, centro del grupo, cantidad y radio
Config.Spawns = {
	{ Enemy = "Slime", Center = Vector3.new(190, 0, 10), Count = 10, Radius = 60 },
	{ Enemy = "Jabali", Center = Vector3.new(230, 0, 60), Count = 6, Radius = 55 },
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
Config.DataStoreName = "AventuraMMO_v1" -- no cambiar: se migran los datos antiguos
Config.AutosaveInterval = 90

----------------------------------------------------------------------
-- Logros: Counter = contador que se mira, Goal = cuánto hace falta.
-- Al conseguirlo das oro (y a veces un objeto) y desbloqueas un título.
----------------------------------------------------------------------
Config.Achievements = {
	{ Id = "Caza1", Name = "Primera sangre", Icon = "⚔️", Counter = "Kills", Goal = 25, Title = "Cazador", Gold = 100 },
	{ Id = "Caza2", Name = "Azote de monstruos", Icon = "💀", Counter = "Kills", Goal = 250, Title = "Azote de monstruos", Gold = 500 },
	{ Id = "Caza3", Name = "Leyenda viva", Icon = "👑", Counter = "Kills", Goal = 1000, Title = "Leyenda de Aurora", Gold = 2000, Item = "HuevoDragon" },
	{ Id = "Elite1", Name = "Brillo dorado", Icon = "⭐", Counter = "Elites", Goal = 5, Title = "Cazaélites", Gold = 300, Item = "HuevoRaro" },
	{ Id = "Jefe1", Name = "Matagolems", Icon = "🗿", Counter = "Jefes", Goal = 1, Title = "Matagolems", Gold = 500 },
	{ Id = "Jefe2", Name = "Rompepiedras", Icon = "🪨", Counter = "Jefes", Goal = 10, Title = "Rompepiedras", Gold = 1500, Item = "HuevoDragon" },
	{ Id = "Nivel5", Name = "Aventurero", Icon = "🎒", Counter = "Nivel", Goal = 5, Title = "Aventurero", Gold = 150 },
	{ Id = "Nivel10", Name = "Veterano", Icon = "🛡️", Counter = "Nivel", Goal = 10, Title = "Veterano", Gold = 600 },
	{ Id = "Nivel15", Name = "Héroe", Icon = "🌟", Counter = "Nivel", Goal = 15, Title = "Héroe de Aurora", Gold = 1500, Item = "HuevoRaro" },
	{ Id = "Craft1", Name = "Manos hábiles", Icon = "🔨", Counter = "Fabricados", Goal = 10, Title = "Artesano", Gold = 150 },
	{ Id = "Craft2", Name = "Maestro artesano", Icon = "⚒️", Counter = "Fabricados", Goal = 60, Title = "Maestro artesano", Gold = 800 },
	{ Id = "Mejora1", Name = "Al rojo vivo", Icon = "🔥", Counter = "Mejoras", Goal = 5, Title = "Herrero", Gold = 300 },
	{ Id = "Pesca1", Name = "Buen pulso", Icon = "🎣", Counter = "Peces", Goal = 20, Title = "Pescador", Gold = 200 },
	{ Id = "Recoger1", Name = "Manos a la obra", Icon = "⛏️", Counter = "Recogidos", Goal = 100, Title = "Recolector", Gold = 200 },
	{ Id = "Cofre1", Name = "Buscatesoros", Icon = "💰", Counter = "Cofres", Goal = 10, Title = "Buscatesoros", Gold = 300 },
	{ Id = "Estrella1", Name = "Polvo de estrellas", Icon = "🌠", Counter = "Estrellas", Goal = 3, Title = "Cazaestrellas", Gold = 300, Item = "HuevoRaro" },
	{ Id = "Mascota1", Name = "Domador", Icon = "🐾", Counter = "Mascotas", Goal = 5, Title = "Domador", Gold = 300 },
	{ Id = "Grupo1", Name = "Buen compañero", Icon = "🤝", Counter = "Grupos", Goal = 1, Title = "Compañero fiel", Gold = 100 },
	{ Id = "Diario1", Name = "Siempre vuelvo", Icon = "📅", Counter = "Dias", Goal = 7, Title = "Incansable", Gold = 500, Item = "HuevoRaro" },
}

-- Recompensa diaria según los días seguidos que entras (se repite cada 7)
Config.DailyRewards = {
	{ Gold = 100 },
	{ Gold = 150, Item = "PocionMayor", Amount = 2 },
	{ Gold = 200, Item = "HuevoComun", Amount = 1 },
	{ Gold = 250, Item = "ElixirFuerza", Amount = 1 },
	{ Gold = 300, Item = "PocionMayor", Amount = 3 },
	{ Gold = 400, Item = "BanqueteDorado", Amount = 1 },
	{ Gold = 600, Item = "HuevoRaro", Amount = 1 },
}

-- Enemigos élite: más grandes, dorados, más fuertes y con mejor botín
Config.Elite = { Chance = 0.06, Health = 3, Damage = 1.5, Rewards = 3, EggChance = 0.25 }

-- Evento: lluvia de estrellas
Config.StarEvent = { First = 180, Every = 420, Duration = 180, Zones = { "Pradera", "Bosque", "Ruinas" } }

-- Grupos
Config.Party = { MaxSize = 5, ShareRange = 120, BonusPerMember = 0.1 }

return Config
