# Espada Carmesí modelada por código en Blender: espada larga dentada, negra, con dientes
# curvos y núcleo rojo incandescente. Uso:
#   blender --background --factory-startup --python carmesi.py -- <MallaCarmesi.lua> [render.png]
import math
import os
import sys
import bmesh
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import piezas as P  # noqa: E402

OUT, RENDER = P.args()
P.setup("Carmesi")

L = 4.4
ROJO = P.srgb(255, 30, 40)
NEGRO = P.srgb(255, 255, 255)  # el color base va en la pieza; esto es el multiplicador


def half_width(z):
    z0 = L * 0.86
    if z <= z0:
        return 0.2 - 0.05 * (z / z0) ** 1.2
    a = (z - z0) / (L - z0)
    return 0.15 * (1 - a ** 1.6) ** 0.8


def thick(z):
    return 0.06 * (1 - 0.4 * z / L)


CZ0, CZ1 = 0.12, L * 0.9


def core(z):
    if z < CZ0 or z > CZ1:
        return 0.0, 0.0
    u = (z - CZ0) / (CZ1 - CZ0)
    k = min(1.0, min(u, 1 - u) * 12)
    k = math.sqrt(max(0.0, 1 - (1 - k) ** 2))
    return 0.05 * k * (1 - 0.3 * u), 0.03 * k


def section(z):
    w = half_width(z)
    h = thick(z)
    s = w - min(0.06, w * 0.6)
    cw, cd = core(z)
    cw = min(cw, s * 0.8)
    r = {}
    for side, sx in ((1, "R"), (-1, "L")):
        r["edge" + sx] = Vector((side * w, 0, z))
        for face, sy in ((1, "F"), (-1, "B")):
            r[f"bev{sx}{sy}"] = Vector((side * s, face * h, z))
            r[f"c{sx}{sy}"] = Vector((side * cw, face * h, z))
            r[f"d{sx}{sy}"] = Vector((side * cw * 0.6, face * (h - cd), z))
    return r


zs = [L * 0.86 * (i / 130) for i in range(131)]
zs += [L * 0.86 + (L - 0.01 - L * 0.86) * (i / 16) for i in range(1, 17)]
rings = [section(z) for z in zs]
TIP = Vector((0, 0, L))

FILO = P.srgb(70, 70, 80)
PLANO = P.srgb(34, 34, 40)
PARED = P.srgb(60, 14, 18)
bm = bmesh.new()
cl = P.colors(bm)
S = []
for sy in ("F", "B"):
    S += [("edgeR", f"bevR{sy}", FILO), (f"bevR{sy}", f"cR{sy}", PLANO), (f"cR{sy}", f"dR{sy}", PARED),
          (f"dL{sy}", f"cL{sy}", PARED), (f"cL{sy}", f"bevL{sy}", PLANO), (f"bevL{sy}", "edgeL", FILO)]
P.strips(bm, cl, rings, S, tip=TIP)
P.outward_axis(bm)
P.obj("Hoja", bm, "Metal", [0.55, 0.55, 0.6], reflejo=0.05)

# núcleo incandescente: el fondo del canal, en neón, y un halo transparente encima
for name, transp, lift in (("Nucleo", 0.0, 0.0), ("Halo", 0.75, 0.006)):
    bm = bmesh.new()
    for face, sy in ((1, "F"), (-1, "B")):
        prev = None
        for z, r in zip(zs, rings):
            a = r[f"dR{sy}"] + Vector((0, face * lift, 0))
            b = r[f"dL{sy}"] + Vector((0, face * lift, 0))
            if name == "Halo":
                a = r[f"cR{sy}"] + Vector((0, face * lift, 0))
                b = r[f"cL{sy}"] + Vector((0, face * lift, 0))
            va, vb = bm.verts.new(a), bm.verts.new(b)
            if prev and (a - b).length > 1e-4:
                f = bm.faces.new((prev[0], prev[1], vb, va) if face > 0 else (prev[1], prev[0], va, vb))
                f.smooth = True
            prev = (va, vb)
    P.obj(name, bm, "Neon", ROJO, transparencia=transp)

# dientes: cuchillas curvas que salen del filo y se inclinan hacia la punta
bm_t = bmesh.new()
cl_t = P.colors(bm_t)
count = 13
for side in (1, -1):
    for i in range(count):
        a = i / count
        y0 = 0.35 + a * (L * 0.82 - 0.35)
        ln = 0.3 * (1 - a * 0.5)
        out = 0.15 * (1 - a * 0.5) + (0.04 if i % 2 == 0 else 0)
        dark = i % 3 == 2
        # contorno del diente en el plano XZ: base sobre el filo, lomo cóncavo, punta en gancho
        n = 10
        base_z0, base_z1 = y0, y0 + ln
        edge_x = lambda z: side * (half_width(z) - 0.005)
        tip = Vector((side * (half_width(base_z1) + out), 0, base_z1 + ln * 0.15))
        pts_front = []  # borde que mira a la punta (cóncavo)
        pts_back = []  # borde que mira al puño (convexo)
        for k in range(n + 1):
            u = k / n
            # trasero: de la base baja a la punta con curva convexa
            zb = base_z0 + (tip.z - base_z0) * u ** 1.4
            xb = edge_x(base_z0) + (tip.x - edge_x(base_z0)) * math.sin(u * math.pi / 2)
            pts_back.append(Vector((xb, 0, zb)))
            zf = base_z1 + (tip.z - base_z1) * u
            xf = edge_x(base_z1) + (tip.x - edge_x(base_z1)) * u ** 1.8
            pts_front.append(Vector((xf, 0, zf)))
        outline = pts_back + list(reversed(pts_front[:-1]))
        center = sum(outline, Vector()) / len(outline)
        thick0 = thick(y0) * 0.75
        top, bot, mid = [], [], []
        for p in outline:
            d = abs(p.x) - abs(edge_x(p.z))
            t = thick0 * max(0.0, 1 - d / (out * 1.05))
            top.append(bm_t.verts.new((p.x, t, p.z)))
            bot.append(bm_t.verts.new((p.x, -t, p.z)))
        ridge_t = bm_t.verts.new((center.x, thick0 * 0.7, center.z))
        ridge_b = bm_t.verts.new((center.x, -thick0 * 0.7, center.z))
        m = len(outline)
        rgb = (0.45, 0.06, 0.08) if dark else (1, 1, 1)
        for k in range(m):
            j = (k + 1) % m
            for f in (bm_t.faces.new((top[k], top[j], ridge_t)), bm_t.faces.new((bot[j], bot[k], ridge_b)),
                      bm_t.faces.new((top[j], top[k], bot[k], bot[j]))):
                f.smooth = False
                P.paint(cl_t, f, rgb)
bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces[:])
P.obj("Dientes", bm_t, "Neon", ROJO)

# punta roja
bm = bmesh.new()
ztip0 = L * 0.9
tip_rings = [r for z, r in zip(zs, rings) if z >= ztip0]
P.strips(bm, P.colors(bm), tip_rings, [(a, b, (1, 1, 1)) for a, b, _ in S], tip=TIP)
for v in bm.verts:
    # un pelín por fuera de la hoja para que se vea encima
    v.co.y *= 1.06
    v.co.x *= 1.03
P.outward_axis(bm)
P.obj("Punta", bm, "Neon", ROJO)

# ----------------------------------------------------------------------------------------
# Guarda en V negra con puntas rojas en forma de lágrima y gema central
# ----------------------------------------------------------------------------------------
bm = bmesh.new()
for side in (1, -1):
    pts = P.bezier(Vector((side * 0.05, 0, -0.03)), Vector((side * 0.3, 0, -0.04)),
                   Vector((side * 0.52, 0, 0.08)), Vector((side * 0.66, 0, 0.32)), 30)
    P.sweep(bm, pts, lambda u: 0.05 * (1 - 0.5 * u) + 0.01, segs=20, ry=lambda u: 0.09 * (1 - 0.55 * u) + 0.015, caps=False)
    # púas pequeñas hacia abajo
    for k in (0.35, 0.65):
        p = pts[int(k * 30)]
        P.sweep(bm, [p, p + Vector((side * 0.04, 0, -0.14 * (1.2 - k)))], lambda u: 0.03 * (1 - u) + 0.002, segs=12)
P.lathe(bm, [(0.0, 0.05), (0.1, 0.04), (0.16, -0.03), (0.1, -0.1), (0.0, -0.11)], segs=40, sy=0.65)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
P.obj("Guarda", bm, "Metal", P.srgb(20, 20, 24), reflejo=0.08)

bm = bmesh.new()
for side in (1, -1):
    c = Vector((side * 0.68, 0, 0.37))
    up = Vector((side * 0.35, 0, 1)).normalized()
    pts = [c - up * 0.08 + up * (0.24 * i / 12) for i in range(13)]
    P.sweep(bm, pts, lambda u: 0.055 * math.sin(math.pi * min(1, u * 1.15)) ** 0.7 + 0.002, segs=18)
P.obj("PuntaGuarda", bm, "Neon", ROJO)
bm = bmesh.new()
for face in (1, -1):
    P.gem(bm, (0, face * 0.1, -0.03), 0.07, 0.025, 0.05, axis="Y", sign=face, facets=6)
P.obj("Gema", bm, "Neon", ROJO, transparencia=0.05)

# ----------------------------------------------------------------------------------------
# Puño de cuero rojo oscuro con tiras negras cruzadas; pomo negro con púa roja
# ----------------------------------------------------------------------------------------
bm = bmesh.new()
P.lathe(bm, [(0.07, -0.1 - 0.95 * i / 20) for i in range(21)], segs=32)
P.obj("Puno", bm, "Leather", P.srgb(76, 8, 14))
bm = bmesh.new()
for hand in (1, -1):
    pts = []
    for i in range(141):
        u = i / 140
        z = -0.14 - 0.86 * u
        a = hand * u * 3.5 * math.tau
        pts.append(Vector((math.cos(a) * 0.074, math.sin(a) * 0.074, z)))
    P.sweep(bm, pts, lambda u: 0.014, segs=8, ry=lambda u: 0.006)
P.obj("Tira", bm, "Leather", P.srgb(12, 12, 14))
bm = bmesh.new()
P.lathe(bm, [(0.0, -1.03), (0.06, -1.035), (0.1, -1.08), (0.095, -1.16), (0.06, -1.2), (0.0, -1.21)], segs=32, sy=0.85)
P.lathe(bm, [(0.08, -0.08), (0.09, -0.1), (0.09, -0.13), (0.08, -0.15)], segs=32)
P.obj("Pomo", bm, "Metal", P.srgb(18, 18, 22), reflejo=0.08)
bm = bmesh.new()
P.lathe(bm, [(0.0, -1.19), (0.05, -1.2), (0.0, -1.43)], segs=6, smooth=False)
P.obj("PuntaPomo", bm, "Neon", ROJO)

P.finish("Carmesi", OUT, {"largo": L})
if RENDER:
    P.render(RENDER, [
        ("entera", (0.3, -9.5, 1.4), (0, 0, 1.4), 32),
        ("guarda", (0.7, -1.5, 0.2), (0, 0, 0.0), 40),
        ("punta", (0.4, -1.4, 3.8), (0, 0, 3.9), 40),
        ("dientes", (0.6, -1.6, 1.4), (0.1, 0, 1.4), 38),
    ])
