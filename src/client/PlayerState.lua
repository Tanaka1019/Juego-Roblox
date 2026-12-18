-- PlayerState: lee los datos que el servidor guarda en los Attributes
-- del jugador (mochila, equipo, oficios...) ya convertidos en tablas.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local PlayerState = {}

local cache: { [string]: any } = {}

local function decode(name: string): any
	local raw = player:GetAttribute(name)
	if type(raw) ~= "string" then
		return {}
	end
	if cache[name] and cache[name].Raw == raw then
		return cache[name].Value
	end
	local ok, value = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	value = ok and value or {}
	cache[name] = { Raw = raw, Value = value }
	return value
end

function PlayerState.Inventory(): { [string]: number }
	return decode("Inventory")
end

function PlayerState.Equipped(): { [string]: string }
	return decode("Equipped")
end

function PlayerState.Upgrades(): { [string]: number }
	return decode("Upgrades")
end

function PlayerState.Skills(): { [string]: number }
	return decode("Skills")
end

function PlayerState.Buffs(): { [string]: any }
	return decode("Buffs")
end

function PlayerState.Stats(): { [string]: number }
	return decode("Stats")
end

-- Cualquier atributo guardado como JSON (Achievements, Counters...)
function PlayerState.Decode(name: string): { [string]: any }
	return decode(name)
end

function PlayerState.Count(id: string): number
	return PlayerState.Inventory()[id] or 0
end

-- Llama a fn cuando cambie cualquiera de estos atributos
function PlayerState.OnChange(names: { string }, fn: () -> ())
	for _, name in names do
		player:GetAttributeChangedSignal(name):Connect(fn)
	end
end

return PlayerState
