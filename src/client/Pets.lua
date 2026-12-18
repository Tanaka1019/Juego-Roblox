-- Pets (cliente): dibuja la mascota de cada jugador y la hace seguirle
-- (flotando o dando saltitos). También muestra la animación al abrir un huevo.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Items = require(ReplicatedStorage.Shared.Items)
local UI = require(script.Parent.UI)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Pets = {}

type PetState = { Model: Model, Root: BasePart, PetId: string, Pos: Vector3, Look: any, Phase: number }

local active: { [Player]: PetState } = {}
local folder: Folder

local function piece(model: Model, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = model
	return p
end

-- Construye la mascota a partir de su "Look". Todas las piezas guardan su
-- posición relativa al cuerpo en el atributo Offset para moverlas juntas.
local function build(item: any): (Model, BasePart)
	local look = item.Look
	local s = look.Size or 1.5
	local m = Instance.new("Model")
	m.Name = "Mascota"
	local function add(props: { [string]: any }, offset: CFrame)
		local p = piece(m, props)
		p:SetAttribute("Ox", offset.X)
		p:SetAttribute("Oy", offset.Y)
		p:SetAttribute("Oz", offset.Z)
		local rx, ry, rz = offset:ToEulerAnglesXYZ()
		p:SetAttribute("Rx", rx)
		p:SetAttribute("Ry", ry)
		p:SetAttribute("Rz", rz)
		return p
	end
	local bodyMaterial = look.Glass and Enum.Material.Glass or (look.Rock and Enum.Material.Slate or Enum.Material.SmoothPlastic)
	local body = piece(m, {
		Name = "Cuerpo",
		Shape = look.Shape == "Ball" and Enum.PartType.Ball or Enum.PartType.Block,
		Size = look.Shape == "Ball" and Vector3.one * s or Vector3.new(s * 0.8, s * 0.7, s),
		Color = look.Color,
		Material = bodyMaterial,
		Transparency = look.Glass and 0.25 or 0,
	})
	local headY = look.Shape == "Ball" and 0 or s * 0.45
	local headZ = look.Shape == "Ball" and 0 or -s * 0.55
	if look.Shape ~= "Ball" then
		add({ Name = "Cabeza", Size = Vector3.one * s * 0.62, Color = look.Color, Material = bodyMaterial }, CFrame.new(0, headY, headZ))
	end
	-- ojos
	local eye = look.BigEyes and 0.3 or 0.18
	for _, x in { -1, 1 } do
		add({ Name = "Ojo", Shape = Enum.PartType.Ball, Size = Vector3.one * s * eye, Color = Color3.new(1, 1, 1) }, CFrame.new(x * s * 0.16, headY + s * 0.1, headZ - s * 0.33))
		add({ Name = "Pupila", Shape = Enum.PartType.Ball, Size = Vector3.one * s * eye * 0.55, Color = Color3.fromRGB(20, 20, 30) }, CFrame.new(x * s * 0.16, headY + s * 0.1, headZ - s * 0.33 - s * eye * 0.3))
	end
	if look.Beak then
		add({ Name = "Pico", Size = Vector3.new(s * 0.18, s * 0.12, s * 0.25), Color = Color3.fromRGB(255, 160, 40) }, CFrame.new(0, headY - s * 0.05, headZ - s * 0.5))
	end
	if look.Ears == "Cat" then
		for _, x in { -1, 1 } do
			add({ Name = "Oreja", Size = Vector3.new(s * 0.16, s * 0.22, s * 0.08), Color = look.Color }, CFrame.new(x * s * 0.18, headY + s * 0.38, headZ) * CFrame.Angles(0, 0, x * -0.3))
		end
	elseif look.Ears == "Long" then
		for _, x in { -1, 1 } do
			add({ Name = "Oreja", Size = Vector3.new(s * 0.14, s * 0.6, s * 0.08), Color = look.Color }, CFrame.new(x * s * 0.15, s * 0.6, 0) * CFrame.Angles(0, 0, x * -0.15))
		end
	end
	if look.Horns then
		for _, x in { -1, 1 } do
			add({ Name = "Cuerno", Size = Vector3.new(s * 0.1, s * 0.3, s * 0.1), Color = Color3.fromRGB(250, 230, 180) }, CFrame.new(x * s * 0.15, headY + s * 0.38, headZ + s * 0.1) * CFrame.Angles(-0.4, 0, x * -0.2))
		end
	end
	if look.Tail then
		add({ Name = "Cola", Size = Vector3.new(s * 0.14, s * 0.14, s * 0.6), Color = look.Color }, CFrame.new(0, s * 0.15, s * 0.65) * CFrame.Angles(0.5, 0, 0))
	end
	if look.Wings then
		for _, x in { -1, 1 } do
			local w = add({ Name = "Ala", Size = Vector3.new(s * 0.7, s * 0.08, s * 0.45), Color = look.Glow and look.Color:Lerp(Color3.new(1, 1, 1), 0.4) or look.Color:Lerp(Color3.new(0, 0, 0), 0.15), Transparency = look.Glow and 0.3 or 0, Material = look.Glow and Enum.Material.Neon or Enum.Material.SmoothPlastic }, CFrame.new(x * s * 0.55, s * 0.15, 0))
			w:SetAttribute("Wing", x)
		end
	end
	if look.Glow then
		local light = Instance.new("PointLight")
		light.Color = look.Color
		light.Range = 8
		light.Brightness = 1.5
		light.Parent = body
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(look.Color:Lerp(Color3.new(1, 1, 1), 0.5))
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.2, 0)
		sparkle.Lifetime = NumberRange.new(0.5, 1)
		sparkle.Rate = 8
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = body
	end
	if look.Fire then
		local fire = Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 4
		fire.Color = Color3.fromRGB(255, 150, 40)
		fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
		fire.Parent = body
	end
	m.PrimaryPart = body
	m.Parent = folder
	return m, body
end

local function petIdOf(player: Player): string
	local raw = player:GetAttribute("Equipped")
	if type(raw) ~= "string" then
		return ""
	end
	local ok, eq = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and eq.Pet or ""
end

local function refresh(player: Player)
	local id = petIdOf(player)
	local current = active[player]
	if current and current.PetId == id then
		return
	end
	if current then
		current.Model:Destroy()
		active[player] = nil
	end
	local item = Items.Get(id)
	if not item or not item.Look then
		return
	end
	local model, root = build(item)
	local start = Vector3.zero
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		start = hrp.Position
	end
	active[player] = { Model = model, Root = root, PetId = id, Pos = start, Look = item.Look, Phase = math.random() * 10 }
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Equipped"):Connect(function()
		refresh(player)
	end)
	refresh(player)
end

local function step(dt: number)
	local now = os.clock()
	for player, pet in active do
		if not player.Parent then
			pet.Model:Destroy()
			active[player] = nil
			continue
		end
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			continue
		end
		-- sitio detrás y a la derecha del jugador
		local goal = (hrp.CFrame * CFrame.new(3, 0, 3.5)).Position
		local alpha = 1 - math.exp(-dt * 6)
		local flatGoal = Vector3.new(goal.X, 0, goal.Z)
		local flatPos = Vector3.new(pet.Pos.X, 0, pet.Pos.Z)
		if (flatGoal - flatPos).Magnitude > 60 then
			flatPos = flatGoal -- si se queda muy atrás, aparece a tu lado
		end
		flatPos = flatPos:Lerp(flatGoal, alpha)
		local moving = (flatGoal - flatPos).Magnitude > 0.6
		local baseY = hrp.Position.Y - 1.6
		local y = baseY
		local t = now + pet.Phase
		if pet.Look.Float then
			y = baseY + 2.2 + math.sin(t * 2.2) * 0.35
		elseif pet.Look.Bounce then
			y = baseY + (moving and math.abs(math.sin(t * 9)) * 0.9 or math.abs(math.sin(t * 2)) * 0.15)
		else
			y = baseY + (moving and math.abs(math.sin(t * 7)) * 0.3 or 0)
		end
		pet.Pos = Vector3.new(flatPos.X, y + (pet.Look.Size or 1.5) * 0.5, flatPos.Z)
		local faceTo = moving and flatGoal or Vector3.new(hrp.Position.X, 0, hrp.Position.Z) + hrp.CFrame.LookVector * 50
		local dir = Vector3.new(faceTo.X - flatPos.X, 0, faceTo.Z - flatPos.Z)
		if dir.Magnitude < 0.05 then
			dir = hrp.CFrame.LookVector
		end
		local cf = CFrame.lookAt(pet.Pos, pet.Pos + dir)
		pet.Root.CFrame = cf
		for _, p in pet.Model:GetChildren() do
			if p:IsA("BasePart") and p ~= pet.Root then
				local offset = CFrame.new(p:GetAttribute("Ox") or 0, p:GetAttribute("Oy") or 0, p:GetAttribute("Oz") or 0)
					* CFrame.fromEulerAnglesXYZ(p:GetAttribute("Rx") or 0, p:GetAttribute("Ry") or 0, p:GetAttribute("Rz") or 0)
				local wing = p:GetAttribute("Wing")
				if wing then
					offset *= CFrame.Angles(0, 0, wing * math.sin(t * (pet.Look.Float and 14 or 6)) * 0.5)
				end
				p.CFrame = cf * offset
			end
		end
	end
end

----------------------------------------------------------------------
-- Animación al abrir un huevo
----------------------------------------------------------------------
local hatchGui: ScreenGui

local function hatch(eggId: any, petId: any)
	local egg = Items.Get(eggId)
	local pet = Items.Get(petId)
	if not egg or not pet then
		return
	end
	local color = Items.RarityColor(pet)
	local back = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Parent = hatchGui,
	})
	TweenService:Create(back, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	-- rayos de luz detrás
	local rays = UI.label({
		Size = UDim2.fromOffset(420, 420),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = "✺",
		TextColor3 = color,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = back,
	})
	local eggLabel = UI.label({
		Size = UDim2.fromOffset(150, 150),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = egg.Icon,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = back,
	})
	-- el huevo tiembla cada vez más
	task.spawn(function()
		for i = 1, 16 do
			eggLabel.Rotation = (i % 2 == 0 and 1 or -1) * (4 + i * 1.2)
			task.wait(0.11 - i * 0.004)
		end
		eggLabel.Rotation = 0
		eggLabel.Text = pet.Icon
		local scale = UI.new("UIScale", { Scale = 0.3, Parent = eggLabel })
		TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1.2 }):Play()
		TweenService:Create(rays, TweenInfo.new(0.4), { TextTransparency = 0.2 }):Play()
		local name = UI.label({
			Size = UDim2.fromOffset(600, 50),
			Position = UDim2.fromScale(0.5, 0.66),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Text = pet.Name,
			Font = UI.Fonts.Title,
			TextColor3 = color,
			TextStrokeTransparency = 0.2,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = back,
		})
		local lines = Items.Describe(pet)
		UI.label({
			Size = UDim2.fromOffset(600, 28),
			Position = UDim2.fromScale(0.5, 0.73),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Text = Items.Rarities[pet.Rarity].Name .. "  ·  " .. table.concat(lines, "  ·  "),
			Font = UI.Fonts.Heading,
			TextStrokeTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = back,
		})
		local _ = name
		local start = os.clock()
		while os.clock() - start < 2.4 do
			rays.Rotation += 1.5
			task.wait()
		end
		TweenService:Create(back, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		for _, d in back:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		back:Destroy()
	end)
end

function Pets.Start(gui: ScreenGui)
	hatchGui = gui
	folder = Instance.new("Folder")
	folder.Name = "Mascotas"
	folder.Parent = workspace
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	RunService.RenderStepped:Connect(step)
	Remotes.PetHatched.OnClientEvent:Connect(hatch)
end

return Pets
