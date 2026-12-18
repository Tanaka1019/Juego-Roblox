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

return UI
