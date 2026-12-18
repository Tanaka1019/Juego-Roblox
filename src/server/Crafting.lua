-- Crafting: forja (armas, armaduras, accesorios y mejoras +1..+5),
-- cocina (comida) y mesa de alquimia (pociones y elixires).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Stats = require(script.Parent.Stats)
local Combat = require(script.Parent.Combat)
local Achievements = require(script.Parent.Achievements)

local Crafting = {}

local STATION_SKILL = {
	Forja = "Herreria",
	Cocina = "Cocina",
	Alquimia = "Alquimia",
}

local stations: { [string]: BasePart } = {}
local lastCraft: { [Player]: number } = {}

local function nearStation(player: Player, station: string): boolean
	local part = stations[station]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not part or not root then
		return false
	end
	return (root.Position - part.Position).Magnitude <= 22
end

local function sparks(station: string)
	local part = stations[station]
	if part then
		Remotes.Events.GatherFX:FireAllClients(part.Position + Vector3.new(0, 3, 0), station == "Cocina" and Color3.fromRGB(255, 170, 60) or (station == "Alquimia" and Color3.fromRGB(190, 110, 255) or Color3.fromRGB(255, 220, 120)))
	end
end

local function throttle(player: Player): boolean
	local now = os.clock()
	if now - (lastCraft[player] or 0) < 0.4 then
		return false
	end
	lastCraft[player] = now
	return true
end

local function craft(player: Player, recipeId: any)
	if type(recipeId) ~= "string" or not throttle(player) then
		return
	end
	local recipe = Items.GetRecipe(recipeId)
	local data = PlayerData.Get(player)
	if not recipe or not data or not nearStation(player, recipe.Station) then
		return
	end
	local skill = STATION_SKILL[recipe.Station]
	local result = Items.Get(recipe.Result)
	if PlayerData.SkillLevel(player, skill) < recipe.Skill then
		Remotes.Send(player, string.format("Necesitas nivel %d de oficio.", recipe.Skill), Color3.fromRGB(255, 150, 150))
		return
	end
	if data.Level < recipe.Level then
		Remotes.Send(player, string.format("Necesitas nivel %d de personaje.", recipe.Level), Color3.fromRGB(255, 150, 150))
		return
	end
	if data.Gold < recipe.Gold then
		Remotes.Send(player, "No tienes suficiente oro.", Color3.fromRGB(255, 150, 150))
		return
	end
	if not PlayerData.TakeMats(player, recipe.Mats) then
		Remotes.Send(player, "Te faltan materiales.", Color3.fromRGB(255, 150, 150))
		return
	end
	if recipe.Gold > 0 then
		PlayerData.AddGold(player, -recipe.Gold)
	end
	PlayerData.AddItem(player, recipe.Result, recipe.Amount)
	PlayerData.AddSkillXP(player, skill, recipe.XP)
	Achievements.Add(player, "Fabricados")
	sparks(recipe.Station)
	Remotes.Send(player, string.format("¡Has fabricado %s %s!", result.Icon, result.Name), Items.RarityColor(result))
end

local function upgrade(player: Player, slot: any)
	if (slot ~= "Weapon" and slot ~= "Head" and slot ~= "Body") or not throttle(player) then
		return
	end
	local data = PlayerData.Get(player)
	if not data or not nearStation(player, "Forja") then
		return
	end
	local id = data.Equipped[slot]
	local item = Items.Get(id)
	if not item then
		return
	end
	local level = data.Upgrades[id] or 0
	if level >= Items.MaxUpgrade then
		Remotes.Send(player, "Ya está al máximo (+" .. Items.MaxUpgrade .. ").", Color3.fromRGB(200, 200, 200))
		return
	end
	local mats, gold = Items.UpgradeCost(item, level)
	if data.Gold < gold then
		Remotes.Send(player, "No tienes suficiente oro.", Color3.fromRGB(255, 150, 150))
		return
	end
	if not PlayerData.TakeMats(player, mats) then
		Remotes.Send(player, "Te faltan materiales.", Color3.fromRGB(255, 150, 150))
		return
	end
	PlayerData.AddGold(player, -gold)
	data.Upgrades[id] = level + 1
	PlayerData.AddSkillXP(player, "Herreria", 20 + level * 15)
	Achievements.Add(player, "Mejoras")
	PlayerData.Sync(player)
	Stats.Apply(player)
	if slot == "Weapon" then
		Combat.GiveWeapon(player)
	end
	sparks("Forja")
	Remotes.Send(player, string.format("¡%s ahora es +%d!", item.Name, level + 1), Color3.fromRGB(255, 220, 90))
end

function Crafting.Start(prompts: { [string]: ProximityPrompt })
	for station, prompt in prompts do
		stations[station] = prompt.Parent :: BasePart
		prompt.Triggered:Connect(function(player)
			Remotes.Events.OpenStation:FireClient(player, station)
		end)
	end
	Remotes.Events.Craft.OnServerEvent:Connect(craft)
	Remotes.Events.Upgrade.OnServerEvent:Connect(upgrade)
	Players.PlayerRemoving:Connect(function(player)
		lastCraft[player] = nil
	end)
end

return Crafting
