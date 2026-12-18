-- Sprint: mantén Shift para correr más rápido (la cámara se abre un poco).
-- El servidor pone la velocidad normal (Stats.lua); aquí solo se multiplica
-- mientras corres y se recuerda la base cada vez que el servidor la cambia.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sprint = {}

local MULT = 1.45
local FOV_NORMAL = 70
local FOV_SPRINT = 82

local player = Players.LocalPlayer
local held = false
local base = 16
local current: Humanoid? = nil
local writing = false

local function apply()
	local humanoid = current
	if not humanoid then
		return
	end
	writing = true
	humanoid.WalkSpeed = if held then base * MULT else base
	writing = false
	local cam = Workspace.CurrentCamera
	if cam then
		local moving = held and humanoid.MoveDirection.Magnitude > 0.1
		TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
			FieldOfView = if moving then FOV_SPRINT else FOV_NORMAL,
		}):Play()
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	current = humanoid
	base = humanoid.WalkSpeed
	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if writing then
			return
		end
		-- el servidor ha cambiado la velocidad (equipo, mejoras...): nueva base
		base = humanoid.WalkSpeed
		if held then
			apply()
		end
	end)
	apply()
end

function Sprint.IsSprinting(): boolean
	return held
end

function Sprint.Start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			held = true
			apply()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			held = false
			apply()
		end
	end)
end

return Sprint
