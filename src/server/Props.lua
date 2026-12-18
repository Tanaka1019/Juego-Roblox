-- Props: piezas de decorado detalladas (árboles, pinos, arbustos, rocas).
-- Las usan World.lua (el mapa) y Gathering.lua (árboles que se pueden talar),
-- así todo el mundo tiene el mismo estilo.
--
-- Ideas para que no parezca "de juguete":
--  * Troncos en varios tramos que se estrechan y se curvan, con raíces y ramas.
--  * Copas hechas de muchos grupos pequeños en la punta de cada rama, con 3 tonos.
--  * Pinos en forma de cono: cada piso es un anillo de cuñas (WedgePart).
--  * Colores apagados y naturales en vez de colores chillones.

local Props = {}

export type Palette = { Color3 }

Props.Palettes = {
	Roble = { Color3.fromRGB(86, 124, 52), Color3.fromRGB(104, 142, 60), Color3.fromRGB(68, 104, 46), Color3.fromRGB(128, 160, 70) },
	RobleOscuro = { Color3.fromRGB(56, 86, 44), Color3.fromRGB(70, 100, 50), Color3.fromRGB(46, 74, 40), Color3.fromRGB(88, 116, 56) },
	Otono = { Color3.fromRGB(150, 110, 50), Color3.fromRGB(170, 90, 40), Color3.fromRGB(120, 100, 50), Color3.fromRGB(185, 140, 60) },
	Cerezo = { Color3.fromRGB(232, 186, 196), Color3.fromRGB(242, 208, 214), Color3.fromRGB(214, 164, 178), Color3.fromRGB(250, 228, 230), Color3.fromRGB(120, 150, 80) },
	Ruinas = { Color3.fromRGB(96, 108, 56), Color3.fromRGB(112, 118, 62), Color3.fromRGB(82, 94, 50), Color3.fromRGB(126, 128, 70) },
	Pino = { Color3.fromRGB(38, 70, 48), Color3.fromRGB(46, 80, 54), Color3.fromRGB(32, 60, 42), Color3.fromRGB(52, 88, 58) },
}

local BARK = Color3.fromRGB(86, 64, 46)
local BARK_DARK = Color3.fromRGB(64, 48, 36)

local function newPart(className: string?, props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(className or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Pieza que no choca ni estorba a los rayos (hojas, adornos)
local function soft(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	return p
end

-- Cilindro entre dos puntos
function Props.Beam(a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material, parent: Instance, collide: boolean?): BasePart
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	local p = newPart("Part", {
		Name = "Rama",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len + diameter * 0.35, diameter, diameter),
		CFrame = cf,
		Color = color,
		Material = material,
	}, parent)
	if not collide then
		soft(p)
	end
	return p
end

-- Grupo de hojas alrededor de un punto: muchas bolas pequeñas, más claras
-- arriba (les da el sol) y más oscuras abajo.
local function leafCluster(center: Vector3, size: number, palette: Palette, rng: Random, parent: Instance, count: number)
	for _ = 1, count do
		local s = size * rng:NextNumber(0.42, 0.72)
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.6, 0.8), rng:NextNumber(-1, 1))
		if dir.Magnitude > 1 then
			dir = dir.Unit
		end
		local offset = dir * size * 0.62
		local height = math.clamp(dir.Y * 0.5 + 0.5, 0, 1)
		local color = palette[rng:NextInteger(1, #palette)]
		color = color:Lerp(Color3.new(0, 0, 0), (1 - height) * 0.28):Lerp(Color3.fromRGB(255, 250, 200), height * 0.1)
		soft(newPart("Part", {
			Name = "Hojas",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s,
			Position = center + offset,
			Color = color,
			Material = Enum.Material.Grass,
		}, parent))
	end
end

-- Roble o árbol de hoja ancha. Devuelve el modelo y el primer tramo del tronco.
function Props.Oak(parent: Instance, pos: Vector3, scale: number, palette: Palette?, rng: Random): (Model, BasePart)
	local pal = palette or Props.Palettes.Roble
	local m = Instance.new("Model")
	m.Name = "Arbol"
	m.Parent = parent
	local s = scale

	-- Tronco: 3 tramos que se estrechan y se tuercen un poco
	local heights = { 0, 4.2 * s, 8 * s, 11 * s }
	local widths = { 2.3 * s, 1.8 * s, 1.35 * s, 1 * s }
	local points = { pos + Vector3.new(0, -0.6, 0) }
	local drift = Vector3.zero
	for i = 2, #heights do
		drift += Vector3.new(rng:NextNumber(-0.7, 0.7), 0, rng:NextNumber(-0.7, 0.7)) * s
		points[i] = pos + Vector3.new(drift.X, heights[i], drift.Z)
	end
	local first: BasePart
	for i = 1, #points - 1 do
		local p = Props.Beam(points[i], points[i + 1], widths[i], i == 1 and BARK_DARK or BARK, Enum.Material.Wood, m, i == 1)
		p.Name = "Tronco"
		if i == 1 then
			first = p
		end
	end
	-- Raíces
	local spin = rng:NextNumber(0, math.pi * 2)
	for i = 1, 4 do
		local a = spin + i * math.pi / 2 + rng:NextNumber(-0.3, 0.3)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		Props.Beam(pos + Vector3.new(0, 1.4 * s, 0) + dir * 0.3 * s, pos + dir * 2.4 * s + Vector3.new(0, -0.4, 0), 0.9 * s, BARK_DARK, Enum.Material.Wood, m)
	end

	-- Ramas y copa
	local top = points[#points]
	local branchCount = rng:NextInteger(4, 5)
	local crown = {}
	for i = 1, branchCount do
		local a = spin + (i / branchCount) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local startIndex = rng:NextNumber() < 0.5 and 3 or 4
		local from = points[startIndex]
		local reach = rng:NextNumber(3.5, 5.5) * s
		local to = from + Vector3.new(math.cos(a) * reach, rng:NextNumber(2, 4) * s, math.sin(a) * reach)
		Props.Beam(from, to, 0.75 * s, BARK, Enum.Material.Wood, m)
		table.insert(crown, to)
	end
	table.insert(crown, top + Vector3.new(0, 2.5 * s, 0))
	for _, c in crown do
		leafCluster(c, 5 * s, pal, rng, m, 8)
	end
	-- relleno interior para que no se vea hueco
	leafCluster(top + Vector3.new(0, 1.5 * s, 0), 6 * s, { pal[3], pal[1] }, rng, m, 5)

	m.PrimaryPart = first
	return m, first
end

-- Pino: tronco y pisos en forma de cono hechos con cuñas
function Props.Pine(parent: Instance, pos: Vector3, scale: number, rng: Random, palette: Palette?): (Model, BasePart)
	local pal = palette or Props.Palettes.Pino
	local m = Instance.new("Model")
	m.Name = "Pino"
	m.Parent = parent
	local s = scale
	local h = 17 * s
	local trunk = Props.Beam(pos + Vector3.new(0, -0.6, 0), pos + Vector3.new(0, h * 0.75, 0), 1.6 * s, BARK_DARK, Enum.Material.Wood, m, true)
	trunk.Name = "Tronco"

	local tiers = 5
	local sides = 8
	local spin = rng:NextNumber(0, math.pi * 2)
	for t = 0, tiers - 1 do
		local k = t / (tiers - 1)
		local radius = (6.4 - k * 4.4) * s
		local tierH = (4.6 - k * 1.2) * s
		local baseY = (3.4 + t * 2.75) * s
		local color = pal[(t % #pal) + 1]
		local width = 2 * radius * math.tan(math.pi / sides) * 1.12
		for i = 0, sides - 1 do
			local a = spin + t * 0.35 + i / sides * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local center = pos + out * radius / 2 + Vector3.new(0, baseY + tierH / 2, 0)
			soft(newPart("WedgePart", {
				Name = "Ramaje",
				Size = Vector3.new(width, tierH, radius),
				-- la cara alta (+Z local) mira al tronco; la pendiente baja hacia fuera
				CFrame = CFrame.lookAt(center, center + out) * CFrame.Angles(math.rad(-4), 0, 0),
				Color = color:Lerp(Color3.new(0, 0, 0), (i % 2) * 0.06),
				Material = Enum.Material.LeafyGrass,
			}, m))
		end
	end
	-- punta
	soft(newPart("Part", {
		Name = "Punta",
		Size = Vector3.new(0.9, 3.2, 0.9) * s,
		CFrame = CFrame.new(pos + Vector3.new(0, (3.4 + tiers * 2.75 + 1.4) * s, 0)) * CFrame.Angles(0, spin, 0),
		Color = pal[2],
		Material = Enum.Material.LeafyGrass,
	}, m))
	m.PrimaryPart = trunk
	return m, trunk
end

-- Arbusto: grupo bajo de hojas, opcionalmente con bayas o flores
function Props.Bush(parent: Instance, pos: Vector3, scale: number, palette: Palette?, rng: Random, berries: Color3?): Model
	local pal = palette or Props.Palettes.Roble
	local m = Instance.new("Model")
	m.Name = "Arbusto"
	m.Parent = parent
	for _ = 1, rng:NextInteger(5, 7) do
		local s = rng:NextNumber(1.8, 3) * scale
		soft(newPart("Part", {
			Name = "Hoja",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s,
			Position = pos + Vector3.new(rng:NextNumber(-1.6, 1.6) * scale, s * 0.32, rng:NextNumber(-1.6, 1.6) * scale),
			Color = pal[rng:NextInteger(1, #pal)],
			Material = Enum.Material.LeafyGrass,
		}, m))
	end
	if berries then
		for _ = 1, 8 do
			soft(newPart("Part", {
				Name = "Baya",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.35,
				Position = pos + Vector3.new(rng:NextNumber(-1.8, 1.8) * scale, rng:NextNumber(0.8, 2.2) * scale, rng:NextNumber(-1.8, 1.8) * scale),
				Color = berries,
				Material = Enum.Material.SmoothPlastic,
			}, m))
		end
	end
	return m
end

-- Roca natural hecha con el terreno (bordes suaves y textura de piedra real)
function Props.Boulder(pos: Vector3, size: number, rng: Random, material: Enum.Material?, mossy: boolean?)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end
	local mat = material or Enum.Material.Rock
	local r = size / 2
	terrain:FillBall(pos + Vector3.new(0, r * 0.15, 0), r, mat)
	for _ = 1, rng:NextInteger(1, 3) do
		local off = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 0.2), rng:NextNumber(-1, 1)) * r
		terrain:FillBall(pos + off, r * rng:NextNumber(0.5, 0.8), mat)
	end
	if mossy then
		terrain:FillBall(pos + Vector3.new(0, r * 0.75, 0), r * 0.55, Enum.Material.LeafyGrass)
	end
end

return Props
