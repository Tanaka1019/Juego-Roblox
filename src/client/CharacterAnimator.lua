-- CharacterAnimator: posturas y golpes de los personajes con arma.
-- Roblox no deja usar animaciones propias sin subirlas, así que se mueven las
-- articulaciones (Motor6D o AnimationConstraint) a mano: se gira su punto de unión cada fotograma, encima de
-- lo que ya haga la animación normal (andar, correr, saltar...).
--
--  * Con un arma en la mano el personaje se pone en guardia (brazo bajado y
--    adelantado, el cuerpo un poco girado) en vez de llevar el brazo estirado.
--  * Cada golpe tiene su movimiento según el arma: tajo en diagonal (espada),
--    golpe de arriba abajo (hacha y martillo, con las dos manos), estocada
--    (lanza), dos puñaladas rápidas (daga), tensar y soltar (arco) y conjuro
--    (báculo). La habilidad E es un giro completo y la esquiva, un agachado.
--  * El servidor avisa con los atributos SwingType y Swing del personaje.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)

local CharacterAnimator = {}

local WEAPON_TAG = "ArmaAventura"
local rad = math.rad

-- Una articulación: Motor6D (cuerpos clásicos) o AnimationConstraint (las nuevas
-- articulaciones de Roblox). En las dos se gira el punto de unión del lado del cuerpo.
-- Una articulación: Motor6D (cuerpos clásicos) o AnimationConstraint (las nuevas).
-- Las dos tienen Transform, que el Animator de Roblox escribe con la animación de cada
-- fotograma; aquí se le suma nuestro giro justo después (PreSimulation).
type Joint = { Motor: any, Base: CFrame, Raw: CFrame, Written: CFrame? }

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
	return { Motor = m, Base = base, Raw = m.Transform, Written = nil }
end

-- Aplica el giro (en ejes de la pieza padre) encima de lo que haya puesto la animación
local function applyJoint(joint: Joint, rot: CFrame)
	local current: CFrame = joint.Motor.Transform
	-- si el Animator no ha tocado la unión este fotograma, partimos de lo último suyo
	if joint.Written and current == joint.Written then
		current = joint.Raw
	else
		joint.Raw = current
	end
	local r = joint.Base.Rotation
	local result = r:Inverse() * rot * r * current
	joint.Motor.Transform = result
	joint.Written = result
end

type Rig = {
	Character: Model,
	Joints: { [string]: Joint },
	SwingStart: number,
	SwingType: string,
	SwingCount: number,
	Guard: number, -- 0..1, suaviza la entrada en guardia
	Frozen: string?, -- solo para pruebas: deja quieto un movimiento en un instante
	FrozenT: number,
	R6: boolean,
}

local rigs: { [Model]: Rig } = {}

-- curva suave 0..1
local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- interpola entre fotogramas clave { {tiempo, valor}, ... }
local function keys(t: number, list: { { number } }): number
	if t <= list[1][1] then
		return list[1][2]
	end
	for i = 1, #list - 1 do
		local a, b = list[i], list[i + 1]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * ease((t - a[1]) / (b[1] - a[1]))
		end
	end
	return list[#list][2]
end

-- Duración de cada movimiento (segundos)
local DURATION = {
	Espada = 0.42,
	Hacha = 0.6,
	Martillo = 0.8,
	Lanza = 0.45,
	Daga = 0.3,
	Arco = 0.55,
	Baculo = 0.6,
	Habilidad = 0.7,
	Esquiva = 0.4,
}

-- Devuelve los giros (en grados) de cada articulación para el instante t (0..1)
-- de un movimiento. Ejes: X = levantar el brazo hacia delante, Y = girar,
-- Z = abrir el brazo hacia fuera.
local function swingPose(kind: string, t: number, flip: number): { [string]: Vector3 }
	if kind == "Espada" then
		-- tajo en diagonal de arriba a la derecha hacia abajo a la izquierda (y al revés el siguiente)
		local x = keys(t, { { 0, 0 }, { 0.3, 95 }, { 0.6, -35 }, { 1, 0 } })
		local z = keys(t, { { 0, 0 }, { 0.3, 40 * flip }, { 0.6, -30 * flip }, { 1, 0 } })
		local waist = keys(t, { { 0, 0 }, { 0.3, 25 * flip }, { 0.6, -30 * flip }, { 1, 0 } })
		return { RightShoulder = Vector3.new(x, 0, z), Waist = Vector3.new(0, waist, 0), RightElbow = Vector3.new(keys(t, { { 0, 0 }, { 0.3, 30 }, { 0.6, 0 } }), 0, 0) }
	elseif kind == "Hacha" or kind == "Martillo" then
		-- golpe con las dos manos de arriba abajo
		local x = keys(t, { { 0, 0 }, { 0.45, 120 }, { 0.65, -40 }, { 1, 0 } })
		local lean = keys(t, { { 0, 0 }, { 0.45, 8 }, { 0.65, -18 }, { 1, 0 } })
		return {
			RightShoulder = Vector3.new(x, 0, 0),
			LeftShoulder = Vector3.new(x + keys(t, { { 0, 0 }, { 0.2, 70 }, { 0.8, 70 }, { 1, 0 } }), 0, keys(t, { { 0, 0 }, { 0.3, -25 }, { 0.8, -25 }, { 1, 0 } })),
			Waist = Vector3.new(lean, 0, 0),
			Root = Vector3.new(lean * 0.5, 0, 0),
		}
	elseif kind == "Lanza" then
		-- estocada: el cuerpo se echa hacia delante y el brazo empuja
		local push = keys(t, { { 0, 0 }, { 0.25, -15 }, { 0.5, 12 }, { 1, 0 } })
		return {
			RightShoulder = Vector3.new(keys(t, { { 0, 0 }, { 0.25, 25 }, { 0.5, 45 }, { 1, 0 } }), 0, 0),
			LeftShoulder = Vector3.new(keys(t, { { 0, 0 }, { 0.25, 60 }, { 0.5, 80 }, { 1, 0 } }), 0, -20),
			Waist = Vector3.new(-push, keys(t, { { 0, 0 }, { 0.25, 25 }, { 0.5, -10 }, { 1, 0 } }), 0),
			Root = Vector3.new(-push * 0.6, 0, 0),
		}
	elseif kind == "Daga" then
		-- dos puñaladas rápidas
		local stab = keys(t, { { 0, 0 }, { 0.2, 50 }, { 0.35, 10 }, { 0.55, 55 }, { 1, 0 } })
		return {
			RightShoulder = Vector3.new(stab, 0, keys(t, { { 0, 0 }, { 0.2, -15 }, { 0.55, 15 }, { 1, 0 } })),
			Waist = Vector3.new(0, keys(t, { { 0, 0 }, { 0.2, -15 }, { 0.55, 15 }, { 1, 0 } }), 0),
		}
	elseif kind == "Arco" then
		-- tensar la cuerda con la otra mano y soltar
		local draw = keys(t, { { 0, 0 }, { 0.5, 1 }, { 0.6, 0.3 }, { 1, 0 } })
		return {
			RightShoulder = Vector3.new(35 * keys(t, { { 0, 0 }, { 0.2, 1 }, { 0.8, 1 }, { 1, 0 } }), 0, 0),
			LeftShoulder = Vector3.new(85 * draw, -35 * draw, 0),
			LeftElbow = Vector3.new(70 * draw, 0, 0),
			Waist = Vector3.new(0, 20 * draw, 0),
		}
	elseif kind == "Baculo" then
		-- levantar el báculo y apuntar
		return {
			RightShoulder = Vector3.new(keys(t, { { 0, 0 }, { 0.35, 80 }, { 0.6, 30 }, { 1, 0 } }), 0, 0),
			LeftShoulder = Vector3.new(keys(t, { { 0, 0 }, { 0.4, 70 }, { 0.7, 70 }, { 1, 0 } }), 0, keys(t, { { 0, 0 }, { 0.4, -20 }, { 1, 0 } })),
			Waist = Vector3.new(keys(t, { { 0, 0 }, { 0.35, 8 }, { 0.6, -8 }, { 1, 0 } }), 0, 0),
		}
	elseif kind == "Habilidad" then
		-- giro completo con el arma extendida
		return {
			Root = Vector3.new(0, -360 * ease(t), 0),
			RightShoulder = Vector3.new(keys(t, { { 0, 0 }, { 0.2, 20 }, { 0.8, 20 }, { 1, 0 } }), 0, keys(t, { { 0, 0 }, { 0.2, 60 }, { 0.8, 60 }, { 1, 0 } })),
			LeftShoulder = Vector3.new(0, 0, keys(t, { { 0, 0 }, { 0.2, -50 }, { 0.8, -50 }, { 1, 0 } })),
		}
	elseif kind == "Esquiva" then
		-- agacharse e inclinarse para rodar
		local crouch = keys(t, { { 0, 0 }, { 0.3, 1 }, { 0.7, 1 }, { 1, 0 } })
		return {
			Root = Vector3.new(-35 * crouch, 0, 0),
			Waist = Vector3.new(-20 * crouch, 0, 0),
			RightShoulder = Vector3.new(40 * crouch, 0, 0),
			LeftShoulder = Vector3.new(40 * crouch, 0, 0),
		}
	end
	return {}
end

-- Postura de guardia con cada tipo de arma (encima de la animación de "llevar herramienta")
local function guardPose(weaponType: string): { [string]: Vector3 }
	if weaponType == "Arco" then
		return { RightShoulder = Vector3.new(10, 0, 8), Waist = Vector3.new(0, 10, 0) }
	elseif weaponType == "Martillo" or weaponType == "Hacha" or weaponType == "Lanza" or weaponType == "Baculo" then
		return {
			RightShoulder = Vector3.new(-35, 0, 18),
			RightElbow = Vector3.new(30, 0, 0),
			LeftShoulder = Vector3.new(25, 0, -10),
			Waist = Vector3.new(0, 15, 0),
		}
	end
	-- espada y daga: punta hacia delante y algo arriba, brazo un poco bajado
	return {
		RightShoulder = Vector3.new(-45, 0, 22),
		RightElbow = Vector3.new(40, 0, 0),
		LeftShoulder = Vector3.new(15, 0, -8),
		Waist = Vector3.new(0, 12, 0),
	}
end

local JOINTS = {
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	Waist = "UpperTorso",
	Root = "LowerTorso",
}

local JOINTS_R6 = {
	RightShoulder = { "Torso", "Right Shoulder" },
	LeftShoulder = { "Torso", "Left Shoulder" },
	Root = { "HumanoidRootPart", "RootJoint" },
}

-- Giro de una articulación (X = levantar hacia delante, Y = girar, Z = abrir hacia fuera)
-- El giro se da en los ejes de la pieza padre (el torso), no en los del punto
-- de unión, que en algunos cuerpos vienen girados.
local function jointRotation(name: string, o: Vector3, _r6: boolean): CFrame
	-- los brazos izquierdos giran al revés en Z e Y
	local sign = (name == "LeftShoulder" or name == "LeftElbow") and -1 or 1
	return CFrame.Angles(rad(o.X), rad(o.Y) * sign, rad(o.Z) * sign)
end

-- Busca las articulaciones del personaje (R15 o R6). Se repite hasta encontrarlas,
-- porque el cuerpo puede tardar en cargarse.
local R6_NAMES = { ["Right Shoulder"] = "RightShoulder", ["Left Shoulder"] = "LeftShoulder", RootJoint = "Root" }
local function findJoints(rig: Rig)
	for _, d in rig.Character:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			if JOINTS[d.Name] and not rig.Joints[d.Name] then
				rig.Joints[d.Name] = makeJoint(d)
			elseif R6_NAMES[d.Name] and not rig.Joints[R6_NAMES[d.Name]] then
				rig.R6 = true
				rig.Joints[R6_NAMES[d.Name]] = makeJoint(d)
			end
		end
	end
end

local function track(character: Model)
	if rigs[character] then
		return
	end
	local rig: Rig = { Character = character, Joints = {}, SwingStart = -10, SwingType = "", SwingCount = 0, Guard = 0, FrozenT = 0, R6 = false }
	rigs[character] = rig
	character:GetAttributeChangedSignal("Swing"):Connect(function()
		rig.SwingType = character:GetAttribute("SwingType") or "Espada"
		rig.SwingStart = os.clock()
		rig.SwingCount += 1
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rigs[character] = nil
		end
	end)
end

-- Para probar en Studio (DevTools): hace un movimiento sin pasar por el servidor
function CharacterAnimator.PlayLocal(character: Model, kind: string)
	track(character)
	local rig = rigs[character]
	rig.SwingType = kind
	rig.SwingStart = os.clock()
	rig.SwingCount += 1
end

-- Para capturas en Studio: congela un movimiento en el instante t (0..1); nil lo quita
function CharacterAnimator.Freeze(character: Model, kind: string?, t: number)
	track(character)
	local rig = rigs[character]
	rig.Frozen = kind
	rig.FrozenT = t
end

-- Texto de diagnóstico para DevTools
function CharacterAnimator.Debug(character: Model): string
	local rig = rigs[character]
	if not rig then
		return "sin rig"
	end
	local n = 0
	local c0 = ""
	for name, joint in rig.Joints do
		n += 1
		if name == "RightShoulder" then
			local x = joint.Base:ToEulerAnglesXYZ()
			c0 = string.format("%.0f %s", math.deg(x), joint.Motor.ClassName)
		end
	end
	return string.format("juntas %d · guardia %.2f · congelado %s · hombro %s", n, rig.Guard, tostring(rig.Frozen), c0)
end

local function heldWeaponType(character: Model): string?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") then
			local id = child:GetAttribute(WEAPON_TAG)
			local item = id and Items.Get(id)
			if item then
				return item.WeaponType
			end
		end
	end
	return nil
end

local function update(dt: number)
	local now = os.clock()
	for character, rig in rigs do
		if next(rig.Joints) == nil or (rig.R6 == false and not rig.Joints.RightShoulder) then
			findJoints(rig)
		end
		local weaponType = heldWeaponType(character)
		rig.Guard += ((weaponType and 1 or 0) - rig.Guard) * math.min(1, dt * 8)
		local offsets: { [string]: Vector3 } = {}
		if weaponType and rig.Guard > 0.01 then
			for name, v in guardPose(weaponType) do
				offsets[name] = v * rig.Guard
			end
		end
		local duration = DURATION[rig.SwingType] or 0.45
		local t = (now - rig.SwingStart) / duration
		local kind = rig.SwingType
		if rig.Frozen then
			kind, t = rig.Frozen, rig.FrozenT
		end
		if t >= 0 and t <= 1 then
			local flip = rig.SwingCount % 2 == 0 and -1 or 1
			for name, v in swingPose(kind, t, flip) do
				offsets[name] = (offsets[name] or Vector3.zero) + v
			end
		end
		if rig.R6 and offsets.Waist then
			-- sin cintura en R6: la mitad del giro va a la cadera
			offsets.Root = (offsets.Root or Vector3.zero) + offsets.Waist * 0.6
		end
		for name, joint in rig.Joints do
			local o = offsets[name]
			if joint.Motor.Parent then
				applyJoint(joint, if o then jointRotation(name, o, rig.R6) else CFrame.identity)
			end
		end
	end
end

function CharacterAnimator.Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(track)
		if player.Character then
			track(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	-- después de las animaciones de Roblox y antes de la física
	RunService.PreSimulation:Connect(function(dt)
		update(dt)
	end)
end

return CharacterAnimator
