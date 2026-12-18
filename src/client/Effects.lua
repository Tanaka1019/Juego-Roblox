-- Effects: números de daño que flotan sobre los golpes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Ambience = require(script.Parent.Ambience)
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
	if onPlayer then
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

function Effects.Start()
	folder = Instance.new("Folder")
	folder.Name = "EfectosLocales"
	folder.Parent = workspace
	Remotes.DamagePopup.OnClientEvent:Connect(popup)
end

return Effects
