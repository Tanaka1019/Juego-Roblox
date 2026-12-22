# Convierte un GLB (mallas + textura base color) en código Luau que lo monta en Studio (modo Edit)
# con EditableMesh + EditableImage, para revisar modelos sin subirlos.
# python glb2luau.py modelo.glb salida.json "NombreModelo" x y z
import base64, io, json, struct, sys
from PIL import Image

src, out, name = sys.argv[1], sys.argv[2], sys.argv[3]
px, py, pz = (float(v) for v in sys.argv[4:7])
data = open(src, "rb").read()
magic, ver, length = struct.unpack_from("<4sII", data, 0)
off = 12
js = None
binc = None
while off < length:
    clen, ctype = struct.unpack_from("<I4s", data, off)
    chunk = data[off + 8: off + 8 + clen]
    if ctype == b"JSON":
        js = json.loads(chunk)
    elif ctype == b"BIN\x00":
        binc = chunk
    off += 8 + clen

COMP = {5126: ("f", 4), 5123: ("H", 2), 5125: ("I", 4), 5121: ("B", 1)}
NUM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def acc(i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    fmt, size = COMP[a["componentType"]]
    n = NUM[a["type"]]
    stride = bv.get("byteStride", size * n)
    base = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return [struct.unpack_from("<" + fmt * n, binc, base + k * stride) for k in range(a["count"])]


def image_rgba(img_index):
    im = js["images"][img_index]
    bv = js["bufferViews"][im["bufferView"]]
    raw = binc[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
    pil = Image.open(io.BytesIO(raw)).convert("RGBA")
    return pil


# nodos con malla y su transformación (solo traslación/escala/rotación simples de nivel superior)
pieces = []
for node in js["nodes"]:
    if "mesh" not in node:
        continue
    t = node.get("translation", [0, 0, 0])
    sc = node.get("scale", [1, 1, 1])
    mesh = js["meshes"][node["mesh"]]
    for prim in mesh["primitives"]:
        pos = acc(prim["attributes"]["POSITION"])
        uv = acc(prim["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in prim["attributes"] else None
        nor = acc(prim["attributes"]["NORMAL"]) if "NORMAL" in prim["attributes"] else None
        idx = [i[0] for i in acc(prim["indices"])]
        img_b64 = None
        w = h = 0
        mat = js["materials"][prim["material"]] if "material" in prim else {}
        bct = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if bct is not None:
            tex = js["textures"][bct["index"]]
            pil = image_rgba(tex["source"])
            w, h = pil.size
            img_b64 = base64.b64encode(pil.tobytes()).decode()
        # glTF ya viene en Y arriba (metros = studs aquí: el modelo está hecho en studs)
        P = [round((p[i] * sc[i] + t[i]), 4) for p in pos for i in range(3)]
        U = [round(c, 4) for q in uv for c in q] if uv else []
        N = [round(c, 3) for q in nor for c in q] if nor else []
        pieces.append({"name": mesh["name"], "pos": P, "uv": U, "nor": N, "idx": idx, "img": img_b64, "w": w, "h": h})

lua = ["local AS = game:GetService('AssetService')", "local HS = game:GetService('HttpService')",
       f"local old = workspace:FindFirstChild({json.dumps(name)}) if old then old:Destroy() end",
       f"local model = Instance.new('Model') model.Name = {json.dumps(name)} model.Parent = workspace",
       "local B = {} local s = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/' for i = 1, 64 do B[string.byte(s, i)] = i - 1 end",
       "local function dec(str, size) local out = buffer.create(size) local o = 0 for i = 1, #str, 4 do local a, b, c, d = string.byte(str, i, i + 3) local v = B[a] * 262144 + B[b] * 4096 + (B[c] or 0) * 64 + (B[d] or 0) if o < size then buffer.writeu8(out, o, v // 65536) end if o + 1 < size then buffer.writeu8(out, o + 1, (v // 256) % 256) end if o + 2 < size then buffer.writeu8(out, o + 2, v % 256) end o += 3 end return out end",
       "local function piece(p)",
       "  local em = AS:CreateEditableMesh()",
       "  local n = #p.pos // 3 local vs = table.create(n) local uvs = table.create(n) local ns = table.create(n)",
       "  local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge",
       "  for i = 0, n - 1 do local v = Vector3.new(p.pos[i*3+1], p.pos[i*3+2], p.pos[i*3+3]) lo = lo:Min(v) hi = hi:Max(v) end",
       "  local c = (lo + hi) / 2",
       "  for i = 0, n - 1 do vs[i+1] = em:AddVertex(Vector3.new(p.pos[i*3+1], p.pos[i*3+2], p.pos[i*3+3]) - c)",
       "    if #p.uv > 0 then uvs[i+1] = em:AddUV(Vector2.new(p.uv[i*2+1], p.uv[i*2+2])) end",
       "    if #p.nor > 0 then ns[i+1] = em:AddNormal(Vector3.new(p.nor[i*3+1], p.nor[i*3+2], p.nor[i*3+3])) end end",
       "  for t = 0, #p.idx // 3 - 1 do local a, b, d = p.idx[t*3+1] + 1, p.idx[t*3+2] + 1, p.idx[t*3+3] + 1",
       "    local f = em:AddTriangle(vs[a], vs[b], vs[d])",
       "    if #p.uv > 0 then em:SetFaceUVs(f, {uvs[a], uvs[b], uvs[d]}) end",
       "    if #p.nor > 0 then em:SetFaceNormals(f, {ns[a], ns[b], ns[d]}) end end",
       "  local mp = AS:CreateMeshPartAsync(Content.fromObject(em)) mp.Name = p.name mp.Anchored = true",
       "  mp.CFrame = CFrame.new(c)",
       "  if p.img then local img = AS:CreateEditableImage({ Size = Vector2.new(p.w, p.h) })",
       "    img:WritePixelsBuffer(Vector2.zero, Vector2.new(p.w, p.h), dec(p.img, p.w * p.h * 4))",
       "    local sa = Instance.new('SurfaceAppearance') sa.ColorMapContent = Content.fromObject(img) sa.Parent = mp end",
       "  mp.Parent = model",
       "end"]
for p in pieces:
    lua.append("piece(HS:JSONDecode(" + json.dumps(json.dumps(p)) + "))")
lua.append(f"model:PivotTo(CFrame.new({px}, {py}, {pz})) return #model:GetChildren() .. ' piezas'")
open(out, "w", encoding="utf-8").write(json.dumps({"code": "\n".join(lua), "datamodel_type": "Edit", "timeout": 200}))
print(len(pieces), "piezas", sum(len(p["idx"]) // 3 for p in pieces), "tris")
