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
	"ItemGained", -- servidor -> cliente: has conseguido un objeto
	"EquipItem", -- cliente -> servidor: equipar / quitar objeto
	"UseItem", -- cliente -> servidor: comer / beber
	"SellItem", -- cliente -> servidor: vender a Bruno
	"OpenStation", -- servidor -> cliente: abrir forja / cocina / alquimia
	"Craft", -- cliente -> servidor: fabricar receta
	"Upgrade", -- cliente -> servidor: mejorar equipo en la forja
	"Dodge", -- cliente -> servidor: esquiva
	"Projectile", -- servidor -> todos: flecha u orbe visual
	"FishBite", -- servidor -> cliente: ¡pica un pez!
	"FishReel", -- cliente -> servidor: tirar de la caña
	"GatherFX", -- servidor -> todos: efecto al recolectar
	"PetHatched", -- servidor -> cliente: ha salido una mascota del huevo
	"Achievement", -- servidor -> cliente: logro conseguido
	"SetTitle", -- cliente -> servidor: elegir título
	"DailyReward", -- servidor -> cliente: recompensa diaria
	"WorldEvent", -- servidor -> todos: cartel de evento (título, subtítulo)
	"Party", -- cliente -> servidor: invitar, aceptar, salir, expulsar
	"PartyUpdate", -- servidor -> cliente: miembros del grupo / invitación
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
