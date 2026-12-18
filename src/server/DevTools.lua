-- DevTools (servidor): solo en Roblox Studio. Reenvía los errores y avisos del
-- servidor a los clientes para verlos en pantalla mientras se prueba el juego.
-- En un servidor publicado no hace nada.

local RunService = game:GetService("RunService")
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevTools = {}

function DevTools.Start()
	if not RunService:IsStudio() then
		return
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "DevLog"
	remote.Parent = ReplicatedStorage
	local history = {}
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
			local entry = { "[S] " .. message, kind == Enum.MessageType.MessageError }
			table.insert(history, entry)
			if #history > 30 then
				table.remove(history, 1)
			end
			remote:FireAllClients(entry[1], entry[2])
		end
	end)
	game:GetService("Players").PlayerAdded:Connect(function(player)
		for _, entry in history do
			remote:FireClient(player, entry[1], entry[2])
		end
	end)
end

return DevTools
