--!strict
-- Malla: reconstruye en el juego los modelos hechos en Blender (herramientas/blender) con
-- EditableMesh, sin subir nada a Roblox. Cada pieza es una MeshPart con su material.
--
--   Malla.Model(modulo, nombre)   Model con todas las piezas, en las coordenadas de Blender
--                                 (pasadas a Roblox: Y arriba). `modulo` es el ModuleScript
--                                 Malla<Nombre> (sus datos van en Malla<Nombre>_1.._N).
--
-- Formato de cada pieza (en un buffer base64): posiciones uint16 cuantizadas en la caja
-- min..max, un índice de paleta uint8 por vértice y triángulos uint16. Las normales las calcula
-- Roblox; las aristas vivas ya vienen con vértices separados.

local AssetService = game:GetService("AssetService")

local Malla = {}

local Ids: { [string]: { id: number, nt: number, nv: number } } = require(script.Parent.MallaIds) :: any

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local decodeMap: { [number]: number } = {}
for i = 1, #B64 do
	decodeMap[string.byte(B64, i)] = i - 1
end

local function decode64(s: string): buffer
	local n = #s
	local pad = 0
	if string.sub(s, -2) == "==" then
		pad = 2
	elseif string.sub(s, -1) == "=" then
		pad = 1
	end
	local out = buffer.create(n // 4 * 3 - pad)
	local size = buffer.len(out)
	local o = 0
	for i = 1, n, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local v = bit32.lshift(decodeMap[a], 18)
			+ bit32.lshift(decodeMap[b], 12)
			+ bit32.lshift(decodeMap[c] or 0, 6)
			+ (decodeMap[d] or 0)
		buffer.writeu8(out, o, bit32.rshift(v, 16))
		if o + 1 < size then
			buffer.writeu8(out, o + 1, bit32.band(bit32.rshift(v, 8), 255))
		end
		if o + 2 < size then
			buffer.writeu8(out, o + 2, bit32.band(v, 255))
		end
		o += 3
	end
	return out
end

local loaded: { [Instance]: { data: any, buf: buffer } } = {}
local parts: { [any]: MeshPart } = {}

local function load(module: ModuleScript)
	local entry = loaded[module]
	if entry then
		return entry
	end
	local data = (require :: any)(module)
	local chunks = {}
	local parent = module.Parent :: Instance
	for _, name in data.datos do
		table.insert(chunks, (require :: any)(parent:FindFirstChild(name)))
	end
	entry = { data = data, buf = decode64(table.concat(chunks)) }
	loaded[module] = entry
	return entry
end

local function pieceCenter(piece: any): Vector3
	local lo = Vector3.new(piece.min[1], piece.min[2], piece.min[3])
	local hi = Vector3.new(piece.max[1], piece.max[2], piece.max[3])
	return (lo + hi) / 2
end

-- EditableMesh de una pieza, centrada en su caja.
local function buildEditable(piece: any, buf: buffer): EditableMesh
	local nv, nt, ofs = piece.nv, piece.nt, piece.ofs
	local lo = Vector3.new(piece.min[1], piece.min[2], piece.min[3])
	local hi = Vector3.new(piece.max[1], piece.max[2], piece.max[3])
	local span = (hi - lo) / 65535
	local center = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local colorIds = {}
	for i, c in piece.paleta do
		colorIds[i - 1] = em:AddColor(Color3.new(c[1], c[2], c[3]), 1)
	end
	local vids = table.create(nv)
	local cids = table.create(nv)
	local cofs = ofs + nv * 6
	for i = 0, nv - 1 do
		local p = ofs + i * 6
		local q = Vector3.new(buffer.readu16(buf, p), buffer.readu16(buf, p + 2), buffer.readu16(buf, p + 4))
		vids[i + 1] = em:AddVertex(lo + q * span - center)
		cids[i + 1] = colorIds[buffer.readu8(buf, cofs + i)]
	end
	local tofs = cofs + nv
	for t = 0, nt - 1 do
		local p = tofs + t * 6
		local a = buffer.readu16(buf, p) + 1
		local b = buffer.readu16(buf, p + 2) + 1
		local c = buffer.readu16(buf, p + 4) + 1
		local ok, f = pcall(em.AddTriangle, em, vids[a], vids[b], vids[c])
		if ok then
			em:SetFaceColors(f, { cids[a], cids[b], cids[c] })
		end
	end
	return em
end

-- Malla ya subida a Roblox (MallaIds.lua) para esta pieza, si sigue siendo la misma.
local function uploadedId(module: ModuleScript, piece: any): number?
	local entry = Ids[module.Name .. "/" .. piece.nombre]
	if entry and entry.nt == piece.nt and entry.nv == piece.nv then
		return entry.id
	end
	return nil
end

local function buildPart(module: ModuleScript, piece: any, buf: buffer): MeshPart
	local id = uploadedId(module, piece)
	local content = if id then Content.fromAssetId(id) else Content.fromObject(buildEditable(piece, buf))
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Name = piece.nombre
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Material = (Enum.Material :: any)[piece.material]
	local c = piece.color
	part.Color = Color3.new(c[1], c[2], c[3])
	part.Reflectance = piece.reflejo or 0
	part.Transparency = piece.transparencia or 0
	if piece.material == "Neon" or (piece.transparencia or 0) > 0 then
		part.CastShadow = false
	end
	part.CFrame = CFrame.new(pieceCenter(piece))
	return part
end

function Malla.Model(module: ModuleScript, name: string): Model
	local entry = load(module)
	local model = Instance.new("Model")
	model.Name = name
	for _, piece in entry.data.piezas do
		local p = parts[piece]
		if not p then
			p = buildPart(module, piece, entry.buf)
			parts[piece] = p
		end
		p:Clone().Parent = model
	end
	return model
end

-- Si este lado (cliente o servidor) puede crear mallas. En un sitio sin publicar el cliente no
-- puede (CreateEditableMesh devuelve nil); las mallas ya subidas a Roblox sí se cargan.
local editable: boolean? = nil
local function canEdit(): boolean
	if editable == nil then
		local ok, em = pcall(function()
			return AssetService:CreateEditableMesh()
		end)
		editable = ok and em ~= nil
		if ok and em then
			em:Destroy()
		end
	end
	return editable :: boolean
end

-- Si se puede construir el modelo aquí: o todas sus piezas están subidas o se pueden crear.
function Malla.Disponible(module: ModuleScript): boolean
	if canEdit() then
		return true
	end
	for _, piece in load(module).data.piezas do
		if not uploadedId(module, piece) then
			return false
		end
	end
	return true
end

-- Para subir las piezas a Roblox (herramientas/subir_mallas.lua): la EditableMesh de cada una.
function Malla.Editables(module: ModuleScript): { [string]: { mesh: EditableMesh, nt: number, nv: number } }
	local entry = load(module)
	local out = {}
	for _, piece in entry.data.piezas do
		out[piece.nombre] = { mesh = buildEditable(piece, entry.buf), nt = piece.nt, nv = piece.nv }
	end
	return out
end

-- Datos extra del modelo (lo que el script de Blender exporta además de las piezas).
function Malla.Datos(module: ModuleScript): any
	return load(module).data
end

return Malla
