-- CharacterAnimator: posturas de combate, combos y habilidades de los personajes.
--
-- Las animaciones (AnimData.lua) son fotogramas clave con el giro de cada
-- articulación. Cada fotograma se calcula aquí y SUSTITUYE (con mezcla suave) a lo
-- que pone la animación normal de Roblox en esas articulaciones, así el cuerpo
-- entero se mueve: cadera, piernas, paso adelante, giro de torso, las dos manos...
--
-- Capas, de abajo arriba:
--   1. La animación de Roblox (andar, correr, saltar).
--   2. Guardia del arma que llevas (solo torso y brazos; las piernas siguen andando).
--   3. Golpe, habilidad o esquiva. Si estás quieto usa el cuerpo entero; si te mueves,
--      solo de cintura para arriba (para que los pies no patinen).
--   4. Encima, gestos sumados: inclinarse al correr y encogerse al recibir un golpe.
--
-- Para el jugador local el golpe empieza al hacer clic (sin esperar al servidor),
-- encara al enemigo más cercano, da un pequeño paso y se para un instante al
-- acertar (parada de impacto). Las técnicas (tecla E) cargan con un brillo del
-- color del arma antes de soltar el golpe.
-- El servidor avisa a los demás con los atributos SwingType, Swing y Combo.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Items = require(ReplicatedStorage.Shared.Items)
local AnimData = require(script.Parent.AnimData) :: { [string]: any }

local CharacterAnimator = {}

local WEAPON_TAG = "ArmaAventura"
local rad = math.rad
local player = Players.LocalPlayer

-- Golpes seguidos de cada arma antes de volver a empezar el combo
local COMBO = Items.ComboLength
local COMBO_WINDOW = Items.ComboWindow

-- Color del brillo de las técnicas (tecla E) de cada arma
local SKILL_COLOR = {
	Espada = Color3.fromRGB(90, 200, 255),
	Hacha = Color3.fromRGB(255, 140, 50),
	Martillo = Color3.fromRGB(255, 80, 60),
	Lanza = Color3.fromRGB(255, 225, 80),
	Daga = Color3.fromRGB(150, 255, 120),
	Arco = Color3.fromRGB(120, 255, 230),
	Baculo = Color3.fromRGB(190, 120, 255),
}

-- Articulaciones que se animan
local IS_JOINT = {}
for _, n in {
	"Root", "Waist", "Neck",
	"RightShoulder", "RightElbow", "RightWrist",
	"LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle",
	"LeftHip", "LeftKnee", "LeftAnkle",
} do
	IS_JOINT[n] = true
end
local LEG = { Root = true, RightHip = true, RightKnee = true, RightAnkle = true, LeftHip = true, LeftKnee = true, LeftAnkle = true }
local MIRROR = { LeftShoulder = true, LeftElbow = true, LeftWrist = true, LeftHip = true, LeftKnee = true, LeftAnkle = true }

----------------------------------------------------------------------
-- Articulaciones: Motor6D (cuerpos clásicos) o AnimationConstraint (las nuevas).
-- Las dos tienen Transform, que el Animator escribe en cada fotograma; aquí se
-- mezcla con el nuestro justo después (PreSimulation).
----------------------------------------------------------------------
type Joint = { Motor: any, Rot: CFrame, RotInv: CFrame, Raw: CFrame, Written: CFrame? }

local function makeJoint(d: Instance): Joint?
	local base: CFrame
	if d:IsA("Motor6D") then
		base = d.C0
	elseif d:IsA("AnimationConstraint") then
		local att = d.Attachment0
		if not att then
			return nil
		end
		base = att.CFrame
	else
		return nil
	end
	local m = d :: any
	local r = base.Rotation
	return { Motor = m, Rot = r, RotInv = r:Inverse(), Raw = m.Transform, Written = nil }
end

-- Lo que ha puesto la animación de Roblox este fotograma
local function animatorValue(joint: Joint): CFrame
	local current: CFrame = joint.Motor.Transform
	if joint.Written and current == joint.Written then
		return joint.Raw -- el Animator no la ha tocado: seguimos con su último valor
	end
	joint.Raw = current
	return current
end

-- Pasa un giro en ejes del torso (o de la pieza padre) al espacio de la articulación
local function toJoint(joint: Joint, name: string, v: { number }): CFrame
	local x, y, z = v[1] or 0, v[2] or 0, v[3] or 0
	if MIRROR[name] then
		y, z = -y, -z
	end
	local cf = CFrame.Angles(rad(x), rad(y), rad(z))
	local dx, dy, dz = v[4] or 0, v[5] or 0, v[6] or 0
	if dx ~= 0 or dy ~= 0 or dz ~= 0 then
		cf = CFrame.new(dx, dy, dz) * cf
	end
	return joint.RotInv * cf * joint.Rot
end

----------------------------------------------------------------------
-- Muestreo de animaciones
----------------------------------------------------------------------
local function easeValue(style: string, a: number): number
	a = math.clamp(a, 0, 1)
	if style == "Out" then
		return 1 - (1 - a) ^ 3
	elseif style == "In" then
		return a ^ 3
	elseif style == "Linear" then
		return a
	end
	return a * a * (3 - 2 * a)
end

local ZERO = { 0, 0, 0 }

-- Devuelve { articulación = {x,y,z,dx,dy,dz} } en el instante t
local function sample(anim: any, t: number): { [string]: { number } }
	local keys = anim.Keys
	if anim.Loop then
		t = t % anim.Length
	end
	local i = 1
	while i < #keys and keys[i + 1].T <= t do
		i += 1
	end
	local a = keys[i]
	local b = keys[math.min(i + 1, #keys)]
	local alpha = 0
	if b ~= a and b.T > a.T then
		alpha = easeValue(a.Ease, (t - a.T) / (b.T - a.T))
	end
	local out = {}
	for name in anim.Joints do
		local va = a.Pose[name] or ZERO
		local vb = b.Pose[name] or ZERO
		local v = table.create(6, 0)
		for k = 1, 6 do
			local p, q = va[k] or 0, vb[k] or 0
			v[k] = p + (q - p) * alpha
		end
		out[name] = v
	end
	return out
end

-- Datos extra de cada animación: articulaciones que usa, cuándo va la estela y cuánto avanza
for _, anim in AnimData do
	local joints = {}
	local minDz = 0
	for _, k in anim.Keys do
		for name, v in k.Pose do
			joints[name] = true
			if name == "Root" and v[6] then
				minDz = math.min(minDz, v[6])
			end
		end
	end
	anim.Joints = joints
	local n = #anim.Keys
	anim.TrailFrom = n >= 3 and anim.Keys[2].T * 0.75 or 0
	anim.TrailTo = n >= 3 and anim.Keys[n - 1].T + 0.06 or anim.Length
	anim.Advance = -minDz
end

----------------------------------------------------------------------
-- Personajes
----------------------------------------------------------------------
type Rig = {
	Character: Model,
	Humanoid: Humanoid?,
	Root: BasePart?,
	Joints: { [string]: Joint },
	Stance: string?,
	StanceT: number,
	StanceW: number,
	Action: string?,
	ActionT: number,
	ActionUpper: boolean,
	ActionW: number,
	Skill: boolean,
	Predicted: number,
	FlinchT: number,
	SlowUntil: number,
	Frozen: string?,
	FrozenT: number,
	Glow: Instance?,
	Lean: number,
	LastHealth: number,
}

local rigs: { [Model]: Rig } = {}

local function findJoints(rig: Rig)
	for _, d in rig.Character:GetDescendants() do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and IS_JOINT[d.Name] and not rig.Joints[d.Name] then
			-- solo las del cuerpo (no las de herramientas ni accesorios)
			local p = d.Parent
			if p and p.Parent == rig.Character then
				local j = makeJoint(d)
				if j then
					rig.Joints[d.Name] = j
				end
			end
		end
	end
end

local function heldTool(character: Model): (Tool?, string?)
	for _, child in character:GetChildren() do
		if child:IsA("Tool") then
			local id = child:GetAttribute(WEAPON_TAG)
			local item = id and Items.Get(id)
			if item then
				return child, item.WeaponType
			end
		end
	end
	return nil, nil
end

-- Estela del arma: solo mientras corta (con el color de la técnica si la hay)
local function setTrail(tool: Tool?, on: boolean, color: Color3?)
	local handle = tool and tool:FindFirstChild("Handle")
	local trail = handle and handle:FindFirstChildOfClass("Trail")
	if not trail then
		return
	end
	if trail:GetAttribute("ColorBase") == nil then
		trail:SetAttribute("ColorBase", trail.Color)
	end
	if on then
		if color then
			trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
			trail.Lifetime = 0.24
		else
			trail.Color = trail:GetAttribute("ColorBase") :: ColorSequence
			trail.Lifetime = 0.16
		end
	end
	trail.Enabled = on
end

-- Brillo de técnica: el arma se ilumina del color del arma mientras carga
local function setGlow(rig: Rig, color: Color3?)
	if rig.Glow then
		rig.Glow:Destroy()
		rig.Glow = nil
	end
	local tool = color and heldTool(rig.Character)
	if not color or not tool then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "BrilloTecnica"
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.OutlineColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.2
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = tool
	h.Parent = folder
	local handle = tool:FindFirstChild("Handle")
	if handle then
		local att = Instance.new("Attachment")
		att.Name = "BrilloTecnica"
		att.Parent = handle
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 12
		light.Brightness = 3
		light.Parent = att
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.35, 0)
		sparks.Lifetime = NumberRange.new(0.25, 0.5)
		sparks.Rate = 70
		sparks.Speed = NumberRange.new(2, 5)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Parent = att
		folder.Destroying:Connect(function()
			att:Destroy()
		end)
	end
	folder.Parent = tool
	rig.Glow = folder
end

local function play(rig: Rig, name: string, isSkill: boolean?)
	if not AnimData[name] then
		return
	end
	local humanoid = rig.Humanoid
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	rig.Action = name
	rig.ActionT = 0
	-- las técnicas y la esquiva siempre con el cuerpo entero
	rig.ActionUpper = moving and not isSkill and name ~= "Esquiva"
	rig.Skill = isSkill == true
	if isSkill then
		local _, weaponType = heldTool(rig.Character)
		setGlow(rig, SKILL_COLOR[weaponType or "Espada"])
	end
end

local function track(character: Model)
	if rigs[character] then
		return
	end
	local rig: Rig = {
		Character = character,
		Humanoid = nil,
		Root = nil,
		Joints = {},
		Stance = nil,
		StanceT = 0,
		StanceW = 0,
		Action = nil,
		ActionT = 0,
		ActionUpper = false,
		ActionW = 0,
		Skill = false,
		Predicted = -10,
		FlinchT = 10,
		SlowUntil = 0,
		Frozen = nil,
		FrozenT = 0,
		Glow = nil,
		Lean = 0,
		LastHealth = 0,
	}
	rigs[character] = rig
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		rig.Humanoid = humanoid
		rig.Root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if humanoid then
			rig.LastHealth = humanoid.Health
			humanoid.HealthChanged:Connect(function(h)
				if h < rig.LastHealth - 0.5 and h > 0 then
					rig.FlinchT = 0
				end
				rig.LastHealth = h
			end)
		end
	end)
	character:GetAttributeChangedSignal("Swing"):Connect(function()
		local kind = (character:GetAttribute("SwingType") :: string?) or "Espada"
		-- el jugador local ya empezó su golpe al hacer clic
		if character == player.Character and os.clock() - rig.Predicted < 0.5 and COMBO[kind] then
			return
		end
		if kind == "Esquiva" then
			play(rig, "Esquiva")
		elseif kind == "Habilidad" then
			local _, weaponType = heldTool(character)
			play(rig, (weaponType or "Espada") .. "_Habilidad", true)
		else
			local combo = (character:GetAttribute("Combo") :: number?) or 1
			local name = kind .. "_" .. combo
			play(rig, if AnimData[name] then name else kind .. "_1")
		end
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			setGlow(rig, nil)
			rigs[character] = nil
		end
	end)
end

----------------------------------------------------------------------
-- Jugador local: golpe inmediato, encarar, paso adelante y parada de impacto
----------------------------------------------------------------------
local localCombo = 0
local lastLocalAttack = -10

local function nearestEnemy(root: BasePart, range: number): BasePart?
	local folder = Workspace:FindFirstChild("Enemigos")
	if not folder then
		return nil
	end
	local best, bestScore = nil, range
	local lv = root.CFrame.LookVector
	local look = Vector3.new(lv.X, 0, lv.Z).Unit
	for _, m in folder:GetChildren() do
		local p = m:IsA("Model") and m.PrimaryPart
		if p and not m:GetAttribute("Dead") then
			local off = Vector3.new(p.Position.X - root.Position.X, 0, p.Position.Z - root.Position.Z)
			local d = off.Magnitude
			-- prioriza lo que tienes delante
			local score = d - (if d > 0.1 then off.Unit:Dot(look) * 3 else 0)
			if score < bestScore then
				best, bestScore = p, score
			end
		end
	end
	return best
end

local function face(root: BasePart, target: Vector3)
	local flat = Vector3.new(target.X, root.Position.Y, target.Z)
	if (flat - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

-- Pequeño paso hacia delante durante el golpe
local function step(root: BasePart, distance: number)
	if distance <= 0.05 then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = att
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.xAxis
	push.SecondaryTangentAxis = Vector3.zAxis
	local look = root.CFrame.LookVector
	push.PlaneVelocity = Vector2.new(look.X, look.Z).Unit * (distance / 0.12)
	push.MaxForce = 60000
	push.Parent = root
	task.delay(0.12, function()
		push:Destroy()
		att:Destroy()
	end)
end

local function onLocalActivate()
	local character = player.Character
	local rig = character and rigs[character]
	if not character or not rig or not rig.Root then
		return
	end
	local _, weaponType = heldTool(character)
	if not weaponType then
		return
	end
	local wt = Items.WeaponTypes[weaponType]
	local now = os.clock()
	if now - lastLocalAttack < wt.Cooldown * 0.95 then
		return
	end
	if rig.Action and rig.Skill then
		return -- no se corta una técnica
	end
	local n = COMBO[weaponType] or 1
	if now - lastLocalAttack < wt.Cooldown + COMBO_WINDOW then
		localCombo = localCombo % n + 1
	else
		localCombo = 1
	end
	lastLocalAttack = now
	rig.Predicted = now
	local root = rig.Root :: BasePart
	-- encarar al enemigo cercano (o hacia donde mira la cámara)
	local target = nearestEnemy(root, wt.Range + 6)
	if target then
		face(root, target.Position)
	else
		local cam = Workspace.CurrentCamera
		if cam then
			face(root, root.Position + cam.CFrame.LookVector * 10)
		end
	end
	local name = weaponType .. "_" .. localCombo
	if not AnimData[name] then
		name = weaponType .. "_1"
	end
	play(rig, name)
	-- paso adelante en los golpes que avanzan, salvo que ya estés encima del enemigo
	local anim = AnimData[name]
	local close = target ~= nil and (target.Position - root.Position).Magnitude < 4.5
	if anim and not close and not wt.Projectile then
		task.delay(anim.TrailFrom, function()
			step(root, math.min(anim.Advance * 1.2, 2.2))
		end)
	end
end

-- Parada de impacto: al acertar, el golpe se queda casi quieto una fracción de segundo
function CharacterAnimator.HitStop(seconds: number?)
	local character = player.Character
	local rig = character and rigs[character]
	if rig and rig.Action then
		rig.SlowUntil = os.clock() + (seconds or 0.07)
	end
end

-- Combo actual del jugador local (para la interfaz)
function CharacterAnimator.LocalCombo(): (number, number)
	local character = player.Character
	local _, weaponType = if character then heldTool(character) else nil
	return localCombo, if weaponType then COMBO[weaponType] or 1 else 1
end

-- Para capturas en Studio: deja quieta una animación en el instante t; nil lo quita
function CharacterAnimator.Freeze(character: Model, name: string?, t: number)
	track(character)
	local rig = rigs[character]
	rig.Frozen = name
	rig.FrozenT = t
end

function CharacterAnimator.Debug(character: Model): string
	local rig = rigs[character]
	if not rig then
		return "sin rig"
	end
	local n = 0
	for _ in rig.Joints do
		n += 1
	end
	return string.format("juntas %d · %s %.2f · %s", n, tostring(rig.Stance), rig.StanceW, tostring(rig.Frozen or rig.Action))
end

----------------------------------------------------------------------
-- Cada fotograma
----------------------------------------------------------------------
local function update(dt: number)
	local now = os.clock()
	for character, rig in rigs do
		if not rig.Joints.RightShoulder or not rig.Joints.Root then
			findJoints(rig)
		end
		local tool, weaponType = heldTool(character)
		-- guardia según el arma
		if weaponType then
			local want = weaponType .. "_Guardia"
			if AnimData[want] then
				rig.Stance = want
			end
		end
		local alive = rig.Humanoid ~= nil and rig.Humanoid.Health > 0
		local targetW = (weaponType and alive) and 1 or 0
		rig.StanceW += (targetW - rig.StanceW) * math.min(1, dt * 10)
		rig.StanceT += dt

		-- golpe, técnica o esquiva
		local actionName, actionT, upper = rig.Action, rig.ActionT, rig.ActionUpper
		if rig.Frozen then
			actionName, actionT, upper = rig.Frozen, rig.FrozenT, false
		elseif rig.Action then
			rig.ActionT += dt * (if now < rig.SlowUntil then 0.06 else 1)
			actionT = rig.ActionT
			local anim = AnimData[rig.Action]
			if not anim or actionT >= anim.Length then
				rig.Action = nil
				actionName = nil
				if rig.Skill then
					setGlow(rig, nil)
					rig.Skill = false
				end
				setTrail(tool, false)
			else
				-- la técnica deja de brillar cuando suelta el golpe
				if rig.Skill and rig.Glow and actionT > anim.Keys[2].T + 0.15 then
					setGlow(rig, nil)
				end
				local inTrail = actionT >= anim.TrailFrom and actionT <= anim.TrailTo
				setTrail(tool, inTrail, if rig.Skill then SKILL_COLOR[weaponType or "Espada"] else nil)
			end
		end
		rig.ActionW += ((actionName and 1 or 0) - rig.ActionW) * math.min(1, dt * 30)

		local stancePose = if rig.Stance and rig.StanceW > 0.01 then sample(AnimData[rig.Stance], rig.StanceT) else nil
		if stancePose then
			-- la guardia nunca toca las piernas: siguen andando y corriendo
			for name in LEG do
				stancePose[name] = nil
			end
		end
		local actionPose = if actionName and AnimData[actionName] then sample(AnimData[actionName], actionT) else nil
		if actionPose and upper then
			-- en movimiento: sin piernas; el giro de cadera pasa a la cintura
			local rootV = actionPose.Root
			if rootV and actionPose.Waist then
				actionPose.Waist[2] += rootV[2]
			end
			for name in LEG do
				actionPose[name] = nil
			end
		end

		-- gestos sumados: inclinarse al correr y encogerse al recibir un golpe
		local root = rig.Root
		local speed = 0
		if root then
			local v = root.AssemblyLinearVelocity
			speed = Vector3.new(v.X, 0, v.Z).Magnitude
		end
		local leanTarget = math.clamp((speed - 8) / 14, 0, 1) * 10
		rig.Lean += (leanTarget - rig.Lean) * math.min(1, dt * 6)
		rig.FlinchT += dt
		local dolor = AnimData.Dolor
		local flinch = if dolor and rig.FlinchT < dolor.Length then sample(dolor, rig.FlinchT) else nil
		local fullBody = actionPose ~= nil and not upper

		for name, joint in rig.Joints do
			if joint.Motor.Parent then
				local cf = animatorValue(joint)
				if stancePose and stancePose[name] then
					cf = cf:Lerp(toJoint(joint, name, stancePose[name]), rig.StanceW)
				end
				if actionPose and actionPose[name] then
					cf = cf:Lerp(toJoint(joint, name, actionPose[name]), math.clamp(rig.ActionW, 0, 1))
				end
				if name == "Waist" and rig.Lean > 0.1 and not fullBody then
					cf = cf * toJoint(joint, name, { -rig.Lean, 0, 0 })
				end
				if flinch and flinch[name] then
					cf = cf * toJoint(joint, name, flinch[name])
				end
				joint.Motor.Transform = cf
				joint.Written = cf
			end
		end
	end
end

function CharacterAnimator.Start()
	local function onPlayer(p: Player)
		p.CharacterAdded:Connect(track)
		if p.Character then
			track(p.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	-- golpe inmediato del jugador local al hacer clic con el arma
	local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function hookTool(child: Instance)
		if child:IsA("Tool") and child:GetAttribute(WEAPON_TAG) and not hooked[child] then
			hooked[child] = true
			child.Activated:Connect(onLocalActivate)
		end
	end
	local function hookCharacter(character: Model)
		character.ChildAdded:Connect(hookTool)
		for _, child in character:GetChildren() do
			hookTool(child)
		end
	end
	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then
		hookCharacter(player.Character)
	end
	-- después de las animaciones de Roblox y antes de la física
	RunService.PreSimulation:Connect(update)
end

return CharacterAnimator
