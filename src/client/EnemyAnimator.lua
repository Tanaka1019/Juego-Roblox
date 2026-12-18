-- EnemyAnimator: anima a los enemigos en el ordenador de cada jugador.
-- El servidor solo mueve la caja de cada enemigo; aquí se mueven las
-- patas, brazos, colas y cabezas para que anden, respiren y ataquen,
-- sin gastar red. También hace la explosión de partículas al morir.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EnemyAnimator = {}

type Joint = {
	Part: BasePart,
	Weld: Weld,
	Base: CFrame,
	Pivot: Vector3,
	Anim: string,
	Mesh: SpecialMesh?,
	BaseScale: Vector3?,
}

type Record = {
	Model: Model,
	Root: BasePart,
	Kind: string,
	LastPos: Vector3,
	Speed: number,
	Phase: number,
	Joints: { Joint },
	Color: Color3,
}

local records: { [Model]: Record } = {}

local function burst(position: Vector3, color: Color3, big: boolean)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = Workspace

	local pieces = Instance.new("ParticleEmitter")
	pieces.Color = ColorSequence.new(color)
	pieces.Size = NumberSequence.new(big and 1.2 or 0.6, 0)
	pieces.Lifetime = NumberRange.new(0.6, 1.2)
	pieces.Speed = NumberRange.new(big and 20 or 10, big and 40 or 20)
	pieces.SpreadAngle = Vector2.new(180, 180)
	pieces.Acceleration = Vector3.new(0, -30, 0)
	pieces.RotSpeed = NumberRange.new(-300, 300)
	pieces.Rate = 0
	pieces.Parent = holder
	pieces:Emit(big and 120 or 35)

	local magic = Instance.new("ParticleEmitter")
	magic.Color = ColorSequence.new(Color3.fromRGB(255, 255, 220), Color3.fromRGB(255, 200, 90))
	magic.LightEmission = 1
	magic.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	magic.Lifetime = NumberRange.new(0.8, 1.5)
	magic.Speed = NumberRange.new(3, 8)
	magic.SpreadAngle = Vector2.new(180, 180)
	magic.Acceleration = Vector3.new(0, 6, 0)
	magic.Rate = 0
	magic.Parent = holder
	magic:Emit(big and 80 or 25)

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 230, 160)
	flash.Range = big and 40 or 16
	flash.Brightness = 4
	flash.Parent = holder
	task.spawn(function()
		for i = 1, 10 do
			flash.Brightness = 4 * (1 - i / 10)
			task.wait(1 / 30)
		end
	end)
	task.delay(2, function()
		holder:Destroy()
	end)
end

local function setup(model: Model)
	if records[model] then
		return
	end
	local root = model:WaitForChild("HitBox", 5) :: BasePart?
	if not root or not model.Parent then
		return
	end
	task.wait(0.1) -- deja que lleguen todas las piezas

	local record: Record = {
		Model = model,
		Root = root,
		Kind = model:GetAttribute("EnemyKind") or "",
		LastPos = root.Position,
		Speed = 0,
		Phase = math.random() * 10,
		Joints = {},
		Color = Color3.new(1, 1, 1),
	}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Cuerpo" then
				record.Color = d.Color
			end
			local anim = d:GetAttribute("Anim")
			local weld = d:FindFirstChild("Union")
			if anim and weld and weld:IsA("Weld") then
				local mesh = d:FindFirstChildOfClass("SpecialMesh")
				table.insert(record.Joints, {
					Part = d,
					Weld = weld,
					Base = weld.C0,
					Pivot = d:GetAttribute("Pivot") or Vector3.zero,
					Anim = anim,
					Mesh = mesh,
					BaseScale = mesh and mesh.Scale or nil,
				})
			end
		end
	end
	records[model] = record

	model:GetAttributeChangedSignal("Dead"):Connect(function()
		if model:GetAttribute("Dead") then
			burst(root.Position, record.Color, record.Kind == "Golem" or record.Kind == "SlimeRey")
		end
	end)
end

local function wave(t: number): number
	return math.sin(t)
end

local function animate(record: Record, dt: number, now: number, serverNow: number)
	local root = record.Root
	local pos = root.Position
	local flatDelta = Vector3.new(pos.X - record.LastPos.X, 0, pos.Z - record.LastPos.Z)
	record.LastPos = pos
	local speed = dt > 0 and flatDelta.Magnitude / dt or 0
	record.Speed += (speed - record.Speed) * math.min(1, dt * 8)
	local moving = math.clamp(record.Speed / 8, 0, 1)
	record.Phase += dt * (3 + record.Speed * 0.55)
	local phase = record.Phase

	local attackT = serverNow - (record.Model:GetAttribute("AttackAt") or -100)
	local slamT = serverNow - (record.Model:GetAttribute("SlamAt") or -100)
	local isGolem = record.Kind == "Golem"

	for _, joint in record.Joints do
		local rot = CFrame.identity
		local anim = joint.Anim
		if anim == "LegA" or anim == "LegB" then
			local offset = anim == "LegA" and 0 or math.pi
			rot = CFrame.Angles(wave(phase + offset) * 0.65 * moving, 0, 0)
		elseif anim == "ArmA" or anim == "ArmB" then
			local offset = anim == "ArmA" and math.pi or 0
			local a = wave(phase + offset) * 0.45 * moving + wave(now * 1.6) * 0.04
			if isGolem then
				if slamT >= 0 and slamT < 1 then
					a = -2.8 * math.sin(math.min(slamT / 0.8, 1) * math.pi / 2) -- brazos arriba
				elseif slamT >= 1 and slamT < 1.3 then
					a = -2.8 + (slamT - 1) / 0.3 * 3.4 -- golpe al suelo
				elseif attackT >= 0 and attackT < 0.6 then
					a = -1.6 * math.sin(attackT / 0.6 * math.pi)
				end
			elseif anim == "ArmB" and attackT >= 0 and attackT < 0.4 then
				a = -0.8 * math.sin(attackT / 0.4 * math.pi) -- levanta el escudo
			end
			rot = CFrame.Angles(a, 0, 0)
		elseif anim == "ArmAttack" then
			local a = wave(phase) * 0.45 * moving
			if attackT >= 0 and attackT < 0.5 then
				if attackT < 0.18 then
					a = -2.4 * (attackT / 0.18) -- prepara el golpe
				else
					a = -2.4 + ((attackT - 0.18) / 0.32) * 3.2 -- tajo
				end
			end
			rot = CFrame.Angles(a, 0, 0)
		elseif anim == "Tail" then
			rot = CFrame.Angles(0, wave(now * (5 + 6 * moving)) * 0.45, 0)
		elseif anim == "Head" then
			local pitch = wave(now * 1.7) * 0.06
			if attackT >= 0 and attackT < 0.35 then
				pitch -= 0.5 * math.sin(attackT / 0.35 * math.pi) -- mordisco / cabezazo
			end
			rot = CFrame.Angles(pitch, wave(now * 0.6 + phase * 0.05) * 0.18, 0)
		elseif anim == "Cape" then
			rot = CFrame.Angles(0.12 + 0.35 * moving + wave(now * 4) * 0.06, 0, 0)
		elseif anim == "Squash" and joint.Mesh and joint.BaseScale then
			local s = wave(phase * 1.15) * 0.14 * moving + wave(now * 3) * 0.04
			if attackT >= 0 and attackT < 0.3 then
				s += 0.25 * math.sin(attackT / 0.3 * math.pi)
			end
			joint.Mesh.Scale = joint.BaseScale * Vector3.new(1 + s, 1 - s, 1 + s)
			continue
		elseif anim == "Pulse" then
			joint.Part.Transparency = 0.2 + (wave(now * 3) * 0.5 + 0.5) * 0.35
			continue
		end
		joint.Weld.C0 = joint.Base * CFrame.new(joint.Pivot) * rot * CFrame.new(-joint.Pivot)
	end
end

function EnemyAnimator.Start()
	local folder = Workspace:WaitForChild("Enemigos")
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			task.spawn(setup, child)
		end
	end
	folder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			setup(child)
		end
	end)
	folder.ChildRemoved:Connect(function(child)
		records[child :: Model] = nil
	end)

	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos = camera.CFrame.Position
		local now = os.clock()
		local serverNow = Workspace:GetServerTimeNow()
		for model, record in records do
			if not model.Parent then
				records[model] = nil
			elseif (record.Root.Position - camPos).Magnitude < 180 then
				animate(record, dt, now, serverNow)
			else
				record.LastPos = record.Root.Position
			end
		end
	end)
end

return EnemyAnimator
