-- CraftUI: ventana de la Forja, la Cocina y la Mesa de alquimia.
-- A la izquierda las recetas, a la derecha lo que necesitas y el botón
-- "Fabricar". En la forja hay además una pestaña para mejorar tu equipo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local UI = require(script.Parent.UI)
local PlayerState = require(script.Parent.PlayerState)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local CraftUI = {}

local STATIONS = {
	Forja = { Title = "🔥 Forja", Skill = "Herreria", Accent = Color3.fromRGB(255, 140, 60), Tabs = { "Armas", "Armaduras", "Joyas", "Mejorar" } },
	Cocina = { Title = "🍳 Cocina", Skill = "Cocina", Accent = Color3.fromRGB(255, 190, 90), Tabs = { "Platos" } },
	Alquimia = { Title = "⚗️ Alquimia", Skill = "Alquimia", Accent = Color3.fromRGB(190, 120, 255), Tabs = { "Pociones" } },
}

local gui: ScreenGui
local window: Frame? = nil
local list: ScrollingFrame
local details: Frame
local skillLabel: TextLabel
local station = "Forja"
local tab = "Armas"
local selected: string? = nil
local openedAt: Vector3? = nil

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function skillLevel(skill: string): number
	local level = Config.SkillLevel(PlayerState.Skills()[skill] or 0)
	return level
end

local function tabOf(item: any): string
	local c = item.Category
	if c == "Weapon" then
		return "Armas"
	elseif c == "Head" or c == "Body" then
		return "Armaduras"
	elseif c == "Ring" or c == "Amulet" then
		return "Joyas"
	elseif station == "Cocina" then
		return "Platos"
	elseif station == "Alquimia" then
		return "Pociones"
	end
	return "Joyas"
end

-- ¿Puedo fabricar la receta? Devuelve (sí/no, motivo)
local function canCraft(recipe: any): (boolean, string?)
	local def = STATIONS[recipe.Station]
	if skillLevel(def.Skill) < recipe.Skill then
		return false, "Oficio nivel " .. recipe.Skill
	end
	if (player:GetAttribute("Level") or 1) < recipe.Level then
		return false, "Nivel " .. recipe.Level
	end
	if (player:GetAttribute("Gold") or 0) < recipe.Gold then
		return false, "Falta oro"
	end
	for id, n in recipe.Mats do
		if PlayerState.Count(id) < n then
			return false, "Faltan materiales"
		end
	end
	return true, nil
end

-- Lista de materiales con "tengo / necesito" en verde o rojo
local function matsList(parent: Instance, mats: { [string]: number }, gold: number, order: number)
	local ids = {}
	for id in mats do
		table.insert(ids, id)
	end
	table.sort(ids)
	for i, id in ids do
		local item = Items.Get(id)
		local have = PlayerState.Count(id)
		local need = mats[id]
		local rowFrame = UI.new("Frame", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundColor3 = Color3.fromRGB(35, 35, 48),
			LayoutOrder = order + i,
			Parent = parent,
		}, { UI.corner(6) })
		UI.label({
			Size = UDim2.new(1, -90, 1, -6),
			Position = UDim2.fromOffset(6, 3),
			Text = (item and item.Icon or "❔") .. " " .. (item and item.Name or id),
			TextColor3 = item and Items.RarityColor(item) or UI.Colors.Text,
			Font = Enum.Font.GothamMedium,
			Parent = rowFrame,
		})
		UI.label({
			Size = UDim2.new(0, 80, 1, -6),
			Position = UDim2.new(1, -86, 0, 3),
			Text = have .. " / " .. need,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = have >= need and Color3.fromRGB(120, 230, 130) or Color3.fromRGB(255, 110, 110),
			Parent = rowFrame,
		})
	end
	if gold > 0 then
		local enough = (player:GetAttribute("Gold") or 0) >= gold
		UI.label({
			Size = UDim2.new(1, 0, 0, 24),
			Text = "💰 " .. gold .. " de oro",
			TextColor3 = enough and UI.Colors.Gold or Color3.fromRGB(255, 110, 110),
			LayoutOrder = order + 50,
			Parent = parent,
		})
	end
end

local function text(parent: Instance, value: string, order: number, color: Color3?, size: number?)
	return UI.label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = value,
		TextScaled = false,
		TextSize = size or 14,
		TextWrapped = true,
		Font = Enum.Font.GothamMedium,
		TextColor3 = color or UI.Colors.Muted,
		LayoutOrder = order,
		Parent = parent,
	})
end

----------------------------------------------------------------------
-- Recetas
----------------------------------------------------------------------
local function showRecipe()
	clear(details)
	local recipe = selected and Items.GetRecipe(selected)
	if not recipe then
		text(details, "Elige una receta de la lista.", 1)
		return
	end
	local item = Items.Get(recipe.Result)
	local rarity = Items.Rarities[item.Rarity]
	UI.itemSlot(item, recipe.Amount, rarity.Color, { Size = UDim2.fromOffset(64, 64), AutoButtonColor = false, LayoutOrder = 1, Parent = details })
	UI.label({
		Size = UDim2.new(1, 0, 0, 24),
		Text = item.Name .. (recipe.Amount > 1 and (" ×" .. recipe.Amount) or ""),
		TextColor3 = rarity.Color,
		Font = Enum.Font.FredokaOne,
		LayoutOrder = 2,
		Parent = details,
	})
	local lines = Items.Describe(item)
	table.insert(lines, 1, rarity.Name .. ((item.Level and item.Level > 1) and (" · Nivel " .. item.Level) or ""))
	if item.Desc then
		table.insert(lines, item.Desc)
	end
	text(details, table.concat(lines, "\n"), 3)
	text(details, "Necesitas:", 4, UI.Colors.Text, 15)
	matsList(details, recipe.Mats, recipe.Gold, 10)

	local ok, why = canCraft(recipe)
	local button = UI.button({
		Size = UDim2.new(1, 0, 0, 42),
		Text = ok and "🔨 Fabricar" or ("🔒 " .. (why or "")),
		BackgroundColor3 = ok and UI.Colors.Good or UI.Colors.Bad,
		AutoButtonColor = ok,
		LayoutOrder = 100,
		Parent = details,
	})
	button.Activated:Connect(function()
		if ok then
			Remotes.Craft:FireServer(recipe.Id)
		end
	end)
	text(details, string.format("+%d exp. de oficio", recipe.XP), 101)
end

local function refreshList()
	clear(list)
	local recipes = Items.RecipesFor(station)
	local first: string? = nil
	local order = 0
	for _, recipe in recipes do
		local item = Items.Get(recipe.Result)
		if item and tabOf(item) == tab then
			order += 1
			first = first or recipe.Id
			local ok, why = canCraft(recipe)
			local rarity = Items.Rarities[item.Rarity]
			local b = UI.new("TextButton", {
				Size = UDim2.new(1, -8, 0, 44),
				LayoutOrder = order,
				Text = "",
				AutoButtonColor = true,
				BackgroundColor3 = selected == recipe.Id and Color3.fromRGB(80, 70, 50) or UI.Colors.PanelLight,
				Parent = list,
			}, { UI.corner(6) })
			UI.label({
				Size = UDim2.new(1, -12, 0, 22),
				Position = UDim2.fromOffset(6, 3),
				Text = item.Icon .. " " .. item.Name,
				TextColor3 = rarity.Color,
				Parent = b,
			})
			UI.label({
				Size = UDim2.new(1, -12, 0, 15),
				Position = UDim2.fromOffset(6, 25),
				Text = ok and "✅ Puedes fabricarlo" or ("🔒 " .. (why or "")),
				TextColor3 = ok and Color3.fromRGB(140, 230, 140) or UI.Colors.Muted,
				Font = Enum.Font.GothamMedium,
				Parent = b,
			})
			b.Activated:Connect(function()
				selected = recipe.Id
				refreshList()
				showRecipe()
			end)
		end
	end
	if not selected or not Items.GetRecipe(selected) or Items.GetRecipe(selected).Station ~= station then
		selected = first
	end
end

----------------------------------------------------------------------
-- Mejoras (solo en la forja)
----------------------------------------------------------------------
local function showUpgrades()
	clear(list)
	clear(details)
	local equipped = PlayerState.Equipped()
	local upgrades = PlayerState.Upgrades()
	text(list, "Mejora el arma y la armadura que llevas puestas. Cada +1 da un 12 % más de daño o defensa (máximo +" .. Items.MaxUpgrade .. ").", 0, UI.Colors.Muted, 13)
	local order = 0
	for _, slot in { "Weapon", "Head", "Body" } do
		local item = Items.Get(equipped[slot])
		order += 1
		if item then
			local level = upgrades[item.Id] or 0
			local b = UI.new("TextButton", {
				Size = UDim2.new(1, -8, 0, 52),
				LayoutOrder = order,
				Text = "",
				BackgroundColor3 = selected == slot and Color3.fromRGB(80, 70, 50) or UI.Colors.PanelLight,
				Parent = list,
			}, { UI.corner(6) })
			UI.label({
				Size = UDim2.new(1, -12, 0, 24),
				Position = UDim2.fromOffset(6, 3),
				Text = item.Icon .. " " .. item.Name .. (level > 0 and (" +" .. level) or ""),
				TextColor3 = Items.RarityColor(item),
				Parent = b,
			})
			UI.label({
				Size = UDim2.new(1, -12, 0, 16),
				Position = UDim2.fromOffset(6, 30),
				Text = Items.SlotNames[slot] .. " · " .. string.rep("★", level) .. string.rep("☆", Items.MaxUpgrade - level),
				TextColor3 = UI.Colors.Gold,
				Font = Enum.Font.GothamMedium,
				Parent = b,
			})
			b.Activated:Connect(function()
				selected = slot
				showUpgrades()
			end)
		else
			text(list, Items.SlotNames[slot] .. ": nada equipado", order, UI.Colors.Muted)
		end
	end

	local slot = selected
	if slot ~= "Weapon" and slot ~= "Head" and slot ~= "Body" then
		slot = "Weapon"
		selected = slot
	end
	local item = Items.Get(equipped[slot])
	if not item then
		text(details, "No llevas nada en ese hueco.", 1)
		return
	end
	local level = upgrades[item.Id] or 0
	local rarity = Items.Rarities[item.Rarity]
	UI.itemSlot(item, nil, rarity.Color, { Size = UDim2.fromOffset(64, 64), AutoButtonColor = false, LayoutOrder = 1, Parent = details })
	UI.label({
		Size = UDim2.new(1, 0, 0, 24),
		Text = item.Name .. (level > 0 and (" +" .. level) or ""),
		TextColor3 = rarity.Color,
		Font = Enum.Font.FredokaOne,
		LayoutOrder = 2,
		Parent = details,
	})
	if level >= Items.MaxUpgrade then
		text(details, "¡Ya está al máximo! " .. table.concat(Items.Describe(item, level), " · "), 3, UI.Colors.Gold)
		return
	end
	local now = Items.Describe(item, level)[1]
	local nextLine = Items.Describe(item, level + 1)[1]
	text(details, "Ahora: " .. now .. "\nCon +" .. (level + 1) .. ": " .. nextLine, 3, UI.Colors.Text)
	text(details, "Necesitas:", 4, UI.Colors.Text, 15)
	local mats, gold = Items.UpgradeCost(item, level)
	matsList(details, mats, gold, 10)
	local ok = (player:GetAttribute("Gold") or 0) >= gold
	for id, n in mats do
		if PlayerState.Count(id) < n then
			ok = false
		end
	end
	local button = UI.button({
		Size = UDim2.new(1, 0, 0, 42),
		Text = ok and ("⬆️ Mejorar a +" .. (level + 1)) or "🔒 Te faltan cosas",
		BackgroundColor3 = ok and Color3.fromRGB(220, 150, 40) or UI.Colors.Bad,
		AutoButtonColor = ok,
		LayoutOrder = 100,
		Parent = details,
	})
	button.Activated:Connect(function()
		if ok then
			Remotes.Upgrade:FireServer(slot)
		end
	end)
end

local function refresh()
	if not window or not window.Visible then
		return
	end
	local def = STATIONS[station]
	local level, xp, need = Config.SkillLevel(PlayerState.Skills()[def.Skill] or 0)
	local skillDef
	for _, s in Config.Skills do
		if s.Id == def.Skill then
			skillDef = s
		end
	end
	skillLabel.Text = string.format("%s %s nivel %d  (%d/%d)", skillDef.Icon, skillDef.Name, level, xp, need)
	if tab == "Mejorar" then
		showUpgrades()
	else
		refreshList()
		showRecipe()
	end
end

-- Cada estación tiene su propia ventana (con sus pestañas)
local windows: { [string]: { Window: Frame, List: ScrollingFrame, Details: Frame, Skill: TextLabel, Select: (string) -> () } } = {}

local function build(name: string)
	local def = STATIONS[name]
	local w, content = UI.window(gui, def.Title, Vector2.new(700, 500), def.Accent)
	local skill = UI.label({
		Size = UDim2.fromOffset(300, 22),
		Position = UDim2.new(1, -360, 0, 14),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = UI.Colors.Muted,
		Font = Enum.Font.GothamMedium,
		Parent = w,
	})
	local l = UI.new("ScrollingFrame", {
		Size = UDim2.new(0.45, -6, 1, -42),
		Position = UDim2.fromOffset(0, 42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = content,
	}, { UI.new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local d = UI.new("ScrollingFrame", {
		Size = UDim2.new(0.55, -6, 1, -42),
		Position = UDim2.new(0.45, 6, 0, 42),
		BackgroundColor3 = Color3.fromRGB(20, 20, 28),
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = content,
	}, {
		UI.corner(8),
		UI.padding(10),
		UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local entry
	local select = UI.tabs(content, def.Tabs, function(tabName)
		if windows[name] and station == name then
			tab = tabName
			selected = nil
			refresh()
		end
	end)
	entry = { Window = w, List = l, Details = d, Skill = skill, Select = select }
	windows[name] = entry
	return entry
end

function CraftUI.Open(name: string)
	if not STATIONS[name] then
		return
	end
	CraftUI.Close()
	local entry = windows[name] or build(name)
	station = name
	window = entry.Window
	list = entry.List
	details = entry.Details
	skillLabel = entry.Skill
	entry.Window.Visible = true
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = root and root.Position or nil
	entry.Select(STATIONS[name].Tabs[1])
end

function CraftUI.Close()
	for _, entry in windows do
		entry.Window.Visible = false
	end
end

function CraftUI.IsOpen(): boolean
	return window ~= nil and window.Visible
end

function CraftUI.Start(screenGui: ScreenGui)
	gui = screenGui
	Remotes.OpenStation.OnClientEvent:Connect(CraftUI.Open)
	PlayerState.OnChange({ "Inventory", "Gold", "Level", "Skills", "Equipped", "Upgrades" }, refresh)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if window and window.Visible and openedAt then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or (root.Position - openedAt).Magnitude > 20 then
					CraftUI.Close()
				end
			end
		end
	end)
end

return CraftUI
