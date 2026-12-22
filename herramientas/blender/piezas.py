# Piezas comunes para modelar armas por código en Blender (las usan espada.py y carmesi.py).
# Convenio: Z de Blender = a lo largo de la hoja (Y en Roblox), X = ancho de la hoja,
# Y = grosor (en Roblox, -Z). 1 unidad = 1 stud.
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import exportar  # noqa: E402

COL = None


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else "Malla.lua"
    render = argv[1] if len(argv) > 1 else None
    return out, render


def setup(name):
    global COL
    bpy.ops.wm.read_factory_settings(use_empty=True)
    COL = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(COL)
    return COL


def srgb(r, g, b):
    return [r / 255, g / 255, b / 255]


def obj(name, bm, material, color, reflejo=0.0, transparencia=0.0):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    COL.objects.link(ob)
    ob["material"] = material
    ob["color"] = color
    ob["reflejo"] = reflejo
    ob["transparencia"] = transparencia
    return ob


def colors(bm):
    return bm.loops.layers.color.get("Col") or bm.loops.layers.color.new("Col")


def paint(layer, face, rgb):
    for lp in face.loops:
        lp[layer] = (rgb[0], rgb[1], rgb[2], 1.0)


def outward_axis(bm, faces=None):
    """Orienta cada cara hacia fuera del eje Z (para hojas hechas de franjas sueltas, donde
    recalc_face_normals no sabe qué es fuera)."""
    for f in faces or bm.faces:
        f.normal_update()
        c = f.calc_center_median()
        if f.normal.dot(Vector((c.x, c.y, 0))) < 0:
            f.normal_flip()


def bevel(ob, width, segments=2, angle=30):
    m = ob.modifiers.new("Bisel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    return m


def subsurf(ob, levels=1):
    m = ob.modifiers.new("Suave", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    return m


# ----------------------------------------------------------------------------------------
# Hoja: secciones -> franjas con aristas vivas entre ellas (cada franja con su color)
# ----------------------------------------------------------------------------------------
def strips(bm, layer, rings, strips_def, tip=None, smooth=True):
    """rings: lista de dicts nombre->Vector. strips_def: lista (a, b, rgb). Cada franja es una
    tira de quads entre los puntos a y b de cada anillo; con tip, se cierra en la punta."""
    for a_key, b_key, rgb in strips_def:
        prev = None
        for r in rings:
            va = bm.verts.new(r[a_key])
            vb = bm.verts.new(r[b_key])
            if prev:
                f = bm.faces.new((prev[0], prev[1], vb, va))
                f.smooth = smooth
                paint(layer, f, rgb)
            prev = (va, vb)
        if tip is not None:
            vt = bm.verts.new(tip)
            f = bm.faces.new((prev[0], prev[1], vt))
            f.smooth = smooth
            paint(layer, f, rgb)


def cap(bm, layer, ring, keys, rgb):
    vs = [bm.verts.new(ring[k]) for k in keys]
    f = bm.faces.new(vs)
    paint(layer, f, rgb)


# ----------------------------------------------------------------------------------------
# Sólidos
# ----------------------------------------------------------------------------------------
def lathe(bm, profile, segs=48, sx=1.0, sy=1.0, smooth=True, layer=None, rgb=None, center=(0, 0)):
    """Revoluciona un perfil [(r, z), ...] alrededor de Z (de arriba abajo o al revés)."""
    rings = []
    for r, z in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((center[0], center[1], z))])
        else:
            rings.append([bm.verts.new((center[0] + math.cos(i / segs * math.tau) * r * sx,
                                        center[1] + math.sin(i / segs * math.tau) * r * sy, z))
                          for i in range(segs)])
    faces = []
    for a, b in zip(rings, rings[1:]):
        if len(a) == 1 and len(b) == 1:
            continue
        for i in range(segs):
            j = (i + 1) % segs
            if len(a) == 1:
                f = bm.faces.new((a[0], b[i], b[j]))
            elif len(b) == 1:
                f = bm.faces.new((a[i], a[j], b[0]))
            else:
                f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.smooth = smooth
            faces.append(f)
            if layer is not None:
                paint(layer, f, rgb)
    return faces


def ellipsoid(bm, center, radii, u=32, v=16, smooth=True, layer=None, rgb=None):
    res = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    for vt in res["verts"]:
        vt.co = Vector((vt.co.x * radii[0], vt.co.y * radii[1], vt.co.z * radii[2])) + Vector(center)
    faces = {f for vt in res["verts"] for f in vt.link_faces}
    for f in faces:
        f.smooth = smooth
        if layer is not None:
            paint(layer, f, rgb)
    return res["verts"]


def frames(points):
    """Marcos (tangente, normal, binormal) a lo largo de una curva, con transporte paralelo."""
    out = []
    n_prev = None
    for i, p in enumerate(points):
        if i == 0:
            t = (points[1] - p).normalized()
        elif i == len(points) - 1:
            t = (p - points[i - 1]).normalized()
        else:
            t = (points[i + 1] - points[i - 1]).normalized()
        if n_prev is None:
            ref = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
            n = (ref - t * ref.dot(t)).normalized()
        else:
            n = (n_prev - t * n_prev.dot(t)).normalized()
        b = t.cross(n)
        out.append((t, n, b))
        n_prev = n
    return out


def sweep(bm, points, radius, segs=20, smooth=True, layer=None, rgb=None, caps=True, ry=None):
    """Tubo a lo largo de points; radius(u) y ry(u) (opcional, elíptico) con u en 0..1."""
    fr = frames(points)
    rings = []
    n = len(points)
    for k, (p, (t, nn, b)) in enumerate(zip(points, fr)):
        u = k / (n - 1)
        r = radius(u)
        r2 = ry(u) if ry else r
        rings.append([bm.verts.new(p + nn * math.cos(i / segs * math.tau) * r2 + b * math.sin(i / segs * math.tau) * r)
                      for i in range(segs)])
    for a, c in zip(rings, rings[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            f = bm.faces.new((a[i], a[j], c[j], c[i]))
            f.smooth = smooth
            if layer is not None:
                paint(layer, f, rgb)
    if caps:
        for ring, rev in ((rings[0], True), (rings[-1], False)):
            f = bm.faces.new(list(reversed(ring)) if rev else ring)
            f.smooth = False
            if layer is not None:
                paint(layer, f, rgb)
    return rings


def bezier(p0, p1, p2, p3, n):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        pts.append(p0 * a + p1 * b + p2 * c + p3 * d)
    return pts


def gem(bm, center, radius, depth_up, depth_down, axis="Y", sign=1, facets=8, layer=None, rgb=None):
    """Gema tallada (corona con mesa y pabellón en punta), mirando a sign*axis."""
    table_r = radius * 0.55
    prof = [(table_r, depth_up), (radius, 0.0), (0.0, -depth_down)]
    verts_before = set(bm.verts)
    rings = []
    for r, z in prof:
        if r == 0:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            off = math.pi / facets if z > 0 else 0
            rings.append([bm.verts.new((math.cos(i / facets * math.tau + off) * r,
                                        math.sin(i / facets * math.tau + off) * r, z)) for i in range(facets)])
    faces = [bm.faces.new(rings[0])]
    for i in range(facets):
        j = (i + 1) % facets
        faces.append(bm.faces.new((rings[0][i], rings[1][i], rings[1][j])))
        faces.append(bm.faces.new((rings[0][i], rings[1][j], rings[0][j])))
        faces.append(bm.faces.new((rings[1][j], rings[1][i], rings[2][0])))
    new = [v for v in bm.verts if v not in verts_before]
    if axis == "Y":
        rot = Matrix.Rotation(-sign * math.pi / 2, 3, "X")
    elif axis == "X":
        rot = Matrix.Rotation(sign * math.pi / 2, 3, "Y")
    else:
        rot = Matrix.Identity(3) if sign > 0 else Matrix.Rotation(math.pi, 3, "X")
    for v in new:
        v.co = rot @ v.co + Vector(center)
    for f in faces:
        f.smooth = False
        if layer is not None:
            paint(layer, f, rgb)
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return faces


def finish(name, out, extra=None):
    exportar.export(name, out, extra)


# ----------------------------------------------------------------------------------------
# Render de comprobación (Eevee), para revisar el modelo sin abrir Roblox
# ----------------------------------------------------------------------------------------
def render(path, shots):
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    for ob in COL.all_objects:
        mat = bpy.data.materials.new(ob.name)
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        c = ob["color"]
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[1].default_value = (c[0], c[1], c[2], 1)
        if ob.data.color_attributes:
            attr = nt.nodes.new("ShaderNodeVertexColor")
            attr.layer_name = "Col"
            nt.links.new(attr.outputs[0], mix.inputs[2])
        else:
            mix.inputs[2].default_value = (1, 1, 1, 1)
        nt.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
        if ob["material"] == "Metal":
            bsdf.inputs["Metallic"].default_value = 0.85
            bsdf.inputs["Roughness"].default_value = 0.3
        if ob["material"] in ("Neon", "Glass"):
            bsdf.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1)
            bsdf.inputs["Emission Strength"].default_value = 3.0 if ob["material"] == "Neon" else 0.6
        ob.data.materials.append(mat)
    world = bpy.data.worlds.new("Mundo")
    scene.world = world
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.09, 0.13, 1)
    sun = bpy.data.objects.new("Sol", bpy.data.lights.new("Sol", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(40), math.radians(20), math.radians(30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    base, ext = os.path.splitext(path)
    for name, pos, look, lens in shots:
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        scene.render.filepath = f"{base}_{name}{ext}"
        bpy.ops.render.render(write_still=True)
