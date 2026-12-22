-- Práctica 2: combo de espada R6 (3 golpes) con principios de animación.
-- Ejes R6 medidos (rig mirando -Z):
--   RootJoint: X+ inclina adelante, Y+ ladea a la izquierda, Z+ gira a la izquierda
--   Neck: X+ mira abajo, Z+ gira a la izquierda
--   Right Shoulder: Z+ brazo adelante/arriba, X- brazo hacia fuera, Y giro del brazo
--   Left Shoulder: Z- adelante/arriba, X- hacia fuera
--   Right Hip: Z+ pierna adelante; Left Hip: Z- pierna adelante
--   Grip (muñeca, Motor6D brazo->espada): X gira la hoja hacia delante/atrás
local D = math.rad
local function A(x, y, z) return CFrame.Angles(D(x or 0), D(y or 0), D(z or 0)) end

-- Cada pose: tabla articulación -> {x,y,z, [dy]} (dy = bajar el cuerpo en studs, solo RootJoint)
local P = {}
P.guardia = { RootJoint = {0, 0, -20, 0.08}, Neck = {0, 0, 20}, ["Right Shoulder"] = {-5, 0, 40},
	["Left Shoulder"] = {-8, 0, -25}, ["Right Hip"] = {0, 0, 12}, ["Left Hip"] = {0, 0, 8}, Grip = {25, 0, 0} }
-- Golpe 1: diagonal de arriba-derecha a abajo-izquierda
P.ant1 = { RootJoint = {-8, 0, -50, 0.08}, Neck = {8, 0, 20}, ["Right Shoulder"] = {-55, 0, 150},
	["Left Shoulder"] = {-35, 0, -55}, ["Right Hip"] = {0, 0, 5}, ["Left Hip"] = {0, 0, 18}, Grip = {-15, 0, 0} }
P.gol1 = { RootJoint = {18, 0, 35, 0.08}, Neck = {-12, 0, -30}, ["Right Shoulder"] = {35, 0, 40},
	["Left Shoulder"] = {-50, 0, 25}, ["Right Hip"] = {-14, 0, 30}, ["Left Hip"] = {-14, 0, -12}, Grip = {-70, 0, 0} }
P.seg1 = { RootJoint = {22, 0, 45, 0.08}, Neck = {-16, 0, -38}, ["Right Shoulder"] = {50, 0, 15},
	["Left Shoulder"] = {-55, 0, 30}, ["Right Hip"] = {-14, 0, 34}, ["Left Hip"] = {-14, 0, -15}, Grip = {-80, 0, 0} }
-- Golpe 2: horizontal de izquierda a derecha (revés)
P.ant2 = { RootJoint = {6, 0, 55, 0.08}, Neck = {-5, 0, -45}, ["Right Shoulder"] = {60, 0, 85},
	["Left Shoulder"] = {-40, 0, 10}, ["Right Hip"] = {-14, 0, 28}, ["Left Hip"] = {-14, 0, -10}, Grip = {-90, 0, 0} }
P.gol2 = { RootJoint = {4, 0, -45, 0.08}, Neck = {-5, 0, 35}, ["Right Shoulder"] = {-70, 0, 85},
	["Left Shoulder"] = {-60, 0, -10}, ["Right Hip"] = {-14, 0, 10}, ["Left Hip"] = {-14, 0, 20}, Grip = {-90, 0, 0} }
P.seg2 = { RootJoint = {4, 0, -60, 0.08}, Neck = {-5, 0, 45}, ["Right Shoulder"] = {-80, 0, 70},
	["Left Shoulder"] = {-65, 0, -5}, ["Right Hip"] = {-14, 0, 6}, ["Left Hip"] = {-14, 0, 22}, Grip = {-85, 0, 0} }
-- Golpe 3: vertical por encima de la cabeza, a dos manos, cae con el cuerpo
P.ant3 = { RootJoint = {-18, 0, -10, 0.08}, Neck = {-15, 0, 10}, ["Right Shoulder"] = {-10, 0, 175},
	["Left Shoulder"] = {10, 0, -175}, ["Right Hip"] = {0, 0, -8}, ["Left Hip"] = {0, 0, 10}, Grip = {40, 0, 0} }
P.gol3 = { RootJoint = {35, 0, 0, 0.08}, Neck = {-25, 0, 0}, ["Right Shoulder"] = {10, 0, 55},
	["Left Shoulder"] = {-10, 0, -55}, ["Right Hip"] = {-14, 0, 55}, ["Left Hip"] = {-14, 0, 35}, Grip = {-35, 0, 0} }
P.seg3 = { RootJoint = {38, 0, 0, 0.08}, Neck = {-28, 0, 0}, ["Right Shoulder"] = {12, 0, 40},
	["Left Shoulder"] = {-12, 0, -40}, ["Right Hip"] = {-14, 0, 60}, ["Left Hip"] = {-14, 0, 40}, Grip = {-45, 0, 0} }

-- Línea de tiempo (s) y easing de llegada a cada pose: lento-rápido-lento
local TL = {
	{0.00, "guardia", "CubicV2", "InOut"},
	{0.22, "ant1", "CubicV2", "Out"},       -- anticipación
	{0.30, "gol1", "Linear", "InOut"},      -- golpe en 2-3 frames
	{0.42, "seg1", "CubicV2", "Out"},       -- seguimiento
	{0.62, "ant2", "CubicV2", "InOut"},
	{0.70, "gol2", "Linear", "InOut"},
	{0.82, "seg2", "CubicV2", "Out"},
	{1.10, "ant3", "CubicV2", "InOut"},     -- anticipación larga para el golpe fuerte
	{1.18, "gol3", "Linear", "InOut"},
	{1.40, "seg3", "CubicV2", "Out"},
	{1.90, "guardia", "CubicV2", "InOut"},  -- recuperación
}
local MARCAS = { Golpe1 = 0.30, Golpe2 = 0.70, Golpe3 = 1.18, Estela1 = 0.22, Estela2 = 0.62, Estela3 = 1.10, FinEstela1 = 0.42, FinEstela2 = 0.82, FinEstela3 = 1.40 }

local function jointCF(name, v)
	local cf = A(v[1], v[2], v[3])
	if name == "RootJoint" and v[4] then cf = CFrame.new(0, 0, -v[4]) * cf end -- en RootJoint, -Z local = abajo
	return cf
end

local Combo = { P = P, TL = TL, MARCAS = MARCAS, jointCF = jointCF }

-- Construye el KeyframeSequence con la jerarquía R6
function Combo.Build()
	local kfs = Instance.new("KeyframeSequence")
	kfs.Name = "ComboEspada" kfs.Loop = false kfs.Priority = Enum.AnimationPriority.Action
	local tree = { HumanoidRootPart = { Torso = { Head = {}, ["Right Arm"] = { Espada = {} }, ["Left Arm"] = {}, ["Right Leg"] = {}, ["Left Leg"] = {} } } }
	local motorOf = { Torso = "RootJoint", Head = "Neck", ["Right Arm"] = "Right Shoulder", ["Left Arm"] = "Left Shoulder",
		["Right Leg"] = "Right Hip", ["Left Leg"] = "Left Hip", Espada = "Grip" }
	for _, k in TL do
		local kf = Instance.new("Keyframe") kf.Time = k[1]
		local pose = P[k[2]]
		local function add(parentPose, name, children)
			local p = Instance.new("Pose") p.Name = name
			local m = motorOf[name]
			if m and pose[m] then p.CFrame = jointCF(m, pose[m]) end
			p.EasingStyle = Enum.PoseEasingStyle[k[3]] p.EasingDirection = Enum.PoseEasingDirection[k[4]]
			if parentPose then parentPose:AddSubPose(p) else p.Parent = kf end
			for n, c in children do add(p, n, c) end
		end
		for n, c in tree do add(nil, n, c) end
		kf.Parent = kfs
	end
	for name, t in MARCAS do
		local kf
		for _, k in kfs:GetChildren() do if math.abs(k.Time - t) < 1e-3 then kf = k end end
		local mk = Instance.new("KeyframeMarker") mk.Name = name mk.Value = name kf:AddMarker(mk)
	end
	return kfs
end

return Combo
