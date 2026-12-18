-- Achievements: logros, títulos, cartel sobre la cabeza y recompensa diaria.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Achievements = {}

local function counterValue(data: any, counter: string): number
	if counter == "Nivel" then
		return data.Level
	end
	return data.Counters[counter] or 0
end

----------------------------------------------------------------------
-- Cartel sobre la cabeza: nombre, nivel y título
----------------------------------------------------------------------
function Achievements.UpdateNameplate(player: Player)
	local data = PlayerData.Get(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local gui = head:FindFirstChild("Cartel") :: BillboardGui?
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "Cartel"
		g.Size = UDim2.fromOffset(220, 54)
		g.StudsOffset = Vector3.new(0, 2.6, 0)
		g.MaxDistance = 90
		g.LightInfluence = 0
		local title = Instance.new("TextLabel")
		title.Name = "Titulo"
		title.Size = UDim2.new(1, 0, 0, 18)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.Fondamento
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(244, 204, 112)
		title.TextStrokeTransparency = 0.3
		title.Parent = g
		local name = Instance.new("TextLabel")
		name.Name = "Nombre"
		name.Size = UDim2.new(1, 0, 0, 26)
		name.Position = UDim2.fromOffset(0, 18)
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.Merriweather
		name.TextScaled = true
		name.TextColor3 = Color3.fromRGB(255, 250, 235)
		name.TextStrokeTransparency = 0.2
		name.Parent = g
		g.Parent = head
		gui = g
	end
	local g = gui :: BillboardGui
	local titleLabel = g:FindFirstChild("Titulo") :: TextLabel
	local nameLabel = g:FindFirstChild("Nombre") :: TextLabel
	titleLabel.Text = data.Title ~= "" and ("« " .. data.Title .. " »") or ""
	nameLabel.Text = string.format("%s  ·  Nv %d", player.DisplayName, data.Level)
end

----------------------------------------------------------------------
-- Logros
----------------------------------------------------------------------
local function unlock(player: Player, data: any, ach: any)
	data.Achievements[ach.Id] = true
	if ach.Gold then
		data.Gold += ach.Gold
	end
	if ach.Item then
		PlayerData.AddItem(player, ach.Item, 1)
	end
	Remotes.Events.Achievement:FireClient(player, ach.Id)
	Remotes.Send(player, string.format("🏆 Logro: %s — nuevo título «%s» (elígelo en la mochila)", ach.Name, ach.Title), Color3.fromRGB(255, 215, 90))
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.Send(other, string.format("🏆 %s ha conseguido el logro «%s»", player.DisplayName, ach.Name), Color3.fromRGB(230, 200, 120))
		end
	end
end

function Achievements.Check(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local any = false
	for _, ach in Config.Achievements do
		if not data.Achievements[ach.Id] and counterValue(data, ach.Counter) >= ach.Goal then
			unlock(player, data, ach)
			any = true
		end
	end
	if any then
		PlayerData.Sync(player)
	end
end

-- Suma a un contador (Kills, Jefes, Fabricados, Peces...) y mira si hay logro nuevo
function Achievements.Add(player: Player, counter: string, amount: number?)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.Counters[counter] = (data.Counters[counter] or 0) + (amount or 1)
	player:SetAttribute("Counters", game:GetService("HttpService"):JSONEncode(data.Counters))
	Achievements.Check(player)
end

local function setTitle(player: Player, achId: any)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	if achId == "" then
		data.Title = ""
	else
		for _, ach in Config.Achievements do
			if ach.Id == achId and data.Achievements[ach.Id] then
				data.Title = ach.Title
			end
		end
	end
	PlayerData.Sync(player)
	Achievements.UpdateNameplate(player)
end

----------------------------------------------------------------------
-- Recompensa diaria
----------------------------------------------------------------------
local function daily(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local today = math.floor(os.time() / 86400)
	if data.Daily.Last == today then
		return
	end
	if data.Daily.Last == today - 1 then
		data.Daily.Streak += 1
	else
		data.Daily.Streak = 1
	end
	data.Daily.Last = today
	local index = (data.Daily.Streak - 1) % #Config.DailyRewards + 1
	local reward = Config.DailyRewards[index]
	data.Gold += reward.Gold
	local text = string.format("+%d de oro", reward.Gold)
	if reward.Item then
		PlayerData.AddItem(player, reward.Item, reward.Amount or 1, false)
		local item = Items.Get(reward.Item)
		if item then
			text ..= string.format("  ·  %s %s ×%d", item.Icon, item.Name, reward.Amount or 1)
		end
	end
	PlayerData.Sync(player)
	task.delay(4, function()
		if player.Parent then
			Remotes.Events.DailyReward:FireClient(player, data.Daily.Streak, text)
		end
	end)
	Achievements.Add(player, "Dias")
end

function Achievements.Start()
	Remotes.Events.SetTitle.OnServerEvent:Connect(setTitle)
	PlayerData.Changed:Connect(function(player, what)
		if what == "LevelUp" then
			Achievements.Check(player)
			Achievements.UpdateNameplate(player)
		end
	end)
	PlayerData.Loaded:Connect(function(player)
		daily(player)
		Achievements.Check(player)
	end)
	for _, player in Players:GetPlayers() do
		if PlayerData.Get(player) then
			task.spawn(daily, player)
		end
	end
end

return Achievements
