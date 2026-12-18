-- Effects: números de daño que flotan sobre los golpes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Effects = {}

local folder: Folder

local function popup(position: any, amount: any, crit: any, onPlayer: any)
	if typeof(position) ~= "Vector3" or type(amount) ~= "number" then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1)
	anchor.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Size = crit and UDim2.fromOffset(120, 50) or UDim2.fromOffset(90, 36)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 90
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextStrokeTransparency = 0.2
	label.Text = crit and (tostring(amount) .. "!") or tostring(amount)
	if onPlayer then
		label.TextColor3 = Color3.fromRGB(255, 80, 80)
		label.Text = "-" .. tostring(amount)
	elseif crit then
		label.TextColor3 = Color3.fromRGB(255, 220, 60)
	else
		label.TextColor3 = Color3.new(1, 1, 1)
	end
	label.Parent = gui

	local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = anchor.Position + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1, function()
		anchor:Destroy()
	end)
end

function Effects.Start()
	folder = Instance.new("Folder")
	folder.Name = "EfectosLocales"
	folder.Parent = workspace
	Remotes.DamagePopup.OnClientEvent:Connect(popup)
end

return Effects
