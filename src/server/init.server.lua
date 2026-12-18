-- Servidor de "Aventura en Aurora": arranca todos los sistemas.

local Players = game:GetService("Players")

local Remotes = require(script.Remotes)
local World = require(script.World)
local PlayerData = require(script.PlayerData)
local Enemies = require(script.Enemies)
local Combat = require(script.Combat)
local Quests = require(script.Quests)
local Shop = require(script.Shop)

local _ = Remotes -- crea los RemoteEvents al cargarse

local npcs = World.Build()
PlayerData.Start()
Enemies.Start()
Combat.Start()
Quests.Start(npcs.QuestPrompt)
Shop.Start(npcs.ShopPrompt)

-- Cada vez que aparece el personaje: vida según nivel + espada
local function setupCharacter(player: Player)
	if not PlayerData.Get(player) or not player.Character then
		return
	end
	local humanoid = player.Character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	PlayerData.ApplyStats(player, true)
	Combat.GiveWeapon(player)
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

print("[Aventura en Aurora] Servidor listo")
