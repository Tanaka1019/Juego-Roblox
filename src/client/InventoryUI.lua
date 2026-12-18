-- InventoryUI: la mochila (tecla B). Equipo, materiales, consumibles y
-- una pestaña de personaje con estadísticas, mejoras activas y oficios.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local UI = require(script.Parent.UI)
local PlayerState = require(script.Parent.PlayerState)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local InventoryUI = {}

local window: Frame
local currentTab = "Equipo"
local selectedId: string? = nil
local grid: ScrollingFrame
local equippedRow: Frame
local details: Frame
local character: ScrollingFrame
local selectTab: (string) -> ()

local CATEGORY_ORDER = { Weapon = 1, Head = 2, Body = 3, Ring = 4, Amulet = 5, Potion = 6, Food = 7, Material = 8 }

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIGridLayout") and not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function slotOf(item: any): string?
	local c = item.Category
	if c == "Weapon" or c == "Head" or c == "Body" or c == "Ring" or c == "Amulet" or c == "Pet" then
		return c
	end
	return nil
end

----------------------------------------------------------------------
-- Panel de detalles del objeto seleccionado
----------------------------------------------------------------------
local function showDetails()
	clear(details)
	local item = Items.Get(selectedId)
	if not item then
		UI.label({
			Size = UDim2.new(1, 0, 0, 60),
			Text = "Elige un objeto para ver qué hace.",
			TextScaled = false,
			TextSize = 16,
			TextWrapped = true,
			TextColor3 = UI.Colors.Muted,
			Font = UI.Fonts.Body,
			Parent = details,
		})
		return
	end
	local upgrades = PlayerState.Upgrades()
	local up = upgrades[item.Id] or 0
	local rarity = Items.Rarities[item.Rarity]
	local level = player:GetAttribute("Level") or 1

	UI.itemSlot(item, nil, rarity.Color, { Size = UDim2.fromOffset(72, 72), LayoutOrder = 1, Parent = details })
	UI.label({
		Size = UDim2.new(1, 0, 0, 26),
		Text = item.Name .. (up > 0 and (" +" .. up) or ""),
		TextColor3 = UI.onLight(rarity.Color),
		Font = UI.Fonts.Heading,
		LayoutOrder = 2,
		Parent = details,
	})
	UI.label({
		Size = UDim2.new(1, 0, 0, 16),
		Text = rarity.Name .. " · " .. Items.Categories[item.Category].Name,
		TextColor3 = UI.Colors.Muted,
		Font = UI.Fonts.Body,
		LayoutOrder = 3,
		Parent = details,
	})
	local order = 4
	for _, line in Items.Describe(item, up) do
		UI.label({
			Size = UDim2.new(1, 0, 0, 18),
			Text = line,
			TextColor3 = Color3.fromRGB(150, 255, 170),
			Font = UI.Fonts.Body,
			LayoutOrder = order,
			Parent = details,
		})
		order += 1
	end
	if item.Desc then
		UI.label({
			Size = UDim2.new(1, 0, 0, 40),
			Text = item.Desc,
			TextScaled = false,
			TextSize = 14,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Font = UI.Fonts.Body,
			TextColor3 = UI.Colors.Text,
			LayoutOrder = order,
			Parent = details,
		})
		order += 1
	end
	if item.Level > 1 then
		UI.label({
			Size = UDim2.new(1, 0, 0, 16),
			Text = "Nivel necesario: " .. item.Level,
			TextColor3 = level >= item.Level and UI.Colors.Muted or Color3.fromRGB(255, 110, 110),
			Font = UI.Fonts.Body,
			LayoutOrder = order,
			Parent = details,
		})
		order += 1
	end
	UI.label({
		Size = UDim2.new(1, 0, 0, 16),
		Text = "Bruno te lo compra por " .. item.Sell .. " de oro",
		TextColor3 = UI.Colors.Gold,
		Font = UI.Fonts.Body,
		LayoutOrder = order,
		Parent = details,
	})
	order += 1

	-- Botón de acción
	local slot = slotOf(item)
	local equipped = PlayerState.Equipped()
	local text, color, action = nil, UI.Colors.Good, nil
	if slot then
		if equipped[slot] == item.Id then
			if slot ~= "Weapon" then
				text, color = "Quitar", Color3.fromRGB(170, 90, 60)
				action = function()
					Remotes.EquipItem:FireServer(nil, slot)
				end
			else
				text, color = "Equipado", UI.Colors.Bad
			end
		elseif level < item.Level then
			text, color = "Nivel " .. item.Level, UI.Colors.Bad
		else
			text = "Equipar"
			action = function()
				Remotes.EquipItem:FireServer(item.Id)
			end
		end
	elseif item.Category == "Food" or item.Category == "Potion" or item.Category == "Egg" then
		text = item.Category == "Food" and "Comer" or (item.Category == "Egg" and "🥚 Abrir" or "Beber")
		action = function()
			Remotes.UseItem:FireServer(item.Id)
		end
	end
	if text then
		local button = UI.button({
			Size = UDim2.new(1, 0, 0, 40),
			Text = text,
			BackgroundColor3 = color,
			LayoutOrder = order,
			Parent = details,
		})
		if action then
			button.Activated:Connect(action)
		end
	end
end

----------------------------------------------------------------------
-- Rejilla de objetos
----------------------------------------------------------------------
local function refreshGrid()
	clear(grid)
	clear(equippedRow)
	local inventory = PlayerState.Inventory()
	local equipped = PlayerState.Equipped()

	equippedRow.Visible = currentTab == "Equipo"
	grid.Size = currentTab == "Equipo" and UDim2.new(1, -250, 1, -130) or UDim2.new(1, -250, 1, -40)
	grid.Position = currentTab == "Equipo" and UDim2.fromOffset(0, 130) or UDim2.fromOffset(0, 40)

	if currentTab == "Equipo" then
		for i, slot in Items.Slots do
			local holder = UI.new("Frame", { Size = UDim2.fromOffset(58, 84), BackgroundTransparency = 1, LayoutOrder = i, Parent = equippedRow })
			local item = Items.Get(equipped[slot])
			local slotButton
			if item then
				slotButton = UI.itemSlot(item, nil, Items.RarityColor(item), { Size = UDim2.fromOffset(58, 58), Parent = holder })
				slotButton.Activated:Connect(function()
					selectedId = item.Id
					showDetails()
				end)
			else
				slotButton = UI.new("Frame", { Size = UDim2.fromOffset(58, 58), BackgroundColor3 = UI.Colors.Inset, BackgroundTransparency = 0.3, Parent = holder }, { UI.corner(8), UI.stroke(UI.Colors.GoldDark, 1.5) })
			end
			UI.label({
				Size = UDim2.new(1, 0, 0, 16),
				Position = UDim2.fromOffset(-4, 61),
				Text = Items.SlotNames[slot],
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = UI.Colors.Muted,
				Font = UI.Fonts.Body,
				Parent = holder,
			})
		end
	end

	local list = {}
	for id, count in inventory do
		local item = Items.Get(id)
		if item and Items.Categories[item.Category].Tab == currentTab then
			table.insert(list, { Item = item, Count = count })
		end
	end
	table.sort(list, function(a, b)
		local ca, cb = CATEGORY_ORDER[a.Item.Category], CATEGORY_ORDER[b.Item.Category]
		if ca ~= cb then
			return ca < cb
		end
		local ra, rb = Items.Rarities[a.Item.Rarity].Order, Items.Rarities[b.Item.Rarity].Order
		if ra ~= rb then
			return ra > rb
		end
		return a.Item.Name < b.Item.Name
	end)
	if #list == 0 then
		UI.label({
			Size = UDim2.new(1, -10, 0, 40),
			Text = "Aquí no tienes nada todavía.",
			TextColor3 = UI.Colors.Muted,
			Font = UI.Fonts.Body,
			TextScaled = false,
			TextSize = 16,
			Parent = grid,
		})
	end
	for i, entry in list do
		local item = entry.Item
		local slot = UI.itemSlot(item, entry.Count, Items.RarityColor(item), { LayoutOrder = i, Parent = grid })
		local isEquipped = false
		for _, id in equipped do
			if id == item.Id then
				isEquipped = true
			end
		end
		if isEquipped then
			UI.label({ Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 2), Text = "✅", ZIndex = 3, Parent = slot })
		end
		if selectedId == item.Id then
			(slot:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 4
		end
		slot.Activated:Connect(function()
			selectedId = item.Id
			refreshGrid()
		end)
	end
	showDetails()
end

----------------------------------------------------------------------
-- Pestaña de personaje
----------------------------------------------------------------------
local function refreshCharacter()
	clear(character)
	local stats = PlayerState.Stats()
	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Enum.Font?)
		order += 1
		UI.label({
			Size = UDim2.new(1, -10, 0, size or 20),
			Text = text,
			TextColor3 = color or UI.Colors.Text,
			Font = font or UI.Fonts.Body,
			LayoutOrder = order,
			Parent = character,
		})
	end
	line("Estadísticas", UI.Colors.Gold, 24, UI.Fonts.Heading)
	line(string.format("⚔️ Daño: %d      🛡️ Defensa: %d      ❤️ Vida máxima: %d", stats.Damage or 0, stats.Defense or 0, stats.MaxHealth or 0))
	line(string.format("🎯 Crítico: %d %%      👟 Velocidad: +%d      💚 Regeneración: %d/s", math.floor((stats.Crit or 0) * 100 + 0.5), stats.Speed or 0, stats.Regen or 0))
	if (stats.XP or 0) > 0 or (stats.Gold or 0) > 0 then
		line(string.format("📜 Experiencia: +%d %%      💰 Oro: +%d %%", math.floor((stats.XP or 0) * 100 + 0.5), math.floor((stats.Gold or 0) * 100 + 0.5)))
	end

	line("Mejoras activas", UI.Colors.Gold, 24, UI.Fonts.Heading)
	local any = false
	local now = workspace:GetServerTimeNow()
	for stat, b in PlayerState.Buffs() do
		local left = math.max(0, math.floor(b.t - now))
		if left > 0 then
			any = true
			line(string.format("%s — %s (%d:%02d)", b.n, Items.FormatStat(stat, b.a), math.floor(left / 60), left % 60), Color3.fromRGB(150, 255, 170))
		end
	end
	if not any then
		line("Ninguna. Come algo o bebe un elixir.", UI.Colors.Muted)
	end

	line("Oficios", UI.Colors.Gold, 24, UI.Fonts.Heading)
	local skills = PlayerState.Skills()
	for _, s in Config.Skills do
		local level, xp, need = Config.SkillLevel(skills[s.Id] or 0)
		order += 1
		local row = UI.new("Frame", { Size = UDim2.new(1, -10, 0, 26), BackgroundTransparency = 1, LayoutOrder = order, Parent = character })
		UI.label({ Size = UDim2.new(0.42, 0, 1, 0), Text = string.format("%s %s  Nv %d", s.Icon, s.Name, level), Font = UI.Fonts.Bold, Parent = row })
		local _, fill, text = UI.bar(Color3.fromRGB(90, 200, 150), { Size = UDim2.new(0.56, 0, 0, 18), Position = UDim2.new(0.44, 0, 0, 4), Parent = row })
		fill.Size = UDim2.fromScale(level >= Config.SkillMaxLevel and 1 or math.clamp(xp / need, 0, 1), 1)
		text.Text = level >= Config.SkillMaxLevel and "MÁXIMO" or string.format("%d / %d", xp, need)
	end
	line("Sube los oficios recolectando, pescando, forjando, cocinando y con la alquimia.", UI.Colors.Muted, 32)
end

----------------------------------------------------------------------
-- Pestaña de logros y títulos
----------------------------------------------------------------------
local COUNTER_NAMES = { Kills = "Enemigos", Elites = "Élites", Jefes = "Jefes", Nivel = "Nivel", Fabricados = "Fabricados", Mejoras = "Mejoras", Peces = "Peces", Recogidos = "Recogidos", Cofres = "Cofres", Estrellas = "Estrellas", Mascotas = "Huevos", Grupos = "Grupos", Dias = "Días" }

local function refreshAchievements()
	clear(character)
	local done = PlayerState.Decode("Achievements")
	local counters = PlayerState.Decode("Counters")
	local current = player:GetAttribute("Title") or ""
	local total, got = #Config.Achievements, 0
	for _, ach in Config.Achievements do
		if done[ach.Id] then
			got += 1
		end
	end
	UI.label({
		Size = UDim2.new(1, -10, 0, 24),
		Text = string.format("🏆 Logros: %d / %d   ·   Título: %s", got, total, current ~= "" and ("«" .. current .. "»") or "ninguno"),
		Font = UI.Fonts.Heading,
		TextColor3 = UI.Colors.Gold,
		LayoutOrder = 0,
		Parent = character,
	})
	for i, ach in Config.Achievements do
		local unlocked = done[ach.Id] == true
		local value = ach.Counter == "Nivel" and (player:GetAttribute("Level") or 1) or (counters[ach.Counter] or 0)
		local row = UI.new("Frame", {
			Size = UDim2.new(1, -10, 0, 56),
			BackgroundColor3 = unlocked and Color3.fromRGB(96, 72, 34) or UI.Colors.PanelLight,
			LayoutOrder = i,
			Parent = character,
		}, { UI.corner(8), UI.stroke(unlocked and UI.Colors.Gold or UI.Colors.GoldDark, unlocked and 2 or 1) })
		UI.label({
			Size = UDim2.fromOffset(44, 44),
			Position = UDim2.fromOffset(6, 6),
			Text = unlocked and ach.Icon or "🔒",
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = row,
		})
		UI.label({
			Size = UDim2.new(1, -190, 0, 22),
			Position = UDim2.fromOffset(56, 5),
			Text = ach.Name .. "  —  título «" .. ach.Title .. "»",
			Font = UI.Fonts.Heading,
			TextColor3 = unlocked and UI.Colors.Gold or UI.Colors.Text,
			Parent = row,
		})
		local _, fill, text = UI.bar(UI.Colors.Gold, { Size = UDim2.new(1, -190, 0, 16), Position = UDim2.fromOffset(56, 32), Parent = row })
		fill.Size = UDim2.fromScale(math.clamp(value / ach.Goal, 0, 1), 1)
		text.Text = string.format("%s: %d / %d", COUNTER_NAMES[ach.Counter] or ach.Counter, math.min(value, ach.Goal), ach.Goal)
		if unlocked then
			local using = current == ach.Title
			local b = UI.button({
				Size = UDim2.fromOffset(120, 36),
				Position = UDim2.new(1, -128, 0, 10),
				Text = using and "Quitar título" or "Usar título",
				BackgroundColor3 = using and UI.Colors.Bad or UI.Colors.Good,
				Parent = row,
			})
			b.Activated:Connect(function()
				Remotes.SetTitle:FireServer(using and "" or ach.Id)
			end)
		else
			local reward = ach.Gold and ("💰 " .. ach.Gold) or ""
			if ach.Item then
				local item = Items.Get(ach.Item)
				reward ..= item and ("  " .. item.Icon) or ""
			end
			UI.label({
				Size = UDim2.fromOffset(120, 22),
				Position = UDim2.new(1, -128, 0, 17),
				Text = reward,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = UI.Colors.Gold,
				Font = UI.Fonts.Heading,
				Parent = row,
			})
		end
	end
end

local function refresh()
	if not window or not window.Visible then
		return
	end
	if currentTab == "Logros" then
		grid.Visible = false
		details.Visible = false
		equippedRow.Visible = false
		character.Visible = true
		refreshAchievements()
	elseif currentTab == "Personaje" then
		grid.Visible = false
		details.Visible = false
		equippedRow.Visible = false
		character.Visible = true
		refreshCharacter()
	else
		grid.Visible = true
		details.Visible = true
		character.Visible = false
		refreshGrid()
	end
end

function InventoryUI.Toggle()
	window.Visible = not window.Visible
	refresh()
end

function InventoryUI.Close()
	window.Visible = false
end

function InventoryUI.Start(gui: ScreenGui)
	local content
	window, content = UI.window(gui, "🎒 Mochila", Vector2.new(700, 520))

	selectTab = UI.tabs(content, { "Equipo", "Materiales", "Consumibles", "Personaje", "Logros" }, function(name)
		currentTab = name
		selectedId = nil
		refresh()
	end)

	equippedRow = UI.new("Frame", {
		Size = UDim2.new(1, -250, 0, 86),
		Position = UDim2.fromOffset(0, 40),
		BackgroundTransparency = 1,
		Parent = content,
	}, {
		UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	grid = UI.new("ScrollingFrame", {
		Size = UDim2.new(1, -250, 1, -130),
		Position = UDim2.fromOffset(0, 130),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = content,
	}, {
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(64, 64), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		UI.new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})

	details = UI.new("Frame", {
		Size = UDim2.new(0, 236, 1, -40),
		Position = UDim2.new(1, -236, 0, 40),
		BackgroundColor3 = UI.Colors.Inset,
		BackgroundTransparency = 0.1,
		Parent = content,
	}, {
		UI.corner(10),
		UI.padding(10),
		UI.new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	character = UI.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -40),
		Position = UDim2.fromOffset(0, 40),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	PlayerState.OnChange({ "Inventory", "Equipped", "Upgrades", "Level", "Skills", "Buffs", "Stats", "Achievements", "Counters", "Title" }, refresh)
	selectTab("Equipo")
	-- el tiempo de las mejoras activas baja cada segundo
	task.spawn(function()
		while true do
			task.wait(1)
			if window.Visible and currentTab == "Personaje" then
				refresh()
			end
		end
	end)
end

return InventoryUI
