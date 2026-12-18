-- Items: el catálogo de TODOS los objetos del juego y sus recetas.
-- Armas, armaduras, accesorios, materiales, comida y pociones.
-- Las armas y armaduras normales se generan por "tipo × nivel de material"
-- para que haya muchísimas sin escribirlas una a una.

local Items = {}

----------------------------------------------------------------------
-- Rarezas
----------------------------------------------------------------------
Items.Rarities = {
	Comun = { Name = "Común", Color = Color3.fromRGB(205, 205, 210), Order = 1, Sell = 2 },
	PocoComun = { Name = "Poco común", Color = Color3.fromRGB(100, 225, 100), Order = 2, Sell = 6 },
	Raro = { Name = "Raro", Color = Color3.fromRGB(80, 165, 255), Order = 3, Sell = 16 },
	Epico = { Name = "Épico", Color = Color3.fromRGB(195, 100, 255), Order = 4, Sell = 40 },
	Legendario = { Name = "Legendario", Color = Color3.fromRGB(255, 175, 40), Order = 5, Sell = 120 },
}

-- Categorías (para la mochila)
Items.Categories = {
	Weapon = { Name = "Arma", Tab = "Equipo" },
	Head = { Name = "Cabeza", Tab = "Equipo" },
	Body = { Name = "Cuerpo", Tab = "Equipo" },
	Ring = { Name = "Anillo", Tab = "Equipo" },
	Amulet = { Name = "Amuleto", Tab = "Equipo" },
	Material = { Name = "Material", Tab = "Materiales" },
	Food = { Name = "Comida", Tab = "Consumibles" },
	Potion = { Name = "Poción", Tab = "Consumibles" },
	Pet = { Name = "Mascota", Tab = "Equipo" },
	Egg = { Name = "Huevo", Tab = "Consumibles" },
}

-- Ranuras de equipo
Items.Slots = { "Weapon", "Head", "Body", "Ring", "Amulet", "Pet" }
Items.SlotNames = { Weapon = "Arma", Head = "Cabeza", Body = "Cuerpo", Ring = "Anillo", Amulet = "Amuleto", Pet = "Mascota" }

-- Nombres de las mejoras temporales (comida, elixires) y de los bonus del equipo
Items.StatNames = {
	Damage = "Daño",
	Defense = "Defensa",
	Regen = "Regeneración",
	Speed = "Velocidad",
	MaxHealth = "Vida máxima",
	XP = "Experiencia",
	Crit = "Crítico",
	Gold = "Oro extra",
}

-- Cómo se muestra cada bonus: "pct" = porcentaje (0.1 → +10 %)
Items.StatFormat = {
	Damage = "pct",
	XP = "pct",
	Crit = "pct",
	Gold = "pct",
	Defense = "flat",
	Regen = "persec",
	Speed = "flat",
	MaxHealth = "flat",
}

----------------------------------------------------------------------
-- Tipos de arma: cómo se comporta cada uno en combate
----------------------------------------------------------------------
-- Combos: golpes seguidos de cada arma, segundos de margen entre golpes y
-- multiplicador de daño del último golpe del combo
Items.ComboLength = { Espada = 4, Hacha = 3, Martillo = 3, Lanza = 3, Daga = 3, Arco = 1, Baculo = 2 }
Items.ComboWindow = 0.75
Items.ComboFinisher = 1.5

Items.WeaponTypes = {
	Espada = { Name = "Espada", Icon = "⚔️", Cooldown = 0.45, Range = 9, Arc = 0.1, Targets = 3, Mult = 1.0, Anim = "Slash", Desc = "Equilibrada. Golpea a varios enemigos delante de ti." },
	Hacha = { Name = "Hacha", Icon = "🪓", Cooldown = 0.75, Range = 9, Arc = 0.0, Targets = 4, Mult = 1.45, Anim = "Slash", Desc = "Lenta pero fuerte. Barre todo lo que tienes delante." },
	Lanza = { Name = "Lanza", Icon = "🔱", Cooldown = 0.55, Range = 13, Arc = 0.6, Targets = 3, Mult = 1.1, Anim = "Lunge", Desc = "Mucho alcance en línea recta." },
	Martillo = { Name = "Martillo", Icon = "🔨", Cooldown = 1.05, Range = 10, Arc = -1, Targets = 8, Mult = 2.0, Anim = "Slash", Shake = true, Desc = "Muy lento. Golpea a TODOS a tu alrededor." },
	Daga = { Name = "Daga", Icon = "🗡️", Cooldown = 0.28, Range = 7, Arc = 0.3, Targets = 1, Mult = 0.62, Crit = 0.15, Anim = "Slash", Desc = "Rapidísima y con más críticos. Un enemigo a la vez." },
	Arco = { Name = "Arco", Icon = "🏹", Cooldown = 0.65, Range = 80, Arc = 0.55, Targets = 1, Mult = 0.95, Projectile = "Flecha", Anim = "Slash", Desc = "Dispara flechas al enemigo que tengas delante." },
	Baculo = { Name = "Báculo", Icon = "🔮", Cooldown = 0.85, Range = 60, Arc = 0.5, Targets = 6, Mult = 1.15, Projectile = "Orbe", Splash = 7, Anim = "Slash", Desc = "Lanza orbes mágicos que explotan y dañan en área." },
}

Items.WeaponTypeOrder = { "Espada", "Hacha", "Lanza", "Martillo", "Daga", "Arco", "Baculo" }

-- Habilidad especial (tecla E) de cada tipo de arma
Items.Abilities = {
	Espada = { Name = "Golpe giratorio", Icon = "🌀", Cooldown = 6, Desc = "Giras con la espada y dañas a todos a tu alrededor." },
	Hacha = { Name = "Tajo devastador", Icon = "💥", Cooldown = 7, Desc = "Un tajo enorme que arrasa todo lo que tienes delante." },
	Lanza = { Name = "Embestida", Icon = "⚡", Cooldown = 6, Desc = "Te lanzas hacia delante atravesando a los enemigos." },
	Martillo = { Name = "Terremoto", Icon = "🌋", Cooldown = 9, Desc = "Golpeas el suelo: daño en área y los enemigos quedan aturdidos." },
	Daga = { Name = "Danza de sombras", Icon = "🌑", Cooldown = 7, Desc = "Apareces tras el enemigo y le das cinco puñaladas críticas." },
	Arco = { Name = "Lluvia de flechas", Icon = "🏹", Cooldown = 8, Desc = "Cae una lluvia de flechas sobre los enemigos." },
	Baculo = { Name = "Meteoro", Icon = "☄️", Cooldown = 10, Desc = "Invocas un meteoro que explota en una zona enorme." },
}

----------------------------------------------------------------------
-- Niveles de material para las armas y armaduras generadas
----------------------------------------------------------------------
Items.Tiers = {
	{ Key = "Cobre", Adj = "de cobre", Level = 2, Rarity = "Comun", Mult = 1.3, Color = Color3.fromRGB(200, 125, 70), Material = Enum.Material.Metal, Gold = 25, Skill = 1, Mats = { MenaCobre = 3, Madera = 2 } },
	{ Key = "Hierro", Adj = "de hierro", Level = 5, Rarity = "PocoComun", Mult = 2.1, Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal, Gold = 80, Skill = 3, Mats = { MenaHierro = 4, MaderaOscura = 2, PielLobo = 1 } },
	{ Key = "Cristal", Adj = "de cristal", Level = 8, Rarity = "Raro", Mult = 3.2, Color = Color3.fromRGB(120, 220, 255), Material = Enum.Material.Neon, Gold = 200, Skill = 6, Mats = { Cristal = 4, MenaHierro = 3, PolvoArcano = 2 } },
	{ Key = "Obsidiana", Adj = "de obsidiana", Level = 11, Rarity = "Epico", Mult = 4.6, Color = Color3.fromRGB(120, 60, 200), Material = Enum.Material.Glass, Gold = 450, Skill = 9, Mats = { Obsidiana = 5, Cristal = 3, Hueso = 4 } },
	{ Key = "Aurora", Adj = "de aurora", Level = 14, Rarity = "Legendario", Mult = 6.5, Color = Color3.fromRGB(120, 255, 210), Material = Enum.Material.Neon, Gold = 1000, Skill = 12, Mats = { FragmentoAurora = 2, NucleoGolem = 1, Obsidiana = 4 } },
}

-- Material extra que necesita cada tipo de arma (además del de su nivel)
local TYPE_EXTRA = {
	Espada = {},
	Hacha = { Madera = 2 },
	Lanza = { Madera = 3 },
	Martillo = { Piedra = 4 },
	Daga = { Gel = 2 },
	Arco = { Madera = 3, Cuero = 1 },
	Baculo = { SetaLuminosa = 2 },
}

-- Armaduras ligeras (tela y cuero): menos defensa pero dan crítico / velocidad
local LIGHT_TIERS = {
	{ Adj = "de cuero", Color = Color3.fromRGB(140, 95, 60), Mats = { Cuero = 3 } },
	{ Adj = "de lobo", Color = Color3.fromRGB(85, 85, 100), Mats = { PielLobo = 3, Cuero = 2 } },
	{ Adj = "arcana", Color = Color3.fromRGB(140, 90, 220), Mats = { PolvoArcano = 3, PielLobo = 2, FlorArcana = 1 } },
	{ Adj = "de sombra", Color = Color3.fromRGB(45, 35, 60), Mats = { Obsidiana = 2, PolvoArcano = 4, Hueso = 3 } },
	{ Adj = "celestial", Color = Color3.fromRGB(240, 240, 255), Mats = { FragmentoAurora = 2, NucleoGolem = 1, FlorArcana = 3 } },
}

----------------------------------------------------------------------
-- Lista de objetos (se rellena abajo)
----------------------------------------------------------------------
Items.List = {} :: { any }
Items.ById = {} :: { [string]: any }
Items.Recipes = {} :: { any }

local function add(item)
	assert(not Items.ById[item.Id], "Objeto repetido: " .. item.Id)
	item.Rarity = item.Rarity or "Comun"
	item.Level = item.Level or 1
	if not item.Sell then
		local base = Items.Rarities[item.Rarity].Sell
		if item.Category == "Material" or item.Category == "Food" or item.Category == "Potion" then
			item.Sell = base
		else
			item.Sell = base * 6
		end
	end
	table.insert(Items.List, item)
	Items.ById[item.Id] = item
	return item
end

local function recipe(station: string, result: string, mats: { [string]: number }, opts: any?)
	opts = opts or {}
	table.insert(Items.Recipes, {
		Id = result,
		Station = station, -- "Forja", "Cocina" o "Alquimia"
		Result = result,
		Amount = opts.Amount or 1,
		Mats = mats,
		Gold = opts.Gold or 0,
		Skill = opts.Skill or 1, -- nivel de oficio necesario
		Level = opts.Level or 1, -- nivel de jugador necesario
		XP = opts.XP or 10, -- experiencia de oficio que da
	})
end

local function merge(a: { [string]: number }, b: { [string]: number }): { [string]: number }
	local out = {}
	for k, v in a do
		out[k] = v
	end
	for k, v in b do
		out[k] = (out[k] or 0) + v
	end
	return out
end

----------------------------------------------------------------------
-- MATERIALES
----------------------------------------------------------------------
for _, m in {
	{ "Madera", "Madera", "🌳", "Comun", "Se consigue talando árboles en la pradera." },
	{ "MaderaOscura", "Madera oscura", "🌳", "PocoComun", "Se consigue talando pinos del Bosque Sombrío." },
	{ "Piedra", "Piedra", "🧱", "Comun", "Sale al picar cualquier roca." },
	{ "MenaCobre", "Mena de cobre", "🟠", "Comun", "Vetas naranjas de la pradera." },
	{ "MenaHierro", "Mena de hierro", "⚙️", "PocoComun", "Vetas grises del Bosque Sombrío." },
	{ "Cristal", "Cristal", "💎", "Raro", "Cristales azules de las Ruinas Olvidadas." },
	{ "Obsidiana", "Obsidiana", "🟣", "Epico", "Roca volcánica de la Guarida del Golem." },
	{ "Gel", "Gel de slime", "🟢", "Comun", "Lo sueltan los slimes." },
	{ "GelReal", "Gel real", "👑", "Raro", "Lo suelta el Slime Rey." },
	{ "Cuero", "Cuero", "🟫", "Comun", "Lo sueltan los jabalíes." },
	{ "PielLobo", "Piel de lobo", "🐺", "PocoComun", "La sueltan los lobos sombríos." },
	{ "Colmillo", "Colmillo", "🦷", "PocoComun", "Lo sueltan los lobos sombríos." },
	{ "Hueso", "Hueso", "🦴", "PocoComun", "Lo sueltan los esqueletos." },
	{ "PolvoArcano", "Polvo arcano", "✨", "Raro", "Lo sueltan los esqueletos y los cristales." },
	{ "NucleoGolem", "Núcleo de golem", "🔥", "Legendario", "El corazón del Golem Antiguo." },
	{ "FragmentoAurora", "Fragmento de aurora", "🌈", "Legendario", "Muy raro. Del Golem y de cofres especiales." },
	{ "HierbaCurativa", "Hierba curativa", "🌿", "Comun", "Crece en la pradera." },
	{ "SetaLuminosa", "Seta luminosa", "🍄", "PocoComun", "Brilla en el Bosque Sombrío." },
	{ "FlorArcana", "Flor arcana", "🌸", "Raro", "Florece entre las ruinas." },
} do
	add({ Id = m[1], Name = m[2], Icon = m[3], Rarity = m[4], Category = "Material", Desc = m[5] })
end

----------------------------------------------------------------------
-- COMIDA (se cocina en la hoguera de la villa)
----------------------------------------------------------------------
-- Ingredientes que también se pueden comer crudos
add({ Id = "Bayas", Name = "Bayas", Icon = "🍇", Category = "Food", Heal = 8, Desc = "Se recogen de los arbustos. Se pueden comer o cocinar." })
add({ Id = "CarneCruda", Name = "Carne cruda", Icon = "🥩", Category = "Food", Heal = 5, Desc = "Mejor cocinarla en la hoguera." })
add({ Id = "PezComun", Name = "Pez común", Icon = "🐟", Category = "Food", Heal = 6, Desc = "Se pesca en el lago." })
add({ Id = "Trucha", Name = "Trucha", Icon = "🐟", Rarity = "PocoComun", Category = "Food", Heal = 10, Desc = "Un pez más difícil de pescar." })
add({ Id = "PezDorado", Name = "Pez dorado", Icon = "🐠", Rarity = "Raro", Category = "Food", Heal = 15, Desc = "Brilla como el oro." })
add({ Id = "PezLuna", Name = "Pez luna", Icon = "🌙", Rarity = "Epico", Category = "Food", Heal = 25, Desc = "Una leyenda del lago." })

local function food(id, name, icon, rarity, heal, buff, mats, skill, desc)
	add({ Id = id, Name = name, Icon = icon, Rarity = rarity, Category = "Food", Heal = heal, Buff = buff, Desc = desc })
	recipe("Cocina", id, mats, { Skill = skill, XP = 8 + skill * 4 })
end
food("BayasAsadas", "Bayas asadas", "🍡", "Comun", 25, { Stat = "Speed", Amount = 2, Duration = 90 }, { Bayas = 3 }, 1, "Dulces y calentitas.")
food("CarneAsada", "Carne asada", "🍖", "Comun", 40, { Stat = "Regen", Amount = 2, Duration = 90 }, { CarneCruda = 1 }, 1, "Clásica comida de aventurero.")
food("PescadoBrasa", "Pescado a la brasa", "🍢", "Comun", 40, { Stat = "Defense", Amount = 3, Duration = 120 }, { PezComun = 1 }, 1, "Huele de maravilla.")
food("TartaBayas", "Tarta de bayas", "🥧", "PocoComun", 50, { Stat = "Speed", Amount = 5, Duration = 150 }, { Bayas = 5, HierbaCurativa = 1 }, 3, "Te hace sentir ligero.")
food("Estofado", "Estofado del bosque", "🍲", "PocoComun", 80, { Stat = "MaxHealth", Amount = 50, Duration = 240 }, { CarneCruda = 2, SetaLuminosa = 1, HierbaCurativa = 1 }, 4, "Contundente. Más vida máxima.")
food("TruchaHierbas", "Trucha a las hierbas", "🐡", "Raro", 90, { Stat = "Damage", Amount = 0.15, Duration = 180 }, { Trucha = 1, HierbaCurativa = 2 }, 5, "Da fuerza para luchar.")
food("BrochetaLobo", "Brocheta de lobo", "🍗", "Raro", 100, { Stat = "Crit", Amount = 0.08, Duration = 180 }, { CarneCruda = 2, Colmillo = 1, Bayas = 2 }, 6, "Picante. Más golpes críticos.")
food("BanqueteDorado", "Banquete dorado", "🍱", "Epico", 160, { Stat = "XP", Amount = 0.3, Duration = 300 }, { PezDorado = 1, CarneCruda = 2, Bayas = 3 }, 8, "Comer bien hace aprender más.")
food("SopaLunar", "Sopa lunar", "🥣", "Legendario", 250, { Stat = "Crit", Amount = 0.18, Duration = 300 }, { PezLuna = 1, FlorArcana = 1, SetaLuminosa = 2 }, 10, "Brilla en la oscuridad.")

----------------------------------------------------------------------
-- POCIONES Y ELIXIRES (mesa de alquimia)
----------------------------------------------------------------------
local function potion(id, name, icon, rarity, heal, buff, mats, skill, desc, price)
	add({ Id = id, Name = name, Icon = icon, Rarity = rarity, Category = "Potion", Heal = heal, Buff = buff, Desc = desc, Price = price })
	if mats then
		recipe("Alquimia", id, mats, { Skill = skill, XP = 8 + skill * 4 })
	end
end
potion("PocionMenor", "Poción menor", "🧪", "Comun", 60, nil, { HierbaCurativa = 2 }, 1, "Cura 60 de vida. Tecla R.", 15)
potion("PocionMayor", "Poción mayor", "⚗️", "PocoComun", 150, nil, { HierbaCurativa = 3, SetaLuminosa = 1 }, 4, "Cura 150 de vida. Tecla R.", 60)
potion("PocionSuprema", "Poción suprema", "🍷", "Raro", 400, nil, { FlorArcana = 2, SetaLuminosa = 2, Gel = 2 }, 8, "Cura 400 de vida. Tecla R.")
potion("ElixirViento", "Elixir del viento", "🌪️", "PocoComun", 0, { Stat = "Speed", Amount = 8, Duration = 120 }, { Bayas = 3, Gel = 2 }, 2, "Corres mucho más rápido.")
potion("ElixirPiedra", "Elixir de piedra", "🛡️", "PocoComun", 0, { Stat = "Defense", Amount = 10, Duration = 180 }, { Piedra = 5, Gel = 3 }, 3, "Tu piel se vuelve dura como la roca.")
potion("ElixirFuerza", "Elixir de fuerza", "💪", "Raro", 0, { Stat = "Damage", Amount = 0.25, Duration = 180 }, { Colmillo = 2, SetaLuminosa = 2 }, 5, "+25 % de daño.")
potion("ElixirVital", "Elixir vital", "❤️", "Raro", 0, { Stat = "Regen", Amount = 6, Duration = 120 }, { HierbaCurativa = 4, GelReal = 1 }, 6, "Te curas solo muy deprisa.")
potion("ElixirSabio", "Elixir del sabio", "📜", "Epico", 0, { Stat = "XP", Amount = 0.5, Duration = 300 }, { PolvoArcano = 2, FlorArcana = 1 }, 7, "+50 % de experiencia.")
potion("ElixirFortuna", "Elixir de la fortuna", "🍀", "Epico", 0, { Stat = "Gold", Amount = 0.5, Duration = 300 }, { FlorArcana = 1, Bayas = 4, PolvoArcano = 1 }, 7, "+50 % de oro de los enemigos.")

----------------------------------------------------------------------
-- ARMAS
----------------------------------------------------------------------
add({ Id = "EspadaMadera", Name = "Espada de madera", Icon = "⚔️", Category = "Weapon", WeaponType = "Espada", Damage = 9, Level = 1, Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.Wood, Price = 0, Desc = "Tu primera espada." })
add({ Id = "ArcoMadera", Name = "Arco de madera", Icon = "🏹", Category = "Weapon", WeaponType = "Arco", Damage = 8, Level = 1, Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.Wood, Price = 40, Desc = "Un arco sencillo de entrenamiento." })
add({ Id = "VaraAprendiz", Name = "Vara de aprendiz", Icon = "🔮", Category = "Weapon", WeaponType = "Baculo", Damage = 8, Level = 1, Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.Wood, Price = 40, Desc = "Para aprender magia." })

for tierIndex, tier in Items.Tiers do
	for _, typeKey in Items.WeaponTypeOrder do
		local wt = Items.WeaponTypes[typeKey]
		local id = typeKey .. tier.Key
		add({
			Id = id,
			Name = wt.Name .. " " .. tier.Adj,
			Icon = wt.Icon,
			Category = "Weapon",
			WeaponType = typeKey,
			Damage = math.floor(10 * tier.Mult + 0.5),
			Level = tier.Level,
			Rarity = tier.Rarity,
			Color = tier.Color,
			Material = tier.Material,
			Tier = tierIndex,
			Price = tierIndex == 1 and 70 or nil,
			Desc = wt.Desc,
		})
		recipe("Forja", id, merge(tier.Mats, TYPE_EXTRA[typeKey]), { Gold = tier.Gold, Skill = tier.Skill, Level = tier.Level - 1, XP = 15 * tierIndex })
	end
end

-- Armas únicas que solo sueltan los enemigos
add({ Id = "CetroGelatinoso", Name = "Cetro gelatinoso", Icon = "🔮", Category = "Weapon", WeaponType = "Baculo", Damage = 26, Level = 3, Rarity = "Raro", Color = Color3.fromRGB(80, 230, 120), Material = Enum.Material.Glass, Splash = 10, Desc = "Del Slime Rey. Sus orbes explotan en un área enorme." })
add({ Id = "ColmilloLunar", Name = "Colmillo lunar", Icon = "🗡️", Category = "Weapon", WeaponType = "Daga", Damage = 34, Level = 5, Rarity = "Epico", Color = Color3.fromRGB(200, 220, 255), Material = Enum.Material.Neon, BonusCrit = 0.2, Desc = "Muy rara de los lobos. +20 % de crítico." })
add({ Id = "ArcoEspectral", Name = "Arco espectral", Icon = "🏹", Category = "Weapon", WeaponType = "Arco", Damage = 42, Level = 8, Rarity = "Epico", Color = Color3.fromRGB(170, 120, 255), Material = Enum.Material.Neon, Desc = "Rara de los esqueletos. Flechas fantasma." })
add({ Id = "Rompemontanas", Name = "Rompemontañas", Icon = "🔨", Category = "Weapon", WeaponType = "Martillo", Damage = 80, Level = 12, Rarity = "Legendario", Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, Desc = "El puño del Golem Antiguo convertido en martillo." })

----------------------------------------------------------------------
-- ARMADURAS
----------------------------------------------------------------------
for tierIndex, tier in Items.Tiers do
	-- Pesada: más defensa
	add({ Id = "Casco" .. tier.Key, Name = "Casco " .. tier.Adj, Icon = "⛑️", Category = "Head", Defense = math.floor(2 * tier.Mult + 0.5), Level = tier.Level, Rarity = tier.Rarity, Color = tier.Color, Tier = tierIndex, Style = "Pesada", Desc = "Armadura pesada." })
	add({ Id = "Coraza" .. tier.Key, Name = "Coraza " .. tier.Adj, Icon = "🛡️", Category = "Body", Defense = math.floor(4 * tier.Mult + 0.5), Level = tier.Level, Rarity = tier.Rarity, Color = tier.Color, Tier = tierIndex, Style = "Pesada", Desc = "Armadura pesada." })
	recipe("Forja", "Casco" .. tier.Key, tier.Mats, { Gold = math.floor(tier.Gold * 0.7), Skill = tier.Skill, Level = tier.Level - 1, XP = 12 * tierIndex })
	recipe("Forja", "Coraza" .. tier.Key, merge(tier.Mats, tier.Mats), { Gold = tier.Gold, Skill = tier.Skill, Level = tier.Level - 1, XP = 18 * tierIndex })

	-- Ligera: menos defensa, pero crítico y velocidad
	local light = LIGHT_TIERS[tierIndex]
	add({ Id = "Capucha" .. tier.Key, Name = "Capucha " .. light.Adj, Icon = "🎩", Category = "Head", Defense = math.floor(1.1 * tier.Mult + 0.5), Bonus = { Crit = 0.02 * tierIndex }, Level = tier.Level, Rarity = tier.Rarity, Color = light.Color, Tier = tierIndex, Style = "Ligera", Desc = "Armadura ligera: da crítico." })
	add({ Id = "Tunica" .. tier.Key, Name = "Túnica " .. light.Adj, Icon = "🥋", Category = "Body", Defense = math.floor(2.2 * tier.Mult + 0.5), Bonus = { Speed = tierIndex }, Level = tier.Level, Rarity = tier.Rarity, Color = light.Color, Tier = tierIndex, Style = "Ligera", Desc = "Armadura ligera: da velocidad." })
	recipe("Forja", "Capucha" .. tier.Key, light.Mats, { Gold = math.floor(tier.Gold * 0.6), Skill = tier.Skill, Level = tier.Level - 1, XP = 12 * tierIndex })
	recipe("Forja", "Tunica" .. tier.Key, merge(light.Mats, light.Mats), { Gold = math.floor(tier.Gold * 0.9), Skill = tier.Skill, Level = tier.Level - 1, XP = 18 * tierIndex })
end
-- Se pueden comprar las de nivel 1
Items.ById.CascoCobre.Price = 60
Items.ById.CorazaCobre.Price = 110
Items.ById.CapuchaCobre.Price = 50
Items.ById.TunicaCobre.Price = 90

----------------------------------------------------------------------
-- ACCESORIOS (anillos y amuletos)
----------------------------------------------------------------------
local function accessory(id, name, icon, category, rarity, level, bonus, mats, opts, desc)
	add({ Id = id, Name = name, Icon = icon, Category = category, Rarity = rarity, Level = level, Bonus = bonus, Color = Items.Rarities[rarity].Color, Desc = desc })
	if mats then
		recipe("Forja", id, mats, opts)
	end
end
accessory("AnilloCobre", "Anillo de cobre", "💍", "Ring", "Comun", 2, { Damage = 0.05 }, { MenaCobre = 4, Gel = 2 }, { Gold = 30, Skill = 1, XP = 15 }, "+5 % de daño.")
accessory("AnilloVida", "Anillo de vida", "💍", "Ring", "PocoComun", 4, { MaxHealth = 40 }, { MenaHierro = 3, HierbaCurativa = 5 }, { Gold = 90, Skill = 3, XP = 25 }, "+40 de vida máxima.")
accessory("AnilloRapidez", "Anillo de rapidez", "💍", "Ring", "PocoComun", 4, { Speed = 3 }, { MenaHierro = 2, PielLobo = 3 }, { Gold = 90, Skill = 3, XP = 25 }, "Corres más.")
accessory("AnilloCritico", "Anillo del halcón", "💍", "Ring", "Raro", 7, { Crit = 0.1 }, { Cristal = 3, Colmillo = 3 }, { Gold = 220, Skill = 6, XP = 40 }, "+10 % de crítico.")
accessory("AnilloAurora", "Anillo de aurora", "💍", "Ring", "Legendario", 12, { Damage = 0.15, Crit = 0.1 }, nil, nil, "Lo suelta el Golem. +15 % de daño y +10 % de crítico.")
accessory("AmuletoRegeneracion", "Amuleto de regeneración", "📿", "Amulet", "PocoComun", 3, { Regen = 2 }, { HierbaCurativa = 6, Gel = 4 }, { Gold = 70, Skill = 2, XP = 20 }, "Te curas poco a poco.")
accessory("AmuletoSabio", "Amuleto del sabio", "📿", "Amulet", "Raro", 6, { XP = 0.2 }, { PolvoArcano = 3, FlorArcana = 2 }, { Gold = 200, Skill = 5, XP = 35 }, "+20 % de experiencia.")
accessory("AmuletoFortuna", "Amuleto de la fortuna", "📿", "Amulet", "Raro", 6, { Gold = 0.3 }, { Cristal = 2, Bayas = 10 }, { Gold = 200, Skill = 5, XP = 35 }, "+30 % de oro.")
accessory("AmuletoGuardian", "Amuleto guardián", "📿", "Amulet", "Epico", 9, { Defense = 8 }, { Obsidiana = 3, Hueso = 6 }, { Gold = 400, Skill = 8, XP = 50 }, "+8 de defensa.")
accessory("AmuletoLunar", "Amuleto lunar", "📿", "Amulet", "Epico", 5, { Crit = 0.1, Speed = 2 }, nil, nil, "Muy raro de los lobos. Crítico y velocidad.")

----------------------------------------------------------------------
-- MASCOTAS: te siguen a todas partes y dan una ventaja.
-- Look describe cómo se dibuja (lo construye el cliente en Pets.lua).
----------------------------------------------------------------------
local function pet(id, name, icon, rarity, bonus, look, desc)
	add({ Id = id, Name = name, Icon = icon, Rarity = rarity, Category = "Pet", Bonus = bonus, Look = look, Desc = desc })
end
pet("MascotaSlime", "Slimito", "🟢", "Comun", { Regen = 1 }, { Shape = "Ball", Color = Color3.fromRGB(90, 220, 110), Size = 1.6, Bounce = true, Glass = true }, "Un slime pequeñito y simpático.")
pet("MascotaPollito", "Pollito", "🐤", "Comun", { Speed = 1 }, { Shape = "Ball", Color = Color3.fromRGB(255, 220, 70), Size = 1.3, Beak = true, Wings = true, Bounce = true }, "Corre detrás de ti sin parar.")
pet("MascotaConejo", "Conejo saltarín", "🐰", "Comun", { Speed = 2 }, { Shape = "Ball", Color = Color3.fromRGB(240, 235, 230), Size = 1.5, Ears = "Long", Bounce = true }, "Salta y salta.")
pet("MascotaGato", "Gato atigrado", "🐱", "PocoComun", { Crit = 0.04 }, { Shape = "Block", Color = Color3.fromRGB(235, 150, 60), Size = 1.5, Ears = "Cat", Tail = true }, "Afila tus golpes: más críticos.")
pet("MascotaLobo", "Cachorro de lobo", "🐺", "PocoComun", { Damage = 0.06 }, { Shape = "Block", Color = Color3.fromRGB(95, 95, 115), Size = 1.8, Ears = "Cat", Tail = true }, "Pequeño, pero muy valiente.")
pet("MascotaBuho", "Búho sabio", "🦉", "Raro", { XP = 0.15 }, { Shape = "Ball", Color = Color3.fromRGB(150, 110, 70), Size = 1.5, Beak = true, Wings = true, Float = true, BigEyes = true }, "Aprendes más rápido a su lado.")
pet("MascotaHada", "Hada del bosque", "🧚", "Raro", { Regen = 3, MaxHealth = 30 }, { Shape = "Ball", Color = Color3.fromRGB(160, 255, 220), Size = 0.9, Wings = true, Float = true, Glow = true }, "Te cura poco a poco.")
pet("MascotaDragon", "Dragoncito", "🐲", "Epico", { Damage = 0.12, Crit = 0.05 }, { Shape = "Block", Color = Color3.fromRGB(200, 50, 60), Size = 2, Wings = true, Tail = true, Horns = true, Float = true }, "Escupe chispas. Más daño y críticos.")
pet("MascotaFenix", "Fénix", "🐦‍🔥", "Legendario", { Damage = 0.15, Regen = 4, XP = 0.1 }, { Shape = "Ball", Color = Color3.fromRGB(255, 140, 30), Size = 1.7, Beak = true, Wings = true, Float = true, Glow = true, Fire = true }, "Renace de sus cenizas.")
pet("MascotaGolem", "Mini Golem", "🗿", "Legendario", { Defense = 12, MaxHealth = 80 }, { Shape = "Block", Color = Color3.fromRGB(120, 110, 100), Size = 2.2, Rock = true, Glow = true }, "Lo suelta el Golem Antiguo. Muy resistente.")

-- Huevos: se abren desde la mochila. Weights = probabilidad de cada mascota.
local function egg(id, name, icon, rarity, weights, price, desc)
	add({ Id = id, Name = name, Icon = icon, Rarity = rarity, Category = "Egg", Weights = weights, Price = price, Desc = desc })
end
egg("HuevoComun", "Huevo moteado", "🥚", "PocoComun", { MascotaSlime = 30, MascotaPollito = 30, MascotaConejo = 25, MascotaGato = 9, MascotaLobo = 5, MascotaBuho = 1 }, 300, "¿Qué saldrá? Ábrelo desde la mochila.")
egg("HuevoRaro", "Huevo brillante", "🥚", "Raro", { MascotaGato = 30, MascotaLobo = 30, MascotaBuho = 20, MascotaHada = 15, MascotaDragon = 4, MascotaFenix = 1 }, nil, "Lo sueltan enemigos élite y estrellas caídas.")
egg("HuevoDragon", "Huevo de dragón", "🔥", "Epico", { MascotaHada = 30, MascotaDragon = 55, MascotaFenix = 15 }, nil, "Late como un corazón. Muy raro.")

----------------------------------------------------------------------
-- Funciones de ayuda
----------------------------------------------------------------------
function Items.Get(id: string?)
	if not id then
		return nil
	end
	return Items.ById[id]
end

function Items.RarityColor(item: any): Color3
	return Items.Rarities[item.Rarity].Color
end

function Items.Icon(item: any): string
	return item.Icon or "❔"
end

-- Bonus de mejora: cada +1 da +12 % al daño o a la defensa
Items.MaxUpgrade = 5
Items.UpgradeBonus = 0.12

function Items.UpgradeCost(item: any, level: number): ({ [string]: number }, number)
	local tier = Items.Tiers[item.Tier or 1] or Items.Tiers[1]
	local mats = {}
	for k, v in tier.Mats do
		mats[k] = math.max(1, math.ceil(v * (level + 1) / 2))
	end
	local gold = math.floor((tier.Gold * 0.5 + 20) * (level + 1))
	return mats, gold
end

-- Texto con los bonus de un objeto: { "Daño 25", "+5 % crítico" }
function Items.FormatStat(stat: string, amount: number): string
	local fmt = Items.StatFormat[stat]
	local name = Items.StatNames[stat] or stat
	if fmt == "pct" then
		return string.format("+%d %% %s", math.floor(amount * 100 + 0.5), string.lower(name))
	elseif fmt == "persec" then
		return string.format("+%d vida/s", amount)
	end
	return string.format("+%d %s", amount, string.lower(name))
end

function Items.Describe(item: any, upgrade: number?): { string }
	local lines = {}
	local up = upgrade or 0
	if item.Category == "Weapon" then
		local wt = Items.WeaponTypes[item.WeaponType]
		local dmg = math.floor(item.Damage * (1 + up * Items.UpgradeBonus))
		table.insert(lines, string.format("%s · Daño %d", wt.Name, dmg))
		table.insert(lines, string.format("Velocidad %.1f golpes/s · Alcance %d", 1 / wt.Cooldown, wt.Range))
		if item.BonusCrit or wt.Crit then
			table.insert(lines, Items.FormatStat("Crit", (item.BonusCrit or 0) + (wt.Crit or 0)))
		end
		local ab = Items.Abilities[item.WeaponType]
		if ab then
			table.insert(lines, string.format("Habilidad (E): %s %s", ab.Icon, ab.Name))
		end
	elseif item.Category == "Head" or item.Category == "Body" then
		table.insert(lines, string.format("Defensa %d", math.floor(item.Defense * (1 + up * Items.UpgradeBonus))))
	elseif item.Heal and item.Heal > 0 then
		table.insert(lines, string.format("Cura %d de vida", item.Heal))
	end
	if item.Bonus then
		for stat, amount in item.Bonus do
			table.insert(lines, Items.FormatStat(stat, amount))
		end
	end
	if item.Buff then
		table.insert(lines, string.format("%s durante %d s", Items.FormatStat(item.Buff.Stat, item.Buff.Amount), item.Buff.Duration))
	end
	return lines
end

function Items.RecipesFor(station: string): { any }
	local list = {}
	for _, r in Items.Recipes do
		if r.Station == station then
			table.insert(list, r)
		end
	end
	table.sort(list, function(a, b)
		if a.Skill ~= b.Skill then
			return a.Skill < b.Skill
		end
		return a.Id < b.Id
	end)
	return list
end

function Items.GetRecipe(id: string)
	for _, r in Items.Recipes do
		if r.Id == id then
			return r
		end
	end
	return nil
end

return Items
