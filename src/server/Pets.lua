-- Pets: abrir huevos de mascota. Las mascotas se equipan como cualquier
-- objeto (hueco "Pet") y su ventaja la suma Stats.lua; el cliente las dibuja.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Achievements = require(script.Parent.Achievements)

local Pets = {}

local rng = Random.new()
local lastHatch: { [Player]: number } = {}

local function roll(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	local last = ""
	for id, w in weights do
		last = id
		r -= w
		if r <= 0 then
			return id
		end
	end
	return last
end

function Pets.Hatch(player: Player, eggId: string)
	local egg = Items.Get(eggId)
	if not egg or egg.Category ~= "Egg" then
		return
	end
	local now = os.clock()
	if now - (lastHatch[player] or 0) < 3 then
		return -- deja ver la animación antes de abrir otro
	end
	if not PlayerData.RemoveItem(player, eggId, 1) then
		return
	end
	lastHatch[player] = now
	local petId = roll(egg.Weights)
	local pet = Items.Get(petId)
	-- el objeto llega cuando termina la animación del huevo
	Remotes.Events.PetHatched:FireClient(player, eggId, petId)
	task.delay(2.2, function()
		if not player.Parent then
			return
		end
		PlayerData.AddItem(player, petId, 1)
		Achievements.Add(player, "Mascotas")
		if pet and (pet.Rarity == "Epico" or pet.Rarity == "Legendario") then
			for _, other in Players:GetPlayers() do
				Remotes.Send(other, string.format("✨ ¡%s ha conseguido %s %s!", player.DisplayName, pet.Icon, pet.Name), Items.RarityColor(pet))
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastHatch[player] = nil
end)

return Pets
