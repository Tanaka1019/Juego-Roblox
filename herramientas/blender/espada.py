# Espada Aurora modelada por código en Blender: espada larga de fantasía, acero claro y oro con
# gemas azules. Uso:
#   blender --background --factory-startup --python espada.py -- <MallaEspada.lua> [render.png]
import math
import bmesh
from mathutils import Vector
import os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import piezas as P  # noqa: E402

OUT, RENDER = P.args()
P.setup("Espada")

L = 3.4
GUARD_Z = -0.1
GRIP_TOP = GUARD_Z - 0.12
GRIP_BOTTOM = GRIP_TOP - 0.9

FILO = P.srgb(236, 239, 244)
PLANO = P.srgb(178, 183, 192)
CANAL = P.srgb(88, 96, 110)
ORO = P.srgb(238, 196, 96)
ORO_OSC = P.srgb(176, 132, 52)
AZUL = P.srgb(60, 140, 255)


# ----------------------------------------------------------------------------------------
# Hoja: doble filo, sección en rombo con bisel y acanaladura central redonda
# ----------------------------------------------------------------------------------------
def half_width(z):
    z0 = L * 0.8
    if z <= z0:
        return 0.215 - 0.04 * (z / z0) ** 1.3
    a = (z - z0) / (L - z0)
    return 0.175 * (1 - a ** 1.9) ** 0.75  # punta en ojiva


def thick(z):
    return 0.058 * (1 - 0.45 * z / L)


FZ0, FZ1 = 0.14, L * 0.66


def fuller(z):
    """(media anchura, profundidad) de la acanaladura; 0 fuera."""
    if z < FZ0 or z > FZ1:
        return 0.0, 0.0
    u = (z - FZ0) / (FZ1 - FZ0)
    k = min(1.0, min(u, 1 - u) * 10)
    k = math.sqrt(max(0.0, 1 - (1 - k) ** 2))
    return 0.062 * k * (1 - 0.15 * u), 0.026 * k


NF = 7  # puntos del fondo redondo de la acanaladura


def section(z):
    w = half_width(z)
    h = thick(z)
    s = w - min(0.075, w * 0.62)  # comienzo del bisel del filo
    fw, fd = fuller(z)
    fw = min(fw, s * 0.85)
    r = {}
    for side in (1, -1):
        sx = "R" if side > 0 else "L"
        r["edge" + sx] = Vector((side * w, 0, z))
        for face in (1, -1):
            sy = "F" if face > 0 else "B"
            r[f"bev{sx}{sy}"] = Vector((side * s, face * h, z))
    for face in (1, -1):
        sy = "F" if face > 0 else "B"
        for i in range(NF + 1):
            a = i / NF  # de +fw a -fw
            x = fw * (1 - 2 * a)
            depth = fd * math.sqrt(max(0.0, 1 - (1 - 2 * a) ** 2))
            r[f"f{sy}{i}"] = Vector((x, face * (h - depth), z))
    return r


zs = [L * 0.86 * (i / 120) for i in range(121)]
zs += [L * 0.86 + (L - 0.01 - L * 0.86) * (i / 16) for i in range(1, 17)]
rings = [section(z) for z in zs]
TIP = Vector((0, 0, L))

bm = bmesh.new()
cl = P.colors(bm)
S = []
for sy in ("F", "B"):
    S.append(("edgeR", f"bevR{sy}", FILO))
    S.append((f"bevR{sy}", f"f{sy}0", PLANO))
    for i in range(NF):
        S.append((f"f{sy}{i}", f"f{sy}{i + 1}", CANAL))
    S.append((f"f{sy}{NF}", f"bevL{sy}", PLANO))
    S.append((f"bevL{sy}", "edgeL", FILO))
P.strips(bm, cl, rings, S, tip=TIP)
P.outward_axis(bm)
P.obj("Hoja", bm, "Metal", [1, 1, 1], reflejo=0.05)

# runas de luz azul en el fondo de la acanaladura (trazos cortos, como una inscripción)
bm = bmesh.new()
import random
random.seed(7)
for face in (1, -1):
    z = FZ0 + 0.18
    while z < FZ1 - 0.2:
        ln = random.uniform(0.035, 0.08)
        kind = random.random()
        fw, fd = fuller(z)
        x0 = 0.0
        y = face * (thick(z) - fd + 0.003)
        w = 0.011
        if kind < 0.4:  # trazo vertical
            pts = [(x0 - w, z), (x0 + w, z), (x0 + w, z + ln), (x0 - w, z + ln)]
        elif kind < 0.7:  # rombo
            pts = [(x0, z), (x0 + 0.022, z + ln / 2), (x0, z + ln), (x0 - 0.022, z + ln / 2)]
        else:  # diagonal
            pts = [(x0 - 0.02, z), (x0 - 0.02 + 2 * w, z), (x0 + 0.02, z + ln), (x0 + 0.02 - 2 * w, z + ln)]
        vs = [bm.verts.new((px, y, pz)) for px, pz in pts]
        bm.faces.new(vs if face > 0 else list(reversed(vs)))
        z += ln + random.uniform(0.03, 0.06)
P.obj("Runas", bm, "Neon", AZUL, transparencia=0.1)

# ----------------------------------------------------------------------------------------
# Guarda: barra central con brazos que se curvan hacia la hoja, gemas y lengüetas
# ----------------------------------------------------------------------------------------
bm = bmesh.new()
cl = P.colors(bm)
for side in (1, -1):
    pts = P.bezier(Vector((0, 0, GUARD_Z)), Vector((side * 0.35, 0, GUARD_Z - 0.04)),
                   Vector((side * 0.6, 0, GUARD_Z + 0.02)), Vector((side * 0.74, 0, GUARD_Z + 0.24)), 30)
    P.sweep(bm, pts, lambda u: 0.07 * (1 - 0.45 * u), segs=24, layer=cl, rgb=(1, 1, 1),
            ry=lambda u: 0.11 * (1 - 0.6 * u) + 0.02, caps=False)
    # remate: bola con un anillo
    tipc = pts[-1] + Vector((side * 0.02, 0, 0.05))
    P.ellipsoid(bm, tipc, (0.065, 0.065, 0.065), layer=cl, rgb=(1, 1, 1))
    P.sweep(bm, [pts[-3], pts[-1]], lambda u: 0.05, segs=24, layer=cl, rgb=ORO_OSC, caps=False)
# bloque central
P.ellipsoid(bm, (0, 0, GUARD_Z - 0.01), (0.2, 0.15, 0.13), layer=cl, rgb=(1, 1, 1))
# lengüetas que suben por la hoja (hoja de laurel), una por cara
for face in (1, -1):
    pts = []
    for i in range(17):
        a = i / 16
        pts.append((0.105 * math.sin(a * math.pi) ** 0.8 * (1 - 0.35 * a), GUARD_Z + 0.08 + a * 0.36))
    outline = [Vector((x, 0, z)) for x, z in pts] + [Vector((-x, 0, z)) for x, z in reversed(pts[1:-1])]
    yb = face * (thick(0) + 0.002)
    top = [bm.verts.new((v.x, yb + face * 0.016 * (1 - abs(v.x) / 0.11), v.z)) for v in outline]
    base = [bm.verts.new((v.x, yb, v.z)) for v in outline]
    n = len(outline)
    c = bm.verts.new((0, yb + face * 0.022, GUARD_Z + 0.24))
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((top[i], top[j], c) if face > 0 else (top[j], top[i], c))
        f.smooth = True
        P.paint(cl, f, (1, 1, 1))
        f = bm.faces.new((base[i], base[j], top[j], top[i]) if face > 0 else (base[j], base[i], top[i], top[j]))
        P.paint(cl, f, ORO_OSC)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
P.obj("Guarda", bm, "Metal", ORO, reflejo=0.1)

# engastes y gemas del centro de la guarda
bm = bmesh.new()
for face in (1, -1):
    P.sweep(bm, [Vector((math.cos(a / 32 * math.tau) * 0.072, face * 0.142, GUARD_Z - 0.01 + math.sin(a / 32 * math.tau) * 0.072)) for a in range(33)],
            lambda u: 0.013, segs=12, caps=False)
P.obj("Engaste", bm, "Metal", ORO_OSC, reflejo=0.1)
bm = bmesh.new()
for face in (1, -1):
    P.gem(bm, (0, face * 0.135, GUARD_Z - 0.01), 0.068, 0.03, 0.06, axis="Y", sign=face, facets=10)
P.obj("Gema", bm, "Glass", P.srgb(40, 110, 240), reflejo=0.3, transparencia=0.15)

# ----------------------------------------------------------------------------------------
# Puño: cuero con tiras en espiral, anillos dorados; pomo dorado con gemas
# ----------------------------------------------------------------------------------------
bm = bmesh.new()
mid = (GRIP_TOP + GRIP_BOTTOM) / 2
prof = []
for i in range(25):
    z = GRIP_TOP - (GRIP_TOP - GRIP_BOTTOM) * i / 24
    u = i / 24
    r = 0.078 + 0.012 * math.sin(u * math.pi)  # más gordo en el centro
    prof.append((r, z))
P.lathe(bm, prof, segs=40)
P.obj("Puno", bm, "Leather", P.srgb(58, 36, 26))

bm = bmesh.new()
cl = P.colors(bm)
for hand, rgb in ((1, (1, 1, 1)), (-1, (0.8, 0.8, 0.8))):
    pts = []
    turns = 4.5
    for i in range(161):
        u = i / 160
        z = GRIP_TOP - 0.04 - (GRIP_TOP - GRIP_BOTTOM - 0.08) * u
        r = 0.078 + 0.012 * math.sin(u * math.pi) + 0.004
        a = hand * u * turns * math.tau
        pts.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
    P.sweep(bm, pts, lambda u: 0.012, segs=8, layer=cl, rgb=rgb, ry=lambda u: 0.006)
P.obj("Tira", bm, "Leather", P.srgb(96, 62, 40))

bm = bmesh.new()
for z in (GRIP_TOP + 0.01, GRIP_BOTTOM - 0.01):
    P.lathe(bm, [(0.075, z + 0.035), (0.1, z + 0.025), (0.105, z), (0.1, z - 0.025), (0.075, z - 0.035)], segs=40)
pz = GRIP_BOTTOM - 0.16
P.lathe(bm, [(0.0, pz + 0.13), (0.05, pz + 0.12), (0.11, pz + 0.07), (0.135, pz), (0.11, pz - 0.07),
             (0.06, pz - 0.11), (0.05, pz - 0.13), (0.06, pz - 0.15), (0.045, pz - 0.18), (0.0, pz - 0.19)], segs=40, sy=0.85)
P.obj("Pomo", bm, "Metal", ORO, reflejo=0.1)
bm = bmesh.new()
for face in (1, -1):
    P.gem(bm, (0, face * 0.112, pz), 0.05, 0.022, 0.04, axis="Y", sign=face, facets=8)
P.obj("GemaPomo", bm, "Glass", P.srgb(40, 110, 240), reflejo=0.3, transparencia=0.15)

P.finish("Espada", OUT, {"largo": L})
if RENDER:
    P.render(RENDER, [
        ("entera", (0.3, -8.0, 1.1), (0, 0, 1.1), 32),
        ("guarda", (0.6, -1.3, 0.1), (0, 0, -0.1), 40),
        ("punta", (0.4, -1.2, 2.9), (0, 0, 3.0), 40),
        ("puno", (0.5, -1.1, -0.8), (0, 0, -0.75), 42),
    ])
