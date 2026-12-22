// node herramientas/subir_mallas.js MallaKatana "Katana Getsuei" -> upl.json: código para execute_luau (MCP de Studio)
// que sube las piezas de esa malla a Roblox y devuelve sus ids en JSON (ONLY=<pieza> sube solo una).
// Necesita el permiso asset:write («Publicar y administrar recursos») de la experiencia abierta.
const fs = require('fs');
const dir = 'C:/Users/ivanl/Juego-Roblox/src/shared/';
const mod = process.argv[2], label = process.argv[3];
const files = fs.readdirSync(dir).filter(f => f === 'Malla.lua' || f === 'MallaIds.lua' || f === mod + '.lua' || f.startsWith(mod + '_'));
let code = `local f = Instance.new('Folder') f.Name = 'TmpMallas' f.Parent = game.ServerStorage\n`;
for (const fl of files) code += `do local m = Instance.new('ModuleScript') m.Name = ${JSON.stringify(fl.replace('.lua',''))} m.Source = ${JSON.stringify(fs.readFileSync(dir + fl, 'utf8'))} m.Parent = f end\n`;
code += `local HttpService = game:GetService('HttpService')
local AS = game:GetService('AssetService')
local out = {}
local ok, err = pcall(function()
	local Malla = require(f.Malla)
	local only = ${JSON.stringify(process.env.ONLY || '')}
	for name, e in Malla.Editables(f[${JSON.stringify(mod)}]) do
		if only ~= '' and name ~= only then e.mesh:Destroy() continue end
		local res, id = AS:CreateAssetAsync(e.mesh, Enum.AssetType.Mesh, { Name = ${JSON.stringify(label)} .. ' - ' .. name, Description = 'Malla hecha en Blender para Juego-Roblox' })
		out[name] = { res = tostring(res), id = id, nt = e.nt, nv = e.nv }
		e.mesh:Destroy()
	end
end)
f:Destroy()
return ok and HttpService:JSONEncode(out) or ('ERROR: ' .. tostring(err) .. ' ' .. HttpService:JSONEncode(out))`;
fs.writeFileSync('upl.json', JSON.stringify({ code, datamodel_type: 'Edit', timeout: 580 }));
