-- UI: estilo común de toda la interfaz, inspirado en los menús de los MMO de
-- ciencia ficción y fantasía (paneles blancos translúcidos, líneas finas, detalles
-- naranjas, letras limpias) y ayudas para crear ventanas, botones y casillas.

local TweenService = game:GetService("TweenService")

local UI = {}

UI.Colors = {
	Panel = Color3.fromRGB(240, 242, 246), -- panel blanco translúcido
	PanelLight = Color3.fromRGB(222, 226, 233), -- filas, pestañas sin elegir
	Inset = Color3.fromRGB(228, 231, 237), -- huecos (casillas)
	Parchment = Color3.fromRGB(250, 251, 253),
	Ink = Color3.fromRGB(48, 50, 58),
	Text = Color3.fromRGB(48, 50, 58),
	Muted = Color3.fromRGB(118, 122, 134),
	Gold = Color3.fromRGB(236, 140, 32), -- naranja de los menús
	GoldDark = Color3.fromRGB(176, 182, 194), -- líneas grises de los bordes
	Health = Color3.fromRGB(120, 220, 60),
	XP = Color3.fromRGB(90, 180, 255),
	Good = Color3.fromRGB(236, 140, 32),
	Bad = Color3.fromRGB(168, 172, 182),
	Danger = Color3.fromRGB(214, 62, 72),
	Ribbon = Color3.fromRGB(58, 62, 72),
	Dark = Color3.fromRGB(24, 26, 32), -- fondo de las barras del HUD
	White = Color3.fromRGB(255, 255, 255),
}

UI.Fonts = {
	Title = Enum.Font.Michroma, -- títulos de ventanas y carteles
	Heading = Enum.Font.GothamBold, -- nombres de objetos, botones importantes
	Body = Enum.Font.GothamMedium, -- textos normales
	Bold = Enum.Font.GothamBold,
}

-- UI.new("Frame", { Size = ..., ... }, { hijos })
function UI.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local obj = Instance.new(className)
	if props then
		for k, v in props do
			if k ~= "Parent" then
				(obj :: any)[k] = v
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = obj
		end
	end
	if props and props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

function UI.corner(radius: number?): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

function UI.stroke(color: Color3?, thickness: number?): UIStroke
	return UI.new("UIStroke", {
		Color = color or UI.Colors.GoldDark,
		Thickness = thickness or 1.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UI.padding(px: number): UIPadding
	return UI.new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

function UI.label(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = UI.Fonts.Bold,
		TextColor3 = UI.Colors.Text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for k, v in props do
		base[k] = v
	end
	-- texto claro sobre paneles blancos: se le pone un contorno oscuro suave
	local c = base.TextColor3 :: Color3
	if props.TextStrokeTransparency == nil and (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) > 0.66 then
		base.TextStrokeTransparency = 0.55
		base.TextStrokeColor3 = Color3.fromRGB(40, 42, 50)
	end
	return UI.new("TextLabel", base)
end

-- Color de texto legible sobre los paneles claros: oscurece los colores muy claros
-- (rarezas, avisos) manteniendo el tono
function UI.onLight(color: Color3): Color3
	local l = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	if l > 0.55 then
		return color:Lerp(UI.Colors.Ink, math.clamp((l - 0.45) * 1.3, 0.2, 0.6))
	end
	return color
end

-- Brillo suave de arriba abajo (cristal esmerilado)
function UI.panelGradient(): UIGradient
	return UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 230, 238)),
		}),
	})
end

-- Rombo naranja decorativo
function UI.gem(props: { [string]: any }): Frame
	local base = {
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45,
		BackgroundColor3 = UI.Colors.Gold,
		BorderSizePixel = 0,
		ZIndex = 6,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("Frame", base, {
		UI.stroke(Color3.fromRGB(255, 255, 255), 1),
	})
end

-- Rombos en las cuatro esquinas de un marco
function UI.cornerGems(frame: GuiObject, inset: number?, size: number?)
	-- en este estilo no se usan rombos en las esquinas: una línea naranja arriba
	if frame:FindFirstChild("LineaAcento") then
		return
	end
	UI.new("Frame", {
		Name = "LineaAcento",
		Size = UDim2.new(0.35, 0, 0, 3),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = UI.Colors.Gold,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = frame,
	})
	if true then
		return
	end
	local i = inset or 4
	for _, pos in {
		UDim2.fromOffset(i, i),
		UDim2.new(1, -i, 0, i),
		UDim2.new(0, i, 1, -i),
		UDim2.new(1, -i, 1, -i),
	} do
		UI.gem({ Position = pos, Size = UDim2.fromOffset(size or 12, size or 12), Parent = frame })
	end
end

-- Panel blanco translúcido con borde fino (para paneles del HUD)
function UI.panel(props: { [string]: any }, gems: boolean?): Frame
	local base = {
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local frame = UI.new("Frame", base, {
		UI.corner(4),
		UI.stroke(Color3.fromRGB(255, 255, 255), 1.5),
		UI.panelGradient(),
	})
	if gems ~= false then
		UI.cornerGems(frame)
	end
	return frame
end

-- Hoja clara para textos (diálogos, tarjetas)
function UI.parchment(props: { [string]: any }): Frame
	local base = {
		BackgroundColor3 = UI.Colors.Parchment,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("Frame", base, {
		UI.corner(4),
		UI.stroke(UI.Colors.GoldDark, 1),
		UI.panelGradient(),
	})
end

-- Línea separadora con un rombo en medio:  ———— ◆ ————
function UI.divider(props: { [string]: any }): Frame
	local base = {
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
	}
	for k, v in props do
		base[k] = v
	end
	local frame = UI.new("Frame", base)
	for _, side in { 0, 1 } do
		UI.new("Frame", {
			Size = UDim2.new(0.5, -12, 0, 1),
			Position = UDim2.new(side * 0.5, side * 12, 0.5, -1),
			BackgroundColor3 = UI.Colors.Muted,
			BorderSizePixel = 0,
			Parent = frame,
		}, {
			UI.new("UIGradient", {
				Transparency = side == 0 and NumberSequence.new(1, 0) or NumberSequence.new(0, 1),
			}),
		})
	end
	UI.gem({ Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), Parent = frame })
	return frame
end

-- Barra con marco dorado y texto encima. Devuelve el marco, el relleno y el texto
function UI.bar(color: Color3, props: { [string]: any }): (Frame, Frame, TextLabel)
	local fill = UI.new("Frame", {
		Name = "Relleno",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, {
		UI.corner(2),
		-- franja brillante arriba
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(235, 235, 235)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
			}),
		}),
	})
	local text = UI.label({
		Size = UDim2.new(1, 0, 0.9, 0),
		Position = UDim2.fromScale(0, 0.05),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		TextColor3 = UI.Colors.White,
		ZIndex = 3,
		Font = UI.Fonts.Bold,
	})
	local base = {
		BackgroundColor3 = UI.Colors.Dark,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local stroke = UI.stroke(Color3.fromRGB(255, 255, 255), 1)
	stroke.Transparency = 0.4
	local frame = UI.new("Frame", base, { UI.corner(3), stroke, fill, text })
	return frame, fill, text
end

-- Cambia el tamaño de una barra con una animación suave
function UI.setBar(fill: Frame, ratio: number)
	TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1),
	}):Play()
end

-- Crece un poco al pasar el ratón por encima
function UI.hover(obj: GuiObject, amount: number?)
	local scale = obj:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = obj })
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
	obj.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = amount or 1.06 }):Play()
	end)
	obj.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	if obj:IsA("GuiButton") then
		obj.MouseButton1Down:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
		end)
		obj.MouseButton1Up:Connect(function()
			TweenService:Create(scale, info, { Scale = amount or 1.06 }):Play()
		end)
	end
end

-- Botón plano: blanco con texto oscuro, o de color con texto blanco.
-- Al pasar el ratón se ilumina en naranja.
function UI.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UI.Colors.Good,
		Font = UI.Fonts.Heading,
		TextColor3 = UI.Colors.White,
		TextStrokeTransparency = 1,
		TextScaled = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	-- botones claros: texto oscuro para que se lea
	local bg = base.BackgroundColor3 :: Color3
	if (bg.R + bg.G + bg.B) / 3 > 0.8 and props.TextColor3 == nil then
		base.TextColor3 = UI.Colors.Ink
	end
	local stroke = UI.stroke(Color3.fromRGB(255, 255, 255), 1.5)
	stroke.Transparency = 0.3
	local button = UI.new("TextButton", base, {
		UI.corner(4),
		UI.padding(6),
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 215, 215)),
			}),
		}),
		stroke,
	})
	button.MouseEnter:Connect(function()
		stroke.Color = UI.Colors.Gold
		stroke.Transparency = 0
	end)
	button.MouseLeave:Connect(function()
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.3
	end)
	UI.hover(button, 1.04)
	return button
end

-- Ventana centrada: panel blanco translúcido con cabecera, línea naranja,
-- botón redondo para cerrar y animación al abrirse. Devuelve (ventana, contenido, cerrar)
-- Sonido corto de interfaz (sonidos que trae Roblox, sin subir nada)
local SOUNDS = {
	Abrir = { "rbxasset://sounds/electronicpingshort.wav", 0.35, 1.25 },
	Cerrar = { "rbxasset://sounds/electronicpingshort.wav", 0.25, 0.85 },
	Nivel = { "rbxasset://sounds/electronicpingshort.wav", 0.6, 0.7 },
	Combo = { "rbxasset://sounds/electronicpingshort.wav", 0.18, 1.8 },
}
function UI.sound(name: string)
	local s = SOUNDS[name]
	if not s then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = s[1]
	sound.Volume = s[2]
	sound.PlaybackSpeed = s[3]
	sound.Parent = game:GetService("SoundService")
	game:GetService("SoundService"):PlayLocalSound(sound)
	task.delay(2, function()
		sound:Destroy()
	end)
end

function UI.window(parent: Instance, title: string, size: Vector2, accent: Color3?): (Frame, Frame, () -> ())
	local window = UI.new("Frame", {
		Name = title,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.08,
		Visible = false,
		Parent = parent,
	}, {
		UI.corner(6),
		UI.stroke(Color3.fromRGB(255, 255, 255), 2),
		UI.panelGradient(),
	})
	-- sombra
	UI.new("Frame", {
		Name = "Sombra",
		Size = UDim2.new(1, 30, 1, 30),
		Position = UDim2.fromOffset(-15, -9),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.75,
		ZIndex = -1,
		Parent = window,
	}, { UI.corner(16) })

	local scale = UI.new("UIScale", { Parent = window })
	local fitScale = 1
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			fitScale = math.min(1, (camera.ViewportSize.X - 20) / size.X, (camera.ViewportSize.Y - 80) / size.Y)
			scale.Scale = fitScale
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	-- animación al abrirse: entra deslizándose desde la derecha, con un sonido corto
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then
			scale.Scale = fitScale * 0.9
			window.BackgroundTransparency = 0.7
			window.Position = UDim2.new(0.5, 40, 0.52, 0)
			local info = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(scale, info, { Scale = fitScale }):Play()
			TweenService:Create(window, info, { Position = UDim2.fromScale(0.5, 0.52) }):Play()
			TweenService:Create(window, TweenInfo.new(0.2), { BackgroundTransparency = 0.08 }):Play()
			UI.sound("Abrir")
		else
			UI.sound("Cerrar")
		end
	end)

	-- cabecera con el título
	local header = UI.new("Frame", {
		Name = "Cabecera",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = window,
	}, { UI.corner(6) })
	UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.new(0, 0, 1, -2),
		BackgroundColor3 = accent or UI.Colors.Gold,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = header,
	}, {
		UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	UI.new("Frame", {
		Size = UDim2.fromOffset(4, 22),
		Position = UDim2.fromOffset(14, 9),
		BackgroundColor3 = accent or UI.Colors.Gold,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = header,
	})
	UI.label({
		Size = UDim2.new(1, -90, 0, 40),
		Position = UDim2.fromOffset(28, 0),
		Text = string.upper(title),
		TextScaled = false,
		TextSize = 18,
		Font = UI.Fonts.Title,
		TextColor3 = UI.Colors.Ink,
		ZIndex = 6,
		Parent = header,
	})

	-- botón redondo para cerrar
	local close = UI.new("TextButton", {
		Name = "Cerrar",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -24, 0, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Danger,
		Text = "✕",
		TextScaled = true,
		Font = UI.Fonts.Heading,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		AutoButtonColor = true,
		ZIndex = 8,
		Parent = window,
	}, {
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		UI.stroke(Color3.fromRGB(255, 255, 255), 2),
		UI.padding(6),
	})
	UI.hover(close, 1.12)

	local content = UI.new("Frame", {
		Name = "Contenido",
		Size = UDim2.new(1, -36, 1, -66),
		Position = UDim2.fromOffset(18, 52),
		BackgroundTransparency = 1,
		Parent = window,
	})
	local function closeWindow()
		window.Visible = false
	end
	close.Activated:Connect(closeWindow)
	return window, content, closeWindow
end

-- Fila de pestañas tipo marcapáginas. Devuelve una función para cambiar de pestaña.
function UI.tabs(parent: Instance, names: { string }, onChange: (string) -> ()): (string) -> ()
	local bar = UI.new("Frame", {
		Name = "Pestanas",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	-- línea dorada bajo las pestañas
	UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 34),
		BackgroundColor3 = UI.Colors.Muted,
		BorderSizePixel = 0,
		Parent = parent,
	}, { UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.6) }) }) })

	local buttons: { [string]: TextButton } = {}
	local function select(name: string)
		for n, b in buttons do
			local active = n == name
			b.BackgroundColor3 = active and UI.Colors.Gold or UI.Colors.PanelLight
			b.TextColor3 = active and UI.Colors.White or UI.Colors.Muted
			b.TextStrokeTransparency = 1
			b.Size = UDim2.fromOffset(b.Size.X.Offset, active and 34 or 28)
		end
		onChange(name)
	end
	local width = math.min(150, math.floor(560 / #names) - 6)
	for i, name in names do
		local b = UI.button({
			Size = UDim2.fromOffset(width, 28),
			Text = name,
			LayoutOrder = i,
			BackgroundColor3 = UI.Colors.PanelLight,
			TextColor3 = UI.Colors.Muted,
			Parent = bar,
		})
		buttons[name] = b
		b.Activated:Connect(function()
			select(name)
		end)
	end
	return select
end

-- Casilla de objeto: hueco oscuro, brillo y borde del color de la rareza
function UI.itemSlot(item: any, count: number?, rarityColor: Color3, props: { [string]: any }?): TextButton
	local base = {
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = UI.Colors.Inset,
		Text = "",
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props or {} do
		base[k] = v
	end
	local slot = UI.new("TextButton", base, {
		UI.corner(4),
		UI.stroke(rarityColor, 2),
	})
	-- brillo de la rareza desde abajo
	UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rarityColor,
		BorderSizePixel = 0,
		Parent = slot,
	}, {
		UI.corner(4),
		UI.new("UIGradient", { Rotation = 270, Transparency = NumberSequence.new(0.55, 1) }),
	})
	UI.label({
		Size = UDim2.new(1, -12, 1, -12),
		Position = UDim2.fromOffset(6, 6),
		Text = item.Icon or "❔",
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = slot,
	})
	if count and count > 1 then
		UI.label({
			Size = UDim2.new(1, -6, 0, 16),
			Position = UDim2.new(0, 3, 1, -18),
			Text = "x" .. count,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeTransparency = 0.2,
			TextStrokeColor3 = Color3.new(1, 1, 1),
			TextColor3 = UI.Colors.Text,
			ZIndex = 3,
			Parent = slot,
		})
	end
	UI.hover(slot, 1.08)
	return slot
end

return UI
