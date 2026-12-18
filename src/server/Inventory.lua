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
	p.CastShadow = false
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
	Inventory.Dress(character, data.Equipped)
end

-- Pone sobre un personaje (o un maniquí) el equipo de la tabla equipped
function Inventory.Dress(character: Model, equipped: { [string]: any })
	local data = { Equipped = equipped }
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
		local accent = Items.RarityColor(headItem)
		local trim = c:Lerp(Color3.fromRGB(212, 172, 76), 0.6)
		if headItem.Style == "Pesada" then
			-- yelmo redondo con banda, nasal, carrilleras y cresta
			attach(head, folder, Vector3.new(1.42, 1.25, 1.48), CFrame.new(0, 0.3, 0.04), c, Enum.Material.Metal, Enum.PartType.Ball)
			attach(head, folder, Vector3.new(0.22, 1.5, 1.52), CFrame.new(0, 0.12, 0.04) * CFrame.Angles(0, 0, math.rad(90)), trim, Enum.Material.Metal, Enum.PartType.Cylinder)
			attach(head, folder, Vector3.new(0.18, 0.62, 0.14), CFrame.new(0, -0.08, -0.72), trim, Enum.Material.Metal)
			for _, x in { -1, 1 } do
				attach(head, folder, Vector3.new(0.12, 0.62, 0.62), CFrame.new(x * 0.7, -0.22, -0.08) * CFrame.Angles(math.rad(-8), 0, math.rad(x * 6)), c, Enum.Material.Metal)
			end
			for i = 0, 6 do
				attach(head, folder, Vector3.new(0.14, 0.32 + math.sin(i / 6 * math.pi) * 0.22, 0.22), CFrame.new(0, 0.98 + math.sin(i / 6 * math.pi) * 0.12, -0.55 + i * 0.2), accent, Enum.Material.Fabric)
			end
		else
			-- capucha que deja ver la cara, con pico atrás
			attach(head, folder, Vector3.new(1.5, 1.48, 1.45), CFrame.new(0, 0.16, 0.3), c, Enum.Material.Fabric, Enum.PartType.Ball)
			attach(head, folder, Vector3.new(0.5, 0.6, 0.7), CFrame.new(0, 0.55, 0.85) * CFrame.Angles(math.rad(-35), 0, 0), c, Enum.Material.Fabric, nil)
			attach(head, folder, Vector3.new(1.55, 0.14, 0.14), CFrame.new(0, 0.62, -0.38) * CFrame.Angles(math.rad(-20), 0, 0), accent, Enum.Material.Fabric)
			attach(head, folder, Vector3.new(1.9, 0.5, 1.5), CFrame.new(0, -0.62, 0.12), c:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Fabric)
		end
	end

	local bodyItem = Items.Get(data.Equipped.Body)
	if torso and bodyItem then
		local c = bodyItem.Color or Color3.new(0.7, 0.7, 0.7)
		local accent = Items.RarityColor(bodyItem)
		local trim = c:Lerp(Color3.fromRGB(212, 172, 76), 0.6)
		local h = isR15 and 1.6 or 2
		if bodyItem.Style == "Pesada" then
			-- peto con arista, cinturón, hombreras de láminas y tabardo
			attach(torso, folder, Vector3.new(2.12, h * 0.92, 1.16), CFrame.new(0, 0.02, 0), c, Enum.Material.Metal)
			attach(torso, folder, Vector3.new(0.16, h * 0.85, 0.1), CFrame.new(0, 0.05, -0.6), trim, Enum.Material.Metal)
			attach(torso, folder, Vector3.new(2.16, 0.26, 1.2), CFrame.new(0, -h * 0.4, 0), Color3.fromRGB(60, 40, 28), Enum.Material.Fabric)
			attach(torso, folder, Vector3.new(0.4, 0.3, 0.1), CFrame.new(0, -h * 0.4, -0.62), trim, Enum.Material.Metal)
			attach(torso, folder, Vector3.new(0.75, h * 0.95, 0.06), CFrame.new(0, -h * 0.72, -0.63), accent:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
			for _, x in { -1, 1 } do
				for i = 0, 2 do
					attach(torso, folder, Vector3.new(1.15 - i * 0.12, 0.3, 1.32 - i * 0.1), CFrame.new(x * (1.25 + i * 0.06), h / 2 - 0.05 - i * 0.24, 0) * CFrame.Angles(0, 0, math.rad(-x * (18 + i * 6))), i == 0 and trim or c, Enum.Material.Metal)
				end
			end
		else
			-- túnica, cinturón con hebilla, esclavina y capa
			attach(torso, folder, Vector3.new(2.08, h * 0.94, 1.1), CFrame.new(0, 0, 0), c, Enum.Material.Fabric)
			attach(torso, folder, Vector3.new(2.12, 0.28, 1.14), CFrame.new(0, -h * 0.32, 0), Color3.fromRGB(70, 45, 30), Enum.Material.Leather)
			attach(torso, folder, Vector3.new(0.34, 0.3, 0.06), CFrame.new(0, -h * 0.32, -0.6), Color3.fromRGB(212, 172, 76), Enum.Material.Metal)
			attach(torso, folder, Vector3.new(2.3, 0.5, 1.3), CFrame.new(0, h / 2 - 0.1, 0.02), c:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Fabric)
			attach(torso, folder, Vector3.new(0.9, 0.12, 0.08), CFrame.new(0, h / 2 - 0.25, -0.67), accent, Enum.Material.Fabric)
			attach(torso, folder, Vector3.new(1.95, h + 1.3, 0.1), CFrame.new(0, -0.55, 0.64) * CFrame.Angles(math.rad(6), 0, 0), c:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)
		end
	end

	local amulet = Items.Get(data.Equipped.Amulet)
	if torso and amulet then
		for i = -3, 3 do
			attach(torso, folder, Vector3.new(0.1, 0.1, 0.1), CFrame.new(i * 0.12, 0.6 + math.abs(i) * 0.07, -0.6), Color3.fromRGB(212, 172, 76), Enum.Material.Metal, Enum.PartType.Ball)
		end
		attach(torso, folder, Vector3.new(0.32, 0.42, 0.12), CFrame.new(0, 0.42, -0.62), Color3.fromRGB(212, 172, 76), Enum.Material.Metal)
		local gem = attach(torso, folder, Vector3.new(0.26, 0.26, 0.26), CFrame.new(0, 0.42, -0.7), amulet.Color, Enum.Material.Neon, Enum.PartType.Ball)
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
