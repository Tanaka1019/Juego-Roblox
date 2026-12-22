--!strict
-- Efectos: chispas de choque, destellos, ondas expansivas, polvo, cargas de energía, onda
-- cortante y estelas de espada. Todo con piezas Neon, luces y ParticleEmitter (sin texturas
-- subidas). Pensado para ejecutarse en el cliente.

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Efectos = {}

local function anchoredPart(props: { [string]: any }): Part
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

local function sphere(p: Part)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
end

local function tween(obj: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

-- Emisor suelto en un punto, para ráfagas con :Emit()
local function emitterAt(pos: Vector3, parent: Instance): (Part, Attachment)
	local holder = anchoredPart({ Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1, CFrame = CFrame.new(pos), Parent = parent })
	local att = Instance.new("Attachment")
	att.Parent = holder
	return holder, att
end

----------------------------------------------------------------------
-- Choque de espadas: chispas, destello, onda y luz
----------------------------------------------------------------------
function Efectos.Clash(pos: Vector3, normal: Vector3, colorA: Color3, colorB: Color3, size: number, parent: Instance)
	size = size or 1
	local holder, att = emitterAt(pos, parent)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 170, 60))
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12 * size), NumberSequenceKeypoint.new(1, 0) })
	sparks.Squash = NumberSequence.new(-2.5)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(14 * size, 34 * size)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Acceleration = Vector3.new(0, -25, 0)
	sparks.Rate = 0
	sparks.Parent = att
	sparks:Emit(math.floor(45 * size))
	-- chispas de los colores de cada espada
	for _, c in { colorA, colorB } do
		local e = sparks:Clone()
		e.Color = ColorSequence.new(Color3.new(1, 1, 1), c)
		e.Parent = att
		e:Emit(math.floor(18 * size))
	end

	-- destello
	local flash = anchoredPart({
		Size = Vector3.one * 0.3,
		CFrame = CFrame.new(pos),
		Color = Color3.fromRGB(255, 245, 220),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	sphere(flash)
	tween(flash, 0.18, { Size = Vector3.one * 2.4 * size, Transparency = 1 })
	-- onda expansiva (disco perpendicular a "normal")
	local ring = anchoredPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.05, 0.5, 0.5),
		CFrame = CFrame.lookAt(pos, pos + normal) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 230, 180),
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		Parent = parent,
	})
	tween(ring, 0.35, { Size = Vector3.new(0.02, 7 * size, 7 * size), Transparency = 1 })
	-- luz
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 170)
	light.Range = 18 * size
	light.Brightness = 10
	light.Shadows = false
	light.Parent = holder
	tween(light, 0.4, { Brightness = 0 })
	Debris:AddItem(holder, 1.2)
	Debris:AddItem(flash, 0.3)
	Debris:AddItem(ring, 0.4)
end

----------------------------------------------------------------------
-- Polvo en el suelo (al frenar, aterrizar o salir corriendo)
----------------------------------------------------------------------
function Efectos.Dust(pos: Vector3, amount: number, parent: Instance)
	local holder, att = emitterAt(Vector3.new(pos.X, 0.2, pos.Z), parent)
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 135, 120))
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dust.Size = NumberSequence.new(0.6, 2.2)
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Speed = NumberRange.new(4, 9)
	dust.SpreadAngle = Vector2.new(80, 10)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Drag = 3
	dust.Acceleration = Vector3.new(0, 1.5, 0)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Rate = 0
	dust.Parent = att
	att.CFrame = CFrame.Angles(0, 0, 0)
	dust:Emit(math.floor(22 * (amount or 1)))
	Debris:AddItem(holder, 1.5)
end

----------------------------------------------------------------------
-- Carga de energía alrededor de la espada: partículas que entran, brillo y luz
-- Devuelve una función para apagarla.
----------------------------------------------------------------------
function Efectos.Charge(sword: Model, color: Color3, parent: Instance): () -> ()
	local handle = sword.PrimaryPart :: BasePart
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = sword
	highlight.Parent = parent
	tween(highlight, 0.5, { FillTransparency = 0.15, OutlineTransparency = 0 })

	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 1.5, 0)
	att.Parent = handle
	local inward = Instance.new("ParticleEmitter")
	inward.Shape = Enum.ParticleEmitterShape.Sphere
	inward.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	inward.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	inward.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	inward.LightEmission = 1
	inward.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.18), NumberSequenceKeypoint.new(1, 0) })
	inward.Squash = NumberSequence.new(-1.5)
	inward.Orientation = Enum.ParticleOrientation.VelocityParallel
	inward.Lifetime = NumberRange.new(0.35, 0.5)
	inward.Speed = NumberRange.new(8, 10)
	inward.Rate = 90
	inward.Parent = att
	-- el emisor se coloca con una esfera de radio 3 alrededor del punto
	local shell = anchoredPart({ Size = Vector3.one * 6, Transparency = 1, CFrame = handle.CFrame, Parent = parent })
	local follow = Instance.new("WeldConstraint")
	local _ = follow
	inward.Parent = nil
	local att2 = Instance.new("Attachment")
	att2.Parent = shell
	inward.Parent = att2
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 4
	light.Brightness = 0
	light.Parent = att
	tween(light, 0.6, { Brightness = 6, Range = 14 })
	local alive = true
	task.spawn(function()
		while alive do
			shell.CFrame = handle.CFrame * CFrame.new(0, 1.2, 0)
			task.wait()
		end
	end)
	return function()
		alive = false
		inward.Enabled = false
		tween(highlight, 0.3, { FillTransparency = 1, OutlineTransparency = 1 })
		tween(light, 0.3, { Brightness = 0 })
		Debris:AddItem(highlight, 0.4)
		Debris:AddItem(att, 0.4)
		Debris:AddItem(shell, 0.6)
	end
end

----------------------------------------------------------------------
-- Onda cortante: media luna de energía que avanza de "from" a "to"
----------------------------------------------------------------------
function Efectos.Wave(from: Vector3, to: Vector3, color: Color3, duration: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Onda"
	local dir = (to - from)
	local flatDir = Vector3.new(dir.X, 0, dir.Z).Unit
	local base = CFrame.lookAt(from, from + flatDir)
	-- media luna vertical hecha con segmentos neon
	local segs = 9
	local parts = {}
	for i = 0, segs - 1 do
		local a0 = math.rad(-75 + 150 * i / segs)
		local a1 = math.rad(-75 + 150 * (i + 1) / segs)
		local r = 2.6
		local p0 = Vector3.new(0, math.sin(a0) * r, -math.cos(a0) * r * 0.55)
		local p1 = Vector3.new(0, math.sin(a1) * r, -math.cos(a1) * r * 0.55)
		local mid = (p0 + p1) / 2
		local thick = 0.35 * math.cos((a0 + a1) / 2) + 0.05
		local seg = anchoredPart({
			Size = Vector3.new(0.12, (p1 - p0).Magnitude + 0.05, thick),
			Color = color,
			Material = Enum.Material.Neon,
			Parent = model,
		})
		local glow = anchoredPart({
			Size = Vector3.new(0.3, (p1 - p0).Magnitude + 0.1, thick * 2.2),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.7,
			Parent = model,
		})
		local localCF = CFrame.lookAt(mid, mid + (p1 - p0)) * CFrame.Angles(math.rad(90), 0, 0)
		table.insert(parts, { seg, localCF })
		table.insert(parts, { glow, localCF })
	end
	local holder, att = emitterAt(from, model)
	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	trail.LightEmission = 0.7
	trail.Size = NumberSequence.new(0.3, 0)
	trail.Lifetime = NumberRange.new(0.3, 0.5)
	trail.Speed = NumberRange.new(1, 3)
	trail.SpreadAngle = Vector2.new(180, 180)
	trail.Rate = 120
	trail.Shape = Enum.ParticleEmitterShape.Box
	trail.Parent = att
	holder.Size = Vector3.new(0.2, 4, 0.5)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 6
	light.Parent = holder
	model.Parent = parent
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local a = math.clamp((os.clock() - t0) / duration, 0, 1)
			local pos = from:Lerp(to, a)
			local cf = CFrame.lookAt(pos, pos + flatDir) * CFrame.Angles(0, 0, math.rad(25))
			local s = 1 + a * 0.3
			for _, entry in parts do
				local lcf = entry[2]
				entry[1].CFrame = cf * CFrame.new(lcf.Position * s) * lcf.Rotation
			end
			holder.CFrame = cf
			if a >= 1 then
				break
			end
			task.wait()
		end
		for _, entry in parts do
			tween(entry[1], 0.15, { Transparency = 1 })
		end
		trail.Enabled = false
		Debris:AddItem(model, 0.6)
	end)
	local _ = base
end

----------------------------------------------------------------------
-- Estela de la espada (Trail entre la base y la punta de la hoja)
----------------------------------------------------------------------
function Efectos.SwordTrail(handle: BasePart, base: Vector3, tip: Vector3, color: Color3): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = base
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Position = tip
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.14
	trail.MinLength = 0.02
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = handle
	return trail
end

----------------------------------------------------------------------
-- Columna de luz de victoria / fin
----------------------------------------------------------------------
function Efectos.Pillar(pos: Vector3, color: Color3, parent: Instance)
	local p = anchoredPart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(30, 0.2, 0.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		Parent = parent,
	})
	tween(p, 0.3, { Size = Vector3.new(30, 3, 3) })
	task.delay(0.35, function()
		tween(p, 0.8, { Size = Vector3.new(30, 0.05, 0.05), Transparency = 1 })
	end)
	Debris:AddItem(p, 1.3)
end

return Efectos
