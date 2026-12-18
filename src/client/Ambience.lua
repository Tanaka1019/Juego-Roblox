-- Ambience: el "ambiente" de cada zona en el ordenador del jugador.
--  * Niebla, color del aire y tono de imagen distintos en cada zona.
--  * Partículas alrededor de la cámara (polen, hojas, polvo, ascuas).
--  * Anima las piezas etiquetadas "Girar", "Flotar" y "GirarModelo".
--  * Temblor de cámara (golpes, ataque del jefe).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Ambience = {}

----------------------------------------------------------------------
-- Ajustes de cada zona
----------------------------------------------------------------------
type Preset = {
	Density: number,
	Haze: number,
	Color: Color3,
	Decay: Color3,
	Tint: Color3,
	Saturation: number,
	Contrast: number,
	Particles: { string },
}

local PRESETS: { [string]: Preset } = {
	Abierto = { Density = 0.3, Haze = 1.3, Color = Color3.fromRGB(200, 215, 240), Decay = Color3.fromRGB(110, 120, 170), Tint = Color3.fromRGB(255, 252, 245), Saturation = 0, Contrast = 0, Particles = { "Polen" } },
	Villa = { Density = 0.28, Haze = 1.2, Color = Color3.fromRGB(205, 215, 240), Decay = Color3.fromRGB(120, 125, 170), Tint = Color3.fromRGB(255, 248, 238), Saturation = 0.05, Contrast = 0, Particles = { "Polen" } },
	Pradera = { Density = 0.26, Haze = 1, Color = Color3.fromRGB(215, 228, 245), Decay = Color3.fromRGB(120, 140, 180), Tint = Color3.fromRGB(255, 252, 235), Saturation = 0.1, Contrast = 0, Particles = { "Polen" } },
	Bosque = { Density = 0.5, Haze = 2.6, Color = Color3.fromRGB(150, 190, 160), Decay = Color3.fromRGB(55, 90, 70), Tint = Color3.fromRGB(220, 245, 225), Saturation = 0.05, Contrast = 0.05, Particles = { "Hojas", "Esporas" } },
	Ruinas = { Density = 0.42, Haze = 2.1, Color = Color3.fromRGB(195, 175, 225), Decay = Color3.fromRGB(100, 80, 140), Tint = Color3.fromRGB(242, 232, 255), Saturation = -0.05, Contrast = 0.08, Particles = { "Polvo" } },
	Arena = { Density = 0.52, Haze = 2.6, Color = Color3.fromRGB(235, 150, 110), Decay = Color3.fromRGB(140, 55, 35), Tint = Color3.fromRGB(255, 222, 200), Saturation = 0.05, Contrast = 0.15, Particles = { "Ascuas" } },
}

local atmosphere: Atmosphere?
local zoneCC: ColorCorrectionEffect
local emitters: { [string]: ParticleEmitter } = {}
local cameraPart: Part

local function applyPreset(name: string)
	local preset = PRESETS[name] or PRESETS.Abierto
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine)
	if atmosphere then
		TweenService:Create(atmosphere, info, {
			Density = preset.Density,
			Haze = preset.Haze,
			Color = preset.Color,
			Decay = preset.Decay,
		}):Play()
	end
	TweenService:Create(zoneCC, info, {
		TintColor = preset.Tint,
		Saturation = preset.Saturation,
		Contrast = preset.Contrast,
	}):Play()
	for key, e in emitters do
		e.Enabled = table.find(preset.Particles, key) ~= nil
	end
end

----------------------------------------------------------------------
-- Partículas que siguen a la cámara
----------------------------------------------------------------------
local function makeEmitter(name: string, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.LockedToPart = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = cameraPart
	emitters[name] = e
end

local function buildCameraParticles()
	cameraPart = Instance.new("Part")
	cameraPart.Name = "ParticulasCamara"
	cameraPart.Anchored = true
	cameraPart.CanCollide = false
	cameraPart.CanQuery = false
	cameraPart.CanTouch = false
	cameraPart.Transparency = 1
	cameraPart.Size = Vector3.new(80, 30, 80)
	cameraPart.Parent = Workspace

	makeEmitter("Polen", {
		Color = ColorSequence.new(Color3.fromRGB(255, 250, 210)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.12), NumberSequenceKeypoint.new(0.8, 0.12), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(6, 10),
		Rate = 25,
		Speed = NumberRange.new(0.3, 1),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.8,
		Acceleration = Vector3.new(0.4, 0.1, 0.2),
	})
	makeEmitter("Hojas", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 120, 40)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(110, 150, 50)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 70, 40)),
		}),
		Size = NumberSequence.new(0.35),
		Lifetime = NumberRange.new(7, 10),
		Rate = 14,
		Speed = NumberRange.new(0.5, 1.5),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(0.8, -1.2, 0.4),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -0.6), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, -0.6) }),
	})
	makeEmitter("Esporas", {
		Color = ColorSequence.new(Color3.fromRGB(170, 255, 200)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(5, 8),
		Rate = 18,
		Speed = NumberRange.new(0.2, 0.6),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 1,
		Brightness = 2,
	})
	makeEmitter("Polvo", {
		Color = ColorSequence.new(Color3.fromRGB(210, 195, 230)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(6, 9),
		Rate = 30,
		Speed = NumberRange.new(0.2, 0.8),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.5,
		Acceleration = Vector3.new(0.6, 0, 0),
	})
	makeEmitter("Ascuas", {
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 90), Color3.fromRGB(255, 70, 20)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(3, 6),
		Rate = 40,
		Speed = NumberRange.new(1, 3),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(30, 30),
		LightEmission = 1,
		Brightness = 2,
		Acceleration = Vector3.new(0, 2, 0),
	})
end

----------------------------------------------------------------------
-- Piezas que giran y flotan
----------------------------------------------------------------------
type Animated = { Base: CFrame, Phase: number }
local animatedParts: { [BasePart]: Animated } = {}
local spinningModels: { [Model]: { Base: CFrame, Pivot: Vector3 } } = {}

local function trackPart(instance: Instance)
	if instance:IsA("BasePart") and not animatedParts[instance] then
		animatedParts[instance] = { Base = instance.CFrame, Phase = math.random() * 10 }
	end
end

local function trackModel(instance: Instance)
	if instance:IsA("Model") and not spinningModels[instance] then
		spinningModels[instance] = { Base = instance:GetPivot(), Pivot = instance:GetAttribute("Pivot") or instance:GetPivot().Position }
	end
end

local function axisRotation(axis: string?, angle: number): CFrame
	if axis == "X" then
		return CFrame.Angles(angle, 0, 0)
	elseif axis == "Z" then
		return CFrame.Angles(0, 0, angle)
	end
	return CFrame.Angles(0, angle, 0)
end

local function updateAnimated(now: number, camPos: Vector3)
	for p, data in animatedParts do
		if not p.Parent then
			animatedParts[p] = nil
			continue
		end
		if (data.Base.Position - camPos).Magnitude > 250 then
			continue
		end
		local cf = data.Base
		if CollectionService:HasTag(p, "Flotar") then
			local amp = p:GetAttribute("Amplitude") or 0.5
			local spd = p:GetAttribute("FloatSpeed") or 1
			cf = CFrame.new(0, math.sin(now * spd + data.Phase) * amp, 0) * cf
		end
		if CollectionService:HasTag(p, "Girar") then
			local deg = p:GetAttribute("Speed") or 30
			cf = cf * axisRotation(p:GetAttribute("Axis"), math.rad(deg) * now)
		end
		p.CFrame = cf
	end
	for m, data in spinningModels do
		if not m.Parent then
			spinningModels[m] = nil
			continue
		end
		if (data.Pivot - camPos).Magnitude > 300 then
			continue
		end
		local deg = m:GetAttribute("Speed") or 25
		local rotation = CFrame.new(data.Pivot) * CFrame.Angles(0, 0, math.rad(deg) * now) * CFrame.new(-data.Pivot)
		m:PivotTo(rotation * data.Base)
	end
end

----------------------------------------------------------------------
-- Temblor de cámara
----------------------------------------------------------------------
local trauma = 0

function Ambience.Shake(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

----------------------------------------------------------------------
function Ambience.Start()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		task.spawn(function()
			atmosphere = Lighting:WaitForChild("Atmosphere", 20) :: Atmosphere?
		end)
	end

	zoneCC = Instance.new("ColorCorrectionEffect")
	zoneCC.Name = "TonoZona"
	zoneCC.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "Profundidad"
	dof.FarIntensity = 0.15
	dof.FocusDistance = 40
	dof.InFocusRadius = 70
	dof.NearIntensity = 0
	dof.Parent = Lighting

	buildCameraParticles()

	for _, tag in { "Girar", "Flotar" } do
		for _, inst in CollectionService:GetTagged(tag) do
			trackPart(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(trackPart)
	end
	for _, inst in CollectionService:GetTagged("GirarModelo") do
		trackModel(inst)
	end
	CollectionService:GetInstanceAddedSignal("GirarModelo"):Connect(trackModel)

	-- Bucle de animación + partículas pegadas a la cámara
	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos = camera.CFrame.Position
		cameraPart.CFrame = CFrame.new(camPos + Vector3.new(0, 4, 0))
		updateAnimated(os.clock(), camPos)
	end)

	-- Temblor: se aplica justo después de que Roblox coloque la cámara
	RunService:BindToRenderStep("TemblorCamara", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if trauma <= 0 then
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local t = os.clock() * 25
		local s = trauma * trauma
		local rx = math.noise(t, 0.1) * 0.05 * s
		local ry = math.noise(0.2, t) * 0.05 * s
		local rz = math.noise(t, t * 0.5) * 0.04 * s
		camera.CFrame *= CFrame.Angles(rx, ry, rz)
		trauma = math.max(0, trauma - dt * 1.6)
	end)

	Remotes.CameraShake.OnClientEvent:Connect(function(position: any, strength: any)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if typeof(position) ~= "Vector3" or type(strength) ~= "number" or not root then
			return
		end
		local falloff = math.clamp(1 - (root.Position - position).Magnitude / 90, 0, 1)
		Ambience.Shake(strength * falloff)
	end)

	-- Detecta la zona y cambia el ambiente
	task.spawn(function()
		local current = ""
		applyPreset("Villa")
		while true do
			task.wait(0.5)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local pos = Vector3.new(root.Position.X, 0, root.Position.Z)
				local found = "Abierto"
				for _, zone in Config.Zones do
					if (pos - zone.Center).Magnitude <= zone.Radius then
						found = zone.Id
						break
					end
				end
				if found ~= current then
					current = found
					applyPreset(found)
				end
			end
		end
	end)
end

return Ambience
