-- Servidor de "Aventura en Aurora": arranca todos los sistemas.

local Players = game:GetService("Players")

local Remotes = require(script.Remotes)
local World = require(script.World)
local PlayerData = require(script.PlayerData)
local Stats = require(script.Stats)
local Enemies = require(script.Enemies)
local Combat = require(script.Combat)
local Inventory = require(script.Inventory)
local Crafting = require(script.Crafting)
local Gathering = require(script.Gathering)
local Quests = require(script.Quests)
local Shop = require(script.Shop)
local Achievements = require(script.Achievements)
local Party = require(script.Party)
local Events = require(script.Events)

local _ = Remotes -- crea los RemoteEvents al cargarse
require(script.DevTools).Start() -- solo hace algo dentro de Studio

local world = World.Build()
PlayerData.Start()
Stats.Start()
Enemies.Start()
Combat.Start()
Inventory.Start()
Crafting.Start(world.Stations)
Gathering.Start()
Quests.Start(world.QuestPrompt)
Shop.Start(world.ShopPrompt)
Achievements.Start()
Party.Start()
Events.Start()
require(script.Animations).Start()

-- Cada vez que aparece el personaje: vida y velocidad, arma y armadura visible
local function setupCharacter(player: Player)
	if not PlayerData.Get(player) or not player.Character then
		return
	end
	local humanoid = player.Character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	Stats.Apply(player, true)
	Combat.GiveWeapon(player)
	Inventory.UpdateGear(player)
	Achievements.UpdateNameplate(player)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(setupCharacter, player)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end

-- Si los datos cargan después de que aparezca el personaje
PlayerData.Loaded:Connect(function(player)
	setupCharacter(player)
end)
-- Jugadores cuyos datos ya cargaron antes de llegar aquí (por ejemplo en Studio sin DataStore)
for _, player in Players:GetPlayers() do
	if PlayerData.Get(player) then
		task.spawn(setupCharacter, player)
	end
end

print("[Aventura en Aurora] Servidor listo")
