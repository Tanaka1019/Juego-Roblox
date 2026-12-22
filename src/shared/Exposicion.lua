--!strict
-- Exposicion: sala sencilla para ver la espada de cerca. Suelo de piedra oscura, pedestal,
-- la espada flotando y girando despacio, y luces que resaltan el metal.

local Lighting = game:GetService("Lighting")

local Espada = require(script.Parent.Espada)

local Exposicion = {}

local CENTER = Vector3.new(0, 0, 0)
Exposicion.SwordHeight = 4.6

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function Exposicion.Build(): Model
	local old = workspace:FindFirstChild("Exposicion")
	if old then
		old:Destroy()
	end
	local room = Instance.new("Model")
	room.Name = "Exposicion"

	-- suelo
	part({
		Name = "Suelo",
		Size = Vector3.new(80, 1, 80),
		CFrame = CFrame.new(CENTER + Vector3.new(0, -0.5, 0)),
		Color = Color3.fromRGB(70, 66, 62),
		Material = Enum.Material.Cobblestone,
		Parent = room,
	})
	-- pedestal de dos escalones
	part({
		Name = "Pedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 5, 5),
		CFrame = CFrame.new(CENTER + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(88, 90, 100),
		Material = Enum.Material.Marble,
		Parent = room,
	})
	part({
		Name = "Pedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 3.2, 3.2),
		CFrame = CFrame.new(CENTER + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 112, 124),
		Material = Enum.Material.Marble,
		Parent = room,
	})
	-- aro de luz azul en el pedestal
	part({
		Name = "Aro",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, 3.35, 3.35),
		CFrame = CFrame.new(CENTER + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(80, 170, 255),
		Material = Enum.Material.Neon,
		Parent = room,
	})

	-- luces: una principal cálida desde arriba y otra fría por detrás
	local lamp = part({
		Name = "Foco",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.lookAt(CENTER + Vector3.new(4, 11, 6), CENTER + Vector3.new(0, Exposicion.SwordHeight, 0)),
		Transparency = 1,
		CanCollide = false,
		Parent = room,
	})
	local spot = Instance.new("SpotLight")
	spot.Angle = 40
	spot.Range = 25
	spot.Brightness = 4
	spot.Color = Color3.fromRGB(255, 240, 220)
	spot.Face = Enum.NormalId.Front
	spot.Shadows = true
	spot.Parent = lamp
	local back = part({
		Name = "Contraluz",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.lookAt(CENTER + Vector3.new(-3, 7, -6), CENTER + Vector3.new(0, Exposicion.SwordHeight, 0)),
		Transparency = 1,
		CanCollide = false,
		Parent = room,
	})
	local rim = Instance.new("SpotLight")
	rim.Angle = 50
	rim.Range = 20
	rim.Brightness = 3
	rim.Color = Color3.fromRGB(140, 190, 255)
	rim.Face = Enum.NormalId.Front
	rim.Parent = back

	-- la espada, de pie con la punta hacia arriba
	local sword = Espada.Build()
	sword:PivotTo(CFrame.new(CENTER + Vector3.new(0, Exposicion.SwordHeight, 0)))
	sword.Parent = room

	-- ambiente: tarde tranquila, niebla suave
	Lighting.ClockTime = 15.5
	Lighting.Brightness = 2
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.Ambient = Color3.fromRGB(40, 42, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(90, 95, 110)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Haze = 1.5
		atmosphere.Color = Color3.fromRGB(190, 200, 220)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 18
		bloom.Threshold = 1.2
		bloom.Parent = Lighting
	end

	room.Parent = workspace
	return room
end

return Exposicion
