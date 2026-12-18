-- Cliente de "Aventura en Aurora": interfaz y controles.
-- Controles: clic = atacar con el arma, E = habilidad, R = poción rápida,
-- Q = esquivar, B = mochila, G = grupo, F = hablar, recoger, pescar y usar estaciones.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Hud = require(script.Hud)
local ShopUI = require(script.ShopUI)
local DialogUI = require(script.DialogUI)
local InventoryUI = require(script.InventoryUI)
local CraftUI = require(script.CraftUI)
local GatherUI = require(script.GatherUI)
local PartyUI = require(script.PartyUI)
local Pets = require(script.Pets)
local Effects = require(script.Effects)
local Ambience = require(script.Ambience)
local EnemyAnimator = require(script.EnemyAnimator)

local player = Players.LocalPlayer
require(script.DevTools).Start() -- solo hace algo dentro de Studio
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

-- Espera a que el servidor cargue los datos del jugador
if not player:GetAttribute("DataLoaded") then
	player:GetAttributeChangedSignal("DataLoaded"):Wait()
end

local function useAbility()
	Remotes.UseAbility:FireServer()
end

local function usePotion()
	Remotes.UsePotion:FireServer()
end

-- Esquiva: un pequeño impulso hacia donde te mueves (o hacia delante).
-- El servidor decide si puedes esquivar y te hace invulnerable un instante.
local function dodge()
	local readyAt = player:GetAttribute("DodgeReadyAt")
	if readyAt and workspace:GetServerTimeNow() < readyAt then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	Remotes.Dodge:FireServer()
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.xAxis
	push.SecondaryTangentAxis = Vector3.zAxis
	push.PlaneVelocity = Vector2.new(dir.X, dir.Z) * Config.Dodge.Power
	push.MaxForce = math.huge
	push.Parent = root

	-- rastro breve para que se note el movimiento
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1.5, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.2
	trail.LightEmission = 0.6
	trail.Color = ColorSequence.new(Color3.fromRGB(150, 255, 220))
	trail.Transparency = NumberSequence.new(0.4, 1)
	trail.Parent = root

	task.delay(0.18, function()
		push:Destroy()
		attachment:Destroy()
	end)
	task.delay(0.45, function()
		trail:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

local function closeAll()
	ShopUI.Close()
	DialogUI.Close()
	InventoryUI.Close()
	CraftUI.Close()
	PartyUI.Close()
end

Hud.Start(useAbility, usePotion, dodge, InventoryUI.Toggle, function()
	PartyUI.Toggle()
end)

local menus = Instance.new("ScreenGui")
menus.Name = "Menus"
menus.ResetOnSpawn = false
menus.DisplayOrder = 5
menus.Parent = player:WaitForChild("PlayerGui")

ShopUI.Start(menus)
DialogUI.Start(menus)
InventoryUI.Start(menus)
CraftUI.Start(menus)
GatherUI.Start(menus)
PartyUI.Start(menus, Hud.Gui :: ScreenGui)
Pets.Start(menus)
Effects.Start()
Ambience.Start()
task.spawn(EnemyAnimator.Start)
require(script.CharacterAnimator).Start()
require(script.Sprint).Start()

-- Sin la barra de objetos de Roblox: el arma se lleva siempre en la mano
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(function(tool)
	task.wait(0.1)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and tool:IsA("Tool") and tool.Parent == backpack and not character:FindFirstChildOfClass("Tool") then
		humanoid:EquipTool(tool)
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E then
		useAbility()
	elseif input.KeyCode == Enum.KeyCode.R then
		usePotion()
	elseif input.KeyCode == Enum.KeyCode.Q then
		dodge()
	elseif input.KeyCode == Enum.KeyCode.B then
		InventoryUI.Toggle()
	elseif input.KeyCode == Enum.KeyCode.G then
		PartyUI.Toggle()
	elseif input.KeyCode == Enum.KeyCode.Escape then
		closeAll()
	end
end)

Hud.Notify("¡Bienvenido a Aurora! Habla con la Capitana Elara (tecla F) para empezar.", Color3.fromRGB(140, 255, 200))
Hud.Notify("Pulsa B para abrir la mochila. Recoge materiales y fabrica en la forja.", Color3.fromRGB(255, 220, 140))
