-- Hud: vida, experiencia, oro, misión actual, botones de habilidad,
-- avisos en pantalla y nombre de la zona.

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

----------------------------------------------------------------------
-- Avisos
----------------------------------------------------------------------
function Hud.Notify(text: string, color: Color3?)
	local label = UI.label({
		Size = UDim2.new(1, 0, 0, 30),
		Text = text,
		TextColor3 = color or UI.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		Font = Enum.Font.FredokaOne,
		Parent = notifyList,
	})
	task.delay(3, function()
		local tween = TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		label:Destroy()
	end)
	-- como mucho 5 avisos a la vez
	local labels = {}
	for _, child in notifyList:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	if #labels > 5 then
		labels[1]:Destroy()
	end
end

local function bigBanner(title: string, subtitle: string, color: Color3)
	local frame = UI.new("Frame", {
		Size = UDim2.fromOffset(600, 90),
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local t = UI.label({
		Size = UDim2.new(1, 0, 0.62, 0),
		Text = title,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.Fantasy,
		TextStrokeTransparency = 0.2,
		TextTransparency = 1,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		Parent = frame,
	})
	local s = UI.label({
		Size = UDim2.new(1, 0, 0.35, 0),
		Position = UDim2.fromScale(0, 0.65),
		Text = subtitle,
		TextColor3 = UI.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.GothamMedium,
		TextStrokeTransparency = 0.3,
		TextTransparency = 1,
		Parent = frame,
	})
	local fadeIn = TweenInfo.new(0.5)
	TweenService:Create(t, fadeIn, { TextTransparency = 0 }):Play()
	TweenService:Create(s, fadeIn, { TextTransparency = 0 }):Play()
	task.delay(2.8, function()
		local fadeOut = TweenInfo.new(0.8)
		TweenService:Create(t, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		local last = TweenService:Create(s, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 })
		last:Play()
		last.Completed:Wait()
		frame:Destroy()
	end)
end

function Hud.BossWarning(text: string)
	bigBanner("¡CUIDADO!", text, Color3.fromRGB(255, 70, 50))
end

----------------------------------------------------------------------
-- Construcción
----------------------------------------------------------------------
function Hud.Start(onAbility: () -> (), onPotion: () -> (), onDodge: () -> (), onBag: () -> ())
	gui = UI.new("ScreenGui", {
		Name = "HUD",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- Panel de estado (arriba a la izquierda, debajo del menú de Roblox)
	local panel = UI.new("Frame", {
		Name = "Estado",
		Size = UDim2.fromOffset(290, 118),
		Position = UDim2.fromOffset(12, 12),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.15,
		Parent = gui,
	}, { UI.corner(10), UI.stroke(Color3.fromRGB(200, 170, 90), 1.5), UI.padding(10), UI.panelGradient() })

	local nameLabel = UI.label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = player.DisplayName,
		Font = Enum.Font.FredokaOne,
		Parent = panel,
	})
	local levelLabel = UI.label({
		Size = UDim2.new(0.4, 0, 0, 22),
		Position = UDim2.fromScale(0.6, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = UI.Colors.Gold,
		Font = Enum.Font.FredokaOne,
		Parent = panel,
	})
	nameLabel.Size = UDim2.new(0.6, 0, 0, 22)

	local hpFrame, hpFill, hpText = UI.bar(UI.Colors.Health, {
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 28),
		Parent = panel,
	})
	local _, xpFill, xpText = UI.bar(UI.Colors.XP, {
		Size = UDim2.new(1, 0, 0, 14),
		Position = UDim2.fromOffset(0, 54),
		Parent = panel,
	})
	local _ = hpFrame

	local goldLabel = UI.label({
		Size = UDim2.new(0.5, 0, 0, 20),
		Position = UDim2.fromOffset(0, 76),
		TextColor3 = UI.Colors.Gold,
		Parent = panel,
	})
	local potionLabel = UI.label({
		Size = UDim2.new(0.5, 0, 0, 20),
		Position = UDim2.new(0.5, 0, 0, 76),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(255, 140, 170),
		Parent = panel,
	})

	-- Misión actual (a la derecha)
	local questPanel = UI.new("Frame", {
		Name = "Mision",
		Size = UDim2.fromOffset(270, 96),
		Position = UDim2.new(1, -12, 0.32, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.2,
		Parent = gui,
	}, { UI.corner(10), UI.stroke(Color3.fromRGB(200, 170, 70)), UI.padding(10), UI.panelGradient() })
	local questTitle = UI.label({
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = UI.Colors.Gold,
		Font = Enum.Font.FredokaOne,
		Parent = questPanel,
	})
	local questText = UI.label({
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 24),
		Font = Enum.Font.GothamMedium,
		Parent = questPanel,
	})
	local questWhere = UI.label({
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, 48),
		Font = Enum.Font.Gotham,
		TextColor3 = UI.Colors.Muted,
		Parent = questPanel,
	})

	-- Botones de acción (abajo a la derecha, también sirven en móvil)
	local actions = UI.new("Frame", {
		Size = UDim2.fromOffset(230, 70),
		Position = UDim2.new(1, -12, 1, -12),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 10),
		}),
	})
	local abilityButton = UI.button({
		Size = UDim2.fromOffset(110, 70),
		BackgroundColor3 = Color3.fromRGB(50, 120, 200),
		Text = "[E]\nGiro",
		Parent = actions,
	})
	local abilityCooldown = UI.new("Frame", {
		Size = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = abilityButton,
	}, { UI.corner(8) })
	local potionButton = UI.button({
		Size = UDim2.fromOffset(110, 70),
		BackgroundColor3 = Color3.fromRGB(190, 60, 90),
		Text = "[R]\nPoción",
		Parent = actions,
	})
	local dodgeButton = UI.button({
		Size = UDim2.fromOffset(80, 70),
		BackgroundColor3 = Color3.fromRGB(70, 170, 140),
		Text = "[Q]\nEsquivar",
		LayoutOrder = -1,
		Parent = actions,
	})
	local dodgeCooldown = UI.new("Frame", {
		Size = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = dodgeButton,
	}, { UI.corner(8) })
	local bagButton = UI.button({
		Size = UDim2.fromOffset(80, 70),
		BackgroundColor3 = Color3.fromRGB(150, 105, 60),
		Text = "[B]\nMochila",
		LayoutOrder = -2,
		Parent = actions,
	})
	abilityButton.Activated:Connect(onAbility)
	potionButton.Activated:Connect(onPotion)
	dodgeButton.Activated:Connect(onDodge)
	bagButton.Activated:Connect(onBag)

	-- Mejoras activas (comida y elixires), encima de los botones
	local buffBar = UI.new("Frame", {
		Name = "Mejoras",
		Size = UDim2.fromOffset(420, 34),
		Position = UDim2.new(1, -12, 1, -92),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 6),
		}),
	})
	local buffLabels: { [string]: TextLabel } = {}
	task.spawn(function()
		while true do
			local raw = player:GetAttribute("Buffs")
			local ok, buffs = pcall(function()
				return game:GetService("HttpService"):JSONDecode(raw or "{}")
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
						Size = UDim2.fromOffset(150, 30),
						BackgroundTransparency = 0.25,
						BackgroundColor3 = Color3.fromRGB(30, 60, 45),
						TextXAlignment = Enum.TextXAlignment.Center,
						TextScaled = false,
						TextSize = 13,
						Parent = buffBar,
					})
					UI.corner(6).Parent = label
					UI.stroke(Color3.fromRGB(120, 230, 160), 1).Parent = label
					buffLabels[stat] = label
				end
				label.Text = string.format("✨ %s · %d:%02d", Items.FormatStat(stat, b.a or 0), left // 60, left % 60)
			end
			task.wait(0.5)
		end
	end)

	-- Objetos conseguidos (a la derecha, en mitad de la pantalla)
	local lootList = UI.new("Frame", {
		Size = UDim2.fromOffset(260, 300),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 4),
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
			Size = UDim2.fromOffset(250, 34),
			BackgroundColor3 = UI.Colors.Panel,
			BackgroundTransparency = 0.15,
			LayoutOrder = lootOrder,
			Parent = lootList,
		}, { UI.corner(8), UI.stroke(color, 1.5) })
		UI.label({
			Size = UDim2.new(1, -12, 1, -8),
			Position = UDim2.fromOffset(6, 4),
			Text = string.format("%s %s ×%d", item.Icon or "❔", item.Name, amount or 1),
			TextColor3 = color,
			Font = Enum.Font.FredokaOne,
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
				TweenService:Create(toast, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
				task.wait(0.5)
				toast:Destroy()
			end
		end)
	end)

	-- Avisos (arriba en el centro)
	notifyList = UI.new("Frame", {
		Size = UDim2.fromOffset(600, 200),
		Position = UDim2.fromScale(0.5, 0.12),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
	})

	-- Viñeta roja que late cuando queda poca vida (cuatro bordes con degradado)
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
	RunService.RenderStepped:Connect(function()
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
		levelLabel.Text = "Nivel " .. level
		UI.setBar(xpFill, xp / xpNext)
		xpText.Text = string.format("XP %d / %d", xp, xpNext)
		goldLabel.Text = "Oro: " .. (player:GetAttribute("Gold") or 0)
		potionLabel.Text = "Pociones: " .. (player:GetAttribute("Potions") or 0)
		potionButton.Text = string.format("[R]\nPoción x%d", player:GetAttribute("Potions") or 0)
		if level < Config.Ability.UnlockLevel then
			abilityButton.Text = string.format("[E] Giro\nNivel %d", Config.Ability.UnlockLevel)
			abilityButton.BackgroundColor3 = UI.Colors.Bad
		else
			abilityButton.Text = "[E]\nGiro"
			abilityButton.BackgroundColor3 = Color3.fromRGB(50, 120, 200)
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
		elseif progress >= quest.Count then
			questText.Text = "¡Completada! Vuelve con Elara"
			questWhere.Text = "En la plaza de Villa Aurora"
		else
			questText.Text = string.format("%s: %d / %d", enemy.Name, progress, quest.Count)
			questWhere.Text = "Dónde: " .. enemy.Where
		end
	end

	for _, attr in { "Level", "XP", "XPNext", "Gold", "Potions", "QuestIndex", "QuestProgress", "QuestAccepted" } do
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
			hpText.Text = string.format("%d / %d", math.ceil(humanoid.Health), humanoid.MaxHealth)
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

	-- Tiempo de espera de la habilidad
	RunService.RenderStepped:Connect(function()
		local readyAt = player:GetAttribute("AbilityReadyAt")
		if readyAt then
			local left = readyAt - workspace:GetServerTimeNow()
			abilityCooldown.Size = UDim2.fromScale(1, math.clamp(left / Config.Ability.Cooldown, 0, 1))
		end
		local dodgeAt = player:GetAttribute("DodgeReadyAt")
		if dodgeAt then
			local left = dodgeAt - workspace:GetServerTimeNow()
			dodgeCooldown.Size = UDim2.fromScale(1, math.clamp(left / Config.Dodge.Cooldown, 0, 1))
		end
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
						bigBanner(found.Name, found.Sub, found.Safe and Color3.fromRGB(140, 255, 200) or Color3.fromRGB(255, 225, 120))
					end
					current = found
				end
			end
		end
	end)

	Remotes.Notify.OnClientEvent:Connect(Hud.Notify)
	Remotes.BossWarning.OnClientEvent:Connect(Hud.BossWarning)
end

return Hud
