-- CombatHud: interfaz de combate al estilo de los juegos de espadas de anime.
--   · Barra del objetivo arriba en el centro: nombre, nivel y vida del enemigo que
--     tienes delante (los jefes salen con una barra grande y roja).
--   · Contador de golpes seguidos («12 HITS») a la derecha.
--   · Rombos del combo del arma bajo el centro de la pantalla.
--   · Destello dorado y anillo al subir de nivel.
-- La vida de los enemigos llega en el atributo HpFrac del modelo (Enemies.lua).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local UI = require(script.Parent.UI)
local CharacterAnimator = require(script.Parent.CharacterAnimator)

local CombatHud = {}

local player = Players.LocalPlayer
local TARGET_RANGE = 35
local BOSS_RANGE = 110

local function hpColor(f: number): Color3
	if f > 0.5 then
		return Color3.fromRGB(120, 220, 60)
	elseif f > 0.2 then
		return Color3.fromRGB(240, 210, 40)
	end
	return Color3.fromRGB(230, 50, 50)
end

-- Barra fina con tramos y un «rastro» que baja con retraso al recibir daño
local function segmentedBar(parent: Instance, size: UDim2, pos: UDim2, segments: number)
	local frame = UI.new("Frame", {
		Size = size,
		Position = pos,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(20, 22, 28),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = parent,
	}, { UI.stroke(Color3.fromRGB(255, 255, 255), 1) })
	local lag = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 240, 200),
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = frame,
	})
	local fill = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hpColor(1),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = frame,
	}, {
		UI.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)),
		}),
	})
	for i = 1, segments - 1 do
		UI.new("Frame", {
			Size = UDim2.new(0, 1, 1, 0),
			Position = UDim2.fromScale(i / segments, 0),
			BackgroundColor3 = Color3.fromRGB(20, 22, 28),
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = frame,
		})
	end
	local shown = 1
	local lagTween: Tween? = nil
	local function set(f: number, instant: boolean?)
		f = math.clamp(f, 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		fill.BackgroundColor3 = hpColor(f)
		if instant or f > shown then
			lag.Size = UDim2.fromScale(f, 1)
		elseif f < shown then
			if lagTween then
				lagTween:Cancel()
			end
			lagTween = TweenService:Create(lag, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35), { Size = UDim2.fromScale(f, 1) })
			lagTween:Play()
		end
		shown = f
	end
	return frame, set
end

function CombatHud.Start(gui: ScreenGui)
	------------------------------------------------------------------
	-- Objetivo (arriba en el centro)
	------------------------------------------------------------------
	local target = UI.new("Frame", {
		Name = "Objetivo",
		Size = UDim2.fromOffset(380, 44),
		Position = UDim2.new(0.5, 0, 0, 12),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	local targetName = UI.label({
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		RichText = true,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.3,
		Font = UI.Fonts.Bold,
		Parent = target,
	})
	local _, setTarget = segmentedBar(target, UDim2.new(1, 0, 0, 9), UDim2.new(0.5, 0, 0, 24), 20)
	local diamond = UI.label({
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(0, -22, 0, 20),
		Text = "◆",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(235, 60, 70),
		TextStrokeTransparency = 0.4,
		Parent = target,
	})

	-- Jefe: barra ancha, más abajo, con nombre a la izquierda
	local boss = UI.new("Frame", {
		Name = "Jefe",
		Size = UDim2.fromOffset(620, 52),
		Position = UDim2.new(0.5, 0, 0, 64),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	local bossName = UI.label({
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
		TextColor3 = Color3.fromRGB(255, 225, 215),
		TextStrokeTransparency = 0.2,
		Font = UI.Fonts.Title,
		Parent = boss,
	})
	local _, setBoss = segmentedBar(boss, UDim2.new(1, 0, 0, 14), UDim2.new(0.5, 0, 0, 26), 40)

	local currentTarget: Model? = nil
	local currentBoss: Model? = nil
	local lastHitAt = -10
	local lastHitModel: Model? = nil

	local function nameText(m: Model, size: number): string
		local name = (m:GetAttribute("EnemyName") :: string?) or m.Name
		local level = (m:GetAttribute("EnemyLevel") :: number?) or 1
		return string.format("%s  <font size=\"%d\" color=\"#C8CCD6\">Lv %d</font>", name, size, level)
	end

	local function pick(root: BasePart): (Model?, Model?)
		local folder = Workspace:FindFirstChild("Enemigos")
		if not folder then
			return nil, nil
		end
		local cam = Workspace.CurrentCamera
		local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
		local best, bestScore, bossM, bossD = nil, math.huge, nil, BOSS_RANGE
		for _, m in folder:GetChildren() do
			local p = m:IsA("Model") and m.PrimaryPart
			if p and not m:GetAttribute("Dead") and m:GetAttribute("EnemyName") then
				local off = p.Position - root.Position
				local d = off.Magnitude
				if m:GetAttribute("Boss") and d < bossD then
					bossM, bossD = m, d
				elseif d < TARGET_RANGE then
					local flat = Vector3.new(off.X, 0, off.Z)
					local facing = if flat.Magnitude > 0.1 then flat.Unit:Dot(look) else 1
					if facing > 0.3 or d < 8 then
						local score = d - facing * 8
						if m == lastHitModel and os.clock() - lastHitAt < 4 then
							score -= 100 -- el último al que pegaste tiene preferencia
						end
						if score < bestScore then
							best, bestScore = m, score
						end
					end
				end
			end
		end
		return best, bossM
	end

	------------------------------------------------------------------
	-- Golpes seguidos (a la derecha) y rombos del combo (centro)
	------------------------------------------------------------------
	local hits = UI.new("Frame", {
		Name = "Golpes",
		Size = UDim2.fromOffset(200, 70),
		Position = UDim2.new(1, -40, 0.5, -20),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	local hitsScale = UI.new("UIScale", { Parent = hits })
	local hitsNumber = UI.label({
		Size = UDim2.new(1, 0, 0, 48),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextStrokeTransparency = 0.2,
		Font = UI.Fonts.Title,
		TextSize = 46,
		TextScaled = false,
		Parent = hits,
	}, {})
	UI.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255)),
		Parent = hitsNumber,
	})
	local hitsWord = UI.label({
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 46),
		Text = "HITS",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(140, 210, 255),
		TextStrokeTransparency = 0.3,
		Font = UI.Fonts.Title,
		Parent = hits,
	})
	local hitCount = 0
	local hitClock = -10

	local comboRow = UI.new("Frame", {
		Name = "Combo",
		Size = UDim2.fromOffset(120, 16),
		Position = UDim2.new(0.5, 0, 0.62, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	local gems: { TextLabel } = {}
	for i = 1, 4 do
		gems[i] = UI.label({
			Size = UDim2.fromOffset(14, 16),
			Text = "◆",
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.4,
			TextTransparency = 1,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			LayoutOrder = i,
			Parent = comboRow,
		})
	end
	local comboShownAt = -10
	local lastCombo = 0

	Remotes.DamagePopup.OnClientEvent:Connect(function(position, _amount, crit, onPlayer, attackerId)
		if onPlayer or attackerId ~= player.UserId then
			return
		end
		local now = os.clock()
		if now - hitClock > 2.2 then
			hitCount = 0
		end
		hitCount += 1
		hitClock = now
		-- recuerda a quién has pegado para la barra del objetivo
		if typeof(position) == "Vector3" then
			local folder = Workspace:FindFirstChild("Enemigos")
			local best, bestD = nil, 12
			for _, m in (if folder then folder:GetChildren() else {}) do
				local p = m:IsA("Model") and m.PrimaryPart
				if p then
					local d = (p.Position - position).Magnitude
					if d < bestD then
						best, bestD = m, d
					end
				end
			end
			if best then
				lastHitModel = best
				lastHitAt = now
			end
		end
		if hitCount >= 2 then
			hits.Visible = true
			hitsNumber.Text = tostring(hitCount)
			hitsScale.Scale = if crit then 1.45 else 1.25
			TweenService:Create(hitsScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			hitsWord.TextColor3 = if crit then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(140, 210, 255)
		end
	end)

	------------------------------------------------------------------
	-- Subir de nivel: destello dorado y anillo que se abre
	------------------------------------------------------------------
	local flash = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 220, 120),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = gui,
	})
	local lastLevel = player:GetAttribute("Level") or 1
	player:GetAttributeChangedSignal("Level"):Connect(function()
		local level = player:GetAttribute("Level") or 1
		if level <= lastLevel then
			lastLevel = level
			return
		end
		lastLevel = level
		UI.sound("Nivel")
		flash.BackgroundTransparency = 0.6
		TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		local ring = UI.new("Frame", {
			Size = UDim2.fromOffset(60, 60),
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = gui,
		}, {
			UI.new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			UI.stroke(Color3.fromRGB(255, 220, 120), 4),
		})
		local stroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke
		TweenService:Create(ring, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(700, 700) }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.9), { Transparency = 1 }):Play()
		local text = UI.label({
			Size = UDim2.fromOffset(600, 60),
			Position = UDim2.fromScale(0.5, 0.36),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Text = "LEVEL UP",
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.fromRGB(255, 235, 170),
			TextStrokeTransparency = 0.2,
			Font = UI.Fonts.Title,
			Parent = gui,
		})
		local sub = UI.label({
			Size = UDim2.fromOffset(400, 26),
			Position = UDim2.fromScale(0.5, 0.36),
			AnchorPoint = Vector2.new(0.5, -1.3),
			Text = "Nivel " .. level,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.3,
			Font = UI.Fonts.Bold,
			Parent = gui,
		})
		local s = UI.new("UIScale", { Scale = 1.8, Parent = text })
		TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(2.2, function()
			TweenService:Create(text, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			TweenService:Create(sub, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.5)
			text:Destroy()
			sub:Destroy()
			ring:Destroy()
		end)
	end)

	------------------------------------------------------------------
	-- Cada fotograma
	------------------------------------------------------------------
	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		-- golpes seguidos: se desvanecen al rato
		if hits.Visible and now - hitClock > 2.2 then
			hits.Visible = false
			hitCount = 0
		end
		-- rombos del combo
		local step, total = CharacterAnimator.LocalCombo()
		if step ~= lastCombo then
			lastCombo = step
			comboShownAt = now
		end
		local fade = math.clamp((now - comboShownAt - 0.9) / 0.4, 0, 1)
		for i, g in gems do
			g.Visible = i <= total and total > 1
			local on = i <= step
			g.TextColor3 = if on then (if step == total then Color3.fromRGB(255, 210, 90) else Color3.fromRGB(120, 210, 255)) else Color3.fromRGB(255, 255, 255)
			g.TextTransparency = if step > 0 then (if on then 0 else 0.6) + fade * 0.4 else 1
			g.TextStrokeTransparency = 0.4 + fade * 0.6
			if fade >= 1 then
				g.TextTransparency = 1
			end
		end

		-- objetivo y jefe (unas 10 veces por segundo)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			target.Visible = false
			boss.Visible = false
			return
		end
		local t, b = pick(root)
		if t ~= currentTarget then
			currentTarget = t
			if t then
				targetName.Text = nameText(t, 13)
				diamond.TextColor3 = if t:GetAttribute("Elite") then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(235, 60, 70)
				setTarget((t:GetAttribute("HpFrac") :: number?) or 1, true)
			end
		end
		target.Visible = t ~= nil
		if t then
			setTarget((t:GetAttribute("HpFrac") :: number?) or 1)
		end
		if b ~= currentBoss then
			currentBoss = b
			if b then
				bossName.Text = "☠ " .. nameText(b, 16)
				setBoss((b:GetAttribute("HpFrac") :: number?) or 1, true)
			end
		end
		boss.Visible = b ~= nil
		if b then
			setBoss((b:GetAttribute("HpFrac") :: number?) or 1)
		end
	end)
end

return CombatHud
