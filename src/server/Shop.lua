-- Shop: la tienda de Bruno el Herrero (comprar y equipar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Combat = require(script.Parent.Combat)

local Shop = {}

local npcPart: BasePart? = nil

local function nearNpc(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not npcPart then
		return false
	end
	return (root.Position - npcPart.Position).Magnitude <= 20
end

local function buy(player: Player, itemId: any)
	if type(itemId) ~= "string" or not nearNpc(player) then
		return
	end
	local data = PlayerData.Get(player)
	local item = Config.GetItem(itemId)
	if not data or not item then
		return
	end

	local owned = data.Owned[item.Id] == true
	if not owned or item.Kind == "Potion" then
		if data.Level < item.Level then
			Remotes.Send(player, string.format("Necesitas nivel %d para %s.", item.Level, item.Name), Color3.fromRGB(255, 150, 150))
			return
		end
		if data.Gold < item.Price then
			Remotes.Send(player, "No tienes suficiente oro.", Color3.fromRGB(255, 150, 150))
			return
		end
		data.Gold -= item.Price
	end

	if item.Kind == "Potion" then
		data.Potions += 1
		Remotes.Send(player, "Compras una poción de vida.", Color3.fromRGB(255, 150, 180))
	else
		data.Owned[item.Id] = true
		if item.Kind == "Weapon" then
			data.Weapon = item.Id
		else
			data.Armor = item.Id
		end
		Remotes.Send(player, (owned and "Equipas " or "¡Compras y equipas ") .. item.Name .. (owned and "." or "!"), Color3.fromRGB(150, 255, 170))
	end
	PlayerData.Sync(player)
	if item.Kind == "Weapon" then
		Combat.GiveWeapon(player)
	end
end

function Shop.Start(prompt: ProximityPrompt)
	npcPart = prompt.Parent :: BasePart
	prompt.Triggered:Connect(function(player)
		Remotes.Events.OpenShop:FireClient(player)
	end)
	Remotes.Events.BuyItem.OnServerEvent:Connect(buy)
end

return Shop
