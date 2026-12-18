-- DevTools (cliente): solo en Roblox Studio.
--  * Muestra arriba a la izquierda los errores y avisos (del cliente y del servidor).
--  * F7: cámara a la siguiente vista del mapa; F6: volver a la cámara normal.
--  * F8: recorrido automático por todas las vistas (5 s cada una), para revisar
--    los gráficos con capturas. F4: lo mismo, pero solo las vistas del jugador.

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
	-- vistas que siguen al jugador (animaciones)
	{ nil, nil, "Jugador en guardia", "guardia" },
	{ nil, nil, "Golpe de espada: preparar", "espada1" },
	{ nil, nil, "Golpe de espada: tajo", "espada2" },
	{ nil, nil, "Golpe de martillo", "martillo" },
	{ nil, nil, "Estocada de lanza", "lanza" },
	{ nil, nil, "Tensar el arco", "arco" },
	{ nil, nil, "Lanzar hechizo", "baculo" },
	{ nil, nil, "Esquiva", "esquiva" },
	{ nil, nil, "Ventana: mochila", "ui:mochila" },
	{ nil, nil, "Ventana: tienda", "ui:tienda" },
	{ nil, nil, "Ventana: forja", "ui:forja" },
	{ nil, nil, "Ventana: grupo", "ui:grupo" },
	{ nil, nil, "Ventana: diálogo", "ui:dialogo" },
	{ nil, nil, "Corriendo", "correr" },
	{ nil, nil, "Saltando", "saltar" },
	{ Vector3.new(16.2, 6.6, 1), Vector3.new(18, 5, -6), "Capitana Elara de cerca" },
	{ Vector3.new(-16.5, 6.8, -0.5), Vector3.new(-19, 5, -8.8), "Bruno el Herrero de cerca" },
	{ Vector3.new(211, 405, 11), Vector3.new(210, 403.5, 0), "Esqueleto de cerca" },
	{ Vector3.new(232, 412, 28), Vector3.new(228, 408, 0), "Golem de cerca" },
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

local CharacterAnimator = require(script.Parent.CharacterAnimator)
local dynamicId = 0

local function touringOrView(): boolean
	return camera.CameraType == Enum.CameraType.Scriptable
end

-- Vistas que siguen al jugador y lo mueven para ver las animaciones
local function runDynamic(mode: string)
	dynamicId += 1
	local myId = dynamicId
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid then
		return
	end
	local start = os.clock()
	-- ventanas de la interfaz: se abren, se dejan unos segundos y se cierran
	if string.sub(mode, 1, 3) == "ui:" then
		local which = string.sub(mode, 4)
		local folder = script.Parent
		local closeFn: (() -> ())?
		local ok, err = pcall(function()
			if which == "mochila" then
				local m = require(folder.InventoryUI) :: any
				m.Toggle()
				closeFn = m.Close
			elseif which == "tienda" then
				local m = require(folder.ShopUI) :: any
				m.Open()
				closeFn = m.Close
			elseif which == "forja" then
				local m = require(folder.CraftUI) :: any
				m.Open("Forja")
				closeFn = m.Close
			elseif which == "grupo" then
				local m = require(folder.PartyUI) :: any
				m.Toggle()
				closeFn = m.Close
			elseif which == "dialogo" then
				local m = require(folder.DialogUI) :: any
				m.Show({ Speaker = "Capitana Elara", Text = "Los slimes están invadiendo la pradera. ¿Nos ayudarás a limpiarla?", ActionText = "Aceptar misión", Action = "prueba" })
				closeFn = m.Close
			end
		end)
		if not ok then
			warn("[DevTools] " .. which .. ": " .. tostring(err))
		end
		task.spawn(function()
			while dynamicId == myId and touringOrView() do
				local cf = root.CFrame
				camera.CFrame = CFrame.lookAt((cf * CFrame.new(3, 3, 9)).Position, (cf * CFrame.new(0, 1, -4)).Position)
				task.wait()
			end
			if closeFn then
				pcall(closeFn)
			end
		end)
		return
	end
	-- a un sitio despejado de la plaza (lejos de la fuente) para verlo bien
	if mode == "guardia" then
		root.CFrame = CFrame.new(Vector3.new(8, root.Position.Y + 1, 26)) * CFrame.Angles(0, math.rad(200), 0)
	end
	task.spawn(function()
		while dynamicId == myId and touringOrView() do
			local t = os.clock() - start
			local cf = root.CFrame
			if mode == "correr" or mode == "saltar" then
				local dir = Vector3.new(math.cos(t * 0.6), 0, math.sin(t * 0.6))
				-- MoveTo y ChangeState: el control del jugador no los pisa como a Move y Jump
				humanoid:MoveTo(root.Position + dir * 8)
				if mode == "saltar" and humanoid.FloorMaterial ~= Enum.Material.Air then
					humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				end
				local side = Vector3.new(-dir.Z, 0, dir.X)
				camera.CFrame = CFrame.lookAt(root.Position + side * 9 + Vector3.new(0, 2, 0), root.Position + Vector3.new(0, 0.5, 0))
			else
				camera.CFrame = CFrame.lookAt((cf * CFrame.new(3.5, 1.5, -8)).Position, (cf * CFrame.new(0, 0.5, 0)).Position)
				if mode == "espada1" then
					CharacterAnimator.Freeze(character, "Espada", 0.3)
				elseif mode == "espada2" then
					CharacterAnimator.Freeze(character, "Espada", 0.55)
				elseif mode == "lanza" then
					CharacterAnimator.Freeze(character, "Lanza", 0.5)
				elseif mode == "arco" then
					CharacterAnimator.Freeze(character, "Arco", 0.5)
				elseif mode == "baculo" then
					CharacterAnimator.Freeze(character, "Baculo", 0.45)
				elseif mode == "esquiva" then
					CharacterAnimator.Freeze(character, "Esquiva", 0.35)
				elseif mode == "martillo" then
					CharacterAnimator.Freeze(character, "Martillo", 0.45)
				end
			end
			label.Text = "Vista: " .. mode .. " · " .. CharacterAnimator.Debug(character)
			task.wait()
		end
		humanoid:MoveTo(root.Position)
		CharacterAnimator.Freeze(character, nil, 0)
	end)
end

local function showView(i: number)
	local v = VIEWS[i]
	camera.CameraType = Enum.CameraType.Scriptable
	dynamicId += 1
	if v[4] then
		runDynamic(v[4])
	else
		camera.CFrame = CFrame.lookAt(v[1], v[2])
	end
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
	logBox.Position = UDim2.fromOffset(8, 130)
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
		elseif input.KeyCode == Enum.KeyCode.F8 or input.KeyCode == Enum.KeyCode.F4 then
			if touring then
				normalCamera()
				return
			end
			touring = true
			-- F4: solo las vistas del jugador (animaciones) y las siguientes
			local first = 1
			if input.KeyCode == Enum.KeyCode.F4 then
				for i, v in VIEWS do
					if v[4] then
						first = i
						break
					end
				end
			end
			task.spawn(function()
				for i = first, #VIEWS do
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
