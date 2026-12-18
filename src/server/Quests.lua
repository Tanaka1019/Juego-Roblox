-- Quests: misiones de la Capitana Elara (aceptar, progreso, entregar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Quests = {}

local SPEAKER = "Capitana Elara"
local npcPart: BasePart? = nil

local function nearNpc(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not npcPart then
		return false
	end
	return (root.Position - npcPart.Position).Magnitude <= 20
end

local function isComplete(data, quest): boolean
	return data.QuestAccepted and data.QuestProgress >= quest.Count
end

local function sendDialog(player: Player, text: string, action: string?, actionText: string?)
	Remotes.Events.Dialog:FireClient(player, {
		Speaker = SPEAKER,
		Text = text,
		Action = action,
		ActionText = actionText,
	})
end

function Quests.Talk(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local quest = Config.GetQuest(data.QuestIndex)
	local enemyName = Config.Enemies[quest.Target].Name

	if not data.QuestAccepted then
		local intro = quest.Intro
			or string.format("Ya eres un héroe de Villa Aurora. ¿Otra cacería? Derrota %d × %s.", quest.Count, enemyName)
		sendDialog(
			player,
			string.format("%s\n\nRecompensa: %d XP y %d de oro.", intro, quest.XP, quest.Gold),
			"accept",
			"Aceptar misión"
		)
	elseif isComplete(data, quest) then
		sendDialog(player, "¡Lo has conseguido! Toma tu recompensa, te la has ganado.", "turnin", "Entregar misión")
	else
		sendDialog(
			player,
			string.format(
				"Sigue así. Te faltan %d × %s (%d/%d).",
				quest.Count - data.QuestProgress,
				enemyName,
				data.QuestProgress,
				quest.Count
			)
		)
	end
end

local function onAction(player: Player, action: any)
	if type(action) ~= "string" or not nearNpc(player) then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local quest = Config.GetQuest(data.QuestIndex)

	if action == "accept" and not data.QuestAccepted then
		data.QuestAccepted = true
		data.QuestProgress = 0
		PlayerData.Sync(player)
		Remotes.Send(player, "Misión aceptada: " .. quest.Name, Color3.fromRGB(120, 200, 255))
	elseif action == "turnin" and isComplete(data, quest) then
		data.QuestAccepted = false
		data.QuestProgress = 0
		data.QuestIndex += 1
		PlayerData.Sync(player)
		Remotes.Send(player, "¡Misión completada: " .. quest.Name .. "!", Color3.fromRGB(120, 255, 150))
		PlayerData.AddGold(player, quest.Gold)
		PlayerData.AddXP(player, quest.XP)
		if data.QuestIndex == #Config.Quests + 1 then
			Remotes.Send(player, "¡Has salvado Villa Aurora! Ahora hay cacerías que se repiten.", Color3.fromRGB(255, 200, 80))
		end
	end
end

-- Llamado por Enemies cuando un jugador ayuda a matar a un enemigo
function Quests.OnKill(player: Player, kind: string)
	local data = PlayerData.Get(player)
	if not data or not data.QuestAccepted then
		return
	end
	local quest = Config.GetQuest(data.QuestIndex)
	if quest.Target ~= kind or data.QuestProgress >= quest.Count then
		return
	end
	data.QuestProgress += 1
	PlayerData.Sync(player)
	if data.QuestProgress >= quest.Count then
		Remotes.Send(player, "¡Objetivo cumplido! Vuelve con la Capitana Elara.", Color3.fromRGB(120, 255, 150))
	end
end

function Quests.Start(prompt: ProximityPrompt)
	npcPart = prompt.Parent :: BasePart
	prompt.Triggered:Connect(Quests.Talk)
	Remotes.Events.QuestAction.OnServerEvent:Connect(onAction)
end

return Quests
