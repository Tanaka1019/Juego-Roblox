-- UI: pequeña ayuda para crear interfaces con menos código.

local UI = {}

UI.Colors = {
	Panel = Color3.fromRGB(25, 25, 35),
	PanelLight = Color3.fromRGB(45, 45, 60),
	Text = Color3.fromRGB(240, 240, 245),
	Muted = Color3.fromRGB(170, 170, 185),
	Gold = Color3.fromRGB(255, 210, 80),
	Health = Color3.fromRGB(225, 60, 70),
	XP = Color3.fromRGB(80, 160, 255),
	Good = Color3.fromRGB(90, 200, 120),
	Bad = Color3.fromRGB(120, 120, 130),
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
		Color = color or Color3.fromRGB(90, 90, 110),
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
		Font = Enum.Font.GothamBold,
		TextColor3 = UI.Colors.Text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("TextLabel", base)
end

-- Barra con texto encima. Devuelve el marco, el relleno y el texto
function UI.bar(color: Color3, props: { [string]: any }): (Frame, Frame, TextLabel)
	local fill = UI.new("Frame", {
		Name = "Relleno",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, {
		UI.corner(6),
		-- brillo arriba y sombra abajo para que parezca una barra "de cristal"
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(230, 230, 230)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
			}),
		}),
	})
	local text = UI.label({
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		ZIndex = 3,
		Font = Enum.Font.GothamBold,
	})
	local base = {
		BackgroundColor3 = Color3.fromRGB(15, 15, 20),
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	local frame = UI.new("Frame", base, { UI.corner(6), UI.stroke(Color3.fromRGB(10, 10, 15), 1.5), fill, text })
	return frame, fill, text
end

-- Cambia el tamaño de una barra con una animación suave
function UI.setBar(fill: Frame, ratio: number)
	game:GetService("TweenService"):Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1),
	}):Play()
end

-- Fondo de panel con degradado
function UI.panelGradient(): UIGradient
	return UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 190)),
	})
end

function UI.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UI.Colors.Good,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for k, v in props do
		base[k] = v
	end
	return UI.new("TextButton", base, {
		UI.corner(8),
		UI.padding(6),
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185)),
		}),
		UI.stroke(Color3.fromRGB(15, 15, 20), 1.5),
	})
end

-- Ventana centrada con título, botón X y escala automática para móviles.
-- Devuelve (ventana, contenido, función para cerrar)
function UI.window(parent: Instance, title: string, size: Vector2, accent: Color3?): (Frame, Frame, () -> ())
	local window = UI.new("Frame", {
		Name = title,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		Visible = false,
		Parent = parent,
	}, {
		UI.corner(12),
		UI.stroke(accent or Color3.fromRGB(200, 150, 80), 2),
		UI.panelGradient(),
	})
	local scale = UI.new("UIScale", { Parent = window })
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			scale.Scale = math.min(1, (camera.ViewportSize.X - 20) / size.X, (camera.ViewportSize.Y - 60) / size.Y)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	UI.label({
		Size = UDim2.new(1, -70, 0, 34),
		Position = UDim2.fromOffset(14, 8),
		Text = title,
		Font = Enum.Font.FredokaOne,
		TextColor3 = UI.Colors.Gold,
		Parent = window,
	})
	local close = UI.button({
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, -46, 0, 8),
		Text = "X",
		BackgroundColor3 = Color3.fromRGB(170, 60, 60),
		Parent = window,
	})
	local content = UI.new("Frame", {
		Name = "Contenido",
		Size = UDim2.new(1, -28, 1, -58),
		Position = UDim2.fromOffset(14, 50),
		BackgroundTransparency = 1,
		Parent = window,
	})
	local function closeWindow()
		window.Visible = false
	end
	close.Activated:Connect(closeWindow)
	return window, content, closeWindow
end

-- Fila de pestañas. Devuelve una función para cambiar de pestaña por código.
function UI.tabs(parent: Instance, names: { string }, onChange: (string) -> ()): (string) -> ()
	local bar = UI.new("Frame", {
		Name = "Pestanas",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local buttons = {}
	local function select(name: string)
		for n, b in buttons do
			b.BackgroundColor3 = n == name and Color3.fromRGB(200, 150, 60) or UI.Colors.PanelLight
		end
		onChange(name)
	end
	for i, name in names do
		local b = UI.button({
			Size = UDim2.fromOffset(math.floor(560 / #names) - 6, 32),
			Text = name,
			LayoutOrder = i,
			BackgroundColor3 = UI.Colors.PanelLight,
			Parent = bar,
		})
		buttons[name] = b
		b.Activated:Connect(function()
			select(name)
		end)
	end
	return select
end

-- Casilla de objeto: icono, borde del color de la rareza y cantidad
function UI.itemSlot(item: any, count: number?, rarityColor: Color3, props: { [string]: any }?): TextButton
	local base = {
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(35, 35, 48),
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
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), rarityColor:Lerp(Color3.new(0, 0, 0), 0.5)),
			Transparency = NumberSequence.new(0, 0.3),
		}),
	})
	UI.label({
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		Text = item.Icon or "❔",
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.GothamBold,
		Parent = slot,
	})
	if count and count > 1 then
		UI.label({
			Size = UDim2.new(1, -6, 0, 16),
			Position = UDim2.new(0, 3, 1, -18),
			Text = "x" .. count,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeTransparency = 0.2,
			ZIndex = 3,
			Parent = slot,
		})
	end
	return slot
end

return UI
