-- Cliente de "Aventura en Aurora": interfaz y controles.
-- Controles: clic = atacar con la espada, E = golpe giratorio,
-- R = beber poción, F = hablar con NPCs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Hud = require(script.Hud)
local ShopUI = require(script.ShopUI)
local DialogUI = require(script.DialogUI)
local Effects = require(script.Effects)
local Ambience = require(script.Ambience)
local EnemyAnimator = require(script.EnemyAnimator)

local player = Players.LocalPlayer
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

Hud.Start(useAbility, usePotion)

local menus = Instance.new("ScreenGui")
menus.Name = "Menus"
menus.ResetOnSpawn = false
menus.DisplayOrder = 5
menus.Parent = player:WaitForChild("PlayerGui")

ShopUI.Start(menus)
DialogUI.Start(menus)
Effects.Start()
Ambience.Start()
task.spawn(EnemyAnimator.Start)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E then
		useAbility()
	elseif input.KeyCode == Enum.KeyCode.R then
		usePotion()
	elseif input.KeyCode == Enum.KeyCode.Escape then
		ShopUI.Close()
		DialogUI.Close()
	end
end)

Hud.Notify("¡Bienvenido a Aurora! Habla con la Capitana Elara (tecla F) para empezar.", Color3.fromRGB(140, 255, 200))
