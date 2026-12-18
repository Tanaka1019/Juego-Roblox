-- GatherUI: recolección y pesca en el cliente.
--  * Cuanto más nivel tienes en un oficio, menos tiempo hay que mantener F
--    para picar, talar o recoger plantas.
--  * Pesca: el servidor avisa cuando lanzas, cuando pica y cuando acaba.
--    Cuando sale "¡TIRA!" hay que pulsar rápido (clic, F o el botón).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)
local PlayerState = require(script.Parent.PlayerState)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GatherUI = {}

----------------------------------------------------------------------
-- Tiempo de recolección según el nivel del oficio
----------------------------------------------------------------------
local function adjust(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local base = prompt:GetAttribute("BaseHold")
	local skill = prompt:GetAttribute("Skill")
	if type(base) ~= "number" or type(skill) ~= "string" then
		return
	end
	local level = Config.SkillLevel(PlayerState.Skills()[skill] or 0)
	prompt.HoldDuration = base * math.max(0.4, 1 - 0.04 * (level - 1))
end

local function adjustAll()
	for _, prompt in CollectionService:GetTagged("Recoleccion") do
		adjust(prompt)
	end
end

----------------------------------------------------------------------
-- Pesca
----------------------------------------------------------------------
local panel: Frame
local status: TextLabel
local reelButton: TextButton
local token: string? = nil
local biting = false

local function hide()
	token = nil
	biting = false
	panel.Visible = false
end

local function reel()
	if token then
		Remotes.FishReel:FireServer(token)
		token = nil
		status.Text = "..."
	end
end

local function onFish(t: any, phase: any)
	if type(t) ~= "string" then
		return
	end
	if phase == "cast" then
		token = t
		biting = false
		panel.Visible = true
		status.Text = "🎣 Esperando a que pique..."
		status.TextColor3 = UI.Colors.Text
		reelButton.Text = "Espera..."
		reelButton.BackgroundColor3 = UI.Colors.Bad
	elseif phase == "bite" and t == token then
		biting = true
		status.Text = "¡¡HA PICADO!!"
		status.TextColor3 = Color3.fromRGB(255, 220, 80)
		reelButton.Text = "¡TIRA! (clic / F)"
		reelButton.BackgroundColor3 = Color3.fromRGB(230, 90, 50)
		local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
		scale.Scale = 1.25
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	elseif phase == "end" then
		hide()
	end
end

function GatherUI.Start(gui: ScreenGui)
	-- recolección
	CollectionService:GetInstanceAddedSignal("Recoleccion"):Connect(adjust)
	PlayerState.OnChange({ "Skills" }, adjustAll)
	adjustAll()

	-- pesca
	panel = UI.new("Frame", {
		Name = "Pesca",
		Size = UDim2.fromOffset(320, 110),
		Position = UDim2.fromScale(0.5, 0.68),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = gui,
	}, { UI.corner(12), UI.stroke(Color3.fromRGB(110, 190, 255), 2), UI.panelGradient(), UI.new("UIScale") })
	status = UI.label({
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 8),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.FredokaOne,
		Parent = panel,
	})
	reelButton = UI.button({
		Size = UDim2.new(1, -40, 0, 50),
		Position = UDim2.fromOffset(20, 48),
		Text = "Espera...",
		Parent = panel,
	})
	reelButton.Activated:Connect(reel)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not token or not biting then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or (not processed and input.UserInputType == Enum.UserInputType.MouseButton1) then
			reel()
		end
	end)

	Remotes.FishBite.OnClientEvent:Connect(onFish)
	player.CharacterRemoving:Connect(function()
		if panel.Visible then
			hide()
		end
	end)
end

return GatherUI
