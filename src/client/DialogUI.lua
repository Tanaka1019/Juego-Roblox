-- DialogUI: cuadro de diálogo de los NPCs (misiones).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local DialogUI = {}

local window: Frame
local speakerLabel: TextLabel
local textLabel: TextLabel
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
	speakerLabel.Text = tostring(data.Speaker or "")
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
	window = UI.new("Frame", {
		Name = "Dialogo",
		Size = UDim2.new(0.6, 0, 0, 170),
		Position = UDim2.new(0.5, 0, 1, -100),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.05,
		Visible = false,
		Parent = gui,
	}, {
		UI.corner(12),
		UI.stroke(Color3.fromRGB(120, 170, 255), 2),
		UI.padding(14),
		UI.new("UISizeConstraint", { MinSize = Vector2.new(320, 170), MaxSize = Vector2.new(760, 170) }),
	})
	speakerLabel = UI.label({
		Size = UDim2.new(1, 0, 0, 26),
		Font = Enum.Font.FredokaOne,
		TextColor3 = UI.Colors.Gold,
		Parent = window,
	})
	textLabel = UI.label({
		Size = UDim2.new(1, 0, 1, -76),
		Position = UDim2.fromOffset(0, 30),
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.GothamMedium,
		Parent = window,
	})
	actionButton = UI.button({
		Size = UDim2.fromOffset(170, 38),
		Position = UDim2.new(1, -290, 1, -38),
		Text = "Aceptar",
		Parent = window,
	})
	local close = UI.button({
		Size = UDim2.fromOffset(110, 38),
		Position = UDim2.new(1, -110, 1, -38),
		Text = "Cerrar",
		BackgroundColor3 = Color3.fromRGB(110, 110, 125),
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
