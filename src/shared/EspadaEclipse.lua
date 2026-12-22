--!strict
-- Espada del Eclipse: espadón negro con aspecto de arma legendaria y peligrosa.
--   · hoja negra ancha que se ensancha hacia la punta, filo de acero oscuro y un núcleo
--     rojo incandescente que recorre la acanaladura hasta casi la punta
--   · púas en forma de garfio en los dos filos, cerca de la guarda
--   · guarda con cuernos curvados hacia arriba, púas hacia abajo y un ojo rojo de pupila
--     rasgada en cada cara
--   · puño de cuero granate con tiras negras y virolas con anillo incandescente
--   · pomo con cuatro pinchos, punta inferior y gemas rojas
--   · aura de brasas y humo oscuro alrededor de la hoja
-- EspadaEclipse.Build() devuelve un Model con PrimaryPart "Handle"; la hoja apunta a +Y.

local Forja = require(script.Parent.Forja)

local Eclipse = {}

local NEON_RED = Color3.fromRGB(255, 42, 30)

local STYLE = {
	Filo = { Color = Color3.fromRGB(72, 74, 84), Material = Enum.Material.Metal, Reflectance = 0.22 },
	Plano = { Color = Color3.fromRGB(16, 16, 20), Material = Enum.Material.Metal, Reflectance = 0.08 },
	Pared = { Color = Color3.fromRGB(40, 8, 10), Material = Enum.Material.Metal, Reflectance = 0 },
	Nucleo = { Color = NEON_RED, Material = Enum.Material.Neon, Reflectance = 0 },
	Negro = { Color = Color3.fromRGB(22, 22, 26), Material = Enum.Material.Metal, Reflectance = 0.12 },
	Grana = { Color = Color3.fromRGB(105, 12, 20), Material = Enum.Material.Metal, Reflectance = 0.05 },
	Brasa = { Color = NEON_RED, Material = Enum.Material.Neon, Reflectance = 0 },
	Cuero = { Color = Color3.fromRGB(38, 6, 10), Material = Enum.Material.Leather, Reflectance = 0 },
	Tira = { Color = Color3.fromRGB(14, 14, 16), Material = Enum.Material.Leather, Reflectance = 0 },
}

local LENGTH = 3.8
local RINGS: { Forja.Ring } = {
	{ y = 0, w = 0.25, h = 0.066, bevel = 0.09, f = 0.06, d = 0 },
	{ y = 0.16, w = 0.255, h = 0.066, bevel = 0.09, f = 0.06, d = 0.034 },
	{ y = LENGTH * 0.5, w = 0.285, h = 0.063, bevel = 0.095, f = 0.055, d = 0.034 },
	{ y = LENGTH * 0.7, w = 0.3, h = 0.058, bevel = 0.095, f = 0.035, d = 0.016 },
	{ y = LENGTH * 0.8, w = 0.27, h = 0.052, bevel = 0.09, f = 0.025, d = 0 },
	{ y = LENGTH * 0.9, w = 0.165, h = 0.037, bevel = 0.07, f = 0.014, d = 0 },
}

local GUARD_Y = -0.12
local GRIP_TOP = GUARD_Y - 0.15
local GRIP_BOTTOM = GRIP_TOP - 1.0

-- púas en garfio que salen de los filos, apuntando hacia la punta
local function buildBarbs(model: Model)
	for _, range in { { 0.22, 0.46 }, { 0.6, 0.84 } } do
		local ya, yb = range[1], range[2]
		local ym = (ya + yb) / 2
		local w, h = 0.258, 0.06
		for _, sx in { 1, -1 } do
			Forja.pyramid(model, {
				Vector3.new(sx * (w - 0.01), ya, 0),
				Vector3.new(sx * (w - 0.07), ym, h * 0.9),
				Vector3.new(sx * (w - 0.01), yb, 0),
				Vector3.new(sx * (w - 0.07), ym, -h * 0.9),
			}, Vector3.new(sx * (w + 0.18), yb + 0.12, 0), STYLE.Filo, "Pua")
		end
	end
end

local function buildGuard(model: Model)
	-- cuerpo central
	Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, 0), Vector3.new(0.62, 0.3, 0.3), STYLE.Negro, "Guarda")
	Forja.ellipsoid(model, Vector3.new(0, GUARD_Y - 0.04, 0), Vector3.new(0.38, 0.36, 0.33), STYLE.Grana, "Guarda")
	-- ojo rojo con pupila rasgada en cada cara
	for _, sz in { 1, -1 } do
		Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, sz * 0.15), Vector3.new(0.26, 0.15, 0.05), STYLE.Negro, "Parpado")
		Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, sz * 0.165), Vector3.new(0.18, 0.09, 0.05), STYLE.Brasa, "Ojo")
		Forja.ellipsoid(model, Vector3.new(0, GUARD_Y, sz * 0.186), Vector3.new(0.025, 0.08, 0.02), STYLE.Tira, "Pupila")
	end
	-- cuernos que suben hacia la hoja y se curvan hacia dentro en la punta
	for _, sx in { 1, -1 } do
		local pts = {}
		for i = 0, 14 do
			local t = i / 14
			local x = 0.22 + 0.46 * math.sin(t * math.pi * 0.62)
			local y = GUARD_Y + 0.04 + 0.62 * t ^ 1.7
			table.insert(pts, Vector3.new(sx * x, y, 0))
		end
		Forja.curve(model, pts, 0.08, 0.014, STYLE.Negro, "Cuerno")
		Forja.ellipsoid(model, pts[#pts], Vector3.one * 0.04, STYLE.Brasa, "PuntaCuerno")
		-- anillos granate en la base del cuerno
		Forja.ellipsoid(model, pts[3], Vector3.new(0.11, 0.11, 0.11), STYLE.Grana, "Cuerno")
		-- púa inferior
		local low = {}
		for i = 0, 6 do
			local t = i / 6
			table.insert(low, Vector3.new(sx * (0.16 + 0.26 * t), GUARD_Y - 0.08 - 0.2 * t ^ 1.3, 0))
		end
		Forja.curve(model, low, 0.05, 0.01, STYLE.Grana, "PuaGuarda")
	end
	-- lengüeta en punta que sube por la hoja, con un filo de brasa
	for _, sz in { 1, -1 } do
		local z = sz * 0.07
		local inside = Vector3.new(0, 0.12, 0)
		Forja.triangle(model, Vector3.new(-0.14, 0, z), Vector3.new(0.14, 0, z), Vector3.new(0, 0.46, z * 0.9), inside, STYLE.Negro, "Lengueta")
		Forja.triangle(model, Vector3.new(-0.05, 0.02, z * 1.03), Vector3.new(0.05, 0.02, z * 1.03), Vector3.new(0, 0.3, z * 0.95), inside, STYLE.Brasa, "Lengueta")
	end
end

local function buildGrip(model: Model)
	local mid = (GRIP_TOP + GRIP_BOTTOM) / 2
	Forja.collar(model, mid, 0.085, 0.6, STYLE.Cuero, "Puno")
	Forja.collar(model, mid + 0.38, 0.078, 0.26, STYLE.Cuero, "Puno")
	Forja.collar(model, mid - 0.38, 0.078, 0.26, STYLE.Cuero, "Puno")
	local count = 10
	for i = 0, count - 1 do
		local y = GRIP_TOP - 0.08 - i * ((GRIP_TOP - GRIP_BOTTOM - 0.16) / (count - 1))
		local r = if math.abs(y - mid) < 0.3 then 0.091 else 0.085
		Forja.collar(model, y, r, 0.04, STYLE.Tira, "Tira", if i % 2 == 0 then 24 else -24)
	end
	for _, y in { GRIP_TOP, GRIP_BOTTOM } do
		Forja.collar(model, y, 0.105, 0.08, STYLE.Negro, "Virola")
		Forja.collar(model, y, 0.108, 0.02, STYLE.Brasa, "Virola")
	end
end

local function buildPommel(model: Model)
	local y = GRIP_BOTTOM - 0.16
	Forja.ellipsoid(model, Vector3.new(0, y, 0), Vector3.new(0.3, 0.28, 0.3), STYLE.Negro, "Pomo")
	-- cuatro pinchos alrededor
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local c = Vector3.new(0, y, 0) + dir * 0.11
		Forja.pyramid(model, {
			c + side * 0.05 + Vector3.yAxis * 0.05,
			c - side * 0.05 + Vector3.yAxis * 0.05,
			c - side * 0.05 - Vector3.yAxis * 0.05,
			c + side * 0.05 - Vector3.yAxis * 0.05,
		}, Vector3.new(0, y - 0.06, 0) + dir * 0.29, STYLE.Grana, "PinchoPomo")
	end
	-- punta inferior
	local b = y - 0.1
	Forja.pyramid(model, {
		Vector3.new(0.06, b, 0.06),
		Vector3.new(-0.06, b, 0.06),
		Vector3.new(-0.06, b, -0.06),
		Vector3.new(0.06, b, -0.06),
	}, Vector3.new(0, b - 0.26, 0), STYLE.Negro, "PuntaPomo")
	for _, sz in { 1, -1 } do
		Forja.ellipsoid(model, Vector3.new(0, y, sz * 0.14), Vector3.new(0.08, 0.08, 0.04), STYLE.Brasa, "Gema")
	end
end

-- brasas que suben y humo oscuro alrededor de la hoja, y luz roja
local function buildAura(model: Model)
	local aura = Forja.part("Part", model, { Color = Color3.new(), Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, "Aura")
	aura.Size = Vector3.new(0.6, LENGTH * 0.95, 0.16)
	aura.CFrame = CFrame.new(0, LENGTH * 0.47, 0)
	aura.Transparency = 1
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Brasas"
	embers.Shape = Enum.ParticleEmitterShape.Box
	embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 150, 70), Color3.fromRGB(200, 20, 20))
	embers.LightEmission = 1
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.07), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(1, 2)
	embers.Rate = 22
	embers.Speed = NumberRange.new(0.2, 0.6)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Acceleration = Vector3.new(0, 1.2, 0)
	embers.Drag = 1
	embers.Parent = aura
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Humo"
	smoke.Shape = Enum.ParticleEmitterShape.Box
	smoke.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	smoke.Color = ColorSequence.new(Color3.fromRGB(30, 0, 6))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new(0.25, 0.7)
	smoke.Lifetime = NumberRange.new(1.2, 2)
	smoke.Rate = 9
	smoke.Speed = NumberRange.new(0.1, 0.3)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Acceleration = Vector3.new(0, 0.6, 0)
	smoke.Parent = aura
	local glow = Instance.new("PointLight")
	glow.Color = NEON_RED
	glow.Range = 6
	glow.Brightness = 1.2
	glow.Parent = aura
end

function Eclipse.Build(): Model
	local model = Instance.new("Model")
	model.Name = "EspadaEclipse"
	Forja.blade(model, RINGS, Vector3.new(0, LENGTH, 0), {
		Filo = STYLE.Filo,
		Plano = STYLE.Plano,
		Pared = STYLE.Pared,
		Fondo = STYLE.Nucleo,
	})
	buildBarbs(model)
	buildGuard(model)
	buildGrip(model)
	buildPommel(model)
	buildAura(model)
	local handle = Forja.finish(model, GRIP_TOP, GRIP_BOTTOM)
	local light = Instance.new("PointLight")
	light.Color = NEON_RED
	light.Range = 4
	light.Brightness = 1
	light.Parent = handle
	return model
end

return Eclipse
