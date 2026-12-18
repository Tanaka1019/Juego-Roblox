-- Inventory: equipar objetos desde la mochila y mostrar la armadura y
-- los accesorios sobre el personaje.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Stats = require(script.Parent.Stats)
local Combat = require(script.Parent.Combat)

local Inventory = {}

----------------------------------------------------------------------
-- Equipo visible en el personaje
----------------------------------------------------------------------
local function attach(parentPart: BasePart, folder: Instance, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = "Pieza"
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = parentPart.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = p
	weld.Parent = p
	p.Parent = folder
	return p
end

function Inventory.UpdateGear(player: Player)
	local data = PlayerData.Get(player)
	local character = player.Character
	if not data or not character then
		return
	end
	local old = character:FindFirstChild("EquipoVisual")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "EquipoVisual"
	folder.Parent = character

	local head = character:FindFirstChild("Head") :: BasePart?
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil

	local headItem = Items.Get(data.Equipped.Head)
	if head and headItem then
		local c = headItem.Color or Color3.new(0.7, 0.7, 0.7)
		if headItem.Style == "Pesada" then
			attach(head, folder, Vector3.new(1.35, 0.75, 1.35), CFrame.new(0, 0.42, 0), c, Enum.Material.Metal)
			attach(head, folder, Vector3.new(1.4, 0.25, 1.4), CFrame.new(0, 0.05, 0), c, Enum.Material.Metal)
			attach(head, folder, Vector3.new(0.2, 0.6, 1.1), CFrame.new(0, 0.95, 0), Items.RarityColor(headItem), Enum.Material.Neon)
			-- protector de la nariz
			attach(head, folder, Vector3.new(0.2, 0.6, 0.15), CFrame.new(0, 0.05, -0.68), c, Enum.Material.Metal)
		else
			attach(head, folder, Vector3.new(1.45, 1.2, 1.4), CFrame.new(0, 0.2, 0.12), c, Enum.Material.Fabric)
			attach(head, folder, Vector3.new(1.2, 0.3, 0.2), CFrame.new(0, 0.62, -0.58), Items.RarityColor(headItem), Enum.Material.Fabric)
		end
	end

	local bodyItem = Items.Get(data.Equipped.Body)
	if torso and bodyItem then
		local c = bodyItem.Color or Color3.new(0.7, 0.7, 0.7)
		local h = isR15 and 1.6 or 2
		if bodyItem.Style == "Pesada" then
			attach(torso, folder, Vector3.new(2.15, h * 0.9, 1.2), CFrame.new(0, 0.05, 0), c, Enum.Material.Metal)
			attach(torso, folder, Vector3.new(0.6, 0.6, 0.15), CFrame.new(0, 0.2, -0.62), Items.RarityColor(bodyItem), Enum.Material.Neon)
			for _, x in { -1, 1 } do
				attach(torso, folder, Vector3.new(1.2, 0.5, 1.3), CFrame.new(x * 1.35, h / 2 - 0.05, 0) * CFrame.Angles(0, 0, math.rad(-x * 15)), c, Enum.Material.Metal)
			end
		else
			attach(torso, folder, Vector3.new(2.1, h * 0.92, 1.12), CFrame.new(0, 0, 0), c, Enum.Material.Fabric)
			attach(torso, folder, Vector3.new(2.1, 0.3, 1.15), CFrame.new(0, -h * 0.3, 0), Color3.fromRGB(70, 45, 30), Enum.Material.Fabric)
			-- capa
			attach(torso, folder, Vector3.new(1.9, h + 1.2, 0.12), CFrame.new(0, -0.5, 0.62) * CFrame.Angles(math.rad(5), 0, 0), c:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Fabric)
		end
	end

	local amulet = Items.Get(data.Equipped.Amulet)
	if torso and amulet then
		local gem = attach(torso, folder, Vector3.new(0.35, 0.35, 0.35), CFrame.new(0, 0.45, -0.68), amulet.Color, Enum.Material.Neon, Enum.PartType.Ball)
		local light = Instance.new("PointLight")
		light.Color = amulet.Color
		light.Range = 5
		light.Brightness = 1
		light.Parent = gem
	end
end

----------------------------------------------------------------------
-- Equipar
----------------------------------------------------------------------
local function slotFor(item: any): string?
	local c = item.Category
	if c == "Weapon" or c == "Head" or c == "Body" or c == "Ring" or c == "Amulet" or c == "Pet" then
		return c
	end
	return nil
end

-- Equipa un objeto, o quita lo que haya en `unequipSlot`
local function equip(player: Player, itemId: any, unequipSlot: any)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	if type(unequipSlot) == "string" and data.Equipped[unequipSlot] ~= nil then
		if unequipSlot == "Weapon" then
			return -- siempre hay que llevar un arma
		end
		data.Equipped[unequipSlot] = ""
	else
		if type(itemId) ~= "string" then
			return
		end
		local item = Items.Get(itemId)
		if not item or PlayerData.Count(player, itemId) < 1 then
			return
		end
		local slot = slotFor(item)
		if not slot then
			return
		end
		if data.Level < item.Level then
			Remotes.Send(player, string.format("Necesitas nivel %d para %s.", item.Level, item.Name), Color3.fromRGB(255, 150, 150))
			return
		end
		data.Equipped[slot] = itemId
		Remotes.Send(player, "Equipas " .. item.Name, Color3.fromRGB(150, 255, 170))
		if slot == "Weapon" then
			PlayerData.Sync(player)
			Combat.GiveWeapon(player)
		end
	end
	PlayerData.Sync(player)
	Stats.Apply(player)
	Inventory.UpdateGear(player)
end

function Inventory.Start()
	Remotes.Events.EquipItem.OnServerEvent:Connect(equip)
end

return Inventory
