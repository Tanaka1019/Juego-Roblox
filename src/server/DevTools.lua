-- DevTools (servidor): solo en Roblox Studio. Reenvía los errores y avisos del
-- servidor a los clientes para verlos en pantalla mientras se prueba el juego.
-- En un servidor publicado no hace nada.

local RunService = game:GetService("RunService")
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevTools = {}

-- Vitrina flotando sobre el mapa (solo Studio) para revisar de cerca armas,
-- armaduras y enemigos con las vistas de cámara F7/F8.
local Y = 400
local function buildShowcase()
	local Players = game:GetService("Players")
	local Items = require(ReplicatedStorage.Shared.Items)
	local Combat = require(script.Parent.Combat)
	local Inventory = require(script.Parent.Inventory)
	local Enemies = require(script.Parent.Enemies)

	local folder = Instance.new("Folder")
	folder.Name = "VitrinaPruebas"
	folder.Parent = workspace
	local floor = Instance.new("Part")
	floor.Name = "Suelo"
	floor.Anchored = true
	floor.Size = Vector3.new(420, 2, 80)
	floor.Position = Vector3.new(90, Y - 1, -10)
	floor.Color = Color3.fromRGB(120, 112, 100)
	floor.Material = Enum.Material.Slate
	floor.Parent = folder

	-- armas: una fila por material, de pie y de cara a la cámara
	local function showWeapon(id: string, pos: Vector3)
		local item = Items.Get(id)
		if not item then
			return
		end
		local tool = Combat.BuildWeapon(item, 0)
		local m = Instance.new("Model")
		m.Name = id
		local handle = tool:FindFirstChild("Handle") :: BasePart
		for _, child in tool:GetChildren() do
			child.Parent = m
		end
		tool:Destroy()
		handle.Anchored = true
		m.PrimaryPart = handle
		m.Parent = folder
		m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0))
	end
	local rows = { { "Cobre", 0 }, { "Cristal", 40 }, { "Aurora", 80 } }
	for _, row in rows do
		for i, typeKey in Items.WeaponTypeOrder do
			showWeapon(typeKey .. row[1], Vector3.new(row[2] - 12 + (i - 1) * 4, Y + 3.2, 0))
		end
	end
	local specials = { "EspadaMadera", "ArcoMadera", "VaraAprendiz", "CetroGelatinoso", "ColmilloLunar", "ArcoEspectral", "Rompemontanas" }
	for i, id in specials do
		showWeapon(id, Vector3.new(120 - 12 + (i - 1) * 4, Y + 3.2, 0))
	end

	-- maniquíes con armadura pesada y ligera de varios materiales
	local outfits = {
		{ Head = "CascoCobre", Body = "CorazaCobre", Amulet = "AmuletoSabio", Weapon = "EspadaHierro" },
		{ Head = "CascoAurora", Body = "CorazaAurora", Weapon = "MartilloAurora" },
		{ Head = "CapuchaCobre", Body = "TunicaCobre", Weapon = "ArcoCobre" },
		{ Head = "CapuchaObsidiana", Body = "TunicaObsidiana", Amulet = "AmuletoRegeneracion", Weapon = "BaculoObsidiana" },
	}
	for i, outfit in outfits do
		local ok, rig = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			local skin = Color3.fromRGB(234, 184, 146)
			desc.HeadColor, desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor = skin, Color3.fromRGB(90, 70, 50), skin, skin
			desc.LeftLegColor, desc.RightLegColor = Color3.fromRGB(70, 56, 44), Color3.fromRGB(70, 56, 44)
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and rig then
			rig.Name = "Maniqui" .. i
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
			root.Anchored = true
			rig.Parent = folder
			rig:PivotTo(CFrame.new(Vector3.new(-60 - 12 + (i - 1) * 8, Y + 3, 0)) * CFrame.Angles(0, math.pi, 0))
			Inventory.Dress(rig, outfit)
			local weapon = Items.Get(outfit.Weapon)
			local humanoid = rig:FindFirstChildOfClass("Humanoid")
			if weapon and humanoid then
				humanoid:EquipTool(Combat.BuildWeapon(weapon, 0))
			end
		end
	end

	-- enemigos
	local kinds = { "Slime", "SlimeRey", "Lobo", "Jabali", "Esqueleto", "Golem" }
	local x = 170
	for _, kind in kinds do
		local ok, err = pcall(Enemies.BuildDisplay, kind, CFrame.new(Vector3.new(x, Y, 0)) * CFrame.Angles(0, math.pi * 0.85, 0), folder)
		if not ok then
			warn("[Vitrina] " .. kind .. ": " .. tostring(err))
		end
		x += kind == "Esqueleto" and 18 or 10
	end
end

function DevTools.Start()
	if not RunService:IsStudio() then
		return
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "DevLog"
	remote.Parent = ReplicatedStorage
	local history = {}
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
			local entry = { "[S] " .. message, kind == Enum.MessageType.MessageError }
			table.insert(history, entry)
			if #history > 30 then
				table.remove(history, 1)
			end
			remote:FireAllClients(entry[1], entry[2])
		end
	end)
	task.delay(2, function()
		local ok, err = pcall(buildShowcase)
		if not ok then
			warn("[Vitrina] " .. tostring(err))
		end
	end)
	game:GetService("Players").PlayerAdded:Connect(function(player)
		for _, entry in history do
			remote:FireClient(player, entry[1], entry[2])
		end
	end)
end

return DevTools
