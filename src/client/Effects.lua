-- Effects: números de daño, flechas y orbes, y destellos al recoger cosas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Ambience = require(script.Parent.Ambience)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local player = Players.LocalPlayer

local Effects = {}

local folder: Folder

-- Chispas del golpe
local function sparks(position: Vector3, crit: boolean)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position - Vector3.new(0, 1, 0)
	holder.Parent = folder

	local e = Instance.new("ParticleEmitter")
	e.Color = crit and ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 120, 40)) or ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 220, 150))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, crit and 0.5 or 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.15, 0.35)
	e.Speed = NumberRange.new(crit and 25 or 15, crit and 45 or 30)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Squash = NumberSequence.new(-1.5)
	e.Rate = 0
	e.Parent = holder
	e:Emit(crit and 30 or 14)

	-- destello en forma de anillo
	local ring = Instance.new("ParticleEmitter")
	ring.Color = ColorSequence.new(Color3.new(1, 1, 1))
	ring.LightEmission = 1
	ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, crit and 5 or 3) })
	ring.Transparency = NumberSequence.new(0, 1)
	ring.Lifetime = NumberRange.new(0.18)
	ring.Speed = NumberRange.new(0)
	ring.Rate = 0
	ring.Parent = holder
	ring:Emit(1)

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 230, 180)
	flash.Range = crit and 14 or 8
	flash.Brightness = 3
	flash.Parent = holder
	task.delay(0.08, function()
		flash:Destroy()
	end)
	task.delay(0.6, function()
		holder:Destroy()
	end)
end

local function popup(position: any, amount: any, crit: any, onPlayer: any, attackerId: any)
	if typeof(position) ~= "Vector3" or type(amount) ~= "number" then
		return
	end
	if not onPlayer then
		sparks(position, crit == true)
		if attackerId == player.UserId then
			Ambience.Shake(crit and 0.35 or 0.18)
			-- parada de impacto: el golpe se congela un instante al acertar
			CharacterAnimator.HitStop(crit and 0.1 or 0.06)
		end
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1)
	anchor.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Size = crit and UDim2.fromOffset(120, 50) or UDim2.fromOffset(90, 36)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 90
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextStrokeTransparency = 0.2
	label.Text = crit and (tostring(amount) .. "!") or tostring(amount)
	if onPlayer and amount <= 0 then
		label.TextColor3 = Color3.fromRGB(140, 255, 220)
		label.Text = "¡Esquivado!"
	elseif onPlayer then
		label.TextColor3 = Color3.fromRGB(255, 80, 80)
		label.Text = "-" .. tostring(amount)
	elseif crit then
		label.TextColor3 = Color3.fromRGB(255, 220, 60)
	else
		label.TextColor3 = Color3.new(1, 1, 1)
	end
	label.Parent = gui

	local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = anchor.Position + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1, function()
		anchor:Destroy()
	end)
end

-- Flechas y orbes mágicos que vuelan hacia el enemigo
local function projectile(kind: any, from: any, to: any, travel: any, color: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or type(travel) ~= "number" then
		return
	end
	local tint = typeof(color) == "Color3" and color or Color3.fromRGB(180, 140, 255)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if kind == "Flecha" then
		p.Size = Vector3.new(0.15, 0.15, 2.4)
		p.Color = Color3.fromRGB(150, 110, 70)
		p.Material = Enum.Material.Wood
	elseif kind == "Meteoro" then
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 6
		p.Color = Color3.fromRGB(255, 110, 30)
		p.Material = Enum.Material.Neon
		local fire = Instance.new("Fire")
		fire.Size = 14
		fire.Heat = 20
		fire.Parent = p
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 60)
		light.Range = 30
		light.Brightness = 4
		light.Parent = p
	else
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 1.2
		p.Color = tint
		p.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Color = tint
		light.Range = 10
		light.Brightness = 2
		light.Parent = p
	end
	p.CFrame = CFrame.lookAt(from, to)
	p.Parent = folder

	local a0 = Instance.new("Attachment")
	local big = kind == "Meteoro" and 2.5 or 0.4
	a0.Position = kind == "Flecha" and Vector3.new(0, 0.1, 1) or Vector3.new(0, big, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = kind == "Flecha" and Vector3.new(0, -0.1, 1) or Vector3.new(0, -big, 0)
	a1.Parent = p
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = kind == "Meteoro" and 0.6 or 0.25
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(kind == "Flecha" and Color3.new(1, 1, 1) or tint)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = p

	local tween = TweenService:Create(p, TweenInfo.new(math.max(0.05, travel), Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from).Unit) })
	tween:Play()
	tween.Completed:Connect(function()
		p.Transparency = 1
		task.delay(0.3, function()
			p:Destroy()
		end)
	end)
end

-- Estallido de partículas al recoger, pescar, fabricar o abrir un cofre
local function burst(position: any, color: any)
	if typeof(position) ~= "Vector3" then
		return
	end
	local tint = typeof(color) == "Color3" and color or Color3.new(1, 1, 1)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = folder
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(tint, Color3.new(1, 1, 1))
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(6, 14)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -20, 0)
	e.Rate = 0
	e.Parent = holder
	e:Emit(22)
	task.delay(1, function()
		holder:Destroy()
	end)
end

function Effects.Start()
	folder = Instance.new("Folder")
	folder.Name = "EfectosLocales"
	folder.Parent = workspace
	Remotes.DamagePopup.OnClientEvent:Connect(popup)
	Remotes.Projectile.OnClientEvent:Connect(projectile)
	Remotes.GatherFX.OnClientEvent:Connect(burst)
end

return Effects
