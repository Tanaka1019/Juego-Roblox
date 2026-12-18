-- ShopUI: ventana de la tienda de Bruno el Herrero.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ShopUI = {}

local window: Frame
local list: ScrollingFrame
local openedAt: Vector3? = nil

local function owned(): { [string]: boolean }
	local raw = player:GetAttribute("Owned")
	if type(raw) ~= "string" then
		return {}
	end
	local ok, result = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and result or {}
end

local function describe(item: any): string
	if item.Kind == "Weapon" then
		return string.format("Espada · Daño %d · Nivel %d", item.Damage, item.Level)
	elseif item.Kind == "Armor" then
		return string.format("Armadura · Defensa %d · Nivel %d", item.Defense, item.Level)
	end
	return string.format("Cura %d de vida · Tecla R", Config.Potion.Heal)
end

local function refresh()
	if not window or not window.Visible then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local have = owned()
	local level = player:GetAttribute("Level") or 1
	local gold = player:GetAttribute("Gold") or 0
	local weapon = player:GetAttribute("Weapon")
	local armor = player:GetAttribute("Armor")

	for i, item in Config.Items do
		local row = UI.new("Frame", {
			Name = item.Id,
			LayoutOrder = i,
			Size = UDim2.new(1, -8, 0, 62),
			BackgroundColor3 = UI.Colors.PanelLight,
			Parent = list,
		}, { UI.corner(8), UI.padding(8) })
		UI.new("Frame", {
			Size = UDim2.fromOffset(12, 46),
			BackgroundColor3 = item.Color,
			Parent = row,
		}, { UI.corner(4) })
		UI.label({
			Size = UDim2.new(0.6, -20, 0, 24),
			Position = UDim2.fromOffset(20, 0),
			Text = item.Name,
			Font = Enum.Font.FredokaOne,
			Parent = row,
		})
		UI.label({
			Size = UDim2.new(0.6, -20, 0, 18),
			Position = UDim2.fromOffset(20, 26),
			Text = describe(item),
			Font = Enum.Font.Gotham,
			TextColor3 = UI.Colors.Muted,
			Parent = row,
		})

		local text, color, enabled
		local isEquipped = item.Id == weapon or item.Id == armor
		if item.Kind ~= "Potion" and isEquipped then
			text, color, enabled = "Equipado", UI.Colors.Bad, false
		elseif item.Kind ~= "Potion" and have[item.Id] then
			text, color, enabled = "Equipar", Color3.fromRGB(60, 130, 210), true
		elseif level < item.Level then
			text, color, enabled = "Nivel " .. item.Level, UI.Colors.Bad, false
		elseif gold < item.Price then
			text, color, enabled = item.Price .. " oro", Color3.fromRGB(150, 70, 70), false
		else
			text, color, enabled = "Comprar · " .. item.Price, UI.Colors.Good, true
		end
		local button = UI.button({
			Size = UDim2.new(0.38, 0, 1, 0),
			Position = UDim2.fromScale(0.62, 0),
			Text = text,
			BackgroundColor3 = color,
			AutoButtonColor = enabled,
			Parent = row,
		})
		if enabled then
			button.Activated:Connect(function()
				Remotes.BuyItem:FireServer(item.Id)
			end)
		end
	end
end

function ShopUI.Open()
	window.Visible = true
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = root and root.Position or nil
	refresh()
end

function ShopUI.Close()
	window.Visible = false
	openedAt = nil
end

function ShopUI.Start(gui: ScreenGui)
	window = UI.new("Frame", {
		Name = "Tienda",
		Size = UDim2.fromOffset(520, 440),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		Visible = false,
		Parent = gui,
	}, {
		UI.corner(12),
		UI.stroke(Color3.fromRGB(200, 150, 80), 2),
		UI.padding(14),
		UI.new("UISizeConstraint", { MaxSize = Vector2.new(520, 440) }),
	})
	-- en pantallas pequeñas (móvil) se encoge
	local uiScale = UI.new("UIScale", { Parent = window })
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			uiScale.Scale = math.min(1, camera.ViewportSize.X / 560, camera.ViewportSize.Y / 480)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	UI.label({
		Size = UDim2.new(1, -50, 0, 32),
		Text = "Tienda de Bruno el Herrero",
		Font = Enum.Font.FredokaOne,
		TextColor3 = UI.Colors.Gold,
		Parent = window,
	})
	local close = UI.button({
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, -36, 0, -2),
		Text = "X",
		BackgroundColor3 = Color3.fromRGB(170, 60, 60),
		Parent = window,
	})
	close.Activated:Connect(ShopUI.Close)

	list = UI.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -44),
		Position = UDim2.fromOffset(0, 44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = window,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	for _, attr in { "Gold", "Level", "Weapon", "Armor", "Owned" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end

	-- se cierra sola si te alejas
	task.spawn(function()
		while true do
			task.wait(0.5)
			if window.Visible and openedAt then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or (root.Position - openedAt).Magnitude > 18 then
					ShopUI.Close()
				end
			end
		end
	end)

	Remotes.OpenShop.OnClientEvent:Connect(ShopUI.Open)
end

return ShopUI
