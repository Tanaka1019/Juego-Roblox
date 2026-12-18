-- PartyUI: ventana de grupo (tecla G), invitaciones y la vida de tus
-- compañeros a la izquierda de la pantalla.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local PartyUI = {}

local window: Frame
local membersList: ScrollingFrame
local playersList: ScrollingFrame
local frames: Frame
local inviteHolder: Frame
local members: { number } = {}
local leaderId = 0

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function row(parent: Instance, order: number, name: string, sub: string, button: { Text: string, Color: Color3, OnClick: () -> () }?)
	local frame = UI.new("Frame", {
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundColor3 = UI.Colors.PanelLight,
		LayoutOrder = order,
		Parent = parent,
	}, { UI.corner(8) })
	UI.label({
		Size = UDim2.new(1, -120, 0, 22),
		Position = UDim2.fromOffset(10, 4),
		Text = name,
		Font = UI.Fonts.Heading,
		TextColor3 = UI.Colors.Gold,
		Parent = frame,
	})
	UI.label({
		Size = UDim2.new(1, -120, 0, 16),
		Position = UDim2.fromOffset(10, 27),
		Text = sub,
		Font = UI.Fonts.Body,
		TextColor3 = UI.Colors.Muted,
		Parent = frame,
	})
	if button then
		local b = UI.button({
			Size = UDim2.fromOffset(100, 36),
			Position = UDim2.new(1, -106, 0, 6),
			Text = button.Text,
			BackgroundColor3 = button.Color,
			Parent = frame,
		})
		b.Activated:Connect(button.OnClick)
	end
end

local function refreshWindow()
	if not window or not window.Visible then
		return
	end
	clear(membersList)
	clear(playersList)
	local iAmLeader = leaderId == player.UserId
	if #members == 0 then
		UI.label({
			Size = UDim2.new(1, -8, 0, 60),
			Text = "No estás en ningún grupo. Invita a alguien de la lista de la derecha.",
			TextScaled = false,
			TextSize = 14,
			TextWrapped = true,
			Font = UI.Fonts.Body,
			TextColor3 = UI.Colors.Muted,
			Parent = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 60), BackgroundTransparency = 1, Parent = membersList }),
		})
	end
	for i, id in members do
		local p = Players:GetPlayerByUserId(id)
		if p then
			local sub = "Nivel " .. (p:GetAttribute("Level") or 1) .. (id == leaderId and "  ·  👑 Líder" or "")
			local button = nil
			if p == player then
				button = { Text = "Salir", Color = UI.Colors.Danger, OnClick = function()
					Remotes.Party:FireServer("leave")
				end }
			elseif iAmLeader then
				button = { Text = "Expulsar", Color = UI.Colors.Bad, OnClick = function()
					Remotes.Party:FireServer("kick", id)
				end }
			end
			row(membersList, i, p.DisplayName, sub, button)
		end
	end
	local order = 0
	for _, p in Players:GetPlayers() do
		if p ~= player and not table.find(members, p.UserId) then
			order += 1
			row(playersList, order, p.DisplayName, "Nivel " .. (p:GetAttribute("Level") or 1), {
				Text = "Invitar",
				Color = UI.Colors.Good,
				OnClick = function()
					Remotes.Party:FireServer("invite", p.UserId)
				end,
			})
		end
	end
	if order == 0 then
		UI.label({
			Size = UDim2.new(1, -8, 0, 60),
			Text = "No hay más jugadores en el servidor. ¡Publica el juego e invita a tus amigos!",
			TextScaled = false,
			TextSize = 14,
			TextWrapped = true,
			Font = UI.Fonts.Body,
			TextColor3 = UI.Colors.Muted,
			Parent = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 60), BackgroundTransparency = 1, Parent = playersList }),
		})
	end
end

-- Marcos con la vida de los compañeros (debajo del panel del personaje)
local function refreshFrames()
	clear(frames)
	for i, id in members do
		local p = Players:GetPlayerByUserId(id)
		if p and p ~= player then
			local f = UI.panel({ Size = UDim2.fromOffset(220, 50), LayoutOrder = i, Parent = frames }, false)
			f:SetAttribute("UserId", id)
			UI.label({
				Size = UDim2.new(1, -20, 0, 18),
				Position = UDim2.fromOffset(10, 5),
				Text = (id == leaderId and "👑 " or "") .. p.DisplayName .. "  ·  Nv " .. (p:GetAttribute("Level") or 1),
				Font = UI.Fonts.Heading,
				TextColor3 = UI.Colors.Gold,
				Parent = f,
			})
			local bar, fill, text = UI.bar(UI.Colors.Health, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 26), Parent = f })
			bar.Name = "Vida"
			fill.Name = "Relleno"
			text.Name = "Texto"
		end
	end
end

local function updateHealth()
	for _, f in frames:GetChildren() do
		local id = f:GetAttribute("UserId")
		local p = id and Players:GetPlayerByUserId(id)
		local humanoid = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local bar = f:FindFirstChild("Vida")
		if bar and humanoid then
			local fill = bar:FindFirstChild("Relleno") :: Frame
			local text = bar:FindFirstChild("Texto") :: TextLabel
			fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1)
			text.Text = humanoid.Health > 0 and string.format("%d / %d", math.ceil(humanoid.Health), humanoid.MaxHealth) or "☠ Caído"
		end
	end
end

-- Tarjeta de invitación arriba en el centro
local function showInvite(fromId: number, fromName: string)
	local card = UI.parchment({
		Size = UDim2.fromOffset(380, 110),
		Parent = inviteHolder,
	})
	UI.cornerGems(card, 4, 10)
	UI.label({
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.fromOffset(12, 10),
		Text = "🤝 Invitación de grupo",
		Font = UI.Fonts.Title,
		TextColor3 = Color3.fromRGB(130, 30, 30),
		Parent = card,
	})
	UI.label({
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.fromOffset(12, 36),
		Text = fromName .. " te invita a su grupo.",
		Font = UI.Fonts.Body,
		TextColor3 = UI.Colors.Ink,
		Parent = card,
	})
	local yes = UI.button({ Size = UDim2.fromOffset(170, 36), Position = UDim2.fromOffset(12, 64), Text = "Aceptar", Parent = card })
	local no = UI.button({ Size = UDim2.fromOffset(170, 36), Position = UDim2.new(1, -182, 0, 64), Text = "Rechazar", BackgroundColor3 = UI.Colors.Bad, Parent = card })
	local scale = UI.new("UIScale", { Scale = 0.6, Parent = card })
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local done = false
	local function close()
		if not done then
			done = true
			card:Destroy()
		end
	end
	yes.Activated:Connect(function()
		Remotes.Party:FireServer("accept", fromId)
		close()
	end)
	no.Activated:Connect(function()
		Remotes.Party:FireServer("decline", fromId)
		close()
	end)
	task.delay(30, close)
end

function PartyUI.Toggle()
	window.Visible = not window.Visible
	refreshWindow()
end

function PartyUI.Close()
	if window then
		window.Visible = false
	end
end

function PartyUI.Start(gui: ScreenGui, hud: ScreenGui)
	local content
	window, content = UI.window(gui, "👥 Grupo", Vector2.new(640, 440))
	UI.label({
		Size = UDim2.new(0.5, -8, 0, 24),
		Text = "Tu grupo (máx. " .. Config.Party.MaxSize .. ")",
		Font = UI.Fonts.Heading,
		TextColor3 = UI.Colors.Gold,
		Parent = content,
	})
	UI.label({
		Size = UDim2.new(0.5, -8, 0, 24),
		Position = UDim2.new(0.5, 8, 0, 0),
		Text = "Jugadores en el servidor",
		Font = UI.Fonts.Heading,
		TextColor3 = UI.Colors.Gold,
		Parent = content,
	})
	local function list(x: number): ScrollingFrame
		return UI.new("ScrollingFrame", {
			Size = UDim2.new(0.5, -8, 1, -70),
			Position = UDim2.new(x, x > 0 and 8 or 0, 0, 30),
			BackgroundColor3 = UI.Colors.Inset,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Parent = content,
		}, {
			UI.corner(8),
			UI.padding(6),
			UI.new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
	end
	membersList = list(0)
	playersList = list(0.5)
	UI.label({
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.new(0, 0, 1, -34),
		Text = string.format("En grupo compartís experiencia, oro, botín y misiones si estáis a menos de %d studs. ¡Y cada compañero cerca da +%d %% de experiencia!", Config.Party.ShareRange, Config.Party.BonusPerMember * 100),
		TextScaled = false,
		TextSize = 13,
		TextWrapped = true,
		Font = UI.Fonts.Body,
		TextColor3 = UI.Colors.Muted,
		Parent = content,
	})

	frames = UI.new("Frame", {
		Name = "Grupo",
		Size = UDim2.fromOffset(220, 300),
		Position = UDim2.fromOffset(12, 132),
		BackgroundTransparency = 1,
		Parent = hud,
	}, { UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

	inviteHolder = UI.new("Frame", {
		Size = UDim2.fromOffset(380, 240),
		Position = UDim2.new(0.5, 0, 0, 70),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { UI.new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

	Remotes.PartyUpdate.OnClientEvent:Connect(function(kind, a, b)
		if kind == "members" and type(a) == "table" then
			members = a
			leaderId = type(b) == "number" and b or 0
			refreshFrames()
			refreshWindow()
		elseif kind == "invite" and type(a) == "number" then
			showInvite(a, tostring(b or "Alguien"))
		end
	end)
	Players.PlayerAdded:Connect(refreshWindow)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshWindow)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			updateHealth()
		end
	end)
end

return PartyUI
