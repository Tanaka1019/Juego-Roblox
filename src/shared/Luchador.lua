--!strict
-- Luchador: caballero con esqueleto propio para coreografías (sin Humanoid ni Animator).
--
-- Cada hueso es una pieza anclada invisible; la armadura va soldada a ella. Cada fotograma
-- se calculan las posiciones de los huesos a partir de una "pose":
--   · tronco y brazos con ángulos (FK): Root, Waist, Neck, RS/RE/RW (hombro, codo y muñeca
--     derechos) y LS/LE/LW (izquierdos, con Y y Z espejados para que los números valgan igual)
--   · piernas con cinemática inversa (IK): se dice dónde están los pies y se calculan cadera y
--     rodilla, así los pies no se hunden ni flotan
--
-- Ángulos en grados, aplicados como giro Y (horizontal) · X (hacia delante) · Z (hacia fuera)
-- (en Root, Waist y Neck, X positivo inclina el cuerpo hacia delante):
--   X positivo levanta el brazo hacia delante, Y positivo lo lleva hacia la izquierda del
--   personaje y Z positivo lo abre hacia fuera. El personaje mira hacia -Z.
-- La espada sale de la mano hacia delante: con el brazo colgando la hoja apunta al frente;
-- con muñeca X = -(hombro X + codo X) la hoja sigue la línea del antebrazo.

local Forja = require(script.Parent.Forja)

local Luchador = {}

local rad = math.rad

-- Medidas del cuerpo (studs)
local D = {
	Waist = 0.3, -- de la pelvis a la cintura
	Neck = 1.55, -- de la cintura al cuello
	ShoulderX = 0.85,
	ShoulderY = 1.35,
	Upper = 1.05, -- brazo
	Fore = 1.0, -- antebrazo
	HipX = 0.42,
	HipY = -0.12,
	Thigh = 1.3,
	Shin = 1.3,
	Ankle = 0.25, -- altura del tobillo sobre el suelo
}
Luchador.D = D

export type Pose = { [string]: { number } }

-- Giro Y · X · Z (en grados). mirror = true para el lado izquierdo.
local function rot(v: { number }?, mirror: boolean?, spine: boolean?): CFrame
	if not v then
		return CFrame.identity
	end
	local x, y, z = v[1] or 0, v[2] or 0, v[3] or 0
	if spine then
		x = -x -- en el tronco y la cabeza, X positivo inclina hacia delante
	end
	if mirror then
		y, z = -y, -z
	end
	return CFrame.Angles(0, rad(y), 0) * CFrame.Angles(rad(x), 0, 0) * CFrame.Angles(0, 0, rad(z))
end
Luchador.rot = rot

----------------------------------------------------------------------
-- Estilos de los dos caballeros
----------------------------------------------------------------------
local function S(r: number, g: number, b: number, mat: Enum.Material, refl: number?): Forja.Style
	return { Color = Color3.fromRGB(r, g, b), Material = mat, Reflectance = refl or 0 }
end

Luchador.Estilos = {
	Aurora = {
		Armadura = S(196, 202, 214, Enum.Material.Metal, 0.08),
		Detalle = S(200, 148, 62, Enum.Material.Metal, 0.05),
		Traje = S(32, 58, 130, Enum.Material.Fabric),
		Guante = S(60, 40, 28, Enum.Material.Leather),
		Capa = S(36, 82, 200, Enum.Material.Fabric),
		CapaBorde = S(200, 148, 62, Enum.Material.Fabric),
		Brillo = S(110, 200, 255, Enum.Material.Neon),
		Cuernos = false,
	},
	Eclipse = {
		Armadura = S(26, 26, 32, Enum.Material.Metal, 0.12),
		Detalle = S(110, 12, 22, Enum.Material.Metal, 0.05),
		Traje = S(18, 12, 14, Enum.Material.Fabric),
		Guante = S(20, 16, 18, Enum.Material.Leather),
		Capa = S(36, 6, 12, Enum.Material.Fabric),
		CapaBorde = S(110, 12, 22, Enum.Material.Fabric),
		Brillo = S(255, 42, 30, Enum.Material.Neon),
		Cuernos = true,
	},
}

----------------------------------------------------------------------
-- Construcción
----------------------------------------------------------------------
type Bone = { Part: BasePart }

export type Fighter = {
	Model: Model,
	Bones: { [string]: BasePart },
	Cape: { BasePart },
	Sword: Model,
	SwordHandle: BasePart,
	BladeBase: Vector3, -- en el espacio del Handle de la espada
	BladeTip: Vector3,
	Style: any,
	CapeAngles: { number },
}

local BONE_STYLE: Forja.Style = { Color = Color3.new(), Material = Enum.Material.SmoothPlastic, Reflectance = 0 }

local function newBone(model: Model, name: string): BasePart
	local p = Forja.part("Part", model, BONE_STYLE, name)
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CFrame = CFrame.identity
	return p
end

-- capsula a lo largo de -Y desde y0 hasta y1
local function capsule(folder: Instance, y0: number, y1: number, r: number, style: Forja.Style, name: string)
	Forja.rod(folder, Vector3.new(0, y0, 0), Vector3.new(0, y1, 0), r, style, name)
	Forja.ellipsoid(folder, Vector3.new(0, y0, 0), Vector3.one * r * 2, style, name)
	Forja.ellipsoid(folder, Vector3.new(0, y1, 0), Vector3.one * r * 2, style, name)
end

-- Suelda a "bone" todas las piezas de "folder" (construidas con el hueso en el origen)
local function attach(bone: BasePart, folder: Instance)
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then
			local w = Instance.new("WeldConstraint")
			w.Part0 = bone
			w.Part1 = p
			w.Parent = p
			p.Anchored = false
		end
	end
end

local function buildBone(model: Model, name: string, build: (Instance) -> ()): BasePart
	local bone = newBone(model, name)
	local folder = Instance.new("Folder")
	folder.Name = name .. "_Pieza"
	folder.Parent = model
	build(folder)
	attach(bone, folder)
	return bone
end

function Luchador.Build(styleName: string, swordModule: any, swordScale: number): Fighter
	local st = Luchador.Estilos[styleName]
	local model = Instance.new("Model")
	model.Name = "Luchador" .. styleName
	local bones: { [string]: BasePart } = {}

	bones.Pelvis = buildBone(model, "Pelvis", function(f)
		Forja.ellipsoid(f, Vector3.new(0, 0, 0), Vector3.new(1.15, 0.8, 0.8), st.Traje, "Cadera")
		Forja.ellipsoid(f, Vector3.new(0, 0.25, 0), Vector3.new(1.2, 0.24, 0.86), st.Detalle, "Cinturon")
		Forja.ellipsoid(f, Vector3.new(0, 0.25, -0.42), Vector3.new(0.26, 0.2, 0.1), st.Brillo, "Hebilla")
		-- faldones de placas
		for _, sx in { -1, 1 } do
			local plate = Forja.part("Part", f, st.Armadura, "Faldon")
			plate.Size = Vector3.new(0.5, 0.55, 0.08)
			plate.CFrame = CFrame.new(sx * 0.32, -0.2, -0.4) * CFrame.Angles(rad(12), 0, rad(sx * 6))
			local side = Forja.part("Part", f, st.Armadura, "Faldon")
			side.Size = Vector3.new(0.08, 0.6, 0.55)
			side.CFrame = CFrame.new(sx * 0.6, -0.2, 0) * CFrame.Angles(0, 0, rad(sx * 12))
		end
	end)

	bones.Torso = buildBone(model, "Torso", function(f)
		Forja.ellipsoid(f, Vector3.new(0, 0.3, 0), Vector3.new(1.05, 0.8, 0.72), st.Traje, "Vientre")
		Forja.ellipsoid(f, Vector3.new(0, 0.95, 0), Vector3.new(1.5, 1.25, 0.9), st.Armadura, "Peto")
		Forja.ellipsoid(f, Vector3.new(0, 1.0, -0.12), Vector3.new(1.1, 0.95, 0.75), st.Armadura, "Peto")
		Forja.ellipsoid(f, Vector3.new(0, 0.95, -0.47), Vector3.new(0.22, 0.22, 0.1), st.Brillo, "Emblema")
		Forja.ellipsoid(f, Vector3.new(0, 0.95, -0.45), Vector3.new(0.36, 0.36, 0.08), st.Detalle, "Emblema")
		Forja.ellipsoid(f, Vector3.new(0, 1.5, 0), Vector3.new(0.85, 0.34, 0.62), st.Detalle, "Gorguera")
	end)

	bones.Head = buildBone(model, "Head", function(f)
		Forja.rod(f, Vector3.new(0, -0.05, 0), Vector3.new(0, 0.25, 0), 0.2, st.Traje, "Cuello")
		Forja.ellipsoid(f, Vector3.new(0, 0.55, 0.02), Vector3.new(0.92, 1.0, 1.0), st.Armadura, "Yelmo")
		Forja.ellipsoid(f, Vector3.new(0, 0.48, -0.36), Vector3.new(0.7, 0.55, 0.4), st.Armadura, "Visera")
		Forja.ellipsoid(f, Vector3.new(0, 0.55, -0.48), Vector3.new(0.56, 0.07, 0.12), st.Brillo, "Ojos")
		Forja.ellipsoid(f, Vector3.new(0, 0.82, 0.02), Vector3.new(0.14, 0.4, 0.95), st.Detalle, "Cresta")
		if st.Cuernos then
			for _, sx in { -1, 1 } do
				local pts = {}
				for i = 0, 10 do
					local t = i / 10
					table.insert(pts, Vector3.new(sx * (0.38 + 0.35 * math.sin(t * 1.6)), 0.7 + 0.65 * t ^ 1.3, 0.1 + 0.35 * t))
				end
				Forja.curve(f, pts, 0.11, 0.015, st.Armadura, "Cuerno")
				Forja.ellipsoid(f, pts[#pts], Vector3.one * 0.05, st.Brillo, "PuntaCuerno")
			end
		else
			-- penacho azul
			for i = 0, 4 do
				local t = i / 4
				Forja.ellipsoid(f, Vector3.new(0, 1.0 - 0.15 * t, 0.15 + 0.32 * t), Vector3.new(0.18, 0.3, 0.3), st.Capa, "Penacho")
			end
		end
	end)

	for _, side in { "R", "L" } do
		bones["Upper" .. side] = buildBone(model, "Upper" .. side, function(f)
			local sx = if side == "R" then 1 else -1
			Forja.ellipsoid(f, Vector3.new(sx * 0.06, 0.08, 0), Vector3.new(0.82, 0.62, 0.8), st.Armadura, "Hombrera")
			Forja.ellipsoid(f, Vector3.new(sx * 0.06, -0.12, 0), Vector3.new(0.86, 0.16, 0.84), st.Detalle, "Hombrera")
			capsule(f, -0.15, -0.9, 0.19, st.Traje, "Brazo")
			Forja.ellipsoid(f, Vector3.new(0, -1.03, 0.02), Vector3.one * 0.42, st.Armadura, "Codera")
		end)
		bones["Fore" .. side] = buildBone(model, "Fore" .. side, function(f)
			capsule(f, -0.05, -0.85, 0.16, st.Traje, "Antebrazo")
			Forja.ellipsoid(f, Vector3.new(0, -0.62, 0), Vector3.new(0.44, 0.66, 0.44), st.Armadura, "Brazal")
			Forja.collar(f, -0.92, 0.22, 0.08, st.Detalle, "Brazal")
		end)
		bones["Hand" .. side] = buildBone(model, "Hand" .. side, function(f)
			Forja.ellipsoid(f, Vector3.new(0, -0.14, -0.02), Vector3.new(0.32, 0.36, 0.36), st.Guante, "Puno")
		end)
		bones["Thigh" .. side] = buildBone(model, "Thigh" .. side, function(f)
			capsule(f, 0, -1.2, 0.26, st.Traje, "Muslo")
			Forja.ellipsoid(f, Vector3.new(0, -0.55, -0.04), Vector3.new(0.58, 1.0, 0.6), st.Armadura, "Quijote")
			Forja.ellipsoid(f, Vector3.new(0, -1.3, -0.08), Vector3.one * 0.44, st.Armadura, "Rodillera")
			Forja.ellipsoid(f, Vector3.new(0, -1.3, -0.2), Vector3.one * 0.16, st.Detalle, "Rodillera")
		end)
		bones["Shin" .. side] = buildBone(model, "Shin" .. side, function(f)
			capsule(f, -0.05, -1.2, 0.2, st.Armadura, "Greba")
			Forja.ellipsoid(f, Vector3.new(0, -0.5, 0.06), Vector3.new(0.46, 0.85, 0.52), st.Armadura, "Greba")
		end)
		bones["Foot" .. side] = buildBone(model, "Foot" .. side, function(f)
			Forja.ellipsoid(f, Vector3.new(0, -0.08, -0.16), Vector3.new(0.44, 0.34, 0.82), st.Armadura, "Bota")
			Forja.ellipsoid(f, Vector3.new(0, -0.2, -0.14), Vector3.new(0.46, 0.1, 0.86), st.Guante, "Suela")
		end)
	end

	-- capa en tres tramos (se mueve sola según la velocidad)
	local cape = {}
	for i = 1, 3 do
		local w = 1.35 - (i - 1) * (if st.Cuernos then 0.2 else 0.08)
		cape[i] = buildBone(model, "Capa" .. i, function(f)
			local p = Forja.part("Part", f, st.Capa, "Capa")
			p.Size = Vector3.new(w, 0.95, 0.05)
			p.CFrame = CFrame.new(0, -0.47, 0)
			if i == 3 then
				local edge = Forja.part("Part", f, st.CapaBorde, "CapaBorde")
				edge.Size = Vector3.new(w + 0.02, 0.1, 0.06)
				edge.CFrame = CFrame.new(0, -0.92, 0)
			end
		end)
	end

	-- espada en la mano derecha
	local sword = swordModule.Build() :: Model
	local handle = sword.PrimaryPart :: BasePart
	local _, size = sword:GetBoundingBox()
	local top = 0
	for _, p in sword:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Punta" then
			top = math.max(top, p.Position.Y + p.Size.Y / 2)
		end
	end
	local hc = handle.Position.Y
	sword:ScaleTo(swordScale)
	local _ = size
	for _, p in sword:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
		end
	end
	sword.Parent = model
	-- luces de la espada más suaves (si no, tiñen al otro luchador)
	for _, l in sword:GetDescendants() do
		if l:IsA("PointLight") then
			l.Range = math.min(l.Range, 3)
			l.Brightness = math.min(l.Brightness, 0.6)
		end
	end

	local fighter: Fighter = {
		Model = model,
		Bones = bones,
		Cape = cape,
		Sword = sword,
		SwordHandle = handle,
		BladeBase = Vector3.new(0, (0 - hc) * swordScale, 0),
		BladeTip = Vector3.new(0, (math.max(top, 3) - hc) * swordScale, 0),
		Style = st,
		CapeAngles = { 0, 0, 0 },
	}
	-- la espada va pegada a la mano (la mano es un hueso anclado)
	handle.Anchored = true
	return fighter
end

----------------------------------------------------------------------
-- Poner una pose
----------------------------------------------------------------------
export type State = {
	Pos: Vector3, -- pelvis en el mundo
	Yaw: number, -- grados
	Pose: Pose,
	FootL: Vector3, -- puntos de apoyo de los pies (suelo) en el mundo
	FootR: Vector3,
	FootPitchL: number?,
	FootPitchR: number?,
}

-- Mano -> espada: la hoja (+Y de la espada) sale hacia -Z de la mano
local GRIP = CFrame.new(0, -0.16, -0.02) * CFrame.Angles(rad(-90), 0, 0) * CFrame.new(0, -0.12, 0)

local function legIK(hip: Vector3, ankle: Vector3, forward: Vector3): (CFrame, CFrame)
	local a, b = D.Thigh, D.Shin
	local d = ankle - hip
	local L = math.clamp(d.Magnitude, 0.2, a + b - 0.002)
	local dn = if d.Magnitude > 1e-4 then d.Unit else Vector3.new(0, -1, 0)
	local fwd = forward - dn * forward:Dot(dn)
	if fwd.Magnitude < 1e-3 then
		fwd = Vector3.new(0, 0, -1)
	end
	local back = -fwd.Unit
	local up = -dn
	local right = up:Cross(back)
	local base = CFrame.fromMatrix(hip, right, up, back)
	local alpha = math.acos(math.clamp((a * a + L * L - b * b) / (2 * a * L), -1, 1))
	local gamma = math.acos(math.clamp((a * a + b * b - L * L) / (2 * a * b), -1, 1))
	local thigh = base * CFrame.Angles(alpha, 0, 0)
	local shin = thigh * CFrame.new(0, -a, 0) * CFrame.Angles(-(math.pi - gamma), 0, 0)
	return thigh, shin
end

function Luchador.Apply(f: Fighter, s: State, dt: number?)
	local pose = s.Pose
	local yawCF = CFrame.Angles(0, rad(s.Yaw), 0)
	local pelvis = CFrame.new(s.Pos) * yawCF * rot(pose.Root, false, true)
	local torso = pelvis * CFrame.new(0, D.Waist, 0) * rot(pose.Waist, false, true)
	local head = torso * CFrame.new(0, D.Neck, 0) * rot(pose.Neck, false, true)
	local upperR = torso * CFrame.new(D.ShoulderX, D.ShoulderY, 0) * rot(pose.RS)
	local foreR = upperR * CFrame.new(0, -D.Upper, 0) * rot(pose.RE)
	local handR = foreR * CFrame.new(0, -D.Fore, 0) * rot(pose.RW)
	local upperL = torso * CFrame.new(-D.ShoulderX, D.ShoulderY, 0) * rot(pose.LS, true)
	local foreL = upperL * CFrame.new(0, -D.Upper, 0) * rot(pose.LE, true)
	local handL = foreL * CFrame.new(0, -D.Fore, 0) * rot(pose.LW, true)

	local forward = yawCF.LookVector
	local cfs: { [string]: CFrame } = {
		Pelvis = pelvis,
		Torso = torso,
		Head = head,
		UpperR = upperR,
		ForeR = foreR,
		HandR = handR,
		UpperL = upperL,
		ForeL = foreL,
		HandL = handL,
	}
	for _, side in { "L", "R" } do
		local sx = if side == "R" then 1 else -1
		local hip = (pelvis * CFrame.new(sx * D.HipX, D.HipY, 0)).Position
		local foot = if side == "L" then s.FootL else s.FootR
		local ankle = foot + Vector3.new(0, D.Ankle, 0)
		-- las rodillas miran un poco hacia fuera
		local kneeDir = (forward + yawCF.RightVector * sx * 0.25).Unit
		local thigh, shin = legIK(hip, ankle, kneeDir)
		cfs["Thigh" .. side] = thigh
		cfs["Shin" .. side] = shin
		local pitch = (if side == "L" then s.FootPitchL else s.FootPitchR) or 0
		cfs["Foot" .. side] = CFrame.new((shin * CFrame.new(0, -D.Shin, 0)).Position) * yawCF * CFrame.Angles(rad(pitch), 0, 0)
	end

	-- capa: cuelga del cuello por detrás y se levanta con la velocidad
	local prev = f.Model:GetAttribute("PrevPos") :: Vector3?
	local vel = Vector3.zero
	if prev and dt and dt > 0 then
		vel = (s.Pos - prev) / dt
	end
	f.Model:SetAttribute("PrevPos", s.Pos)
	local localVel = torso.Rotation:Inverse() * vel
	local lift = math.clamp(-localVel.Z * 4 + math.abs(localVel.X) * 2 + math.max(0, localVel.Y) * 2, 0, 70)
	local swayT = os.clock()
	local capeCF = torso * CFrame.new(0, 1.45, 0.42)
	local parts = { "Capa1", "Capa2", "Capa3" }
	for i, name in parts do
		local target = 8 + lift * (0.6 + i * 0.25) + math.sin(swayT * 2.3 + i) * 3
		local cur = f.CapeAngles[i]
		cur += (target - cur) * math.clamp((dt or 0.016) * 8, 0, 1)
		f.CapeAngles[i] = cur
		local base = if i == 1 then capeCF else capeCF
		capeCF = base * CFrame.Angles(rad(-cur / (if i == 1 then 1 else 2)), 0, 0)
		cfs[name] = capeCF
		capeCF = capeCF * CFrame.new(0, -0.95, 0)
	end

	local partsList, cfList = {}, {}
	for name, cf in cfs do
		local bone = f.Bones[name] or f.Model:FindFirstChild(name) :: BasePart
		if bone then
			table.insert(partsList, bone)
			table.insert(cfList, cf)
		end
	end
	table.insert(partsList, f.SwordHandle)
	table.insert(cfList, handR * GRIP)
	workspace:BulkMoveTo(partsList, cfList, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Solo el cálculo de la mano derecha (sin mover nada): para afinar los choques
function Luchador.SwordCF(s: State): CFrame
	local pose = s.Pose
	local pelvis = CFrame.new(s.Pos) * CFrame.Angles(0, rad(s.Yaw), 0) * rot(pose.Root, false, true)
	local torso = pelvis * CFrame.new(0, D.Waist, 0) * rot(pose.Waist, false, true)
	local upperR = torso * CFrame.new(D.ShoulderX, D.ShoulderY, 0) * rot(pose.RS)
	local foreR = upperR * CFrame.new(0, -D.Upper, 0) * rot(pose.RE)
	return foreR * CFrame.new(0, -D.Fore, 0) * rot(pose.RW) * GRIP
end

-- Extremos de la hoja en el mundo (para chispas y estelas)
function Luchador.Blade(f: Fighter): (Vector3, Vector3)
	local cf = f.SwordHandle.CFrame
	return cf:PointToWorldSpace(f.BladeBase), cf:PointToWorldSpace(f.BladeTip)
end

return Luchador
