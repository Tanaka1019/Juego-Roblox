# Exporta objetos de Blender a módulos Lua para el juego (src/shared/Mallas/<Nombre>.lua).
# Cada objeto es una pieza con un material de Roblox; la geometría va con normales (sombreado
# suave donde toca) y colores por vértice. En el juego, Malla.lua la reconstruye con EditableMesh,
# así no hace falta subir mallas a Roblox.
#
# Convenio de ejes: en Blender Z es arriba; en Roblox Y es arriba. Se convierte (x, y, z) de
# Blender a (x, z, -y) de Roblox. Unidades: 1 unidad de Blender = 1 stud.
import bpy
import bmesh
import math
import base64
import os
import struct


def _r(v, d=4):
    s = f"{v:.{d}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def mesh_data(obj):
    """Triángulos de un objeto ya evaluado (con modificadores), en coordenadas de mundo."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.verts.ensure_lookup_table()
    mw = obj.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    color_layer = bm.loops.layers.color.active or bm.loops.layers.float_color.active
    smooth_angle = obj.get("suave", 40)
    verts = {}  # clave -> índice
    vlist = []
    tris = []
    for f in bm.faces:
        idx = []
        for loop in f.loops:
            co = mw @ loop.vert.co
            if f.smooth:
                n = nm @ loop.vert.normal
            else:
                n = nm @ f.normal
            n = n.normalized()
            if color_layer is not None:
                c = loop[color_layer]
                col = (c[0], c[1], c[2])
            else:
                col = (1, 1, 1)
            key = (
                round(co.x, 4), round(co.y, 4), round(co.z, 4),
                round(n.x, 2), round(n.y, 2), round(n.z, 2),
                round(col[0], 2), round(col[1], 2), round(col[2], 2),
            )
            i = verts.get(key)
            if i is None:
                i = len(vlist)
                verts[key] = i
                vlist.append(key)
            idx.append(i)
        tris.append(idx)
    bm.free()
    ev.to_mesh_clear()
    return vlist, tris


def piece_bin(obj):
    """Pieza en binario: posiciones uint16 cuantizadas en su caja, índice de color uint8 por
    vértice y triángulos uint16. Las normales las calcula Roblox (las aristas vivas ya tienen
    vértices separados)."""
    vlist, tris = mesh_data(obj)
    pts = [(k[0], k[2], -k[1]) for k in vlist]  # a Roblox
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    palette = []
    pidx = {}
    cols = []
    for k in vlist:
        c = (round(k[6] * 31) / 31, round(k[7] * 31) / 31, round(k[8] * 31) / 31)
        i = pidx.get(c)
        if i is None:
            i = len(palette)
            pidx[c] = i
            palette.append(c)
        cols.append(i)
    assert len(palette) < 256 and len(pts) < 65536
    out = bytearray()
    for p in pts:
        for i in range(3):
            span = hi[i] - lo[i]
            q = 0 if span < 1e-9 else round((p[i] - lo[i]) / span * 65535)
            out += struct.pack("<H", q)
    out += bytes(cols)
    for t in tris:
        out += struct.pack("<HHH", t[0], t[1], t[2])  # (x, z, -y) es un giro: no cambia el sentido de los triángulos
    meta = {
        "nombre": obj.name,
        "material": obj.get("material", "SmoothPlastic"),
        "color": list(obj.get("color", [1, 1, 1])),
        "reflejo": obj.get("reflejo", 0),
        "transparencia": obj.get("transparencia", 0),
        "min": lo, "max": hi,
        "nv": len(pts), "nt": len(tris),
        "paleta": palette,
    }
    return meta, bytes(out)


def _lua_list(vals, d=4):
    return "{ " + ", ".join(_r(v, d) for v in vals) + " }"


CHUNK = 190000


def export(collection_name, path, extra=None):
    """Escribe <path> (Malla<Nombre>.lua) y los trozos de datos <path>_N.lua (Roblox limita
    el tamaño de cada script)."""
    col = bpy.data.collections[collection_name]
    metas = []
    blob = bytearray()
    for obj in sorted(col.all_objects, key=lambda o: o.name):
        if obj.type != "MESH" or obj.hide_render:
            continue
        meta, data = piece_bin(obj)
        meta["ofs"] = len(blob)
        blob += data
        metas.append(meta)
    b64 = base64.b64encode(bytes(blob)).decode("ascii")
    base = os.path.splitext(path)[0]
    modname = os.path.basename(base)
    for old in os.listdir(os.path.dirname(path)):
        if old.startswith(modname + "_") and old.endswith(".lua"):
            os.remove(os.path.join(os.path.dirname(path), old))
    chunks = [b64[i:i + CHUNK] for i in range(0, len(b64), CHUNK)]
    for i, ch in enumerate(chunks):
        with open(f"{base}_{i + 1}.lua", "w", encoding="utf-8") as f:
            f.write(f'-- Generado por herramientas/blender (no editar a mano).\nreturn "{ch}"\n')
    total = sum(m["nt"] for m in metas)
    L = [
        "-- Generado por herramientas/blender (no editar a mano).",
        f"-- {collection_name}: {len(metas)} piezas, {total} triángulos. Los datos van en base64 en",
        f"-- {modname}_1..{len(chunks)} (cada script de Roblox tiene un tamaño máximo).",
        "return {",
        f'\tdatos = {{ {", ".join(chr(34) + modname + "_" + str(i + 1) + chr(34) for i in range(len(chunks)))} }},',
    ]
    if extra:
        for k, v in extra.items():
            L.append(f"\t{k} = {v},")
    L.append("\tpiezas = {")
    for m in metas:
        L.append("\t\t{")
        L.append(f'\t\t\tnombre = "{m["nombre"]}", material = "{m["material"]}",')
        L.append(f"\t\t\tcolor = {_lua_list(m['color'], 3)}, reflejo = {_r(m['reflejo'], 3)}, transparencia = {_r(m['transparencia'], 3)},")
        L.append(f"\t\t\tmin = {_lua_list(m['min'])}, max = {_lua_list(m['max'])},")
        L.append(f"\t\t\tnv = {m['nv']}, nt = {m['nt']}, ofs = {m['ofs']},")
        L.append("\t\t\tpaleta = { " + ", ".join(_lua_list(c, 3) for c in m["paleta"]) + " },")
        L.append("\t\t},")
    L.append("\t},")
    L.append("}")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    print(f"exportado {collection_name}: {len(metas)} piezas, {total} triángulos, {len(blob)} bytes, {len(chunks)} trozos -> {path}")
