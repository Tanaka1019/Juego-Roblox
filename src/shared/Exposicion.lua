--!strict
-- Exposicion: sala para ver las espadas de cerca. Cada espada flota sobre su pedestal
-- (con aro de luz de su color) y el servidor las hace girar despacio (atributo "Girar").

local Lighting = game:GetService("Lighting")

local Espada = require(script.Parent.Espada)
local EspadaEclipse = require(script.Parent.EspadaEclipse)

local Exposicion = {}

Exposicion.SwordHeight = 4.6

-- Espadas expuestas: módulo, posición del pedestal y color del aro de luz
Exposicion.Piezas = {
	{ Module = Espada, Position = Vector3.new(-4, 0, 0), Color = Color3.fromRGB(80, 170, 255) },
	{ Module = EspadaEclipse, Position = Vector3.new(4, 0, 0), Color = Color3.fromRGB(255, 45, 35) },
}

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

local function spot(parent: Instance, from: Vector3, to: Vector3, color: Color3, brightness: number, shadows: boolean)
	local holder = part({
		Name = "Luz",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.lookAt(from, to),
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	local light = Instance.new("SpotLight")
	light.Angle = 45
	light.Range = 25
	light.Brightness = brightness
	light.Color = color
	light.Face = Enum.NormalId.Front
	light.Shadows = shadows
	light.Parent = holder
end

local function pedestal(room: Model, at: Vector3, color: Color3)
	part({
		Name = "Pedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 5, 5),
		CFrame = CFrame.new(at + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(88, 90, 100),
		Material = Enum.Material.Marble,
		Parent = room,
	})
	part({
		Name = "Pedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 3.2, 3.2),
		CFrame = CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 112, 124),
		Material = Enum.Material.Marble,
		Parent = room,
	})
	part({
		Name = "Aro",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, 3.35, 3.35),
		CFrame = CFrame.new(at + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = room,
	})
	local target = at + Vector3.new(0, Exposicion.SwordHeight, 0)
	spot(room, at + Vector3.new(3, 11, 6), target, Color3.fromRGB(255, 240, 220), 4, true)
	spot(room, at + Vector3.new(-2, 7, -6), target, color, 3, false)
end

function Exposicion.Build(): Model
	local old = workspace:FindFirstChild("Exposicion")
	if old then
		old:Destroy()
	end
	local room = Instance.new("Model")
	room.Name = "Exposicion"

	part({
		Name = "Suelo",
		Size = Vector3.new(90, 1, 90),
		CFrame = CFrame.new(0, -0.5, 0),
		Color = Color3.fromRGB(70, 66, 62),
		Material = Enum.Material.Cobblestone,
		Parent = room,
	})

	for _, pieza in Exposicion.Piezas do
		pedestal(room, pieza.Position, pieza.Color)
		local sword = pieza.Module.Build()
		sword:PivotTo(CFrame.new(pieza.Position + Vector3.new(0, Exposicion.SwordHeight, 0)))
		sword:SetAttribute("Girar", true)
		sword.Parent = room
	end

	Lighting.ClockTime = 18.4
	Lighting.Brightness = 1.4
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.Ambient = Color3.fromRGB(40, 42, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(90, 95, 110)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Haze = 1.5
		atmosphere.Color = Color3.fromRGB(150, 120, 140)
		atmosphere.Decay = Color3.fromRGB(90, 50, 70)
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
