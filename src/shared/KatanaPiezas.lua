--!strict
-- Versión hecha solo con piezas de Roblox: la usa Katana.lua cuando el cliente no puede crear
-- mallas (EditableMesh), por ejemplo al probar en Studio un sitio sin publicar.
-- Katana "Getsuei" (sombra de luna): katana de un solo filo, hecha solo con piezas de Roblox.
--   · hoja curva (sori) de acero oscuro con sección shinogi-zukuri: filo a un lado, lomo
--     (mune) con arista al otro, línea del shinogi y canal (bo-hi) en el shinogi-ji
--   · hamon (la línea ondulada del temple) brillante, color luz de luna, a lo largo del filo
--   · punta kissaki con la curva del filo (fukura) y la línea yokote
--   · habaki dorado, seppa, tsuba negra con borde dorado, media luna y estrellas
--   · tsuka con piel de raya (samegawa) blanca bajo el trenzado (ito) morado en rombos,
--     menuki dorados, fuchi y kashira
-- Katana.Build() devuelve un Model con PrimaryPart "Handle"; la hoja apunta a +Y y el filo
-- mira a +X (el lomo a -X).

local Forja = require(script.Parent.Forja)

local Katana = {}

local LUNA = Color3.fromRGB(175, 230, 255)

local STYLE = {
	Hamon = { Color = Color3.fromRGB(110, 205, 255), Material = Enum.Material.Neon, Reflectance = 0, Transparency = 0.2 },
	Jigane = { Color = Color3.fromRGB(196, 202, 216), Material = Enum.Material.Metal, Reflectance = 0 },
	Shinogi = { Color = Color3.fromRGB(84, 90, 108), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Mune = { Color = Color3.fromRGB(165, 170, 184), Material = Enum.Material.Metal, Reflectance = 0.2 },
	Hi = { Color = Color3.fromRGB(12, 12, 18), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Oro = { Color = Color3.fromRGB(214, 172, 82), Material = Enum.Material.Metal, Reflectance = 0.25 },
	OroOscuro = { Color = Color3.fromRGB(150, 110, 45), Material = Enum.Material.Metal, Reflectance = 0.1 },
	Hierro = { Color = Color3.fromRGB(22, 22, 28), Material = Enum.Material.Metal, Reflectance = 0.08 },
	Same = { Color = Color3.fromRGB(232, 228, 214), Material = Enum.Material.Pebble, Reflectance = 0 },
	Ito = { Color = Color3.fromRGB(70, 30, 110), Material = Enum.Material.Fabric, Reflectance = 0 },
	Brillo = { Color = LUNA, Material = Enum.Material.Neon, Reflectance = 0 },
}

Katana.LENGTH = 4.3
local L = Katana.LENGTH
local SORI = 0.17 -- curvatura: cuánto se separa el lomo en la punta
local YOKOTE = L - 0.52 -- donde empieza la punta (kissaki)

-- Lomo (mune) en cada altura: la hoja se curva hacia atrás
local function spineX(y: number): number
	local a = math.clamp(y / L, 0, 1)
	return -0.12 - SORI * a * a
end

-- Ancho de la hoja (del lomo al filo)
local function widthAt(y: number): number
	local a = math.clamp(y / YOKOTE, 0, 1)
	return 0.3 - 0.075 * a
end

-- Línea del hamon: fracción del camino del filo al shinogi (ondas irregulares, gunome)
local function hamonAt(y: number): number
	return 0.34 + 0.07 * math.sin(y * 6.5) + 0.04 * math.sin(y * 15.3 + 1.2) + 0.02 * math.sin(y * 31 + 0.4)
end

-- Sección de la hoja a una altura: 8 puntos alrededor
--   1 filo · 2 hamon (delante) · 3 shinogi (delante) · 4 lomo (delante) · 5 arista del lomo
--   6 lomo (detrás) · 7 shinogi (detrás) · 8 hamon (detrás)
local function section(y: number, scale: number, hamonFrac: number?): { Vector3 }
	local xb = spineX(y)
	local w = widthAt(y) * scale
	local xe = xb + w
	local xs = xb + w * 0.24
	local h = 0.048 * (1 - 0.35 * y / L) * math.max(scale, 0.35)
	local hm = h * 0.62
	local f = hamonFrac or hamonAt(y)
	local edge = Vector3.new(xe, y, 0)
	local sf = Vector3.new(xs, y, h)
	local sb = Vector3.new(xs, y, -h)
	return {
		edge,
		edge:Lerp(sf, f),
		sf,
		Vector3.new(xb, y, hm),
		Vector3.new(xb - 0.022 * math.max(scale, 0.4), y, 0),
		Vector3.new(xb, y, -hm),
		sb,
		edge:Lerp(sb, f),
	}
end

local FACES = { "Hamon", "Jigane", "Shinogi", "Mune", "Mune", "Shinogi", "Jigane", "Hamon" }

local function buildBlade(model: Model)
	local rings: { { Vector3 } } = {}
	local ys: { number } = {}
	-- cuerpo de la hoja: anillos cada ~0.14 para que el hamon ondule
	local n = 27
	for i = 0, n do
		local y = YOKOTE * i / n
		table.insert(ys, y)
		table.insert(rings, section(y, 1))
	end
	-- punta: el filo sube en curva (fukura) hasta juntarse con el lomo
	local tipRings = 6
	for i = 1, tipRings do
		local a = i / (tipRings + 1)
		local y = YOKOTE + (L - 0.03 - YOKOTE) * a
		local scale = math.sqrt(1 - a ^ 1.7) * 0.97
		table.insert(ys, y)
		table.insert(rings, section(y, scale, 0.42))
	end
	for i = 1, #rings - 1 do
		local lo, hi = rings[i], rings[i + 1]
		local yMid = (ys[i] + ys[i + 1]) / 2
		local inside = Vector3.new(spineX(yMid) + widthAt(yMid) * 0.35, yMid, 0)
		for k = 1, 8 do
			local k2 = k % 8 + 1
			local style = STYLE[FACES[k]]
			Forja.triangle(model, lo[k], lo[k2], hi[k], inside, style, "Hoja")
			Forja.triangle(model, lo[k2], hi[k2], hi[k], inside, style, "Hoja")
		end
	end
	-- cierre de la punta
	local last = rings[#rings]
	local tip = Vector3.new(spineX(L) + 0.035, L, 0)
	local inside = (last[1] + last[5]) / 2 + Vector3.new(0, 0.01, 0)
	for k = 1, 8 do
		local style = if FACES[k] == "Hamon" then STYLE.Hamon else STYLE[FACES[k]]
		Forja.triangle(model, last[k], last[k % 8 + 1], tip, inside, style, "Punta")
	end
	-- cierre de abajo (dentro del habaki, por si se ve)
	local first = rings[1]
	for k = 2, 7 do
		Forja.triangle(model, first[1], first[k], first[k + 1], Vector3.new(0, 0.05, 0), STYLE.Shinogi, "Base")
	end
	-- yokote: línea fina que separa la punta, en las dos caras
	for side = -1, 1, 2 do
		local s = section(YOKOTE, 1)
		local a, b = s[1], s[3]
		if side < 0 then
			b = s[7]
		end
		local p = Forja.part("Part", model, STYLE.Brillo, "Yokote")
		local dir = b - a
		p.Size = Vector3.new(0.012, 0.012, dir.Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	-- bo-hi: canal oscuro por el shinogi-ji, de casi la base a dos tercios de la hoja
	for side = -1, 1, 2 do
		local pts = {}
		for i = 0, 12 do
			local y = 0.32 + (L * 0.66 - 0.32) * i / 12
			local s = section(y, 1)
			local a, b = s[3], s[4]
			if side < 0 then
				a, b = s[7], s[6]
			end
			table.insert(pts, (a + b) / 2)
		end
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local s = section((a.Y + b.Y) / 2, 1)
			local faceW = (s[3] - s[4]).Magnitude
			local p = Forja.part("Part", model, STYLE.Hi, "Hi")
			p.Size = Vector3.new(faceW * 0.5, 0.006, (b - a).Magnitude + 0.01)
			local mid = (a + b) / 2
			local across = (if side > 0 then s[3] - s[4] else s[7] - s[6]).Unit
			local along = (b - a).Unit
			local normal = across:Cross(along).Unit
			if normal.Z * side < 0 then
				normal = -normal
			end
			p.CFrame = CFrame.fromMatrix(mid + normal * 0.002, across, normal, -along)
		end
	end
end

local function buildHabaki(model: Model)
	-- collar dorado que abraza la base de la hoja
	local s0 = section(0, 1)
	local xMid = (s0[1].X + s0[5].X) / 2
	local w = s0[1].X - s0[5].X
	local h = Forja.part("Part", model, STYLE.Oro, "Habaki")
	h.Size = Vector3.new(w + 0.06, 0.28, 0.15)
	h.CFrame = CFrame.new(xMid, 0.1, 0)
	-- escalón de arriba, más estrecho, hacia la hoja
	local top = Forja.part("Part", model, STYLE.Oro, "Habaki")
	top.Size = Vector3.new(w + 0.03, 0.06, 0.11)
	top.CFrame = CFrame.new(xMid, 0.27, 0)
	-- grabado en diagonal
	for side = -1, 1, 2 do
		for i = 0, 3 do
			local p = Forja.part("Part", model, STYLE.OroOscuro, "Grabado")
			p.Size = Vector3.new(0.012, 0.2, 0.006)
			p.CFrame = CFrame.new(xMid - w * 0.3 + i * w * 0.2, 0.1, side * 0.077) * CFrame.Angles(0, 0, math.rad(35))
		end
	end
end

local function ellipticDisc(model: Model, y: number, sx: number, sz: number, thick: number, style: Forja.Style, name: string): BasePart
	local p = Forja.part("Part", model, style, name)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(thick, sx, sz)
	p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

local function buildTsuba(model: Model)
	-- seppa (arandelas) y tsuba
	ellipticDisc(model, -0.035, 0.42, 0.24, 0.03, STYLE.Oro, "Seppa")
	ellipticDisc(model, -0.135, 0.42, 0.24, 0.03, STYLE.Oro, "Seppa")
	ellipticDisc(model, -0.085, 0.86, 0.72, 0.045, STYLE.Oro, "TsubaBorde")
	ellipticDisc(model, -0.085, 0.82, 0.68, 0.07, STYLE.Hierro, "Tsuba")
	-- media luna dorada y estrellas en las dos caras
	for _, face in { -0.048, -0.122 } do
		local dir = if face > -0.085 then 1 else -1
		local yy = face + dir * 0.003
		local pts = {}
		for i = 0, 10 do
			local a = math.rad(200 + i * 14)
			table.insert(pts, Vector3.new(math.cos(a) * 0.29, yy, math.sin(a) * 0.23))
		end
		-- dos mitades que se afinan hacia las puntas
		local half = 6
		local left, right = {}, {}
		for i = half, 1, -1 do
			table.insert(left, pts[i])
		end
		for i = half, #pts do
			table.insert(right, pts[i])
		end
		for _, list in { left, right } do
			for i = 1, #list - 1 do
				local r = 0.035 * (1 - (i - 1) / (#list - 1)) + 0.008
				local p = Forja.rod(model, list[i], list[i + 1], r, STYLE.Oro, "Luna")
				p.Size = Vector3.new(p.Size.X, 0.012, r * 2)
				p.CFrame = CFrame.lookAt((list[i] + list[i + 1]) / 2, list[i + 1], Vector3.new(0, dir, 0)) * CFrame.Angles(0, math.rad(90), 0)
			end
		end
		for _, star in { Vector3.new(0.12, 0, 0.12), Vector3.new(0.25, 0, -0.02), Vector3.new(0.05, 0, 0.21) } do
			Forja.ellipsoid(model, Vector3.new(star.X, yy, star.Z), Vector3.new(0.045, 0.01, 0.045), STYLE.Brillo, "Estrella")
		end
	end
end

local GRIP_TOP = -0.15
local GRIP_BOTTOM = -1.42

local function buildTsuka(model: Model)
	-- fuchi
	Forja.collar(model, -0.19, 0.105, 0.08, STYLE.Hierro, "Fuchi")
	Forja.collar(model, -0.155, 0.11, 0.015, STYLE.Oro, "FuchiBorde")
	-- piel de raya debajo del trenzado
	local same = Forja.rod(model, Vector3.new(0, -0.22, 0), Vector3.new(0, -1.33, 0), 0.088, STYLE.Same, "Samegawa")
	same.Size = Vector3.new(same.Size.X, 0.176, 0.15) -- un poco ovalada
	-- ito: cada vuelta son dos tiras cruzadas; entre ellas asoman rombos blancos
	local wraps = 8
	for i = 0, wraps - 1 do
		local y = -0.29 - i * (1.0 / wraps)
		-- las tiras se inclinan vistas desde la cara plana de la hoja (eje Z), así se cruzan en X
		-- delante y detrás
		for _, tilt in { 38, -38 } do
			local p = Forja.collar(model, y, 0.095, 0.07, STYLE.Ito, "Ito")
			p.Size = Vector3.new(p.Size.X, 0.19, 0.165)
			p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90 + tilt))
		end
		-- nudo en el centro de cada cruce
		for side = -1, 1, 2 do
			Forja.ellipsoid(model, Vector3.new(0, y, side * 0.08), Vector3.new(0.06, 0.06, 0.025), STYLE.Ito, "Nudo")
		end
	end
	-- menuki dorados (adornos bajo el trenzado), uno a cada lado
	for side = -1, 1, 2 do
		Forja.ellipsoid(model, Vector3.new(side * 0.012, -0.72, side * 0.083), Vector3.new(0.06, 0.2, 0.035), STYLE.Oro, "Menuki")
		Forja.ellipsoid(model, Vector3.new(side * 0.012, -0.62, side * 0.085), Vector3.new(0.045, 0.045, 0.03), STYLE.Brillo, "MenukiGema")
	end
	-- kashira (remate) con borde dorado
	Forja.collar(model, -1.36, 0.1, 0.05, STYLE.Oro, "KashiraBorde")
	local k = Forja.ellipsoid(model, Vector3.new(0, -1.41, 0), Vector3.new(0.2, 0.13, 0.17), STYLE.Hierro, "Kashira")
	local _ = k
	Forja.ellipsoid(model, Vector3.new(0, -1.465, 0), Vector3.new(0.06, 0.03, 0.06), STYLE.Brillo, "KashiraGema")
end

function Katana.Build(): Model
	local model = Instance.new("Model")
	model.Name = "Katana"
	buildBlade(model)
	buildHabaki(model)
	buildTsuba(model)
	buildTsuka(model)
	local handle = Forja.finish(model, GRIP_TOP - 0.1, GRIP_BOTTOM + 0.1)
	local light = Instance.new("PointLight")
	light.Color = LUNA
	light.Range = 4
	light.Brightness = 0.8
	light.Parent = handle
	return model
end

return Katana
