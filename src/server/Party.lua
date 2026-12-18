-- Party: grupos de amigos. Se invita desde la ventana de grupo (tecla G).
-- Los del grupo que estén cerca comparten experiencia, oro, botín y
-- el progreso de las misiones, y ganan un poco más de experiencia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Achievements = require(script.Parent.Achievements)

local Party = {}

type Group = { Leader: Player, Members: { Player } }

local groups: { [Player]: Group } = {} -- jugador -> su grupo
local invites: { [Player]: { [Player]: number } } = {} -- invitado -> { quien invita = hora }
local lastInvite: { [Player]: number } = {}

local function broadcast(group: Group?)
	if not group then
		return
	end
	local ids = {}
	for _, m in group.Members do
		table.insert(ids, m.UserId)
	end
	for _, m in group.Members do
		Remotes.Events.PartyUpdate:FireClient(m, "members", ids, group.Leader.UserId)
	end
end

local function leave(player: Player)
	local group = groups[player]
	if not group then
		return
	end
	groups[player] = nil
	local i = table.find(group.Members, player)
	if i then
		table.remove(group.Members, i)
	end
	Remotes.Events.PartyUpdate:FireClient(player, "members", {}, 0)
	if #group.Members <= 1 then
		-- un grupo de uno no es un grupo
		for _, m in group.Members do
			groups[m] = nil
			Remotes.Events.PartyUpdate:FireClient(m, "members", {}, 0)
			Remotes.Send(m, "El grupo se ha deshecho.", Color3.fromRGB(200, 200, 200))
		end
		return
	end
	if group.Leader == player then
		group.Leader = group.Members[1]
	end
	for _, m in group.Members do
		Remotes.Send(m, player.DisplayName .. " ha salido del grupo.", Color3.fromRGB(200, 200, 200))
	end
	broadcast(group)
end

local function invite(player: Player, target: Player)
	if target == player or not target.Parent then
		return
	end
	local now = os.clock()
	if now - (lastInvite[player] or 0) < 1 then
		return
	end
	lastInvite[player] = now
	local group = groups[player]
	if group and #group.Members >= Config.Party.MaxSize then
		Remotes.Send(player, "Tu grupo está lleno.", Color3.fromRGB(255, 150, 150))
		return
	end
	if groups[target] and groups[target] == group then
		return
	end
	if groups[target] then
		Remotes.Send(player, target.DisplayName .. " ya está en otro grupo.", Color3.fromRGB(255, 150, 150))
		return
	end
	invites[target] = invites[target] or {}
	invites[target][player] = now
	Remotes.Events.PartyUpdate:FireClient(target, "invite", player.UserId, player.DisplayName)
	Remotes.Send(player, "Invitación enviada a " .. target.DisplayName .. ".", Color3.fromRGB(170, 230, 255))
end

local function accept(player: Player, from: Player)
	local pending = invites[player]
	if not pending or not pending[from] or os.clock() - pending[from] > 60 or not from.Parent then
		Remotes.Send(player, "Esa invitación ya no es válida.", Color3.fromRGB(255, 150, 150))
		return
	end
	invites[player] = nil
	if groups[player] then
		leave(player)
	end
	local group = groups[from]
	if not group then
		group = { Leader = from, Members = { from } }
		groups[from] = group
		Achievements.Add(from, "Grupos")
	end
	if #group.Members >= Config.Party.MaxSize then
		Remotes.Send(player, "Ese grupo está lleno.", Color3.fromRGB(255, 150, 150))
		return
	end
	table.insert(group.Members, player)
	groups[player] = group
	Achievements.Add(player, "Grupos")
	for _, m in group.Members do
		Remotes.Send(m, "🤝 " .. player.DisplayName .. " se ha unido al grupo.", Color3.fromRGB(150, 255, 170))
	end
	broadcast(group)
end

local function onAction(player: Player, action: any, userId: any)
	if action == "leave" then
		leave(player)
		return
	end
	if type(userId) ~= "number" then
		return
	end
	local target = Players:GetPlayerByUserId(userId)
	if not target then
		return
	end
	if action == "invite" then
		invite(player, target)
	elseif action == "accept" then
		accept(player, target)
	elseif action == "decline" then
		if invites[player] then
			invites[player][target] = nil
		end
		Remotes.Send(target, player.DisplayName .. " ha rechazado la invitación.", Color3.fromRGB(200, 200, 200))
	elseif action == "kick" then
		local group = groups[player]
		if group and group.Leader == player and groups[target] == group then
			Remotes.Send(target, "Te han sacado del grupo.", Color3.fromRGB(255, 170, 150))
			leave(target)
		end
	end
end

-- Compañeros de grupo de `player` (sin contarle) cerca de `position`
function Party.Nearby(player: Player, position: Vector3): { Player }
	local group = groups[player]
	local result = {}
	if not group then
		return result
	end
	for _, m in group.Members do
		if m ~= player then
			local character = m.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and (root.Position - position).Magnitude <= Config.Party.ShareRange then
				table.insert(result, m)
			end
		end
	end
	return result
end

function Party.Start()
	Remotes.Events.Party.OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		invites[player] = nil
		lastInvite[player] = nil
		for _, list in invites do
			list[player] = nil
		end
	end)
end

return Party
