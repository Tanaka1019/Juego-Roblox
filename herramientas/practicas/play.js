// node play.js -> client code: R6 rig with sword, plays the combo with trail, hitstop and impact
const fs = require('fs');
const src = fs.readFileSync(__dirname + '/combo.lua', 'utf8');
const code = `
local ms = Instance.new('ModuleScript') ms.Source = ${JSON.stringify(src)}
local C = require(ms)
local RS = game:GetService('RunService')
for _, n in {'DummyA','Suelo','FX'} do local o = workspace:FindFirstChild(n) if o then o:Destroy() end end
local fx = Instance.new('Folder') fx.Name = 'FX' fx.Parent = workspace
local floor = Instance.new('Part') floor.Name = 'Suelo' floor.Anchored = true floor.Size = Vector3.new(60, 1, 60)
floor.CFrame = CFrame.new(0, 49.5, 220) floor.Material = Enum.Material.Slate floor.Color = Color3.fromRGB(70, 74, 82) floor.Parent = workspace
local rig = game.ReplicatedStorage:WaitForChild('DummyTpl'):Clone() rig.Name = 'DummyA' rig.Parent = workspace
rig:PivotTo(CFrame.new(0, 53, 220)) rig.HumanoidRootPart.Anchored = true
local sw = rig:FindFirstChild('Espada') local h = sw.PrimaryPart
-- extremos de la hoja en el espacio de la empuñadura
local top = 0
for _, p in sw:GetDescendants() do if p:IsA('BasePart') then local y = (h.CFrame:PointToObjectSpace(p.Position)).Y + p.Size.Y / 2 if y > top then top = y end end end
local a0 = Instance.new('Attachment') a0.Position = Vector3.new(0, top * 0.5, 0) a0.Parent = h
local a1 = Instance.new('Attachment') a1.Position = Vector3.new(0, top * 0.98, 0) a1.Parent = h
local tr0 = Instance.new('Trail') tr0.Attachment0 = a0 tr0.Attachment1 = a1 tr0.Lifetime = 0.14 tr0.MinLength = 0
tr0.LightEmission = 1 tr0.FaceCamera = false tr0.WidthScale = NumberSequence.new(1, 0.2)
tr0.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(90, 170, 255))
tr0.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) })
tr0.Enabled = false tr0.Parent = h
local kfs = C.Build()
local id = game:GetService('KeyframeSequenceProvider'):RegisterKeyframeSequence(kfs)
local anim = Instance.new('Animation') anim.AnimationId = id
local animator = rig.Humanoid:FindFirstChildOfClass('Animator') or Instance.new('Animator', rig.Humanoid)
local track = animator:LoadAnimation(anim)
local cam = workspace.CurrentCamera cam.CameraType = Enum.CameraType.Scriptable
local camBase = CFrame.lookAt(Vector3.new(-8, 55, 210), Vector3.new(0, 52, 220)) cam.CFrame = camBase cam.FieldOfView = 50
local shake = 0
RS.RenderStepped:Connect(function(dt)
	shake = math.max(0, shake - dt * 6)
	local s = shake * shake
	cam.CFrame = camBase * CFrame.new(math.noise(os.clock() * 40, 1) * s, math.noise(os.clock() * 40, 2) * s, 0)
end)
local function impact(strength)
	-- hitstop: casi congelar la pista un instante
	track:AdjustSpeed(0.03) task.delay(0.07 * strength, function() track:AdjustSpeed(1) end)
	shake = 0.35 * strength
	local pos = h.CFrame * Vector3.new(0, top * 0.8, 0)
	local att = Instance.new('Part') att.Anchored = true att.CanCollide = false att.Transparency = 1 att.Size = Vector3.one att.Position = pos att.Parent = fx
	local em = Instance.new('ParticleEmitter') em.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
	em.Rate = 0 em.Speed = NumberRange.new(18, 34) em.SpreadAngle = Vector2.new(180, 180) em.Lifetime = NumberRange.new(0.15, 0.3)
	em.Drag = 6 em.LightEmission = 1 em.Size = NumberSequence.new(0.35, 0) em.Color = ColorSequence.new(Color3.fromRGB(200, 230, 255))
	em.Orientation = Enum.ParticleOrientation.VelocityParallel em.Squash = NumberSequence.new(-1.5) em.Parent = att em:Emit(math.floor(20 * strength))
	local ring = Instance.new('Part') ring.Shape = Enum.PartType.Cylinder ring.Anchored = true ring.CanCollide = false ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(170, 215, 255) ring.Size = Vector3.new(0.05, 0.4, 0.4) ring.Transparency = 0.5 ring.CFrame = CFrame.lookAt(pos, cam.CFrame.Position) * CFrame.Angles(0, math.pi / 2, 0) ring.Parent = fx
	local flash = Instance.new('Part') flash.Shape = Enum.PartType.Ball flash.Anchored = true flash.CanCollide = false flash.Material = Enum.Material.Neon
	flash.Color = Color3.new(1, 1, 1) flash.Size = Vector3.one * 0.3 flash.Position = pos flash.Parent = fx
	local TS = game:GetService('TweenService')
	TS:Create(ring, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, 3 * strength, 3 * strength), Transparency = 1 }):Play()
	TS:Create(flash, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 0.8 * strength, Transparency = 1 }):Play()
	local light = Instance.new('PointLight') light.Range = 8 light.Brightness = 1.5 light.Color = Color3.fromRGB(170, 215, 255) light.Parent = flash
	game:GetService('Debris'):AddItem(att, 1) game:GetService('Debris'):AddItem(ring, 0.3) game:GetService('Debris'):AddItem(flash, 0.2)
end
for i = 1, 3 do
	track:GetMarkerReachedSignal('Estela' .. i):Connect(function() tr0.Enabled = true end)
	track:GetMarkerReachedSignal('FinEstela' .. i):Connect(function() tr0.Enabled = false end)
	track:GetMarkerReachedSignal('Golpe' .. i):Connect(function() impact(i == 3 and 1.6 or 1) end)
end
task.spawn(function() for i = 1, 4 do track:Play(0.15) task.wait(track.Length + 0.8) end end)
return 'top=' .. top`;
fs.writeFileSync(__dirname + '/play.json', JSON.stringify({ code, datamodel_type: 'Client' }));
