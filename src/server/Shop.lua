-- Shop: la tienda de Bruno el Herrero. Vende lo básico y compra
-- cualquier objeto que le lleves (materiales, comida, equipo...).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Shop = {}

local npcPart: BasePart? = nil

local function nearNpc(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not npcPart then
		return false
	end
	return (root.Position - npcPart.Position).Magnitude <= 22
end

local function buy(player: Player, itemId: any, amount: any)
	if type(itemId) ~= "string" or not nearNpc(player) or not table.find(Config.ShopStock, itemId) then
		return
	end
	local n = (type(amount) == "number" and amount == 5) and 5 or 1
	local data = PlayerData.Get(player)
	local item = Items.Get(itemId)
	if not data or not item or not item.Price then
		return
	end
	if data.Level < item.Level then
		Remotes.Send(player, string.format("Necesitas nivel %d para %s.", item.Level, item.Name), Color3.fromRGB(255, 150, 150))
		return
	end
	local cost = item.Price * n
	if data.Gold < cost then
		Remotes.Send(player, "No tienes suficiente oro.", Color3.fromRGB(255, 150, 150))
		return
	end
	PlayerData.AddGold(player, -cost)
	PlayerData.AddItem(player, itemId, n)
end

local function sell(player: Player, itemId: any, amount: any)
	if type(itemId) ~= "string" or not nearNpc(player) then
		return
	end
	local item = Items.Get(itemId)
	if not item then
		return
	end
	-- no se puede vender lo que llevas puesto
	local free = PlayerData.Count(player, itemId) - PlayerData.EquippedCount(player, itemId)
	local n = (amount == "all") and free or 1
	if n < 1 or free < n then
		Remotes.Send(player, "No puedes vender lo que llevas equipado.", Color3.fromRGB(255, 150, 150))
		return
	end
	if PlayerData.RemoveItem(player, itemId, n) then
		local gold = item.Sell * n
		PlayerData.AddGold(player, gold)
		Remotes.Send(player, string.format("Vendes %d × %s por %d de oro.", n, item.Name, gold), Color3.fromRGB(255, 220, 120))
	end
end

function Shop.Start(prompt: ProximityPrompt)
	npcPart = prompt.Parent :: BasePart
	prompt.Triggered:Connect(function(player)
		Remotes.Events.OpenShop:FireClient(player)
	end)
	Remotes.Events.BuyItem.OnServerEvent:Connect(buy)
	Remotes.Events.SellItem.OnServerEvent:Connect(sell)
end

return Shop
