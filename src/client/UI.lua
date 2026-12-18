-- UI: estilo común de toda la interfaz (madera oscura, pergamino y oro,
-- letras de fantasía) y ayudas para crear ventanas, botones y casillas.

local TweenService = game:GetService("TweenService")

local UI = {}

UI.Colors = {
	Panel = Color3.fromRGB(46, 31, 22), -- madera de nogal
	PanelLight = Color3.fromRGB(78, 54, 37), -- madera clara (filas, pestañas)
	Inset = Color3.fromRGB(28, 19, 14), -- huecos oscuros (detalles, casillas)
	Parchment = Color3.fromRGB(236, 219, 177),
	Ink = Color3.fromRGB(62, 40, 24),
	Text = Color3.fromRGB(246, 236, 214),
	Muted = Color3.fromRGB(196, 176, 146),
	Gold = Color3.fromRGB(244, 204, 112),
	GoldDark = Color3.fromRGB(150, 108, 46),
	Health = Color3.fromRGB(200, 40, 50),
	XP = Color3.fromRGB(70, 150, 235),
	Good = Color3.fromRGB(64, 140, 72),
	Bad = Color3.fromRGB(96, 84, 74),
	Danger = Color3.fromRGB(150, 40, 40),
	Ribbon = Color3.fromRGB(122, 28, 36),
}

UI.Fonts = {
	Title = Enum.Font.GrenzeGotisch, -- títulos de ventanas y carteles
	Heading = Enum.Font.Fondamento, -- nombres de objetos, botones importantes
	Body = Enum.Font.Merriweather, -- textos normales
	Bold = Enum.Font.Merriweather,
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
	return UI.new("TextLabel", base)
end

-- Vetas de madera: degradado con franjas suaves
function UI.panelGradient(): UIGradient
	return UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 220)),
			ColorSequenceKeypoint.new(0.18, Color3.fromRGB(215, 200, 185)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(235, 220, 205)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(200, 185, 170)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 135, 120)),
		}),
	})
end

-- Rombo dorado decorativo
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
		UI.stroke(Color3.fromRGB(60, 38, 18), 1.5),
		UI.new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(190, 130, 50)) }),
	})
end

-- Rombos en las cuatro esquinas de un marco
function UI.cornerGems(frame: GuiObject, inset: number?, size: number?)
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

-- Marco de madera con doble borde dorado (para paneles del HUD)
function UI.panel(props: { [string]: any }, gems: boolean?): Frame
	local base = {
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local frame = UI.new("Frame", base, {
		UI.corner(10),
		UI.stroke(UI.Colors.GoldDark, 2.5),
		UI.panelGradient(),
	})
	UI.new("Frame", {
		Name = "BordeInterior",
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = frame,
	}, { UI.corner(7), UI.stroke(Color3.fromRGB(110, 78, 40), 1) })
	if gems ~= false then
		UI.cornerGems(frame, 3, 9)
	end
	return frame
end

-- Hoja de pergamino (texto en tinta oscura)
function UI.parchment(props: { [string]: any }): Frame
	local base = {
		BackgroundColor3 = UI.Colors.Parchment,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("Frame", base, {
		UI.corner(6),
		UI.stroke(Color3.fromRGB(120, 86, 48), 2),
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 235)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(245, 235, 210)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 195, 160)),
			}),
		}),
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
			Size = UDim2.new(0.5, -12, 0, 2),
			Position = UDim2.new(side * 0.5, side * 12, 0.5, -1),
			BackgroundColor3 = UI.Colors.Gold,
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
		UI.corner(5),
		-- brillo arriba y sombra abajo para que parezca una barra "de cristal"
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(235, 235, 235)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(185, 185, 185)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 120, 120)),
			}),
		}),
	})
	local text = UI.label({
		Size = UDim2.new(1, 0, 0.9, 0),
		Position = UDim2.fromScale(0, 0.05),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		ZIndex = 3,
		Font = UI.Fonts.Bold,
	})
	local base = {
		BackgroundColor3 = Color3.fromRGB(20, 12, 8),
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local frame = UI.new("Frame", base, { UI.corner(6), UI.stroke(UI.Colors.GoldDark, 2), fill, text })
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

-- Botón con relieve, borde dorado y letras de fantasía
function UI.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UI.Colors.Good,
		Font = UI.Fonts.Heading,
		TextColor3 = Color3.fromRGB(255, 248, 230),
		TextStrokeTransparency = 0.55,
		TextScaled = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local button = UI.new("TextButton", base, {
		UI.corner(8),
		UI.padding(6),
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.48, Color3.fromRGB(225, 225, 225)),
				ColorSequenceKeypoint.new(0.52, Color3.fromRGB(190, 190, 190)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
			}),
		}),
		UI.stroke(UI.Colors.Gold, 1.5),
	})
	UI.hover(button)
	return button
end

-- Ventana centrada con cinta de título, sello para cerrar, rombos en las
-- esquinas y animación al abrirse. Devuelve (ventana, contenido, cerrar)
function UI.window(parent: Instance, title: string, size: Vector2, accent: Color3?): (Frame, Frame, () -> ())
	local window = UI.new("Frame", {
		Name = title,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		Visible = false,
		Parent = parent,
	}, {
		UI.corner(12),
		UI.stroke(UI.Colors.Gold, 3),
		UI.panelGradient(),
	})
	-- sombra
	UI.new("Frame", {
		Name = "Sombra",
		Size = UDim2.new(1, 24, 1, 24),
		Position = UDim2.fromOffset(-12, -6),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6,
		ZIndex = -1,
		Parent = window,
	}, { UI.corner(20) })
	-- segundo borde por dentro
	UI.new("Frame", {
		Name = "BordeInterior",
		Size = UDim2.new(1, -12, 1, -12),
		Position = UDim2.fromOffset(6, 6),
		BackgroundTransparency = 1,
		Parent = window,
	}, { UI.corner(9), UI.stroke(accent or UI.Colors.GoldDark, 1.5) })
	UI.cornerGems(window, 6, 14)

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
	-- animación al abrirse
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then
			scale.Scale = fitScale * 0.86
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fitScale }):Play()
		end
	end)

	-- cinta con el título (sobresale por arriba)
	local ribbon = UI.new("Frame", {
		Name = "Cinta",
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(0.5, 0, 0, -16),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = UI.Colors.Ribbon,
		ZIndex = 5,
		Parent = window,
	}, {
		UI.corner(6),
		UI.stroke(UI.Colors.Gold, 2),
		UI.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 200, 200), Color3.fromRGB(150, 110, 110)) }),
		UI.new("UIPadding", { PaddingLeft = UDim.new(0, 34), PaddingRight = UDim.new(0, 34) }),
	})
	UI.label({
		Size = UDim2.fromOffset(0, 42),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = title,
		TextScaled = false,
		TextSize = 30,
		Font = UI.Fonts.Title,
		TextColor3 = UI.Colors.Gold,
		TextStrokeTransparency = 0.3,
		TextStrokeColor3 = Color3.fromRGB(40, 10, 10),
		ZIndex = 6,
		Parent = ribbon,
	})
	for _, side in { 0, 1 } do
		UI.gem({ Position = UDim2.new(side, side == 0 and -18 or 18, 0.5, 0), Size = UDim2.fromOffset(10, 10), ZIndex = 7, Parent = ribbon })
	end

	-- sello de cera para cerrar
	local close = UI.new("TextButton", {
		Name = "Cerrar",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(165, 30, 35),
		Text = "✕",
		TextScaled = true,
		Font = UI.Fonts.Heading,
		TextColor3 = Color3.fromRGB(255, 220, 200),
		AutoButtonColor = true,
		ZIndex = 8,
		Parent = window,
	}, {
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		UI.stroke(UI.Colors.Gold, 2),
		UI.padding(9),
		UI.new("UIGradient", { Rotation = 135, Color = ColorSequence.new(Color3.fromRGB(255, 190, 190), Color3.fromRGB(140, 90, 90)) }),
	})
	UI.hover(close, 1.12)

	local content = UI.new("Frame", {
		Name = "Contenido",
		Size = UDim2.new(1, -36, 1, -66),
		Position = UDim2.fromOffset(18, 48),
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
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromOffset(0, 34),
		BackgroundColor3 = UI.Colors.Gold,
		BorderSizePixel = 0,
		Parent = parent,
	}, { UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.6) }) }) })

	local buttons: { [string]: TextButton } = {}
	local function select(name: string)
		for n, b in buttons do
			local active = n == name
			b.BackgroundColor3 = active and UI.Colors.Parchment or UI.Colors.PanelLight
			b.TextColor3 = active and UI.Colors.Ink or UI.Colors.Muted
			b.TextStrokeTransparency = active and 1 or 0.6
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
		UI.corner(8),
		UI.stroke(rarityColor, 2),
	})
	-- brillo de la rareza desde abajo
	UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rarityColor,
		BorderSizePixel = 0,
		Parent = slot,
	}, {
		UI.corner(8),
		UI.new("UIGradient", { Rotation = 270, Transparency = NumberSequence.new(0.45, 1) }),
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
			TextStrokeTransparency = 0.1,
			TextColor3 = UI.Colors.Text,
			ZIndex = 3,
			Parent = slot,
		})
	end
	UI.hover(slot, 1.08)
	return slot
end

return UI
