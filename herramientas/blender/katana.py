# Katana Getsuei modelada por código en Blender.
# Uso: blender --background --factory-startup --python katana.py -- <salida.lua> [render.png]
# Ejes de Blender: Z = a lo largo de la hoja (arriba), X = hacia el filo, Y = hacia la cara
# (en Roblox será -Z). La hoja sale de la guarda en Z = 0.
import bpy
import bmesh
import math
import sys
import os
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import exportar  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "Katana.lua"
RENDER = argv[1] if len(argv) > 1 else None

bpy.ops.wm.read_factory_settings(use_empty=True)
col = bpy.data.collections.new("Katana")
bpy.context.scene.collection.children.link(col)
cutters = bpy.data.collections.new("Cortadores")
bpy.context.scene.collection.children.link(cutters)

L = 4.3
SORI = 0.17
YOKOTE = L - 0.52


def srgb(r, g, b):
    return [r / 255, g / 255, b / 255]


def new_obj(name, bm, material, color, reflejo=0.0, transparencia=0.0, smooth_all=None):
    me = bpy.data.meshes.new(name)
    if smooth_all is not None:
        for f in bm.faces:
            f.smooth = smooth_all
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    ob["material"] = material
    ob["color"] = color
    ob["reflejo"] = reflejo
    ob["transparencia"] = transparencia
    return ob


def color_layer(bm):
    return bm.loops.layers.color.new("Col")


def paint(bm, layer, face, rgb):
    for lp in face.loops:
        lp[layer] = (rgb[0], rgb[1], rgb[2], 1.0)


# ----------------------------------------------------------------------------------------
# Hoja
# ----------------------------------------------------------------------------------------
def spine_x(z):
    a = max(0.0, min(1.0, z / L))
    return -0.12 - SORI * a * a


def width_at(z):
    a = max(0.0, min(1.0, z / YOKOTE))
    return 0.3 - 0.075 * a


def hamon_at(z):
    # ondas irregulares (gunome + notare) entre el filo y el shinogi
    return (0.36 + 0.075 * math.sin(z * 6.5) + 0.045 * math.sin(z * 15.3 + 1.2)
            + 0.025 * math.sin(z * 31 + 0.4) + 0.015 * math.sin(z * 57 + 2.0))


def section(z, scale, hamon_frac=None):
    """Puntos de la sección (en el plano XY de Blender, a la altura z)."""
    xb = spine_x(z)
    w = width_at(z) * scale
    xe = xb + w
    xs = xb + w * 0.24
    h = 0.048 * (1 - 0.35 * z / L) * max(scale, 0.35)
    hm = h * 0.62
    f = hamon_frac if hamon_frac is not None else hamon_at(z)
    edge = Vector((xe, 0, z))
    sf = Vector((xs, h, z))
    sb = Vector((xs, -h, z))
    hf = edge.lerp(sf, f)
    hb = edge.lerp(sb, f)
    return {
        "edge": edge, "hf": hf, "sf": sf, "mf": Vector((xb, hm, z)),
        "peak": Vector((xb - 0.022 * max(scale, 0.4), 0, z)),
        "mb": Vector((xb, -hm, z)), "sb": sb, "hb": hb,
    }


# anillos: cuerpo (denso para que el hamon ondule) + punta
zs = []
N_BODY = 150
for i in range(N_BODY + 1):
    zs.append((YOKOTE * i / N_BODY, 1.0, None))
N_TIP = 14
for i in range(1, N_TIP + 1):
    a = i / (N_TIP + 1)
    z = YOKOTE + (L - 0.02 - YOKOTE) * a
    scale = math.sqrt(1 - a ** 1.7) * 0.97
    zs.append((z, scale, hamon_at(YOKOTE)))
rings = [section(z, s, hf) for z, s, hf in zs]
TIP = Vector((spine_x(L) + 0.035, 0, L))

# franjas de la hoja: cada una con sus propios vértices (aristas vivas entre planos)
STEEL = srgb(196, 202, 216)
STRIPS = [
    ("edge", "hf", srgb(240, 245, 252)),  # ha (zona templada, más clara)
    ("hf", "sf", srgb(206, 212, 226)),  # ji
    ("sf", "mf", srgb(96, 104, 124)),  # shinogi-ji (bruñido oscuro)
    ("mf", "peak", srgb(196, 200, 212)),  # mune
    ("peak", "mb", srgb(196, 200, 212)),
    ("mb", "sb", srgb(96, 104, 124)),
    ("sb", "hb", srgb(206, 212, 226)),
    ("hb", "edge", srgb(230, 236, 245)),
]

bm = bmesh.new()
cl = color_layer(bm)
for a_key, b_key, rgb in STRIPS:
    prev = None
    for r in rings:
        va = bm.verts.new(r[a_key])
        vb = bm.verts.new(r[b_key])
        if prev:
            f = bm.faces.new((prev[0], prev[1], vb, va))
            f.smooth = True
            paint(bm, cl, f, rgb)
        prev = (va, vb)
    # cierre de la punta
    vt = bm.verts.new(TIP)
    f = bm.faces.new((prev[0], prev[1], vt))
    f.smooth = True
    paint(bm, cl, f, rgb)
# cada franja va suelta (aristas vivas): orientar a mano hacia fuera de la línea media
for f in bm.faces:
    f.normal_update()
    c = f.calc_center_median()
    mid = Vector((spine_x(c.z) + width_at(c.z) * 0.5, 0, c.z))
    if f.normal.dot(c - mid) < 0:
        f.normal_flip()
# el canal (bo-hi): franja oscura y algo hundida en el shinogi-ji, de 0.3 a 2/3 de la hoja
for side in (1, -1):
    prev = None
    for z, s, hf in zs:
        if z < 0.32 or z > L * 0.66:
            continue
        r = section(z, s, hf)
        a = r["sf"] if side > 0 else r["sb"]
        b = r["mf"] if side > 0 else r["mb"]
        n = Vector((0, side, 0))
        p0 = a.lerp(b, 0.22) + n * 0.002
        p1 = a.lerp(b, 0.78) + n * 0.002
        # extremos redondeados del canal: se estrecha al principio y al final
        u = (z - 0.32) / (L * 0.66 - 0.32)
        k = min(1.0, min(u, 1 - u) * 14)
        mid = (p0 + p1) / 2
        p0 = mid.lerp(p0, k)
        p1 = mid.lerp(p1, k)
        v0, v1 = bm.verts.new(p0), bm.verts.new(p1)
        if prev:
            f = bm.faces.new((prev[0], prev[1], v1, v0) if side > 0 else (prev[1], prev[0], v0, v1))
            f.smooth = True
            paint(bm, cl, f, srgb(28, 30, 40))
        prev = (v0, v1)
blade = new_obj("Hoja", bm, "Metal", [1, 1, 1], reflejo=0.0)

# hamon que brilla: franja de neón sobre la zona templada + halo más ancho y transparente
for name, spread, transp, off in (("Hamon", 1.0, 0.25, 0.003), ("Nioi", 1.35, 0.78, 0.005)):
    bm = bmesh.new()
    for side in (1, -1):
        prev = None
        for i, r in enumerate(rings):
            e = r["edge"]
            h = r["hf"] if side > 0 else r["hb"]
            top = e.lerp(h, min(1.0, spread))
            if spread > 1:
                s_ = r["sf"] if side > 0 else r["sb"]
                top = h.lerp(s_, (spread - 1) * 0.5)
            n = Vector((0, side, 0))
            v0 = bm.verts.new(e + Vector((0.004, 0, 0)) + n * off)
            v1 = bm.verts.new(top + n * off)
            if prev:
                f = bm.faces.new((prev[0], prev[1], v1, v0) if side > 0 else (prev[1], prev[0], v0, v1))
                f.smooth = True
            prev = (v0, v1)
    new_obj(name, bm, "Neon", srgb(120, 210, 255), transparencia=transp)

# ----------------------------------------------------------------------------------------
# Montura
# ----------------------------------------------------------------------------------------
def add_bevel(ob, width, segments=2):
    m = ob.modifiers.new("Bisel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    return m


def box(name, center, size, material, color, reflejo=0.0, bevel=0.01):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(center)
    ob = new_obj(name, bm, material, color, reflejo, smooth_all=False)
    if bevel:
        add_bevel(ob, bevel)
    return ob


def oval_cyl(name, z0, z1, rx, ry, material, color, reflejo=0.0, segs=48, bevel=0.008, taper=1.0):
    bm = bmesh.new()
    bot, top = [], []
    for i in range(segs):
        a = i / segs * math.tau
        bot.append(bm.verts.new((math.cos(a) * rx, math.sin(a) * ry, z0)))
        top.append(bm.verts.new((math.cos(a) * rx * taper, math.sin(a) * ry * taper, z1)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new((bot[i], bot[j], top[j], top[i]))
        f.smooth = True
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob = new_obj(name, bm, material, color, reflejo)
    if bevel:
        add_bevel(ob, bevel)
    return ob


GOLD = srgb(214, 172, 82)
IRON = srgb(26, 26, 32)

# habaki: collar dorado ajustado a la hoja, con un escalón y estrías en diagonal
s0 = section(0, 1)
xm = (s0["edge"].x + s0["peak"].x) / 2
w0 = s0["edge"].x - s0["peak"].x
hab = box("Habaki", (xm, 0, 0.1), (w0 + 0.07, 0.15, 0.28), "Metal", GOLD, 0.25, bevel=0.018)
box("Habaki2", (xm, 0, 0.27), (w0 + 0.035, 0.115, 0.06), "Metal", GOLD, 0.25, bevel=0.012)
bm = bmesh.new()
for side in (1, -1):
    for i in range(5):
        x = xm - w0 * 0.38 + i * w0 * 0.19
        c = Vector((x, side * 0.077, 0.1))
        rot = Matrix.Rotation(math.radians(35), 3, "Y")
        corners = [Vector((-0.006, 0, -0.1)), Vector((0.006, 0, -0.1)), Vector((0.006, 0, 0.1)), Vector((-0.006, 0, 0.1))]
        vs = [bm.verts.new(c + rot @ p) for p in corners]
        bm.faces.new(vs if side > 0 else list(reversed(vs)))
new_obj("HabakiGrabado", bm, "Metal", srgb(150, 110, 45), 0.1)

# seppa
oval_cyl("Seppa1", -0.05, -0.02, 0.21, 0.125, "Metal", GOLD, 0.25, bevel=0.006)
oval_cyl("Seppa2", -0.15, -0.12, 0.21, 0.125, "Metal", GOLD, 0.25, bevel=0.006)

# tsuba: disco ovalado de hierro con media luna y estrellas caladas, y borde dorado
tsuba = oval_cyl("Tsuba", -0.12, -0.05, 0.42, 0.35, "Metal", IRON, 0.08, segs=96, bevel=0.012)
# cortadores: media luna (círculo menos círculo) y estrellas
def prism(name, pts2d, z0, z1):
    bm = bmesh.new()
    bot = [bm.verts.new((p[0], p[1], z0)) for p in pts2d]
    top = [bm.verts.new((p[0], p[1], z1)) for p in pts2d]
    n = len(pts2d)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    cutters.objects.link(ob)
    ob.hide_render = True
    ob.hide_viewport = True
    return ob


moon_pts = []
R1, C2, R2 = 0.13, Vector((0.055, 0.03)), 0.115
cx, cy = -0.2, 0.05  # en el lado del lomo
for i in range(64):
    a = i / 64 * math.tau
    p = Vector((math.cos(a) * R1, math.sin(a) * R1))
    if (p - C2).length < R2:
        # proyectar al círculo interior para formar la media luna
        d = (p - C2).normalized()
        p = C2 + d * R2
    moon_pts.append((p.x + cx, p.y + cy))
moon_cut = prism("CorteLuna", moon_pts, -0.2, 0.0)
stars = []
for k, (sx, sy, sr) in enumerate(((0.2, 0.16, 0.035), (0.27, -0.06, 0.028), (0.12, -0.2, 0.022))):
    pts = []
    for i in range(10):
        a = i / 10 * math.tau + math.pi / 2
        r = sr if i % 2 == 0 else sr * 0.45
        pts.append((sx + math.cos(a) * r, sy + math.sin(a) * r))
    stars.append(prism(f"CorteEstrella{k}", pts, -0.2, 0.0))
for cut in [moon_cut] + stars:
    m = tsuba.modifiers.new("Calado", "BOOLEAN")
    m.object = cut
    m.operation = "DIFFERENCE"
    m.solver = "EXACT"
# el bisel después de los calados
tsuba.modifiers.move(0, len(tsuba.modifiers) - 1)

# borde dorado (mimi): anillo
bm = bmesh.new()
segs = 96
rings_ = []
for (rx, ry, z) in ((0.425, 0.355, -0.125), (0.44, 0.37, -0.11), (0.44, 0.37, -0.06), (0.425, 0.355, -0.045),
                    (0.4, 0.33, -0.045), (0.4, 0.33, -0.125)):
    rings_.append([bm.verts.new((math.cos(i / segs * math.tau) * rx, math.sin(i / segs * math.tau) * ry, z)) for i in range(segs)])
for k in range(len(rings_)):
    a, b = rings_[k], rings_[(k + 1) % len(rings_)]
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        f.smooth = True
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
new_obj("TsubaBorde", bm, "Metal", GOLD, 0.25)

# fuchi y kashira
oval_cyl("Fuchi", -0.24, -0.15, 0.115, 0.095, "Metal", IRON, 0.08, bevel=0.01)
oval_cyl("FuchiBorde", -0.165, -0.15, 0.12, 0.1, "Metal", GOLD, 0.25, bevel=0.004)
oval_cyl("KashiraBorde", -1.37, -1.34, 0.112, 0.093, "Metal", GOLD, 0.25, bevel=0.004)
# kashira: cúpula ovalada
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=20, radius=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 0.112, v.co.y * 0.093, -1.37 + min(0.0, v.co.z) * 0.09 + max(0.0, v.co.z) * 0.01))
for f in bm.faces:
    f.smooth = True
new_obj("Kashira", bm, "Metal", IRON, 0.1)

# tsuka: núcleo de piel de raya (algo más estrecho en el centro)
bm = bmesh.new()
segs, nz = 48, 30
grid = []
for k in range(nz + 1):
    z = -0.24 - (1.34 - 0.24) * k / nz
    u = k / nz
    waist = 1 - 0.06 * math.sin(u * math.pi)
    grid.append([bm.verts.new((math.cos(i / segs * math.tau) * 0.098 * waist, math.sin(i / segs * math.tau) * 0.082 * waist, z)) for i in range(segs)])
for k in range(nz):
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new((grid[k][i], grid[k][j], grid[k + 1][j], grid[k + 1][i]))
        f.smooth = True
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
new_obj("Samegawa", bm, "Pebble", srgb(232, 228, 214))

# ito: funda de cinta sobre la piel de raya con las ventanas en rombo de una tsuka de verdad.
# Los rombos van en las dos caras planas; en el filo y el lomo las cintas se cruzan (con una
# arista más oscura donde una pasa por encima de la otra).
ZT, ZB = -0.265, -1.315
NWIN = 7
PITCH = (ZT - ZB) / NWIN
def win_info(t, z):
    """(d, centro t, centro zz) de la ventana más cercana; d < 1 dentro."""
    zz = (ZT - z) / PITCH
    best = (9, 0, 0)
    for c in (math.pi / 2, -math.pi / 2):
        dt = (t - c + math.pi) % math.tau - math.pi
        kc = math.floor(zz) + 0.5
        d = abs(dt) / 0.62 + abs(zz - kc) / 0.40
        if d < best[0]:
            best = (d, c, kc)
    return best


def shell_point(t, z):
    u = (ZT - z) / (ZT - ZB)
    waist = 1 - 0.06 * math.sin(u * math.pi)
    bulge = 0.004 * abs(math.sin((ZT - z) / PITCH * math.pi))
    rx, ry = (0.098 + LIFT + bulge) * waist, (0.082 + LIFT + bulge) * waist
    return Vector((math.cos(t) * rx, math.sin(t) * ry, z))


bm = bmesh.new()
cl = color_layer(bm)
segs, nz = 72, 126
LIFT = 0.013
params = []
for k in range(nz + 1):
    z = ZT - (ZT - ZB) * k / nz
    params.append([(i / segs * math.tau, z) for i in range(segs)])
inside = [[win_info(t, z)[0] < 1 for (t, z) in row] for row in params]
verts = {}


def vert(k, i):
    key = (k, i % segs)
    v = verts.get(key)
    if v is None:
        t, z = params[k][i % segs]
        d, c, kc = win_info(t, z)
        if d < 1:
            # llevar el punto al borde de la ventana (la métrica es homogénea: se escala)
            dt = (t - c + math.pi) % math.tau - math.pi
            zz = (ZT - z) / PITCH
            dzz = zz - kc
            dd = max(d, 1e-6)
            t = c + dt / dd
            z = ZT - (kc + dzz / dd) * PITCH
        v = bm.verts.new(shell_point(t, z))
        verts[key] = v
    return v


def diamond(t, z):
    return win_info(t, z)[0]


def smoothstep(a, b, x):
    x = max(0.0, min(1.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def ito_shade(co):
    t = math.atan2(co.y / 0.082, co.x / 0.098)
    z = co.z
    d = diamond(t, z)
    zz = (ZT - z) / PITCH
    shade = 0.62 + 0.38 * smoothstep(1.0, 1.3, d)
    tt = (t + math.pi / 2) % math.pi
    side = tt / math.pi * 2 - 1
    c1 = side * 0.62 - ((zz % 1) - 0.5) * 0.8
    c2 = side * 0.62 + ((zz % 1) - 0.5) * 0.8
    shade *= 0.65 + 0.35 * smoothstep(0.02, 0.12, min(abs(c1), abs(c2)))
    return shade


for k in range(nz):
    for i in range(segs):
        j = (i + 1) % segs
        if inside[k][i] and inside[k][j] and inside[k + 1][i] and inside[k + 1][j]:
            continue
        t = (i + 0.5) / segs * math.tau
        z = ZT - (ZT - ZB) * (k + 0.5) / nz
        d = diamond(t, z)
        vs = [vert(k, i), vert(k, i + 1), vert(k + 1, i + 1), vert(k + 1, i)]
        if len(set(vs)) < 3:
            continue
        uniq = []
        for v in vs:
            if v not in uniq:
                uniq.append(v)
        try:
            f = bm.faces.new(uniq)
        except ValueError:
            continue
        f.smooth = True
        for lp in f.loops:
            sh = ito_shade(lp.vert.co)
            lp[cl] = (sh, sh, sh, 1.0)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
for f in bm.faces:
    f.normal_update()
    c = f.calc_center_median()
    if f.normal.dot(Vector((c.x, c.y, 0))) < 0:
        f.normal_flip()
new_obj("Ito", bm, "Fabric", srgb(118, 58, 178))


# menuki: adornos dorados en forma de media luna con nube, uno a cada lado bajo el ito
bm = bmesh.new()
for side in (1, -1):
    pts = []
    for i in range(24):
        a = i / 23 * math.pi * 1.4 - 0.2
        pts.append(Vector((math.cos(a) * 0.028, 0, ZT - PITCH * 3.5 + math.sin(a) * 0.045)))
    prev = None
    for p in pts:
        c = p + Vector((0, side * 0.084, 0))
        v0 = bm.verts.new(c + Vector((0.0, side * 0.004, 0.012)))
        v1 = bm.verts.new(c + Vector((0.0, side * 0.012, 0)))
        v2 = bm.verts.new(c + Vector((0.0, side * 0.004, -0.012)))
        if prev:
            for a_, b_ in ((0, 1), (1, 2)):
                f = bm.faces.new((prev[a_], prev[b_], (v0, v1, v2)[b_], (v0, v1, v2)[a_]))
                f.smooth = True
        prev = (v0, v1, v2)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
new_obj("Menuki", bm, "Metal", GOLD, 0.25)

exportar.export("Katana", OUT, {"largo": L})

# ----------------------------------------------------------------------------------------
# Render de comprobación
# ----------------------------------------------------------------------------------------
if RENDER:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    for ob in col.all_objects:
        mat = bpy.data.materials.new(ob.name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        c = ob["color"]
        attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        mix = mat.node_tree.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[1].default_value = (c[0], c[1], c[2], 1)
        if ob.data.color_attributes:
            mat.node_tree.links.new(attr.outputs[0], mix.inputs[2])
        else:
            mix.inputs[2].default_value = (1, 1, 1, 1)
        mat.node_tree.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
        if ob["material"] == "Metal":
            bsdf.inputs["Metallic"].default_value = 0.9
            bsdf.inputs["Roughness"].default_value = 0.3
        if ob["material"] == "Neon":
            bsdf.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1)
            bsdf.inputs["Emission Strength"].default_value = 4.0
            bsdf.inputs["Alpha"].default_value = 1 - ob["transparencia"]
        ob.data.materials.append(mat)
    world = bpy.data.worlds.new("Mundo")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.09, 0.13, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    sun = bpy.data.objects.new("Sol", bpy.data.lights.new("Sol", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(40), math.radians(20), math.radians(30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    shots = [
        ("entera", Vector((0.4, -9.0, 1.4)), Vector((0, 0, 1.4)), 30),
        ("guarda", Vector((0.9, -1.4, 0.25)), Vector((0, 0, -0.25)), 40),
        ("punta", Vector((0.4, -1.4, 3.8)), Vector((-0.1, 0, 3.9)), 40),
        ("tsuka", Vector((0.6, -1.1, -0.8)), Vector((0, 0, -0.8)), 45),
    ]
    base, ext = os.path.splitext(RENDER)
    for name, pos, look, lens in shots:
        cam.location = pos
        d = look - pos
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        scene.render.filepath = f"{base}_{name}{ext}"
        bpy.ops.render.render(write_still=True)
    print("render ok")
