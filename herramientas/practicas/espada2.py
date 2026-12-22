# Práctica 1: espada estilizada game-ready.
# Low-poly (silueta), una malla por material, UV, textura horneada (degradado + AO + bordes),
# exportada a GLB. blender -b --factory-startup --python espada1.py -- <outdir>
import bpy, bmesh, math, sys, os
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 64


def new_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob


# ---------------- Hoja: sección rombo con bisel de filo, 9 anillos + punta ----------------
L = 3.6


def hw(z):  # media anchura: ancha en la base, se estrecha poco, punta en ojiva
    if z < L * 0.78:
        return 0.24 - 0.04 * z / (L * 0.78)
    a = (z - L * 0.78) / (L * 0.22)
    return 0.2 * (1 - a ** 1.5) ** 0.7


def fuller(z):
    return 0.0 if z < 0.15 or z > 2.5 else min(1.0, (z - 0.15) / 0.2, (2.5 - z) / 0.25)


def sec(z):
    w = hw(z)
    t = 0.06 * (1 - 0.4 * z / L)
    b = w * 0.55  # donde empieza el bisel del filo
    f = 0.06 * fuller(z)  # canal: media anchura
    d = 0.022 * fuller(z)
    return [Vector((w, 0, z)), Vector((b, t, z)), Vector((f + 0.004, t, z)), Vector((0, t - d, z)), Vector((-f - 0.004, t, z)),
            Vector((-b, t, z)), Vector((-w, 0, z)), Vector((-b, -t, z)), Vector((-f - 0.004, -t, z)), Vector((0, -t + d, z)),
            Vector((f + 0.004, -t, z)), Vector((b, -t, z))]


zs = [0, 0.15, 0.35, 1.0, 1.6, 2.25, 2.5, L * 0.78, L * 0.86, L * 0.93]
bm = bmesh.new()
rings = [[bm.verts.new(p) for p in sec(z)] for z in zs]
tip = bm.verts.new((0, 0, L))
n = 12
for a, b in zip(rings, rings[1:]):
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
for i in range(n):
    bm.faces.new((rings[-1][i], rings[-1][(i + 1) % n], tip))
bm.faces.new(list(reversed(rings[0])))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
zl = bm.loops.layers.color.new("Col")
ZONE = {0: 1.35, 11: 1.35, 5: 1.35, 6: 1.35, 6.5: 1.35}
for f in bm.faces:
    idx = sorted({v.index for v in f.verts if v.index < len(rings) * n})
    ks = {i % n for i in idx}
    if ks <= {0, 1, 11} or ks <= {5, 6, 7} or ks <= {0, 11} or ks <= {6, 7}:
        k = 1.3  # bisel del filo: claro
    elif ks <= {2, 3, 4} or ks <= {8, 9, 10}:
        k = 0.5  # canal: oscuro
    else:
        k = 1.0
    for lp in f.loops:
        lp[zl] = (k / 1.35, k / 1.35, k / 1.35, 1)
blade = new_obj("Hoja", bm)

# ---------------- Guarda: barra curvada con bisel ----------------
bm = bmesh.new()
segs = 20
prev = None
for k in range(segs + 1):
    u = k / segs * 2 - 1  # -1..1
    x = u * 0.75
    z = -0.05 + 0.12 * u * u  # curva hacia la hoja
    flare = max(0.0, abs(u) - 0.75) / 0.25
    hz = 0.08 * (1 - 0.3 * abs(u)) + 0.07 * flare ** 2 + 0.05 * max(0.0, 1 - abs(u) * 5)
    hy = 0.11 * (1 - 0.3 * abs(u)) + 0.03 * flare ** 2 + 0.03 * max(0.0, 1 - abs(u) * 5)
    ring = [bm.verts.new((x, sy * hy, z + sz * hz)) for sy, sz in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    if prev:
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((prev[i], prev[j], ring[j], ring[i]))
    else:
        bm.faces.new(list(reversed(ring)))
    prev = ring
bm.faces.new(prev)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
guard = new_obj("Guarda", bm)
m = guard.modifiers.new("b", "BEVEL"); m.width = 0.025; m.segments = 2

# ---------------- Puño y pomo: tornos de pocos lados ----------------
bm = bmesh.new()
prof = [(0.075, -0.12), (0.085, -0.3), (0.09, -0.6), (0.085, -0.9), (0.08, -1.05)]
res = bmesh.ops.create_circle(bm, cap_ends=False, segments=8, radius=1)
bm.free()
bm = bmesh.new()
rs = []
for r, z in prof:
    rs.append([bm.verts.new((math.cos(i / 8 * math.tau) * r, math.sin(i / 8 * math.tau) * r, z)) for i in range(8)])
for a, b in zip(rs, rs[1:]):
    for i in range(8):
        j = (i + 1) % 8
        bm.faces.new((a[i], a[j], b[j], b[i]))
bm.faces.new(rs[0]); bm.faces.new(list(reversed(rs[-1])))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
grip = new_obj("Puno", bm)

bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.15)
for v in bm.verts:
    v.co.z = v.co.z * 1.1 - 1.18
bm.verts.ensure_lookup_table()
pommel = new_obj("Pomo", bm)

# suavizado por ángulo: aristas vivas en el filo y la arista central
for ob in (blade, guard, grip, pommel):
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.modifiers.new("Auto", "EDGE_SPLIT").split_angle = math.radians(35)


# ---------------- Materiales para hornear ----------------
def bake_material(name, dark, light, edge, metal, kind=""):
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    for nd in list(nodes):
        nodes.remove(nd)
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    # degradado a lo largo de Z (claro arriba)
    tex = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    mapr = nodes.new("ShaderNodeMapRange")
    mapr.inputs["From Min"].default_value = -1.2
    mapr.inputs["From Max"].default_value = L
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*dark, 1)
    ramp.color_ramp.elements[1].color = (*light, 1)
    links.new(tex.outputs["Object"], sep.inputs[0])
    links.new(sep.outputs["Z"], mapr.inputs["Value"])
    links.new(mapr.outputs["Result"], ramp.inputs["Fac"])
    # AO
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.25
    aor = nodes.new("ShaderNodeMapRange")
    aor.inputs["To Min"].default_value = 0.45
    links.new(ao.outputs["AO"], aor.inputs["Value"])
    mul = nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1
    base = ramp.outputs["Color"]
    if kind == "hoja":
        ca = nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
        m2 = nodes.new("ShaderNodeMix"); m2.data_type = "RGBA"; m2.blend_type = "MULTIPLY"; m2.inputs["Factor"].default_value = 1
        links.new(base, m2.inputs[6]); links.new(ca.outputs["Color"], m2.inputs[7])
        br = nodes.new("ShaderNodeMix"); br.data_type = "RGBA"; br.blend_type = "MULTIPLY"; br.inputs["Factor"].default_value = 1
        links.new(m2.outputs[2], br.inputs[6]); br.inputs[7].default_value = (1.35, 1.35, 1.35, 1)
        base = br.outputs[2]
    if kind == "puno":
        # dos familias de bandas en diagonal -> rombos (trenzado)
        tc = nodes.new("ShaderNodeTexCoord")
        bands = []
        for rot in (0.6, -0.6):
            mp = nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value = (rot, 0, 0)
            links.new(tc.outputs["Object"], mp.inputs[0])
            wv = nodes.new("ShaderNodeTexWave"); wv.wave_type = "BANDS"; wv.bands_direction = "Z"
            wv.inputs["Scale"].default_value = 2.2; wv.wave_profile = "SAW"
            links.new(mp.outputs[0], wv.inputs["Vector"])
            bands.append(wv.outputs["Fac"])
        mx = nodes.new("ShaderNodeMath"); mx.operation = "MAXIMUM"
        links.new(bands[0], mx.inputs[0]); links.new(bands[1], mx.inputs[1])
        rr = nodes.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value = 0.55; rr.inputs["To Max"].default_value = 1.15
        links.new(mx.outputs[0], rr.inputs["Value"])
        m3 = nodes.new("ShaderNodeMix"); m3.data_type = "RGBA"; m3.blend_type = "MULTIPLY"; m3.inputs["Factor"].default_value = 1
        links.new(base, m3.inputs[6]); links.new(rr.outputs["Result"], m3.inputs[7])
        base = m3.outputs[2]
    links.new(base, mul.inputs[6])
    links.new(aor.outputs["Result"], mul.inputs[7])
    # bordes: diferencia entre la normal biselada y la real
    bev = nodes.new("ShaderNodeBevel"); bev.inputs["Radius"].default_value = 0.02
    geo = nodes.new("ShaderNodeNewGeometry")
    dot = nodes.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
    links.new(bev.outputs["Normal"], dot.inputs[0]); links.new(geo.outputs["Normal"], dot.inputs[1])
    er = nodes.new("ShaderNodeMapRange")
    er.inputs["From Min"].default_value = 0.995; er.inputs["From Max"].default_value = 0.9
    links.new(dot.outputs["Value"], er.inputs["Value"])
    add = nodes.new("ShaderNodeMix"); add.data_type = "RGBA"; add.blend_type = "MIX"
    links.new(er.outputs["Result"], add.inputs["Factor"])
    links.new(mul.outputs[2], add.inputs[6])
    add.inputs[7].default_value = (*edge, 1)
    links.new(add.outputs[2], emit.inputs["Color"])
    links.new(emit.outputs[0], out.inputs["Surface"])
    mat["metal"] = metal
    return mat


def srgb(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def col(r, g, b):
    return (srgb(r), srgb(g), srgb(b))


specs = {
    "Hoja": (col(80, 96, 122), col(196, 214, 236), col(255, 255, 255), 1, 512),
    "Guarda": (col(120, 70, 20), col(240, 190, 80), col(255, 240, 190), 1, 256),
    "Puno": (col(30, 18, 14), col(95, 55, 38), col(150, 100, 70), 0, 256),
    "Pomo": (col(120, 70, 20), col(240, 190, 80), col(255, 240, 190), 1, 128),
}
for ob in (blade, guard, grip, pommel):
    dark, light, edge, metal, size = specs[ob.name]
    ob.data.materials.append(bake_material("M_" + ob.name, dark, light, edge, metal,
                                           {"Hoja": "hoja", "Puno": "puno"}.get(ob.name, "")))

# ---------------- UV + horneado ----------------
for ob in (blade, guard, grip, pommel):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=ob.modifiers[0].name) if ob.modifiers and ob.modifiers[0].type == "BEVEL" else None
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.02)
    bpy.ops.uv.pack_islands(rotate=True, margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    size = specs[ob.name][4]
    img = bpy.data.images.new("T_" + ob.name, size, size)
    nt = ob.data.materials[0].node_tree
    node = nt.nodes.new("ShaderNodeTexImage"); node.image = img
    nt.nodes.active = node
    bpy.ops.object.bake(type="EMIT", margin=8)
    img.filepath_raw = os.path.join(OUT, f"T_{ob.name}.png"); img.file_format = "PNG"; img.save()
    print("horneado", ob.name, len(ob.data.polygons))

# ---------------- Material final (lo que verá Roblox) y GLB ----------------
for ob in (blade, guard, grip, pommel):
    old = ob.data.materials[0]
    mat = bpy.data.materials.new(ob.name)
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images["T_" + ob.name]
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.0  # estilizado: el brillo ya está pintado
    bsdf.inputs["Roughness"].default_value = 0.6
    ob.data.materials[0] = mat
    ob.modifiers.clear()

tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for ob in (blade, guard, grip, pommel):
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    tris += len(me.loop_triangles)
print("TRIANGULOS", tris)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "espada2.glb"), export_format="GLB", use_selection=False,
                          export_apply=True, export_yup=True)

# ---------------- Render de revisión (Eevee, luz tipo Roblox) ----------------
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 1280, 720
world = bpy.data.worlds.new("w"); scene.world = world
world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.45, 0.6, 1)
sun = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN")); sun.data.energy = 3
sun.rotation_euler = (math.radians(50), 0, math.radians(35)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
for name, pos, look, lens in [("entera", (2.5, -7.5, 1.6), (0, 0, 1.2), 35), ("cerca", (0.9, -1.6, 0.3), (0, 0, 0.0), 35),
                              ("silueta", (0, -9, 1.2), (0, 0, 1.2), 35)]:
    cam.location = pos
    cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scene.render.filepath = os.path.join(OUT, f"r_{name}.png")
    bpy.ops.render.render(write_still=True)
print("OK")
