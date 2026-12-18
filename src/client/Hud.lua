-- Hud: pantalla de juego con estilo de fantasía. Medallón de nivel con vida
-- y experiencia, pergamino de la misión, barra de acciones, mejoras activas,
-- objetos conseguidos, avisos y carteles al entrar en cada zona.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local UI = require(script.Parent.UI)
local Ambience = require(script.Parent.Ambience)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Hud = {}

local gui: ScreenGui
local notifyList: Frame
local notifyOrder = 0
Hud.Gui = nil :: ScreenGui?

----------------------------------------------------------------------
-- Avisos (arriba en el centro, en franjas blancas translúcidas)
----------------------------------------------------------------------
function Hud.Notify(text: string, color: Color3?)
	notifyOrder += 1
	local strip = UI.new("Frame", {
		Size = UDim2.new(0, 0, 0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		LayoutOrder = notifyOrder,
		Parent = notifyList,
	}, {
		UI.corner(3),
		UI.new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 16) }),
	})
	UI.new("Frame", {
		Size = UDim2.new(0, 4, 1, 0),
		Position = UDim2.fromOffset(-18, 0),
		BackgroundColor3 = color or UI.Colors.Gold,
		BorderSizePixel = 0,
		Parent = strip,
	})
	local label = UI.label({
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = text,
		TextScaled = false,
		TextSize = 17,
		TextColor3 = UI.Colors.Ink,
		Font = UI.Fonts.Heading,
		Parent = strip,
	})
	local scale = UI.new("UIScale", { Scale = 0.8, Parent = strip })
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	task.delay(3.2, function()
		local info = TweenInfo.new(0.5)
		TweenService:Create(strip, info, { BackgroundTransparency = 1 }):Play()
		for _, d in strip:GetChildren() do
			if d:IsA("Frame") then
				TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
			end
		end
		local tween = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		strip:Destroy()
	end)
	-- como mucho 5 avisos a la vez
	local strips = {}
	for _, child in notifyList:GetChildren() do
		if child:IsA("Frame") then
			table.insert(strips, child)
		end
	end
	if #strips > 5 then
		table.sort(strips, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		strips[1]:Destroy()
	end
end

-- Cartel grande en el centro (zonas y avisos del jefe): letras finas entre dos líneas
local function bigBanner(title: string, subtitle: string, color: Color3)
	local frame = UI.new("Frame", {
		Size = UDim2.fromOffset(700, 120),
		Position = UDim2.fromScale(0.5, 0.26),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local group = UI.new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Parent = frame,
	})
	for _, y in { 8, 104 } do
		UI.new("Frame", {
			Size = UDim2.new(0.8, 0, 0, 1),
			Position = UDim2.new(0.1, 0, 0, y),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Parent = group,
		}, { UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	end
	UI.label({
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 16),
		Text = string.upper(title),
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = UI.Fonts.Title,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Color3.fromRGB(20, 22, 30),
		Parent = group,
	})
	UI.label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 72),
		Text = subtitle,
		TextColor3 = UI.Colors.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = UI.Fonts.Body,
		TextStrokeTransparency = 0.4,
		TextStrokeColor3 = Color3.fromRGB(20, 22, 30),
		Parent = group,
	})
	local scale = UI.new("UIScale", { Scale = 1.08, Parent = frame })
	TweenService:Create(group, TweenInfo.new(0.5), { GroupTransparency = 0 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	task.delay(3, function()
		local last = TweenService:Create(group, TweenInfo.new(0.9), { GroupTransparency = 1 })
		last:Play()
		last.Completed:Wait()
		frame:Destroy()
	end)
end

-- Cartel grande público (eventos, logros, recompensa diaria)
function Hud.Banner(title: string, subtitle: string, color: Color3?)
	bigBanner(title, subtitle, color or UI.Colors.White)
end

function Hud.BossWarning(text: string)
	bigBanner("¡Cuidado!", text, Color3.fromRGB(255, 90, 80))
end

----------------------------------------------------------------------
-- Botón redondo de la barra de acciones: icono, tecla, nombre y enfriamiento
----------------------------------------------------------------------
type ActionSlot = { Button: TextButton, Icon: TextLabel, Name: TextLabel, Cooldown: Frame, Timer: TextLabel, Badge: TextLabel }

local function actionSlot(parent: Instance, order: number, icon: string, key: string, name: string, tint: Color3): ActionSlot
	local holder = UI.new("Frame", {
		Size = UDim2.fromOffset(64, 86),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	})
	local ring = UI.stroke(Color3.fromRGB(255, 255, 255), 2)
	local button = UI.new("TextButton", {
		Size = UDim2.fromOffset(60, 60),
		Position = UDim2.fromOffset(2, 0),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.1,
		Text = "",
		AutoButtonColor = true,
		Parent = holder,
	}, {
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		ring,
		UI.panelGradient(),
	})
	-- aro de color de la acción por dentro
	UI.new("Frame", {
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		BackgroundTransparency = 1,
		Parent = button,
	}, { UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }), UI.stroke(tint, 2) })
	local iconLabel = UI.label({
		Size = UDim2.new(1, -24, 1, -24),
		Position = UDim2.fromOffset(12, 12),
		Text = icon,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = button,
	})
	local cooldown = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(30, 32, 40),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
		Parent = button,
	}, { UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local timer = UI.label({
		Size = UDim2.new(1, 0, 0.5, 0),
		Position = UDim2.fromScale(0, 0.25),
		Text = "",
		TextColor3 = UI.Colors.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Font = UI.Fonts.Heading,
		ZIndex = 5,
		Parent = button,
	})
	-- tecla en un círculo oscuro
	local keyLabel = UI.label({
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.fromOffset(-4, -4),
		BackgroundTransparency = 0,
		BackgroundColor3 = UI.Colors.Ribbon,
		Text = key,
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = UI.Fonts.Heading,
		ZIndex = 6,
		Parent = button,
	})
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = keyLabel })
	UI.stroke(Color3.fromRGB(255, 255, 255), 1.5).Parent = keyLabel
	UI.padding(3).Parent = keyLabel
	-- cantidad (para las pociones)
	local badge = UI.label({
		Size = UDim2.fromOffset(34, 16),
		Position = UDim2.new(1, -30, 1, -14),
		Text = "",
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = button,
	})
	local nameLabel = UI.label({
		Size = UDim2.new(1, 16, 0, 16),
		Position = UDim2.new(0, -8, 0, 66),
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = UI.Colors.White,
		Font = UI.Fonts.Heading,
		TextStrokeTransparency = 0.45,
		Parent = holder,
	})
	button.MouseEnter:Connect(function()
		ring.Color = UI.Colors.Gold
	end)
	button.MouseLeave:Connect(function()
		ring.Color = Color3.fromRGB(255, 255, 255)
	end)
	UI.hover(button, 1.08)
	return { Button = button, Icon = iconLabel, Name = nameLabel, Cooldown = cooldown, Timer = timer, Badge = badge }
end

----------------------------------------------------------------------
-- Construcción
----------------------------------------------------------------------
function Hud.Start(onAbility: () -> (), onPotion: () -> (), onDodge: () -> (), onBag: () -> (), onParty: () -> ())
	gui = UI.new("ScreenGui", {
		Name = "HUD",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	------------------------------------------------------------------
	-- Estado del personaje (arriba a la izquierda): nombre, barra de
	-- vida fina por tramos que pasa de verde a amarillo y rojo, nivel
	------------------------------------------------------------------
	local panel = UI.new("Frame", {
		Name = "Estado",
		Size = UDim2.fromOffset(440, 84),
		Position = UDim2.fromOffset(16, 14),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local nameplate = UI.new("Frame", {
		Size = UDim2.fromOffset(130, 32),
		BackgroundColor3 = UI.Colors.Dark,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = panel,
	}, { UI.corner(3) })
	UI.new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = UI.Colors.Gold, BorderSizePixel = 0, Parent = nameplate })
	UI.label({
		Size = UDim2.new(1, -16, 1, -10),
		Position = UDim2.fromOffset(10, 5),
		Text = player.DisplayName,
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 1,
		Font = UI.Fonts.Heading,
		Parent = nameplate,
	})
	local hpFrame, hpFill, hpText = UI.bar(UI.Colors.Health, {
		Size = UDim2.new(1, -140, 0, 18),
		Position = UDim2.fromOffset(136, 7),
		Parent = panel,
	})
	hpText.Visible = false
	-- rastro claro que baja con retraso al recibir daño
	hpFill.ZIndex = 2
	local hpLag = UI.new("Frame", {
		Name = "Rastro",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 235, 190),
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = hpFrame,
	}, { UI.corner(2) })
	local hpLagTween: Tween? = nil
	-- tramos de la barra
	for i = 1, 19 do
		UI.new("Frame", {
			Size = UDim2.new(0, 1, 1, 0),
			Position = UDim2.fromScale(i / 20, 0),
			BackgroundColor3 = UI.Colors.Dark,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = hpFrame,
		})
	end
	local _, xpFill, xpText = UI.bar(UI.Colors.XP, {
		Size = UDim2.new(1, -140, 0, 4),
		Position = UDim2.fromOffset(136, 28),
		Parent = panel,
	})
	xpText.Visible = false
	local hpNumbers = UI.label({
		Size = UDim2.new(1, -140, 0, 18),
		Position = UDim2.fromOffset(136, 36),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 0.4,
		Font = UI.Fonts.Title,
		Parent = panel,
	})
	local medal = UI.new("Frame", {
		Size = UDim2.fromOffset(80, 20),
		Position = UDim2.fromOffset(136, 36),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	local levelLabel = UI.label({
		Size = UDim2.fromScale(1, 1),
		Text = "Lv 1",
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 0.4,
		Font = UI.Fonts.Title,
		Parent = medal,
	})
	local xpSmall = UI.label({
		Size = UDim2.fromOffset(140, 14),
		Position = UDim2.fromOffset(212, 39),
		TextColor3 = Color3.fromRGB(190, 225, 255),
		TextStrokeTransparency = 0.5,
		Font = UI.Fonts.Body,
		Parent = panel,
	})
	local goldLabel = UI.label({
		Size = UDim2.fromOffset(70, 18),
		Position = UDim2.fromOffset(2, 38),
		TextColor3 = Color3.fromRGB(255, 214, 120),
		TextStrokeTransparency = 0.4,
		Font = UI.Fonts.Heading,
		Parent = panel,
	})
	local potionLabel = UI.label({
		Size = UDim2.fromOffset(50, 18),
		Position = UDim2.fromOffset(76, 38),
		TextColor3 = Color3.fromRGB(255, 170, 185),
		TextStrokeTransparency = 0.4,
		Font = UI.Fonts.Heading,
		Parent = panel,
	})

	------------------------------------------------------------------
	-- Misión (a la derecha), panel blanco con cabecera
	------------------------------------------------------------------
	local scroll = UI.panel({
		Name = "Mision",
		Size = UDim2.fromOffset(260, 104),
		Position = UDim2.new(1, -16, 0.2, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = gui,
	})
	local sheet = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = scroll })
	UI.padding(10).Parent = sheet
	UI.label({
		Size = UDim2.new(1, 0, 0, 13),
		Position = UDim2.fromOffset(0, 2),
		Text = "MISIÓN",
		TextColor3 = UI.Colors.Gold,
		TextStrokeTransparency = 1,
		Font = UI.Fonts.Title,
		Parent = sheet,
	})
	local questTitle = UI.label({
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 20),
		TextColor3 = UI.Colors.Ink,
		Font = UI.Fonts.Heading,
		Parent = sheet,
	})
	local questText = UI.label({
		Size = UDim2.new(1, 0, 0, 15),
		Position = UDim2.fromOffset(0, 42),
		TextColor3 = UI.Colors.Ink,
		Font = UI.Fonts.Body,
		Parent = sheet,
	})
	local questBar = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.fromOffset(0, 62),
		BackgroundColor3 = UI.Colors.PanelLight,
		BorderSizePixel = 0,
		Parent = sheet,
	}, { UI.corner(2) })
	local questFill = UI.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = UI.Colors.Gold,
		BorderSizePixel = 0,
		Parent = questBar,
	}, { UI.corner(2) })
	local questWhere = UI.label({
		Size = UDim2.new(1, 0, 0, 13),
		Position = UDim2.fromOffset(0, 70),
		TextColor3 = UI.Colors.Muted,
		Font = UI.Fonts.Body,
		Parent = sheet,
	})

	------------------------------------------------------------------
	-- Barra de acciones (abajo en el centro, también para móvil)
	------------------------------------------------------------------
	local plaque = UI.new("Frame", {
		Name = "Acciones",
		Size = UDim2.fromOffset(420, 92),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local row = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 90),
		BackgroundTransparency = 1,
		Parent = plaque,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 16),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local bag = actionSlot(row, 1, "🎒", "B", "Mochila", Color3.fromRGB(170, 120, 60))
	local dodge = actionSlot(row, 2, "💨", "Q", "Esquivar", Color3.fromRGB(80, 200, 170))
	local ability = actionSlot(row, 3, "🌀", "E", "Habilidad", Color3.fromRGB(70, 130, 230))
	local potion = actionSlot(row, 4, "🧪", "R", "Poción", Color3.fromRGB(210, 60, 90))
	local party = actionSlot(row, 5, "👥", "G", "Grupo", Color3.fromRGB(120, 180, 90))
	party.Button.Activated:Connect(onParty)
	Hud.Gui = gui
	bag.Button.Activated:Connect(onBag)
	dodge.Button.Activated:Connect(onDodge)
	ability.Button.Activated:Connect(onAbility)
	potion.Button.Activated:Connect(onPotion)

	------------------------------------------------------------------
	-- Mejoras activas (comida y elixires), encima de la barra
	------------------------------------------------------------------
	local buffBar = UI.new("Frame", {
		Name = "Mejoras",
		Size = UDim2.fromOffset(520, 30),
		Position = UDim2.new(0.5, 0, 1, -108),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	local buffLabels: { [string]: TextLabel } = {}
	task.spawn(function()
		while true do
			local raw = player:GetAttribute("Buffs")
			local ok, buffs = pcall(function()
				return HttpService:JSONDecode(raw or "{}")
			end)
			buffs = ok and buffs or {}
			local now = workspace:GetServerTimeNow()
			for stat, label in buffLabels do
				if not buffs[stat] then
					label:Destroy()
					buffLabels[stat] = nil
				end
			end
			for stat, b in buffs do
				local left = math.max(0, math.floor((b.t or 0) - now))
				local label = buffLabels[stat]
				if not label then
					label = UI.label({
						Size = UDim2.fromOffset(160, 26),
						BackgroundTransparency = 0.15,
						BackgroundColor3 = UI.Colors.Panel,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextColor3 = Color3.fromRGB(40, 130, 60),
						TextScaled = false,
						TextSize = 14,
						Font = UI.Fonts.Heading,
						Parent = buffBar,
					})
					UI.corner(13).Parent = label
					UI.stroke(Color3.fromRGB(255, 255, 255), 1.5).Parent = label
					buffLabels[stat] = label
				end
				label.Text = string.format("✨ %s · %d:%02d", Items.FormatStat(stat, b.a or 0), left // 60, left % 60)
			end
			task.wait(0.5)
		end
	end)

	------------------------------------------------------------------
	-- Objetos conseguidos (a la derecha, a media altura)
	------------------------------------------------------------------
	local lootList = UI.new("Frame", {
		Size = UDim2.fromOffset(270, 300),
		Position = UDim2.new(1, -14, 0.72, 0),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 5),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local lootOrder = 0
	Remotes.ItemGained.OnClientEvent:Connect(function(itemId, amount)
		local item = Items.Get(itemId)
		if not item then
			return
		end
		lootOrder += 1
		local color = Items.RarityColor(item)
		local toast = UI.new("Frame", {
			Size = UDim2.fromOffset(256, 38),
			BackgroundColor3 = UI.Colors.Panel,
			BackgroundTransparency = 0.08,
			LayoutOrder = lootOrder,
			Parent = lootList,
		}, { UI.corner(3), UI.stroke(Color3.fromRGB(255, 255, 255), 1), UI.panelGradient() })
		UI.new("Frame", {
			Size = UDim2.new(0, 4, 1, 0),
			Position = UDim2.fromOffset(0, 0),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = toast,
		}, { UI.corner(3) })
		UI.label({
			Size = UDim2.fromOffset(28, 28),
			Position = UDim2.fromOffset(16, 5),
			Text = item.Icon or "❔",
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = toast,
		})
		UI.label({
			Size = UDim2.new(1, -60, 1, -12),
			Position = UDim2.fromOffset(50, 6),
			Text = string.format("%s  ×%d", item.Name, amount or 1),
			TextColor3 = UI.Colors.Ink,
			Font = UI.Fonts.Heading,
			Parent = toast,
		})
		local scale = UI.new("UIScale", { Scale = 0.6, Parent = toast })
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local kids = {}
		for _, c in lootList:GetChildren() do
			if c:IsA("Frame") then
				table.insert(kids, c)
			end
		end
		if #kids > 6 then
			table.sort(kids, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			kids[1]:Destroy()
		end
		task.delay(3.5, function()
			if toast.Parent then
				local tween = TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
				tween:Play()
				tween.Completed:Wait()
				toast:Destroy()
			end
		end)
	end)

	------------------------------------------------------------------
	-- Avisos (arriba en el centro)
	------------------------------------------------------------------
	notifyList = UI.new("Frame", {
		Size = UDim2.fromOffset(640, 200),
		Position = UDim2.fromScale(0.5, 0.17),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 3),
		}),
	})

	------------------------------------------------------------------
	-- Viñeta roja que late cuando queda poca vida
	------------------------------------------------------------------
	local vignette = UI.new("Frame", {
		Name = "VidaBaja",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 0,
		Parent = gui,
	})
	for _, edge in {
		{ UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0.75), 270 },
		{ UDim2.new(0.2, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0.2, 0, 1, 0), UDim2.fromScale(0.8, 0), 180 },
	} do
		UI.new("Frame", {
			Size = edge[1],
			Position = edge[2],
			BackgroundColor3 = Color3.fromRGB(200, 0, 0),
			BorderSizePixel = 0,
			Parent = vignette,
		}, {
			UI.new("UIGradient", {
				Rotation = edge[3],
				Transparency = NumberSequence.new(0.35, 1),
			}),
		})
	end
	local lowHealth = false

	-- Destello rojo al recibir daño
	local hurt = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = gui,
	})

	------------------------------------------------------------------
	-- Actualizar datos
	------------------------------------------------------------------
	local function refreshStats()
		local level = player:GetAttribute("Level") or 1
		local xp = player:GetAttribute("XP") or 0
		local xpNext = player:GetAttribute("XPNext") or 1
		levelLabel.Text = "Lv " .. tostring(level)
		UI.setBar(xpFill, xp / xpNext)
		xpText.Text = string.format("%d / %d exp.", xp, xpNext)
		xpSmall.Text = string.format("EXP %d / %d", xp, xpNext)
		goldLabel.Text = "💰 " .. (player:GetAttribute("Gold") or 0)
		local potions = player:GetAttribute("Potions") or 0
		potionLabel.Text = "🧪 " .. potions
		potion.Badge.Text = "x" .. potions
		local weapon = Items.Get(player:GetAttribute("Weapon"))
		local info = Items.Abilities[weapon and weapon.WeaponType or "Espada"] or Items.Abilities.Espada
		if level < Config.Ability.UnlockLevel then
			ability.Icon.Text = "🔒"
			ability.Name.Text = "Nivel " .. Config.Ability.UnlockLevel
		else
			ability.Icon.Text = info.Icon
			ability.Name.Text = info.Name
		end

		local questIndex = player:GetAttribute("QuestIndex") or 1
		local quest = Config.GetQuest(questIndex)
		local enemy = Config.Enemies[quest.Target]
		local accepted = player:GetAttribute("QuestAccepted")
		local progress = player:GetAttribute("QuestProgress") or 0
		questTitle.Text = quest.Name
		if not accepted then
			questText.Text = "Habla con la Capitana Elara"
			questWhere.Text = "En la plaza de Villa Aurora"
			questFill.Size = UDim2.fromScale(0, 1)
		elseif progress >= quest.Count then
			questText.Text = "¡Completada! Vuelve con Elara"
			questWhere.Text = "En la plaza de Villa Aurora"
			TweenService:Create(questFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(1, 1) }):Play()
		else
			questText.Text = string.format("%s: %d / %d", enemy.Name, progress, quest.Count)
			questWhere.Text = "📍 " .. enemy.Where
			TweenService:Create(questFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(progress / quest.Count, 1) }):Play()
		end
	end

	for _, attr in { "Level", "XP", "XPNext", "Gold", "Potions", "QuestIndex", "QuestProgress", "QuestAccepted", "Weapon" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshStats)
	end
	refreshStats()

	-- Vida del personaje actual
	local function hookCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		local last = humanoid.Health
		local function update()
			local ratio = humanoid.Health / humanoid.MaxHealth
			UI.setBar(hpFill, ratio)
			if hpLagTween then
				hpLagTween:Cancel()
			end
			if humanoid.Health < last then
				hpLagTween = TweenService:Create(hpLag, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.4), { Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) })
				hpLagTween:Play()
			else
				hpLag.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
			end
			hpText.Text = string.format("%d / %d", math.ceil(humanoid.Health), humanoid.MaxHealth)
			hpNumbers.Text = hpText.Text
			-- verde, amarillo o rojo según la vida que quede
			local barColor = ratio > 0.5 and UI.Colors.Health or (ratio > 0.2 and Color3.fromRGB(240, 210, 40) or Color3.fromRGB(230, 50, 50))
			TweenService:Create(hpFill, TweenInfo.new(0.25), { BackgroundColor3 = barColor }):Play()
			lowHealth = humanoid.Health > 0 and ratio < 0.3
			if humanoid.Health < last - 0.5 then
				hurt.BackgroundTransparency = 0.75
				TweenService:Create(hurt, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				Ambience.Shake(math.clamp((last - humanoid.Health) / humanoid.MaxHealth * 2, 0.15, 0.6))
			end
			last = humanoid.Health
		end
		humanoid.HealthChanged:Connect(update)
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
		update()
		humanoid.Died:Connect(function()
			Hud.Notify("Has caído... Vuelves a Villa Aurora.", Color3.fromRGB(255, 120, 120))
		end)
	end
	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end

	-- Enfriamientos, viñeta y brillo del medallón
	local function cooldown(slot: ActionSlot, readyAt: any, total: number)
		local left = type(readyAt) == "number" and readyAt - workspace:GetServerTimeNow() or 0
		slot.Cooldown.Visible = left > 0
		slot.Cooldown.BackgroundTransparency = 0.25 + 0.5 * (1 - math.clamp(left / total, 0, 1))
		slot.Timer.Text = left > 0 and string.format("%.1f", left) or ""
	end
	RunService.RenderStepped:Connect(function()
		cooldown(ability, player:GetAttribute("AbilityReadyAt"), player:GetAttribute("AbilityCooldown") or Config.Ability.Cooldown)
		cooldown(dodge, player:GetAttribute("DodgeReadyAt"), Config.Dodge.Cooldown)
		vignette.Visible = lowHealth
		if lowHealth then
			local pulse = (math.sin(os.clock() * 5) + 1) / 2
			for _, f in vignette:GetChildren() do
				if f:IsA("Frame") then
					f.BackgroundTransparency = 0.1 + pulse * 0.4
				end
			end
		end
	end)

	-- Destello del medallón al subir de nivel
	player:GetAttributeChangedSignal("Level"):Connect(function()
		local s = medal:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = medal })
		s.Scale = 1.35
		TweenService:Create(s, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
	end)

	-- Nombre de la zona al entrar en ella
	task.spawn(function()
		local current = nil
		while true do
			task.wait(0.5)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local pos = Vector3.new(root.Position.X, 0, root.Position.Z)
				local found = nil
				for _, zone in Config.Zones do
					if (pos - zone.Center).Magnitude <= zone.Radius then
						found = zone
						break
					end
				end
				if found ~= current then
					if found then
						bigBanner(found.Name, found.Sub, found.Safe and Color3.fromRGB(200, 255, 230) or Color3.fromRGB(255, 255, 255))
					end
					current = found
				end
			end
		end
	end)

	-- objetivo, golpes seguidos, combo y subida de nivel
	require(script.Parent.CombatHud).Start(gui)

	Remotes.Notify.OnClientEvent:Connect(Hud.Notify)
	Remotes.BossWarning.OnClientEvent:Connect(Hud.BossWarning)
	Remotes.WorldEvent.OnClientEvent:Connect(function(title, subtitle)
		bigBanner(tostring(title), tostring(subtitle), Color3.fromRGB(170, 230, 255))
	end)
	Remotes.Achievement.OnClientEvent:Connect(function(id)
		for _, ach in Config.Achievements do
			if ach.Id == id then
				bigBanner("🏆 " .. ach.Name, "Nuevo título: «" .. ach.Title .. "»" .. (ach.Gold and ("  ·  +" .. ach.Gold .. " oro") or ""), Color3.fromRGB(255, 214, 120))
			end
		end
	end)
	Remotes.DailyReward.OnClientEvent:Connect(function(streak, text)
		bigBanner("Recompensa diaria · Día " .. tostring(streak), tostring(text), Color3.fromRGB(255, 225, 140))
	end)
end

return Hud
