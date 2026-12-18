-- Remotes: crea los RemoteEvents que usan servidor y cliente.
-- El cliente los busca en ReplicatedStorage/Remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}
Remotes.Events = {} :: { [string]: RemoteEvent }

local NAMES = {
	"Notify", -- servidor -> cliente: mensaje en pantalla
	"OpenShop", -- servidor -> cliente: abrir tienda
	"Dialog", -- servidor -> cliente: diálogo de NPC
	"BuyItem", -- cliente -> servidor: comprar / equipar objeto
	"UsePotion", -- cliente -> servidor: beber poción
	"UseAbility", -- cliente -> servidor: habilidad especial
	"QuestAction", -- cliente -> servidor: aceptar / entregar misión
	"DamagePopup", -- servidor -> todos: número de daño flotante
	"BossWarning", -- servidor -> todos: aviso de ataque del jefe
	"CameraShake", -- servidor -> todos: temblor de cámara (posición, fuerza)
}

local folder = Instance.new("Folder")
folder.Name = "Remotes"

for _, name in NAMES do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	Remotes.Events[name] = remote
end

folder.Parent = ReplicatedStorage

-- Muestra un mensaje en la pantalla de un jugador
function Remotes.Send(player: Player, text: string, color: Color3?)
	Remotes.Events.Notify:FireClient(player, text, color)
end

return Remotes
