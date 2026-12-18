-- ShopUI: tienda de Bruno el Herrero. Pestaña "Comprar" con lo que vende
-- y pestaña "Vender" con todo lo que llevas en la mochila.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local UI = require(script.Parent.UI)
local PlayerState = require(script.Parent.PlayerState)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ShopUI = {}

local window: Frame
local list: ScrollingFrame
local goldLabel: TextLabel
local currentTab = "Comprar"
local openedAt: Vector3? = nil

local function clear()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

-- Fila con icono, nombre, descripción y botones a la derecha
local function row(order: number, item: any, subtitle: string, buttons: { { Text: string, Color: Color3, Enabled: boolean, OnClick: () -> () } })
	local rarity = Items.Rarities[item.Rarity]
	local frame = UI.new("Frame", {
		Name = item.Id,
		LayoutOrder = order,
		Size = UDim2.new(1, -10, 0, 64),
		BackgroundColor3 = UI.Colors.PanelLight,
		Parent = list,
	}, { UI.corner(8) })
	UI.itemSlot(item, nil, rarity.Color, {
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.fromOffset(6, 6),
		AutoButtonColor = false,
		Parent = frame,
	})
	local width = #buttons * 92
	UI.label({
		Size = UDim2.new(1, -(70 + width), 0, 24),
		Position = UDim2.fromOffset(66, 6),
		Text = item.Name,
		TextColor3 = rarity.Color,
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	UI.label({
		Size = UDim2.new(1, -(70 + width), 0, 28),
		Position = UDim2.fromOffset(66, 30),
		Text = subtitle,
		TextScaled = false,
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.GothamMedium,
		TextColor3 = UI.Colors.Muted,
		Parent = frame,
	})
	for i, b in buttons do
		local button = UI.button({
			Size = UDim2.fromOffset(86, 40),
			Position = UDim2.new(1, -(92 * (#buttons - i + 1)), 0, 12),
			Text = b.Text,
			BackgroundColor3 = b.Enabled and b.Color or UI.Colors.Bad,
			AutoButtonColor = b.Enabled,
			Parent = frame,
		})
		button.Activated:Connect(function()
			if b.Enabled then
				b.OnClick()
			end
		end)
	end
end

local function refresh()
	if not window or not window.Visible then
		return
	end
	clear()
	local gold = player:GetAttribute("Gold") or 0
	local level = player:GetAttribute("Level") or 1
	goldLabel.Text = "💰 " .. gold

	if currentTab == "Comprar" then
		for i, id in Config.ShopStock do
			local item = Items.Get(id)
			if item and item.Price then
				local lines = Items.Describe(item)
				local sub = table.concat(lines, " · ")
				if (item.Level or 1) > level then
					sub = "🔒 Nivel " .. item.Level .. " · " .. sub
				end
				local okLevel = (item.Level or 1) <= level
				row(i, item, sub, {
					{
						Text = "💰" .. item.Price,
						Color = UI.Colors.Good,
						Enabled = okLevel and gold >= item.Price,
						OnClick = function()
							Remotes.BuyItem:FireServer(id, 1)
						end,
					},
					{
						Text = "x5",
						Color = Color3.fromRGB(70, 150, 200),
						Enabled = okLevel and gold >= item.Price * 5,
						OnClick = function()
							Remotes.BuyItem:FireServer(id, 5)
						end,
					},
				})
			end
		end
	else
		local inventory = PlayerState.Inventory()
		local equipped = PlayerState.Equipped()
		local ids = {}
		for id, n in inventory do
			if n > 0 and Items.Get(id) then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			local ia, ib = Items.Get(a), Items.Get(b)
			if ia.Category ~= ib.Category then
				return ia.Category < ib.Category
			end
			return ia.Name < ib.Name
		end)
		if #ids == 0 then
			UI.new("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundTransparency = 1, Parent = list }, {
				UI.label({ Size = UDim2.fromScale(1, 1), Text = "Tu mochila está vacía.", TextColor3 = UI.Colors.Muted }),
			})
		end
		for i, id in ids do
			local item = Items.Get(id)
			local n = inventory[id]
			local worn = 0
			for _, e in equipped do
				if e == id then
					worn += 1
				end
			end
			local free = n - worn
			local sub = string.format("Tienes %d · %d de oro cada uno", n, item.Sell or 1)
			if worn > 0 then
				sub ..= " · (equipado)"
			end
			row(i, item, sub, {
				{
					Text = "Vender 1",
					Color = Color3.fromRGB(210, 150, 50),
					Enabled = free >= 1,
					OnClick = function()
						Remotes.SellItem:FireServer(id, 1)
					end,
				},
				{
					Text = "Todo",
					Color = Color3.fromRGB(200, 90, 60),
					Enabled = free >= 1,
					OnClick = function()
						Remotes.SellItem:FireServer(id, "all")
					end,
				},
			})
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
	if window then
		window.Visible = false
	end
end

function ShopUI.Start(gui: ScreenGui)
	local content
	window, content = UI.window(gui, "⚒️ Tienda de Bruno", Vector2.new(620, 480), Color3.fromRGB(220, 160, 70))
	goldLabel = UI.label({
		Size = UDim2.fromOffset(140, 30),
		Position = UDim2.new(1, -196, 0, 10),
		Text = "💰 0",
		TextColor3 = UI.Colors.Gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = window,
	})
	local selectTab = UI.tabs(content, { "Comprar", "Vender" }, function(name)
		currentTab = name
		refresh()
	end)
	selectTab("Comprar")
	list = UI.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -42),
		Position = UDim2.fromOffset(0, 42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	Remotes.OpenShop.OnClientEvent:Connect(ShopUI.Open)
	PlayerState.OnChange({ "Gold", "Level", "Inventory", "Equipped" }, refresh)

	-- Se cierra sola si te alejas de Bruno
	task.spawn(function()
		while true do
			task.wait(0.5)
			if window.Visible and openedAt then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or (root.Position - openedAt).Magnitude > 20 then
					ShopUI.Close()
				end
			end
		end
	end)
end

return ShopUI
