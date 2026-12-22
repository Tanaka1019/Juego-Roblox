// node sheet_poses.js "pose1,pose2,..."  -> json que clona el Dummy en cada pose (Edit) en fila
const fs = require('fs');
const src = fs.readFileSync(__dirname + '/combo.lua', 'utf8');
const poses = process.argv[2].split(',');
const code = `
local ms = game.ServerStorage:FindFirstChild('Combo') or Instance.new('ModuleScript') ms.Name = 'Combo' ms.Source = ${JSON.stringify(src)} ms.Parent = game.ServerStorage
local C = require(ms:Clone())
local f = workspace:FindFirstChild('Poses') if f then f:Destroy() end
f = Instance.new('Folder') f.Name = 'Poses' f.Parent = workspace
local base = workspace:FindFirstChild("Dummy") or game.ServerStorage.Dummy
local bc = base:FindFirstChildOfClass('BodyColors') if bc then bc:Destroy() end
for _, p in base:GetChildren() do if p:IsA('BasePart') then p.Color = p.Name == 'Torso' and Color3.fromRGB(60,90,160) or (p.Name:find('Leg') and Color3.fromRGB(40,40,50) or Color3.fromRGB(230,190,150)) end end
local names = {${poses.map(p=>JSON.stringify(p)).join(",")}}
for i, n in names do
  local r = base:Clone() r.Parent = f r.Name = n
  r:PivotTo(CFrame.new((i - (#names+1)/2) * 6, 53, 220))
  for jn, v in C.P[n] do local m = r:FindFirstChild(jn, true) if m then m.C0 = m.C0 * C.jointCF(jn, v) end end
end
base.Parent = game.ServerStorage
return 'ok'`;
fs.writeFileSync(__dirname + '/sheet.json', JSON.stringify({ code, datamodel_type: 'Edit' }));
