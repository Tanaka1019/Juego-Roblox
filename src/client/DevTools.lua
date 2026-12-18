-- DevTools (cliente): solo en Roblox Studio.
--  * Muestra arriba a la izquierda los errores y avisos (del cliente y del servidor).
--  * F7: cámara a la siguiente vista del mapa; F6: volver a la cámara normal.
--  * F8: recorrido automático por todas las vistas (5 s cada una), para revisar
--    los gráficos con capturas.

local RunService = game:GetService("RunService")
local LogService = game:GetService("LogService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local DevTools = {}

-- { posición de la cámara, punto al que mira, nombre }
local VIEWS = {
	{ Vector3.new(0, 14, 48), Vector3.new(0, 6, 0), "Plaza de Villa Aurora" },
	{ Vector3.new(60, 70, 90), Vector3.new(0, 0, 0), "Villa desde el aire" },
	{ Vector3.new(-10, 9, 10), Vector3.new(-22, 3, -10), "Herrería" },
	{ Vector3.new(95, 12, 20), Vector3.new(200, 8, 30), "Camino a la pradera" },
	{ Vector3.new(230, 25, 120), Vector3.new(300, 12, 70), "Molino" },
	{ Vector3.new(110, 16, -120), Vector3.new(150, 0, -170), "Lago Espejo" },
	{ Vector3.new(0, 10, -100), Vector3.new(0, 8, -200), "Entrada al bosque" },
	{ Vector3.new(0, 50, -150), Vector3.new(-20, 10, -250), "Bosque desde arriba" },
	{ Vector3.new(-150, 14, 20), Vector3.new(-260, 8, 40), "Ruinas" },
	{ Vector3.new(-230, 30, -140), Vector3.new(-230, 5, -235), "Guarida del Golem" },
	{ Vector3.new(0, 260, 300), Vector3.new(0, 0, -40), "Mapa entero" },
	{ Vector3.new(13, 6, 4), Vector3.new(18, 4, -6), "Capitana Elara" },
	{ Vector3.new(-17, 6, 0), Vector3.new(-20, 4, -9.5), "Bruno el Herrero" },
	{ Vector3.new(14, 9, 14), Vector3.new(34, 8, 34), "Casa de cerca" },
	{ Vector3.new(0, 404, 13), Vector3.new(0, 403.5, 0), "Armas de cobre" },
	{ Vector3.new(80, 404, 13), Vector3.new(80, 403.5, 0), "Armas de aurora" },
	{ Vector3.new(120, 404, 13), Vector3.new(120, 403.5, 0), "Armas especiales" },
	{ Vector3.new(-60, 405, 14), Vector3.new(-60, 403.5, 0), "Armaduras" },
	{ Vector3.new(-72, 405.5, 5), Vector3.new(-72, 404.5, 0), "Armadura pesada de cerca" },
	{ Vector3.new(-56, 405.5, 5), Vector3.new(-56, 404.5, 0), "Armadura ligera de cerca" },
	{ Vector3.new(185, 408, 22), Vector3.new(185, 402, 0), "Slimes, lobo y jabalí" },
	{ Vector3.new(222, 410, 30), Vector3.new(222, 405, 0), "Esqueleto y Golem" },
}

local camera = workspace.CurrentCamera
local index = 0
local touring = false
local label: TextLabel
local logBox: TextLabel
local lines = {}

local function addLine(text: string, isError: boolean)
	local short = string.sub(text, 1, 220)
	table.insert(lines, (isError and "<font color=\"#ff6060\">" or "<font color=\"#ffd060\">") .. short:gsub("[<>&]", "") .. "</font>")
	if #lines > 12 then
		table.remove(lines, 1)
	end
	logBox.Text = table.concat(lines, "\n")
end

local function showView(i: number)
	local v = VIEWS[i]
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(v[1], v[2])
	label.Text = string.format("Vista %d/%d: %s", i, #VIEWS, v[3])
	label.Visible = true
end

local function normalCamera()
	touring = false
	camera.CameraType = Enum.CameraType.Custom
	label.Visible = false
end

function DevTools.Start()
	if not RunService:IsStudio() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "DevTools"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 36)
	label.Position = UDim2.new(0, 0, 1, -36)
	label.BackgroundTransparency = 0.4
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.Visible = false
	label.Parent = gui

	logBox = Instance.new("TextLabel")
	logBox.Size = UDim2.new(0.6, 0, 0.5, 0)
	logBox.Position = UDim2.fromOffset(8, 60)
	logBox.BackgroundTransparency = 1
	logBox.TextXAlignment = Enum.TextXAlignment.Left
	logBox.TextYAlignment = Enum.TextYAlignment.Top
	logBox.RichText = true
	logBox.TextWrapped = true
	logBox.Font = Enum.Font.Code
	logBox.TextSize = 14
	logBox.TextStrokeTransparency = 0.3
	logBox.Text = ""
	logBox.Parent = gui

	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
			addLine("[C] " .. message, kind == Enum.MessageType.MessageError)
		end
	end)
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("DevLog", 30) :: RemoteEvent?
		if remote then
			remote.OnClientEvent:Connect(addLine)
		end
	end)

	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.F7 then
			touring = false
			index = index % #VIEWS + 1
			showView(index)
		elseif input.KeyCode == Enum.KeyCode.F6 then
			normalCamera()
		elseif input.KeyCode == Enum.KeyCode.F8 then
			if touring then
				normalCamera()
				return
			end
			touring = true
			task.spawn(function()
				for i = 1, #VIEWS do
					if not touring then
						return
					end
					index = i
					showView(i)
					task.wait(5)
				end
				normalCamera()
			end)
		end
	end)
end

return DevTools
