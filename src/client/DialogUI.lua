-- DialogUI: cuadro de diálogo de los NPCs (misiones).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent.UI)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local DialogUI = {}

local window: Frame
local speakerLabel: TextLabel
local textLabel: TextLabel
local portraitLabel: TextLabel
local actionButton: TextButton
local currentAction: string? = nil
local typingId = 0

function DialogUI.Close()
	window.Visible = false
	currentAction = nil
end

function DialogUI.Show(data: any)
	if type(data) ~= "table" then
		return
	end
	window.Visible = true
	local speaker = tostring(data.Speaker or "")
	speakerLabel.Text = speaker
	portraitLabel.Text = string.find(speaker, "Elara") and "🛡️" or (string.find(speaker, "Bruno") and "⚒️" or "💬")
	currentAction = data.Action
	actionButton.Visible = data.Action ~= nil
	actionButton.Text = tostring(data.ActionText or "Aceptar")

	-- efecto de máquina de escribir
	typingId += 1
	local myId = typingId
	local full = tostring(data.Text or "")
	textLabel.Text = full
	textLabel.MaxVisibleGraphemes = 0
	task.spawn(function()
		local total = utf8.len(full) or #full
		for i = 1, total do
			if typingId ~= myId then
				return
			end
			textLabel.MaxVisibleGraphemes = i
			task.wait(0.012)
		end
		textLabel.MaxVisibleGraphemes = -1
	end)
end

function DialogUI.Start(gui: ScreenGui)
	-- hoja de pergamino abajo en el centro, encima de la barra de acciones
	window = UI.parchment({
		Name = "Dialogo",
		Size = UDim2.new(0.6, 0, 0, 180),
		Position = UDim2.new(0.5, 0, 1, -132),
		AnchorPoint = Vector2.new(0.5, 1),
		Visible = false,
		Parent = gui,
	})
	UI.new("UISizeConstraint", { MinSize = Vector2.new(340, 180), MaxSize = Vector2.new(780, 180), Parent = window })
	UI.cornerGems(window, 4, 11)
	local scale = UI.new("UIScale", { Parent = window })
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then
			scale.Scale = 0.9
			TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end)

	-- retrato del personaje en un medallón
	local portrait = UI.new("Frame", {
		Size = UDim2.fromOffset(96, 96),
		Position = UDim2.fromOffset(18, 34),
		BackgroundColor3 = UI.Colors.Gold,
		Parent = window,
	}, {
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		UI.stroke(Color3.fromRGB(90, 55, 20), 2),
		UI.new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(255, 245, 200), Color3.fromRGB(170, 110, 40)) }),
	})
	portraitLabel = UI.label({
		Size = UDim2.new(1, -16, 1, -16),
		Position = UDim2.fromOffset(8, 8),
		BackgroundTransparency = 0,
		BackgroundColor3 = UI.Colors.Panel,
		Text = "💬",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = portrait,
	})
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = portraitLabel })
	UI.padding(12).Parent = portraitLabel

	-- cinta con el nombre de quien habla
	local plate = UI.new("Frame", {
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(130, -14),
		BackgroundColor3 = UI.Colors.Ribbon,
		Parent = window,
	}, {
		UI.corner(6),
		UI.stroke(UI.Colors.Gold, 2),
		UI.new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
	})
	speakerLabel = UI.label({
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 24,
		Font = UI.Fonts.Title,
		TextColor3 = UI.Colors.Gold,
		Parent = plate,
	})
	textLabel = UI.label({
		Size = UDim2.new(1, -150, 1, -86),
		Position = UDim2.fromOffset(132, 28),
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = UI.Fonts.Body,
		TextColor3 = UI.Colors.Ink,
		Parent = window,
	})
	actionButton = UI.button({
		Size = UDim2.fromOffset(180, 40),
		Position = UDim2.new(1, -316, 1, -52),
		Text = "Aceptar",
		Parent = window,
	})
	local close = UI.button({
		Size = UDim2.fromOffset(120, 40),
		Position = UDim2.new(1, -132, 1, -52),
		Text = "Adiós",
		BackgroundColor3 = UI.Colors.Bad,
		Parent = window,
	})
	actionButton.Activated:Connect(function()
		if currentAction then
			Remotes.QuestAction:FireServer(currentAction)
		end
		DialogUI.Close()
	end)
	close.Activated:Connect(DialogUI.Close)

	Remotes.Dialog.OnClientEvent:Connect(DialogUI.Show)
end

return DialogUI
