--!strict
-- Impactos: efectos al estilo de los juegos de batalla de Roblox.
--   Trozos (fragmentos de neón que saltan), Crater (rocas levantadas), Fantasma (estela del
--   cuerpo al hacer un dash), Arco (tajo blanco en forma de media luna), Cadenas (desde el
--   cielo hasta un punto), Pinchos (rocas negras que salen del suelo), Rocas (rocas flotando).
-- Se ejecuta en el cliente; las piezas sueltas usan la física del cliente.

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local Impactos = {}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- Ejecuta fn(alpha, dt) cada fotograma durante "dur" segundos reales; al final llama a done
local function animate(dur: number, fn: (number, number) -> (), done: (() -> ())?)
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		local a = math.clamp(t / dur, 0, 1)
		fn(a, dt)
		if a >= 1 then
			conn:Disconnect()
			if done then
				done()
			end
		end
	end)
end
Impactos.animate = animate

----------------------------------------------------------------------
-- Fragmentos que saltan (con física) y caen al suelo
----------------------------------------------------------------------
function Impactos.Trozos(pos: Vector3, dir: Vector3, color: Color3, count: number, parent: Instance, speed: number?)
	local rng = Random.new()
	for _ = 1, count do
		local s = rng:NextNumber(0.15, 0.45)
		local p = part({
			Name = "Trozo",
			Size = Vector3.new(s, s * rng:NextNumber(0.4, 1), s * rng:NextNumber(0.5, 1.5)),
			CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
			Color = color,
			Material = Enum.Material.Neon,
			Anchored = false,
			CanCollide = true,
			Massless = false,
		})
		p.CollisionGroup = "Default"
		local d = (dir.Unit + rng:NextUnitVector() * 0.9 + Vector3.new(0, 0.6, 0)).Unit
		p.AssemblyLinearVelocity = d * rng:NextNumber(15, 38) * (speed or 1)
		p.AssemblyAngularVelocity = rng:NextUnitVector() * 20
		p.Parent = parent
		local life = rng:NextNumber(0.9, 1.6)
		task.delay(life * 0.6, function()
			animate(life * 0.4, function(a)
				p.Size = p.Size * (1 - a * 0.08)
				p.Transparency = a
			end)
		end)
		Debris:AddItem(p, life)
	end
end

----------------------------------------------------------------------
-- Cráter: rocas inclinadas hacia fuera alrededor de un punto, polvo y escombros que saltan
----------------------------------------------------------------------
function Impactos.Crater(pos: Vector3, radius: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Crater"
	local rng = Random.new(7)
	local ground = Vector3.new(pos.X, 0, pos.Z)
	part({
		Name = "Hoyo",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, radius * 2, radius * 2),
		CFrame = CFrame.new(ground + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(45, 42, 44),
		Material = Enum.Material.Slate,
		Parent = model,
	})
	local n = 14
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = radius * rng:NextNumber(0.85, 1.05)
		local k = math.clamp(radius / 4, 0.5, 1)
		local size = Vector3.new(rng:NextNumber(1.0, 1.8), rng:NextNumber(0.35, 0.7), rng:NextNumber(1.3, 2.1)) * k
		local outward = Vector3.new(math.cos(a), 0, math.sin(a))
		local final = CFrame.lookAt(ground + outward * r, ground + outward * (r + 5)) * CFrame.Angles(math.rad(-rng:NextNumber(25, 45)), 0, math.rad(rng:NextNumber(-12, 12))) * CFrame.new(0, 0.05, 0)
		local rock = part({
			Name = "Roca",
			Size = size,
			CFrame = final * CFrame.new(0, -1.2, 0),
			Color = Color3.fromRGB(110 + rng:NextInteger(-12, 12), 108, 112),
			Material = Enum.Material.Slate,
			CastShadow = true,
			Parent = model,
		})
		animate(0.12, function(alpha)
			rock.CFrame = final * CFrame.new(0, -1.2 * (1 - alpha), 0)
		end)
	end
	-- escombros que saltan
	for _ = 1, 16 do
		local s = rng:NextNumber(0.3, 0.8)
		local p = part({
			Name = "Escombro",
			Size = Vector3.new(s, s, s),
			CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-1, 1), 0.6, rng:NextNumber(-1, 1))),
			Color = Color3.fromRGB(105, 102, 106),
			Material = Enum.Material.Slate,
			Anchored = false,
			CanCollide = true,
			CastShadow = true,
		})
		p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(1.2, 2.2), rng:NextNumber(-1, 1)).Unit * rng:NextNumber(25, 45)
		p.AssemblyAngularVelocity = rng:NextUnitVector() * 15
		p.Parent = parent
		Debris:AddItem(p, 3)
	end
	model.Parent = parent
	return model
end

----------------------------------------------------------------------
-- Fantasma del cuerpo (dash): copia translúcida que se desvanece
----------------------------------------------------------------------
function Impactos.Fantasma(body: { BasePart }, color: Color3, parent: Instance, life: number?)
	local life2 = life or 0.35
	for _, p in body do
		local g = part({
			Name = "Fantasma",
			Size = p.Size,
			CFrame = p.CFrame,
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			Parent = parent,
		})
		animate(life2, function(a)
			g.Transparency = 0.35 + 0.65 * a
		end, function()
			g:Destroy()
		end)
	end
end

----------------------------------------------------------------------
-- Tajo en media luna: un arco de segmentos de neón que barre y se desvanece.
-- cf: centro y orientación del plano del arco (el arco está en el plano XZ de cf)
----------------------------------------------------------------------
function Impactos.Arco(cf: CFrame, radius: number, color: Color3, parent: Instance, dur: number?, sweep: number?)
	local n = 28
	local total = math.rad(sweep or 260)
	local segs = {}
	local model = Instance.new("Model")
	model.Name = "Arco"
	for i = 1, n do
		local p = part({
			Name = "Seg",
			Size = Vector3.new(0.1, 0.1, 0.1),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 1,
			Parent = model,
		})
		segs[i] = p
	end
	model.Parent = parent
	local d = dur or 0.35
	animate(d, function(a)
		local head = math.clamp(a * 1.6, 0, 1) -- el arco crece
		local fade = math.clamp((a - 0.45) / 0.55, 0, 1)
		local r = radius * (1 + a * 0.25)
		for i, p in segs do
			local u = (i - 1) / (n - 1)
			if u > head then
				p.Transparency = 1
			else
				local ang0 = -total / 2 + total * u
				local ang1 = ang0 + total / n
				local p0 = cf:PointToWorldSpace(Vector3.new(math.cos(ang0) * r, 0, math.sin(ang0) * r))
				local p1 = cf:PointToWorldSpace(Vector3.new(math.cos(ang1) * r, 0, math.sin(ang1) * r))
				-- más grueso en el centro del arco
				local thick = 0.08 + 0.32 * math.sin(u * math.pi)
				p.Size = Vector3.new(thick, thick * 0.4, (p1 - p0).Magnitude + 0.05)
				p.CFrame = CFrame.lookAt((p0 + p1) / 2, p1, cf.UpVector)
				p.Transparency = fade + (1 - fade) * (0.05 + 0.6 * (1 - u) * (1 - head))
			end
		end
	end, function()
		model:Destroy()
	end)
end

----------------------------------------------------------------------
-- Cadena: eslabones (cada uno, 4 barras) del punto a al b. Devuelve una función que
-- muestra la cadena hasta "progreso" (0..1) y otra que la destruye.
----------------------------------------------------------------------
function Impactos.Cadena(a: Vector3, b: Vector3, parent: Instance): ((number) -> (), () -> ())
	local model = Instance.new("Model")
	model.Name = "Cadena"
	local dir = (b - a)
	local len = dir.Magnitude
	local step = 0.78
	local count = math.floor(len / step)
	local links: { { BasePart } } = {}
	local color = Color3.fromRGB(205, 205, 210)
	for i = 0, count - 1 do
		local center = a + dir.Unit * (i + 0.5) * step
		local cf = CFrame.lookAt(center, center + dir) * CFrame.Angles(0, 0, if i % 2 == 0 then 0 else math.rad(90))
		local pieces = {}
		for side = -1, 1, 2 do
			table.insert(pieces, part({ Name = "Barra", Size = Vector3.new(0.12, 0.12, 0.9), CFrame = cf * CFrame.new(side * 0.2, 0, 0), Color = color, Material = Enum.Material.Metal, Reflectance = 0.3, Transparency = 1, Parent = model }))
			table.insert(pieces, part({ Name = "Barra", Size = Vector3.new(0.52, 0.12, 0.12), CFrame = cf * CFrame.new(0, 0, side * 0.45), Color = color, Material = Enum.Material.Metal, Reflectance = 0.3, Transparency = 1, Parent = model }))
		end
		links[i + 1] = pieces
	end
	model.Parent = parent
	local shown = 0
	local function show(progress: number)
		local want = math.floor(progress * #links + 0.5)
		if want == shown then
			return
		end
		for i, pieces in links do
			local vis = i <= want
			for _, p in pieces do
				p.Transparency = if vis then 0 else 1
			end
		end
		shown = want
	end
	return show, function()
		model:Destroy()
	end
end

----------------------------------------------------------------------
-- Pinchos negros que salen del suelo alrededor de un punto
----------------------------------------------------------------------
function Impactos.Pinchos(center: Vector3, radius: number, count: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Pinchos"
	local rng = Random.new(11)
	local made = 0
	while made < count do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = radius * rng:NextNumber(0.55, 1.25)
		local pos = Vector3.new(center.X + math.cos(a) * r, 0, center.Z + math.sin(a) * r)
		-- no delante de la cámara (que suele estar del lado +Z)
		if pos.Z > 2 and math.abs(pos.X) < 26 then
			continue
		end
		made += 1
		local h = rng:NextNumber(3, 9)
		local w = rng:NextNumber(0.8, 2)
		local final = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35)) * CFrame.new(0, h / 2 - 0.5, 0)
		local spike = part({
			Name = "Pincho",
			Size = Vector3.new(w, h, w),
			CFrame = final * CFrame.new(0, -h, 0),
			Color = Color3.fromRGB(18, 10, 12),
			Material = Enum.Material.Basalt,
			CastShadow = true,
			Parent = model,
		})
		animate(0.25, function(alpha)
			local e = 1 - (1 - alpha) ^ 3
			spike.CFrame = final * CFrame.new(0, -h * (1 - e), 0)
		end)
		local tip = part({
			Name = "Punta",
			Size = Vector3.new(w * 0.7, w * 0.7, w * 0.7),
			Color = Color3.fromRGB(255, 40, 40),
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			Parent = model,
		})
		animate(0.25, function(alpha)
			local e = 1 - (1 - alpha) ^ 3
			tip.CFrame = final * CFrame.new(0, -h * (1 - e) + h / 2, 0) * CFrame.Angles(0.6, 0.6, 0)
		end)
	end
	model.Parent = parent
	return model
end

----------------------------------------------------------------------
-- Rocas flotando alrededor (durante el dominio)
----------------------------------------------------------------------
function Impactos.Rocas(center: Vector3, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Rocas"
	local rng = Random.new(5)
	local rocks = {}
	for _ = 1, 22 do
		local s = rng:NextNumber(0.6, 2.4)
		local r = rng:NextNumber(10, 30)
		local a = rng:NextNumber(0, math.pi * 2)
		local y = rng:NextNumber(2, 16)
		local p = part({
			Name = "Roca",
			Size = Vector3.new(s, s * rng:NextNumber(0.6, 1.2), s * rng:NextNumber(0.7, 1.3)),
			Color = Color3.fromRGB(30, 14, 16),
			Material = Enum.Material.Basalt,
			CastShadow = true,
			Parent = model,
		})
		table.insert(rocks, { p = p, r = r, a = a, y = y, spin = rng:NextUnitVector(), w = rng:NextNumber(0.05, 0.2) })
	end
	model.Parent = parent
	local t = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent then
			conn:Disconnect()
			return
		end
		t += dt
		for _, k in rocks do
			local a = k.a + t * k.w
			k.p.CFrame = CFrame.new(center + Vector3.new(math.cos(a) * k.r, k.y + math.sin(t * 1.3 + k.a) * 0.6, math.sin(a) * k.r)) * CFrame.fromAxisAngle(k.spin, t * 0.8)
		end
	end)
	return model
end

return Impactos
