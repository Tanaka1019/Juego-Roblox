--!strict
-- Muneco: un personaje R6 de Roblox (cabeza, torso, brazos y piernas de bloque) con espada,
-- animado por código. Todas las piezas están ancladas y se colocan cada fotograma con
-- BulkMoveTo, así la misma pose sale igual en Studio (sin jugar) y en el juego.
--
-- La pose del brazo de la espada se describe con dos cosas, en el espacio del torso
-- (X derecha, Y arriba, Z atrás; delante es -Z):
--   Mano: punto al que apunta la mano derecha (el brazo es rígido, así que se queda a su alcance)
--   Hoja: dirección hacia la que apunta la hoja
-- El canto de la hoja mira hacia donde apunta el antebrazo, como al sujetar una espada de verdad.

local Muneco = {}

export type Pose = {
	Pos: Vector3, -- centro del torso en el mundo (si Suelo es true, la Y se calcula sola)
	Yaw: number, -- grados; 0 = mirando a -Z
	Lean: Vector3, -- inclinación del torso en grados {X adelante, Y giro, Z lado}
	Mano: Vector3,
	Hoja: Vector3,
	Izq: Vector3?, -- punto de la mano izquierda (si no, usa BrazoI)
	DosManos: boolean?,
	BrazoI: Vector3, -- ángulos del brazo izquierdo {X adelante, Y, Z hacia fuera}
	PiernaD: Vector3, -- ángulos de las piernas {X adelante, Y, Z hacia fuera}
	PiernaI: Vector3,
	Cabeza: Vector3,
	Suelo: boolean, -- pies en el suelo: ajusta la altura para que el pie más bajo toque Y=0
	SobreSuelo: boolean?, -- en el aire: si algún pie quedase bajo el suelo, lo sube
	Visible: boolean?,
}

export type Rig = {
	Model: Model,
	Parts: { [string]: BasePart },
	Sword: Model,
	Handle: BasePart,
	BladeBase: Vector3, -- en el espacio del Handle
	BladeTip: Vector3,
	Highlight: Highlight,
	LastCF: { [string]: CFrame },
	Offsets: { any },
}

local rad = math.rad
local ARM = 1.85 -- del hombro a la mano

local function rot(v: Vector3, mirror: boolean?): CFrame
	local x, y, z = v.X, v.Y, v.Z
	if mirror then
		y, z = -y, -z
	end
	return CFrame.Angles(0, rad(y), 0) * CFrame.Angles(rad(x), 0, 0) * CFrame.Angles(0, 0, rad(z))
end
Muneco.rot = rot

local function block(model: Model, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

export type Colores = { Cabeza: Color3, Torso: Color3, Brazos: Color3, Piernas: Color3, Borde: Color3?, SinCara: boolean? }

function Muneco.Build(name: string, colors: Colores, swordModule: any, swordScale: number): Rig
	local model = Instance.new("Model")
	model.Name = name
	local parts: { [string]: BasePart } = {}
	parts.Torso = block(model, "Torso", Vector3.new(2, 2, 1), colors.Torso)
	parts.Head = block(model, "Head", Vector3.new(2, 1, 1), colors.Cabeza)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = parts.Head
	if not colors.SinCara then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Face = Enum.NormalId.Front
		face.Parent = parts.Head
	end
	parts.RightArm = block(model, "Right Arm", Vector3.new(1, 2, 1), colors.Brazos)
	parts.LeftArm = block(model, "Left Arm", Vector3.new(1, 2, 1), colors.Brazos)
	parts.RightLeg = block(model, "Right Leg", Vector3.new(1, 2, 1), colors.Piernas)
	parts.LeftLeg = block(model, "Left Leg", Vector3.new(1, 2, 1), colors.Piernas)
	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.RigType = Enum.HumanoidRigType.R6
	hum.Parent = model
	model.PrimaryPart = parts.Torso

	-- espada a escala, todo anclado
	local sword = swordModule.Build()
	local tipY = 0
	for _, p in sword:GetDescendants() do
		if p:IsA("BasePart") then
			tipY = math.max(tipY, p.Position.Y + p.Size.Y / 2)
		end
	end
	sword:ScaleTo(swordScale)
	local handle = sword.PrimaryPart :: BasePart
	for _, p in sword:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
		elseif p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	sword.Parent = model
	local hc = handle.Position.Y -- el escalado es alrededor del Handle, que no se mueve
	local offsets = {}
	for _, p in sword:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(offsets, { p, handle.CFrame:ToObjectSpace(p.CFrame) })
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineColor = colors.Borde or Color3.new(1, 1, 1)
	highlight.OutlineTransparency = if colors.Borde then 0.1 else 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = model
	return {
		Model = model,
		Parts = parts,
		Sword = sword,
		Handle = handle,
		BladeBase = Vector3.new(0, (0.05 - hc) * swordScale, 0),
		BladeTip = Vector3.new(0, (tipY - hc) * swordScale, 0),
		Offsets = offsets,
		Highlight = highlight,
		LastCF = {},
	}
end

-- Brazo rígido del hombro hacia un punto: CFrame de la pieza del brazo
local function aimArm(torso: CFrame, shoulder: Vector3, target: Vector3, side: number): (CFrame, Vector3)
	local s = torso:PointToWorldSpace(shoulder)
	local t = torso:PointToWorldSpace(target)
	local dir = t - s
	if dir.Magnitude < 1e-3 then
		dir = -torso.UpVector
	end
	dir = dir.Unit
	local down = -dir -- el eje Y del brazo apunta del hombro hacia arriba
	local right = torso.RightVector
	local back = right:Cross(down)
	if back.Magnitude < 1e-3 then
		back = torso.LookVector * -1
	end
	back = back.Unit
	right = down:Cross(back).Unit
	local cf = CFrame.fromMatrix(s + dir * (ARM / 2 + 0.05), right, down, back)
	local _ = side
	return cf, s + dir * ARM
end

local function partFromAngles(torso: CFrame, pivot: Vector3, angles: Vector3, mirror: boolean): CFrame
	return torso * CFrame.new(pivot) * rot(angles, mirror) * CFrame.new(0, -1, 0)
end

-- CFrames de todas las piezas y de la espada para una pose
function Muneco.Solve(rig: Rig, pose: Pose): ({ [string]: CFrame }, CFrame)
	local yaw = CFrame.Angles(0, rad(pose.Yaw), 0)
	-- La cintura de una persona solo se dobla un poco: hacia delante hasta 25 grados, hacia
	-- atrás y a los lados unos 12 y gira unos 35. Lo que pase de ahí inclina el cuerpo entero
	-- (caer, salir despedido, tumbarse), con las piernas incluidas.
	local l = pose.Lean
	local waist = Vector3.new(math.clamp(l.X, -12, 25), math.clamp(l.Y, -35, 35), math.clamp(l.Z, -12, 12))
	local whole = l - waist
	local lean = rot(Vector3.new(-waist.X, waist.Y, waist.Z))
	local body = rot(Vector3.new(-whole.X, whole.Y, whole.Z))
	local function build(pos: Vector3): ({ [string]: CFrame }, CFrame)
		-- el torso se dobla desde la cadera; las piernas cuelgan de la cadera
		local hips = CFrame.new(pos - Vector3.new(0, 1, 0)) * yaw * body
		local torso = hips * lean * CFrame.new(0, 1, 0)
		local cfs: { [string]: CFrame } = {}
		cfs.Torso = torso
		cfs.Head = torso * CFrame.new(0, 1, 0) * rot(pose.Cabeza) * CFrame.new(0, 0.5, 0)
		cfs.RightLeg = partFromAngles(hips * CFrame.new(0, 1, 0), Vector3.new(0.5, -1, 0), pose.PiernaD, false)
		cfs.LeftLeg = partFromAngles(hips * CFrame.new(0, 1, 0), Vector3.new(-0.5, -1, 0), pose.PiernaI, true)
		-- brazo de la espada
		local armCF, hand = aimArm(torso, Vector3.new(1.5, 0.5, 0), pose.Mano, 1)
		cfs.RightArm = armCF
		local bladeDir = torso:VectorToWorldSpace(pose.Hoja).Unit
		local armDir = (hand - torso:PointToWorldSpace(Vector3.new(1.5, 0.5, 0))).Unit
		local edge = armDir - bladeDir * armDir:Dot(bladeDir)
		if edge.Magnitude < 0.05 then
			edge = torso.LookVector - bladeDir * torso.LookVector:Dot(bladeDir)
		end
		edge = edge.Unit
		local zAxis = edge:Cross(bladeDir).Unit
		local swordCF = CFrame.fromMatrix(hand, edge, bladeDir, zAxis)
		-- mano izquierda
		if pose.DosManos then
			local left = swordCF:PointToWorldSpace(Vector3.new(0, -0.55, 0))
			cfs.LeftArm = aimArm(torso, Vector3.new(-1.5, 0.5, 0), torso:PointToObjectSpace(left), -1)
		elseif pose.Izq then
			cfs.LeftArm = aimArm(torso, Vector3.new(-1.5, 0.5, 0), pose.Izq, -1)
		else
			cfs.LeftArm = partFromAngles(torso, Vector3.new(-1.5, 0.5, 0), pose.BrazoI, true)
		end
		return cfs, swordCF
	end
	local cfs, swordCF = build(pose.Pos)
	if pose.Suelo or pose.SobreSuelo then
		local lowest = math.huge
		for _, n in { "RightLeg", "LeftLeg" } do
			local c = cfs[n]
			for _, sx in { -0.5, 0.5 } do
				for _, sz in { -0.5, 0.5 } do
					lowest = math.min(lowest, c:PointToWorldSpace(Vector3.new(sx, -1, sz)).Y)
				end
			end
		end
		if pose.Suelo or lowest < 0 then
			cfs, swordCF = build(pose.Pos + Vector3.new(0, -lowest, 0))
		end
	end
	return cfs, swordCF
end

function Muneco.Apply(rig: Rig, pose: Pose)
	local cfs, swordCF = Muneco.Solve(rig, pose)
	local parts, frames = {}, {}
	for name, cf in cfs do
		table.insert(parts, rig.Parts[name])
		table.insert(frames, cf)
		rig.LastCF[name] = cf
	end
	-- la espada entera sigue al Handle
	for _, o in rig.Offsets do
		table.insert(parts, o[1])
		table.insert(frames, swordCF * o[2])
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	rig.LastCF.Sword = swordCF
end

-- Hoja en el mundo (base y punta) para una CFrame de espada
function Muneco.Blade(rig: Rig, swordCF: CFrame?): (Vector3, Vector3)
	local cf = swordCF or rig.Handle.CFrame
	return cf:PointToWorldSpace(rig.BladeBase), cf:PointToWorldSpace(rig.BladeTip)
end

return Muneco
