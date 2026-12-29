"""Siêu Lính Gác, a biscuit sentry for Card War. Blender 5.3.
blender -b --factory-startup --python build_sieulinhgac.py -- OUTPUT_DIR [--render] [--spin]
Coordinates follow the front drawing at 1 unit per pixel. Z is height above
the sole, -Y faces the camera. The display plinth stays out of the GLB.
"""

import random
import sys
from contextlib import contextmanager
from itertools import pairwise
from math import cos, exp, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix
from mathutils import Vector as V

ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = Path(ARGS[0]).resolve() if ARGS else Path(__file__).resolve().parent / "SieuLinhGac"
OUT.mkdir(exist_ok=True, parents=True)
BLOCK = "--block" in ARGS
GAME = False
S = 0.004
R = random.Random(518)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
I = Matrix.Identity(3)
O = V((0, 0, 0))
BASE, AXES = O, I
points, faces, pigments, bones, groups = [], [], [], {}, {}
joint = "Root"

# PBR swatches are also the fallback colors in the standard Creature3DHost.
PALETTE = {
    "Cookie": ("e8ac66", 0.73),
    "Wafer": ("f6bd6a", 0.64),
    "Crust": ("b76633", 0.60),
    "Honey": ("ffda89", 0.57),
    "Cocoa": ("743524", 0.43),
    "Ganache": ("86452f", 0.36),
    "Milk": ("a35b3d", 0.45),
    "Fudge": ("51221c", 0.46),
    "Icing": ("fff5de", 0.34),
    "Vanilla": ("fffdf5", 0.26),
    "Jam": ("431321", 0.47),
    "Licorice": ("211423", 0.22),
    "Cherry": ("eb3a52", 0.25),
    "Berry": ("ff709b", 0.26),
    "Petal": ("ffadba", 0.30),
    "Lemon": ("ffcf2c", 0.29),
    "Orange": ("ff8126", 0.28),
    "Mint": ("57cc91", 0.28),
    "Blue": ("36bbf2", 0.22),
    "Grape": ("bd75cf", 0.29),
}
CANDY = ["Mint", "Blue", "Lemon", "Berry", "Orange", "Cherry", "Grape"]


def rot(x=0, y=0, z=0):
    return Euler(tuple(map(radians, (x, y, z))), "XYZ").to_matrix()


@contextmanager
def space(p, axes=I):
    global BASE, AXES
    prev = BASE, AXES
    BASE, AXES = BASE + AXES @ V(p), AXES @ axes
    try:
        yield
    finally:
        BASE, AXES = prev


def register(name, parent, p, length=12):
    global joint
    bones[name] = (parent, BASE + AXES @ V(p), length)
    joint = name


def use(name):
    global joint
    joint = name


def vert(p):
    i = len(points)
    points.append(BASE + AXES @ V(p))
    groups.setdefault(joint, []).append(i)
    return i


def face(f, mat):
    faces.append(tuple(f))
    pigments.append(mat)


def loft(rings, mat, caps=True):
    ids = [[vert(p) for p in row] for row in rings]
    n = len(ids[0])
    for j, (a, b) in enumerate(pairwise(ids)):
        for k in range(n):
            face((a[k - 1], a[k], b[k], b[k - 1]), mat(j, k) if callable(mat) else mat)
    if caps:
        for j, idx in [(0, 0), (len(ids) - 2, -1)]:
            face(ids[idx], mat(j, 0) if callable(mat) else mat)
    return ids


def rounded(w, d, r, n=3, lines=1):
    """Sample a rounded rectangle with additional points on straight runs."""
    a, b = w * 0.5, d * 0.5
    r = max(0.01, min(r, a - 0.01, b - 0.01))
    ring = []
    for i, (x, y) in enumerate(((a - r, b - r), (-a + r, b - r), (-a + r, -b + r), (a - r, -b + r))):
        for k in range(n + 1):
            u = (i + k / n) * pi / 2
            ring.append((x + r * cos(u), y + r * sin(u)))
        px, py = ring[-1]
        for k in range(1, lines):
            ring.append(
                (px - (2 * x * k / lines if i % 2 == 0 else 0), py - (2 * y * k / lines if i % 2 else 0))
            )
    return ring


def box(p, size, mat, b=2, n=2, axes=I, corner=None, rough=0, flare=0):
    w, d, h = size
    if GAME:
        n, rough = (2 if w >= 48 and d >= 36 else 1), 0
        if min(size) < 4:
            with space(p, axes):
                loft(
                    [
                        [
                            (x, y, z)
                            for x, y in [
                                (w / 2, d / 2),
                                (-w / 2, d / 2),
                                (-w / 2, -d / 2),
                                (w / 2, -d / 2),
                            ]
                        ]
                        for z in [-h / 2, h / 2]
                    ],
                    mat,
                )
            return
    b = min(b, min(size) * 0.48)
    r = corner or b * 1.08
    with space(p, axes):
        rings = []
        for s in (-1, 1):
            for k in range(n + 1):
                u = (n - k if s < 0 else k) / n * pi * 0.5
                cut = b * (1 - cos(u))
                z = s * (h / 2 - b + b * sin(u))
                ring = rounded(
                    w - 2 * cut - flare * z / h,
                    d - 2 * cut - flare * z / h,
                    r - cut,
                    n,
                    4 if rough else 1,
                )
                rings.append(
                    [
                        (
                            x + R.uniform(-rough, rough),
                            y + R.uniform(-rough, rough),
                            z + R.uniform(-rough, rough),
                        )
                        for x, y in ring
                    ]
                    if rough
                    else [(x, y, z) for x, y in ring]
                )
        loft(rings, mat)


def lathe(p, profile, mat, n=14, axes=I):
    if GAME:
        n = min(12, max(4, n // 2))
        if not callable(mat):
            if len(profile) == 4:
                profile = [(profile[0][0], profile[1][1]), (profile[-1][0], profile[-2][1])]
            elif len(profile) > 4:
                profile = [profile[0], profile[2], profile[4], profile[5]]
    with space(p, axes):
        loft(
            [[(r * cos(tau * i / n), r * sin(tau * i / n), z) for i in range(n)] for z, r in profile], mat
        )


def ball(p, r, mat, n=12, m=8, axes=I):
    a, b, c = (r, r, r) if isinstance(r, (float, int)) else r
    if GAME:
        if joint.startswith("Eye"):
            n, m = (14, 9) if a > 10 else (9, 5)
        elif max(a, b, c) < 2.9:
            return
        else:
            n, m = (10, 6) if max(a, b, c) > 6 else (6, 3)
    with space(p, axes):
        rr = []
        for j in range(1, m):
            u = (j / m - 0.5) * pi
            rr.append(
                [
                    (a * cos(u) * cos(tau * i / n), b * cos(u) * sin(tau * i / n), c * sin(u))
                    for i in range(n)
                ]
            )
        ids = loft(rr, mat, False)
        for k in [-1, 0]:
            pole = vert((0, 0, c if k else -c))
            for i in range(n):
                face((ids[k][i - 1], ids[k][i], pole), mat)


def band(a, b, r, mat, bevel=0.6, n=12):
    if GAME and r < 2:
        r = max(1.65, r)
    v = V(b) - V(a)
    L = v.length
    e = min(bevel, r * 0.7, L * 0.4)
    lathe(a, [(0, r - e), (e, r), (L - e, r), (L, r - e)], mat, n, Z.rotation_difference(v).to_matrix())


def curve(ctrl, res=4):
    pts = [V(v) for v in ctrl]
    pts = [pts[0]] + pts + [pts[-1]]
    out = []
    for a, b, c, d in zip(pts, pts[1:], pts[2:], pts[3:]):
        for i in range(res):
            t = i / res
            out.append(
                0.5
                * (
                    2 * b
                    + (c - a) * t
                    + (2 * a - 5 * b + 4 * c - d) * t * t
                    + (3 * b - a - 3 * c + d) * t**3
                )
            )
    return out + [pts[-2]]


def tube(path, r, mat, n=8, turn=0, up=Y, closed=False):
    """Parallel-transport rings. A rotating cross section traces peppermint stripes."""
    if GAME:
        if not callable(r) and r < 0.6:
            return
        if turn:
            step = 3 if joint == "Sceptre" else 2
            if joint == "Torso":
                step = 6
        else:
            step = 3 if len(path) > 10 else 1
            n = 4 if n <= 8 else 7
            if mat == "Wafer" and len(path) == 2:
                n = 3
        path = path[:-1:step] + [path[-1]]
    path = [V(p) for p in path]
    reference = up
    rings = []
    distance = 0
    for i, p in enumerate(path):
        tangent = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if abs(reference.dot(tangent)) > 0.995:
            reference = tangent.orthogonal()
        side = tangent.cross(reference).normalized()
        reference = side.cross(tangent).normalized()
        if i:
            distance += (p - path[i - 1]).length
        phase = tau * distance / turn if turn else 0
        rad = r(i / (len(path) - 1)) if callable(r) else r
        rings.append(
            [
                p + rad * (reference * cos(phase + k * tau / n) + side * sin(phase + k * tau / n))
                for k in range(n)
            ]
        )
    loft(rings, mat, not closed)


def line(coords, r, mat, n=8, res=4):
    tube(curve(coords, res), r, mat, n)


def twist(path, r, a, b, pitch, n=12):
    if GAME and n != 40:
        n = 8
    tube(
        path,
        r,
        lambda j, k: a if k % (4 if n == 40 else n // 2) < (2 if n == 40 else n // 4) else b,
        n,
        pitch,
    )


def piece(a, b, wide, deep, mat, bv=3):
    vec = V(b) - V(a)
    box((V(a) + V(b)) / 2, (wide, deep, vec.length), mat, bv, 2, Z.rotation_difference(-vec).to_matrix())


def skeleton():
    register("Root", None, O, 25)
    register("Torso", "Root", (0, 0, 174), 28)
    register("Head", "Torso", (0, -2, 303), 24)
    for s, suf in [(-1, "R"), (1, "L")]:
        register("Eye." + suf, "Head", (23 * s, -46, 357))
        register("Brow." + suf, "Head", (23 * s, -47, 379))
        register("Upper." + suf, "Torso", (s * 71, 0, 286), 20)
        register("Forearm." + suf, "Upper." + suf, (s * 94, -4, 225), 18)
        register("Hand." + suf, "Forearm." + suf, (-106, -62, 224) if s < 0 else (101, -17, 166))
        register("Thigh." + suf, "Root", (s * 31, 0, 165))
        register("Shin." + suf, "Thigh." + suf, (s * 45, 0, 96))
        register("Foot." + suf, "Shin." + suf, (s * 45, 0, 22))
    register("Tongue", "Head", (18, -49, 323))
    register("Sceptre", "Hand.R", (-110, -68, 224), 20)
    register("Crest", "Head", (0, 0, 399))


def head():
    use("Head")
    box((0, -4, 350), (96, 84, 95), "Cookie", 9, 4, rough=0.42)
    for s in (-1, 1):
        box((s * 52, -5, 349), (14, 29, 26), "Berry", 4, 3)
    if BLOCK:
        box((0, -4, 395), (100, 88, 13), "Icing", 5)
        for s in (-1, 1):
            band((s * 34, 0, 398), (s * 48, 0, 450), 4, "Cherry")
        return
    face_details()
    crown()


def body():
    use("Torso")
    band((0, 0, 289), (0, 0, 311), 26, "Cherry", 2, 24)
    box((0, 1, 262), (119, 81, 69), "Cocoa", 8, 3)
    box((0, 0, 207), (103, 69, 60), "Cookie", 8, 3, rough=0.38)
    box((0, 0, 170), (107, 72, 29), "Ganache", 8, 3)
    ball((0, 0, 163), (41, 30, 24), "Cocoa")
    if BLOCK:
        box((0, 0, 226), (108, 72, 12), "Icing", 4)
        return
    armour()


def arms():
    for s, suf in [(-1, "R"), (1, "L")]:
        use("Upper." + suf)
        with space((80 * s, 0, 288), rot(-4, -s * 18, 0)):
            box((0, 0, 0), (45, 55, 43), "Ganache", 7, 3, flare=6)
            box((0, 0, -39), (34, 36, 44), "Cookie", 3)
            if not BLOCK:
                shoulder(s)
        use("Forearm." + suf)
        with space((94 * s, -4, 225), rot(90, 0, 0)):
            ball(O, (17, 16, 16), "Berry")
            if not BLOCK:
                elbow()
        if s == 1:
            with space((100, -11, 196), rot(-14, -9, -9)):
                box((0, 0, 0), (40, 44, 49), "Milk", 4)
                if not BLOCK:
                    forearm()
            use("Hand.L")
            with space((101, -18, 150), rot(-16, 14, -15)):
                fist(False)
        else:
            piece((-94, -6, 225), (-106, -63, 224), 37, 36, "Milk", 4)
            use("Hand.R")
            with space((-110, -68, 224), rot(0, -4, 0)):
                fist(True)


def fist(grip):
    if BLOCK:
        box(O, (41, 36, 42), "Cocoa", 5)
        return
    fingers(grip)


def legs():
    for s, suf in [(-1, "R"), (1, "L")]:
        use("Thigh." + suf)
        with space((38 * s, 0, 132), rot(0, -s * 12, s * 9)):
            if BLOCK:
                box(O, (43, 47, 57), "Cookie", 4)
            else:
                thigh(s)
        use("Shin." + suf)
        with space((45 * s, 0, 0), rot(0, 0, s * 10)):
            band((0, 21, 96), (0, -23, 96), 16, "Wafer", 2, 18)
            box((0, 0, 56), (49, 53, 57), "Cocoa", 5)
            if not BLOCK:
                greave(s)
        use("Foot." + suf)
        with space((46 * s, 0, 0), rot(0, 0, s * 14)):
            box((0, -12, 11), (58, 85, 22), "Cookie", 7, 3, corner=15)
            box((0, -3, 22), (52, 59, 14), "Cookie", 6, 3)
            if not BLOCK:
                boot(s)


def staff():
    use("Sceptre")
    with space((-96, -68, 0), rot(0, -3.65, 0)):
        if BLOCK:
            band((0, 0, 1), (0, 0, 308), 6, "Honey")
            ball((0, 0, 327), 26, "Berry")
            lathe((0, 0, 352), [(0, 6), (23, 15), (75, 0.5)], "Petal")
            return
        sceptre()


def make_mesh():
    mesh = bpy.data.meshes.new("Chocolate • wafer • boiled sugar")
    mesh.from_pydata([v * S for v in points], [], faces)
    mesh.update()
    mats = list(dict.fromkeys(pigments))
    for key in mats:
        hexcol, roughness = PALETTE[key]
        mat = bpy.data.materials.new(key)
        col = [((u / 255 + 0.055) / 1.055) ** 2.4 for u in bytes.fromhex(hexcol)] + [1]
        mat.diffuse_color = col
        bs = mat.node_tree.nodes["Principled BSDF"]
        bs.inputs["Base Color"].default_value = col
        bs.inputs["Roughness"].default_value = roughness
        mesh.materials.append(mat)
    for poly, col in zip(mesh.polygons, pigments):
        poly.material_index = mats.index(col)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.set_sharp_from_angle(angle=radians(56))
    mesh.update()
    obj = bpy.data.objects.new("Siêu Lính Gác", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mod = obj.modifiers.new("Broad biscuit faces", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 25
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print(len(mesh.vertices), "vertices", len(mesh.loop_triangles), "triangles", len(mats), "materials")
    return obj


def build():
    points.clear()
    faces.clear()
    pigments.clear()
    bones.clear()
    groups.clear()
    R.seed(518)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    skeleton()
    head()
    body()
    arms()
    legs()
    staff()
    return make_mesh()


def camera(scene):
    data = bpy.data.cameras.new("Orthographic")
    ob = bpy.data.objects.new("Camera", data)
    bpy.context.collection.objects.link(ob)
    scene.camera = ob
    data.type = "ORTHO"
    return ob


def angle(ob, yaw, pitch, center, scale):
    ob.rotation_euler = (radians(90 - pitch), 0, radians(yaw))
    ob.location = V(center) * S + ob.rotation_euler.to_matrix() @ Z * 5
    ob.data.ortho_scale = scale * S


def proof():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x = 490
    sc.render.resolution_y = 800
    sc.render.resolution_percentage = 100
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_cavity = True
    sc.display.shading.cavity_type = "BOTH"
    sc.view_settings.view_transform = "Standard"
    cam = camera(sc)
    for i, yaw in enumerate([0, 90]):
        angle(cam, yaw, 0, (-5, -10, 227), 490)
        sc.render.filepath = str(OUT / f"block{i}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__" and BLOCK:
    build()
    proof()


# Rolled icing follows the entire perimeter. Each drip has its own width,
# rounded tip and height, with a little waviness between the large drops.
def glaze(p, w, d, r, h, mat, drops, steps=20):
    with space(p):
        rings = []
        for inset, t, dz in [
            (3, 0, 2.4),
            (1.45, 0, 0.05),
            (-0.4, 0, 0.8),
            (-1.05, 0, 2.7),
            (-0.44, 0.72, 0),
            (0.38, 1, -1.7),
            (2.5, 1, -0.35),
            (5, 1, 0),
        ]:
            ring = []
            if GAME and inset not in (1.45, -1.05, 0.38, 5):
                continue
            for x, y in rounded(
                w - 2 * inset, d - 2 * inset, r - inset, 2 if GAME else 5, steps if GAME else steps * 2
            ):
                edge = -1.2 * sin(0.15 * x - 0.09 * y) - 0.6 * cos(0.22 * y + 0.24 * x)
                for cx, cy, l, b in drops:
                    offset = ((x - cx) ** 2 + (y - cy) ** 2) / b**2
                    edge -= l * exp(-(offset**1.68))
                ring.append((x, y, edge * (1 - t) + h * t + dz))
            rings.append(ring)
        loft(rings, mat)


def drops(w, d, front, back, sides):
    return (
        [(x, -d * 0.5, l, b) for x, l, b in front]
        + [(x, d * 0.5, l, b) for x, l, b in back]
        + [(sign * w * 0.5, y, l, b) for sign in [-1, 1] for y, l, b in sides]
    )


def sprinkle(p, ang, mat, length=5, r=1.15, axes=I):
    with space(p, axes @ rot(0, ang, 0)):
        lathe(
            O,
            [
                (-length * 0.5 - r * 0.6, 0.48 * r),
                (-length * 0.5, r),
                (length * 0.5, r),
                (length * 0.5 + r * 0.6, 0.48 * r),
            ],
            mat,
            7,
        )


def scatter(w, d, h, n, z=0):
    for _ in range(n // 3 if GAME else n):
        sprinkle(
            (R.uniform(-w, w), R.uniform(-d, d), z + h),
            R.uniform(0, 180),
            R.choice(CANDY),
            R.uniform(3, 5),
            1.22,
            rot(90, 0, R.uniform(0, 180)),
        )


def spot(p, r, mat="Crust", axes=I):
    if GAME:
        if r >= 1 and joint in ("Head", "Shin.R", "Shin.L"):
            # Small toasted marks have a shallow solid backing.
            with space(p, axes):
                lathe(O, [(-0.4, r), (0.6, r)], mat, 10, rot(90, 0, 0))
        return
    # Small caramelized dimples and the lighter edge below the indentation.
    with space(p, axes):
        ball((0, 0.17, -0.36), (r * 1.16, 0.39, r * 1.25), "Honey", 7, 4)
        ball(O, (r, 0.39, r * 1.09), mat, 7, 4)


def freckles(p, w, h, axes=I, cols=5, rows=4):
    with space(p, axes):
        for i in range(cols):
            for j in range(rows):
                x = w * (i / (cols - 1) - 0.5) + R.uniform(-2.3, 2.3)
                z = h * (j / (rows - 1) - 0.5) + R.uniform(-2.3, 2.3)
                spot((x, -0.04, z), R.uniform(0.85, 1.65))


def strip_solid(outline, y, depth, mat):
    # A solid relief with beveled perimeter and shallow convex face.
    cx = sum(v[0] for v in outline) / len(outline)
    cz = sum(v[1] for v in outline) / len(outline)
    rings = [
        [(cx + (x - cx) * s, y + dz, cz + (z - cz) * s) for x, z in outline]
        for s, dz in [(0.94, 0.85), (1, -0.4), (0.982, -depth * 0.7), (0.943, -depth)]
    ]
    loft(rings, mat)


def face_details():
    use("Head")
    for s in [-1, 1]:
        with space((s * 59, -5, 349), rot(0, 0, s * 90)):
            box((0, 0, 0), (23, 3, 21), "Petal", 1.3, 2, corner=2)
            box((0, -1.3, 0), (20, 2.6, 18), "Berry", 1, 2, corner=2)
        with space((s * 48, 0, 350), rot(0, 0, s * 90)):
            for x, z in [
                (-29, -24),
                (-11, -32),
                (15, -31),
                (29, -18),
                (28, 2),
                (29, 20),
                (-24, 17),
                (-3, 23),
                (16, 15),
            ]:
                spot((x, -0.08, z), R.uniform(1, 1.6))
    freckles((0, 38, 346), 70, 59, rot(0, 0, 180), 5, 4)
    for x, z, r in [
        (-38, 371, 1.2),
        (-37, 316, 1.35),
        (-24, 311, 1),
        (-15, 319, 1.3),
        (2, 310, 0.95),
        (35, 316, 1.1),
        (41, 341, 1.1),
        (15, 374, 1),
        (-3, 368, 0.95),
        (-5, 359, 0.7),
    ]:
        spot((x, -46.1, z), r)
    # One eye looks up and left, the other down and right.
    for s, suf in [(-1, "R"), (1, "L")]:
        x = 23 * s
        z = 357 + 0.6 * s
        use("Eye." + suf)
        with space((x, -46, z)):
            ball((0, 0.65, -0.9), (14.25, 4.8, 13.8), "Crust", 20, 12)
            ball(O, (13.6, 10.3, 13.25), "Vanilla", 24, 14)
            with space(O, rot(19 if s > 0 else -9, 0, s * 21)):
                ball((0, -9.95, 0), (5.72, 1.25, 5.72), "Cocoa" if s > 0 else "Licorice", 16, 8)
                ball((0, -10.45, 0), (5.23, 1.29, 5.24), "Lemon" if s > 0 else "Blue", 16, 8)
                ball((0, -11.42, 0), (2.62, 0.79, 2.97), "Licorice", 14, 8)
                ball((-1.52, -12, 1.94), (1.38, 0.62, 1.4), "Vanilla", 10, 6)
                ball((1.52, -12, -0.81), (0.63, 0.33, 0.64), "Vanilla", 8, 4)
        use("Brow." + suf)
        with space((x, -48.6, 378.6), rot(0, s * 15, 0)):
            path = curve(
                [
                    (-13, 0, -2),
                    (-9, 0, 0.2),
                    (-3, -0.4, 1.4),
                    (5, 0, 1.2),
                    (11, 0.3, -0.25),
                    (13, 0.5, -1),
                ],
                4,
            )
            twist(path, 3.6, "Petal", "Cherry", 14)
            for c in [path[0], path[-1]]:
                ball(c, 3.57, "Berry", 10, 6)
        use("Head")
        ball((s * 32, -46.1, 343.7), (7, 0.85, 2.2), "Berry", 12, 6, rot(0, -s * 11, 0))
    ball((0, -48.6, 343), (10.3, 6.4, 6.3), "Berry", 20, 12)
    ball((-3.4, -54, 345.9), (2.55, 0.5, 1.05), "Petal", 10, 6, rot(0, -13, 0))
    smile = [
        (-34, 335),
        (-32, 337),
        (-27, 335.9),
        (-19, 332.7),
        (-10, 330.5),
        (-1, 329.8),
        (10, 331.1),
        (20, 334),
        (29, 338.4),
        (34, 340.25),
        (36, 339),
        (36.6, 336.4),
        (35, 332.1),
        (31, 327.8),
        (24, 322.4),
        (15, 318.7),
        (5, 316.2),
        (-5, 316.3),
        (-15, 318),
        (-24, 321.5),
        (-31, 327),
        (-34.6, 332),
    ]
    strip_solid(smile, -46, 2.05, "Jam")
    line(
        [
            (-33, -47, 332),
            (-24, -47, 323),
            (-8, -47, 317),
            (11, -47, 317.5),
            (28, -47, 325),
            (35, -47, 333),
        ],
        1.45,
        "Crust",
        8,
        4,
    )
    for x, z, w, h, a in [
        (-23, 331.6, 8, 7.15, 20),
        (-10, 327.35, 12.4, 9.35, 8),
        (7.8, 327.3, 11.5, 9.7, -8),
        (21.2, 331.9, 7.7, 7.2, -16),
    ]:
        box((x, -48.8, z), (w, 4.7, h), "Vanilla", 1.7, 3, rot(0, a, 0))
    use("Tongue")
    with space((20, -50.1, 321), rot(18, -10, 0)):
        line(
            [(0, 0, 2), (2, -4, -1), (4, -6, -5), (6, -6, -8)],
            lambda t: 5.9 + 1.3 * sin(t * pi) - 1.6 * t,
            "Berry",
            14,
            4,
        )
        ball((5.2, -6.4, -6.8), (6.3, 4.6, 5.75), "Berry", 16, 10)
        line([(0.2, -4, 3), (1, -8, 0.8), (3, -11, -2.1), (4.5, -11.2, -5.5)], 0.76, "Cherry", 7, 3)
    use("Head")


def cane(p, tilt, height):
    with space(p, rot(0, tilt, 0)):
        path = [(0, 0, height * i / 15) for i in range(15)]
        path.extend([(8 * (1 - cos(i * pi / 17)), 0, height + 8 * sin(i * pi / 17)) for i in range(18)])
        path.extend([(16, 0, height - 2 * i) for i in range(1, 4)])
        twist(path, 3.9, "Cherry", "Vanilla", 25)
        ball(path[-1], 3.9, "Cherry", 10, 6)


def crown():
    use("Head")
    glaze(
        (0, -4, 391),
        100,
        88,
        10,
        11,
        "Icing",
        drops(
            100,
            88,
            [(-43, 13, 6), (-19, 5, 6), (0, 9, 6), (31, 4, 6), (43, 10, 5.2)],
            [(-38, 7, 5), (-24, 11, 6), (10, 13, 7), (38, 7, 5)],
            [(-34, 10, 5), (-17, 6, 4), (1, 13, 6), (22, 8, 6), (32, 4, 4)],
        ),
        25,
    )
    for x, z, m, a in [
        (-39, 395, "Mint", 59),
        (-23, 396, "Cherry", 59),
        (-9, 396, "Blue", 110),
        (12, 395, "Berry", 120),
        (25, 395, "Mint", -55),
        (39, 396, "Lemon", 27),
    ]:
        sprinkle((x, -48.97, z), a, m)
    for s in [-1, 1]:
        with space((50 * s, -4, 394), rot(0, 0, 90 * s)):
            for x in [-26, -10, 8, 27]:
                sprinkle((x, -0.68, 1), R.uniform(20, 150), R.choice(CANDY))
    scatter(39, 33, 402.5, 23)
    use("Crest")
    for x, y, h, a in [
        (-26, -20, 22, -9),
        (-2, -28, 30, 0),
        (22, -23, 20, 8),
        (5, 21, 25, -4),
        (-31, 22, 19, -8),
        (30, 14, 21, 7),
    ]:
        with space((x, y, 400), rot(0, a, 0)):
            lathe(
                O,
                [
                    (0, 10),
                    (2, 10.4),
                    (h * 0.32, 8.2),
                    (h * 0.66, 5.6),
                    (h * 0.92, 3.4),
                    (h, 2.1),
                    (h + 0.5, 0.9),
                ],
                lambda j, k: ["Lemon", "Lemon", "Orange", "Icing", "Icing", "Icing"][j],
                14,
            )
    with space((-37, -1, 398), rot(0, 0, 180)):
        cane(O, 18, 25)
    cane((31, 3, 398), 13, 43)
    for foot, tip, r, col in [
        ((12, -12, 400), (15, -12, 430), 7, "Lemon"),
        ((39, -12, 399), (54, -10, 423), 8.5, "Berry"),
        ((-38, 19, 400), (-43, 23, 421), 6.2, "Berry"),
    ]:
        band(foot, tip, 1.42, "Icing", 0.36, 8)
        ball(tip, r, col, 14, 9)
    band((-15, 1, 400), (-24, 0, 442), 1.84, "Vanilla", 0.4, 10)
    with space((-24, 0, 442), rot(3, -12, -12)):
        ball(O, (14, 5.3, 14), "Berry", 24, 14)
        for s in [-1, 1]:
            path = []
            for j in range(90):
                t = j / 89
                r = 0.7 + 12.44 * t
                a = t * 3.08 * tau
                path.append((r * cos(a), s * 5.08 * sqrt(1 - (r / 14) ** 2), r * sin(a)))
            tube(path, 1.06, "Icing", 6)
    for x, y, z, r, col in [
        (-12, -29, 402, 5, "Berry"),
        (14, -25, 402, 6, "Cherry"),
        (34, -18, 402, 4, "Lemon"),
        (-26, 2, 402, 6, "Blue"),
        (25, 23, 402, 5, "Mint"),
        (-12, 24, 402, 4, "Berry"),
    ]:
        ball((x, y, z), r, col, 10, 6)


def chocolate(p, w, h, mat="Ganache"):
    if GAME:
        with space(p, rot(90, 0, 0)):
            loft(
                [
                    [(x, y, z) for x, y in [(a, b), (-a, b), (-a, -b), (a, -b)]]
                    for z, c in [(-2.5, 0), (1, 0), (6, 3.6)]
                    for a, b in [(w * 0.5 - c, h * 0.5 - c)]
                ],
                lambda j, k: "Cocoa" if j == 0 else mat,
            )
        return
    # Pressed tablet with two bevels and a raised centre.
    with space(p, rot(90, 0, 0)):
        loft(
            [
                [(x, y, z) for x, y in rounded(w - c, h - c, max(0.65, 2.2 - c * 0.11), 2)]
                for z, c in [(-2.5, 0), (0.4, 0), (1.5, 0.75), (5.65, 7.0), (6.4, 9)]
            ],
            lambda j, k: "Cocoa" if j < 2 else ("Milk" if j == 2 and k in [3, 4, 5, 6] else mat),
        )


def biscuit_corner(s):
    with space((44 * s, -46.45, 281), rot(0, s * 4, 0)):
        outline = [(-14, 11), (-12, 14), (11, 14), (14, 12), (14, -12), (11, -15)]
        for i in range(6):
            x = 11 - 4 * i
            z = -14 + 4 * i
            outline.extend([(x - 3.5, z + 0.35), (x - 4.6, z + 1.8), (x - 4, z + 4)])
        strip_solid([(s * x, z) for x, z in outline], 0, 3.2, "Wafer")
        for x, z in [(-6, 9), (0, 5), (7, 8), (6, -2)]:
            spot((s * x, -3.21, z), 1.1)


def armour():
    twist([(0, 0, 291 + j) for j in range(20)], 28.5, "Berry", "Icing", 177, 40)
    box((0, -38, 262), (118, 9, 65), "Fudge", 3.25, 3, corner=5)
    for j in range(2):
        for i in range(4):
            chocolate(((i - 1.5) * 28.55, -42, 246.65 + j * 30.55), 27.55, 29.7)
    for s in [-1, 1]:
        biscuit_corner(s)
        for x in [-22, 4, 26]:
            with space((s * 59.58, x, 264), rot(0, 0, s * 90)):
                ball((0, 0, R.uniform(-18, 18)), (1.9, 1.05, 2.6), "Milk", 8, 5)
    for _ in range(27):
        x, z = R.uniform(-50, 50), R.uniform(-24, 24)
        ball((x, 41, 262 + z), (1.7, 0.82, 2.55), "Ganache", 8, 5, rot(0, -35, 0))
    glaze(
        (0, 0, 221),
        108,
        74,
        10,
        11,
        "Icing",
        drops(
            108,
            74,
            [(-42, 18, 6), (-20, 6, 5), (0, 9, 7), (30, 4, 7), (41, 14, 5)],
            [(-39, 10, 6), (-12, 16, 7), (18, 6, 6), (39, 12, 5)],
            [(-18, 8, 6), (3, 13, 5), (21, 6, 6)],
        ),
        26,
    )
    for z in [224, 187]:
        for x in range(-41, 46, 16):
            sprinkle((x, -37.84, z), R.uniform(20, 160), R.choice(CANDY), 4.1, 1)
    for s in [-1, 1]:
        with space((0, 0, 0), rot(0, 0, 0 if s == 1 else 180)):
            for j in range(3):
                for k in range(6):
                    x = -37 + 15 * k + R.uniform(-4, 4)
                    z = 190 + 9 * j + R.uniform(-2, 2)
                    if abs(x) > 33 and z > 204:
                        continue
                    sprinkle((x, -34.9, z), R.uniform(12, 165), R.choice(CANDY), 4.35, 1.22)
        with space((51.5 * s, 0, 200), rot(0, 0, s * 90)):
            for j in range(6):
                sprinkle(
                    (R.uniform(-20, 20), -0.42, R.uniform(-9, 8)), R.uniform(0, 180), R.choice(CANDY), 4.5
                )
    glaze(
        (0, 0, 180),
        107,
        74,
        9,
        6,
        "Icing",
        drops(
            107,
            74,
            [(-42, 6, 5), (-15, 4, 5), (4, 7, 6), (35, 10, 5)],
            [(-32, 10, 5), (-9, 3, 4), (29, 9, 5)],
            [(-16, 6, 4), (13, 5, 6)],
        ),
        21,
    )
    strip_solid(
        [
            (x, z)
            for x, z in [
                (-48, 176),
                (48, 176),
                (49, 166),
                (44, 163),
                (28, 157),
                (16, 145),
                (9, 141),
                (0, 140),
                (-12, 142),
                (-24, 152),
                (-44, 161),
            ]
        ],
        -35.2,
        1.5,
        "Ganache",
    )


def waffle(p, w, h, axes=I, pitch=10):
    """Intersect the two diagonal families with the edges of each wafer."""
    if GAME:
        pitch *= 1.20
    with space(p, axes):
        box(O, (w + 2, 3, h + 2), "Cookie", 1.38, 2)
        for s in (-1, 1):
            box((w * s / 2, -1.6, 0), (2.8, 2.6, h + 1), "Wafer", 0.9, 1)
            box((0, -1.6, h * s / 2), (w, 2.6, 2.7), "Wafer", 0.9, 1)
            for k in range(-5, 6):
                v = k * pitch
                x0 = max(-w * 0.5, -h * 0.5 - v)
                x1 = min(w * 0.5, h * 0.5 - v)
                if x1 - x0 > 2.5:
                    a, b = (s * x0, -1.7, x0 + v), (s * x1, -1.7, x1 + v)
                    tube([a, b], 1.06, "Wafer", 6)


def shoulder(s):
    box((0, 0, -19.7), (47, 56, 6), "Cocoa", 2.4, 2)
    glaze(
        (0, 0, 8),
        46,
        56,
        8,
        15,
        "Cocoa",
        drops(
            46,
            56,
            [(-16, 10, 5), (-5, 4, 3.5), (7, 14, 5), (17, 6, 4)],
            [(-14, 8, 5), (5, 11, 5), (17, 6, 4)],
            [(-18, 11, 5), (-4, 5, 4), (9, 14, 6), (19, 3, 4)],
        ),
        15,
    )
    scatter(16, 19, 23.4, 12)
    for k, x in enumerate([-9, 10]):
        p = (x * 1.25, -6 + 10 * k, 35 + 4 * k)
        band((x, 0, 18), p, 1.08, "Icing", 0.2, 7)
        col = ("Mint", "Orange")[k] if s > 0 else ("Lemon", "Berry")[k]
        ball(p, 4.85, col, 10, 7)
    for x, z in [(-13, 16), (0, 12), (11, 17)]:
        sprinkle((x, -28.98, z), R.uniform(20, 140), R.choice(CANDY), 4.4, 1.04)
    waffle((0, -17.9, -42), 29, 32)
    waffle((s * 16.9, 0, -42), 30, 32, rot(0, 0, s * 90))
    waffle((0, 18, -42), 29, 32, rot(0, 0, 180))


def elbow():
    with space(O, rot(0, 90, 0)):
        for i, m in enumerate(["Crust", "Icing", "Petal", "Cherry", "Petal", "Icing", "Crust"]):
            z = (i - 3) * 4.25
            lathe((0, 0, z), [(-2.4, 15), (-1.4, 17.3), (1.2, 17.5), (2.4, 15)], m, 14)


def forearm():
    box((0, 0, -22), (39, 43, 7), "Cocoa", 2.5, 2)
    waffle((0, -22, 1), 34, 42)
    waffle((0, 22, 1), 34, 41, rot(0, 0, 180))
    for s in [-1, 1]:
        for zz in [-14, 15]:
            with space((s * 20, 0, zz), rot(0, 0, 90 * s)):
                for x in [-14, 14]:
                    ball((x, -0.3, 0), (1.85, 0.8, 1.85), "Ganache", 7, 5)


def fingers(grip):
    if grip:
        box((0, 9, 0), (41, 26, 41), "Cocoa", 5.5, 3)
        for j in range(3):
            z = (j - 1) * 13.1
            box((-12, -5, z), (14, 24, 12.8), "Ganache", 3, 2)
            box((-6, -15.5, z), (26, 14, 12.7), "Ganache", 3.4, 3, rot(0, 1 - j, 0))
            box((12, -14, z), (13, 13, 12.6), "Milk", 3.2, 2, rot(0, -3, 8))
        box((16, 0, 12), (15, 25, 17), "Ganache", 4, 2, rot(21, -12, -7))
    else:
        box((0, 0, -1), (39, 36, 34), "Cocoa", 5, 3)
        box((4, -1, 0), (32, 37, 34), "Ganache", 4.8, 3)
        for j in range(3):
            y = -13 + j * 12.9
            box((-3, y, -15), (25, 12.4, 15), "Ganache", 3, 2, rot(0, -18, 0))
            box((-15, y, -10), (13, 12.2, 14.5), "Milk", 3, 2, rot(0, 30, 0))
        box((-14, -16, 5), (16, 15, 25), "Ganache", 4, 3, rot(-8, 25, 12))
        box((-19, -15, -3), (14, 14, 13), "Milk", 3, 2, rot(0, 34, 0))
        for x in [-2, 14]:
            for z in [-7, 9]:
                ball((x, -19, z), (1.74, 1.1, 1.7), "Milk", 8, 5)


def thigh(s):
    box((0, 0, 0), (41, 42, 54), "Crust", 4)
    for side in [-1, 1]:
        if side == s:
            waffle((0, side * 22, 0), 33, 45, rot(0, 0, 0 if side < 0 else 180), 10.8)
        else:
            for x in [-14, 0, 14]:
                twist([(x, side * 20, -26 + 2.6 * k) for k in range(21)], 7.15, "Wafer", "Cocoa", 39)
    waffle((s * 21, 0, 0), 36, 46, rot(0, 0, s * 90))
    if not GAME:
        waffle((-s * 21, 0, 0), 36, 46, rot(0, 0, -s * 90))


def greave(s):
    for k in [-1, 1]:
        band((0, 6 * k, 96), (0, k * 11, 96), 16.2, "Cocoa", 1, 16)
        with space((0, k * 22.7, 96), rot(0, 0, 0 if k < 0 else 180)):
            band((0, 2, 0), (0, -4, 0), 15.7, "Cookie", 1.6, 20)
            for i in range(8):
                spot((10 * cos(tau * i / 8), -4.05, 10 * sin(tau * i / 8)), 1)
            spot((0, -4.06, 0), 1.35)
    band((-23, 1, 96), (23, 1, 96), 11.7, "Cookie", 1.6, 14)
    for i in (-1, 1):
        for j in (-1, 1):
            chocolate((11.72 * i, -26.4, 56 + 13.56 * j), 22.6, 26.4)
    for _ in range(5):
        ball((R.uniform(-17, 17), 26.55, R.uniform(35, 77)), (1.65, 0.9, 2.25), "Ganache", 7, 5)


def boot(s):
    for i, col in enumerate(
        ["Berry", "Blue", "Lemon", "Orange"] if s == -1 else ["Orange", "Grape", "Mint", "Orange"]
    ):
        x = s * (i - 1.5) * 13.25
        with space((x, -53 + (2.7 if abs(x) > 18 else 0), 0)):
            lathe(O, [(0, 6.3), (1, 7.25), (5.5, 7.22), (9, 6.55), (12.4, 4.4), (13.65, 1.84)], col, 12)
    for x, y, z, r in [
        (-15, -40, 21.7, 3.55),
        (2, -43, 21.7, 3.1),
        (15, -39, 21.9, 3.35),
        (-7, -29, 28.9, 3),
        (10, -30, 28.7, 2.9),
        (-21, 13, 27, 3.2),
    ]:
        ball((x, y, z), (r, r * 0.88, 1.64), "Cocoa", 9, 5)
    for j in [-1, 1]:
        with space((29 * j, -9, 10), rot(0, 0, j * 90)):
            for x in [-27, -11, 0, 14, 26]:
                spot((x, 0, R.uniform(-1.5, 1.5)), R.uniform(0.7, 1.35))


def sceptre():
    band((0, 0, 0.38), (0, 0, 105), 6.25, "Wafer", 1, 14)
    # Waffle handle, a grip of translucent-looking fruit pearls and a candy shaft.
    for j in [-1, 1]:
        for i in range(3):
            tube(
                [
                    (6.04 * cos(u), 6.04 * sin(u), 2 + t * 2.55)
                    for t in range(38)
                    for u in [tau * i / 3 + j * t * 0.31]
                ],
                0.58,
                "Cookie",
                5,
            )
    twist([(0, 0, 91 + i * 3) for i in range(68)], 5.8, "Icing", "Cherry", 51)
    for i, color in enumerate(
        ["Cherry", "Cherry", "Cherry", "Orange", "Orange", "Lemon", "Lemon", "Honey", "Honey"]
    ):
        for j in range(6):
            u = tau * (j + 0.5 * (i % 2)) / 6
            ball((7.2 * cos(u), 7.2 * sin(u), 94 + 8 * i), 4.92, color, 8, 5)
    with space((0, 0, 287)):
        loft(
            [
                [
                    (
                        (r + sin(i * pi / 2) * d) * cos(i * pi / 12),
                        (r + sin(i * pi / 2) * d) * sin(i * pi / 12),
                        z + cos(i * pi / 2) * d,
                    )
                    for i in range(24)
                ]
                for z, r, d in [(-6, 13, 2.5), (-4, 14, 2.6), (2, 10, 1), (10, 7, 0.2)]
            ],
            "Icing",
        )
        band((0, 0, 7), (0, 0, 15), 8, "Cherry", 1, 16)
        ball((0, -9, 9), 4.2, "Cherry", 10, 6)
        for s in [-1, 1]:
            line(
                [
                    (0, -9, 9),
                    (s * 10, -9, 5),
                    (s * 20, -7, -4),
                    (s * 17, -10, -11),
                    (s * 9, -11, -4),
                    (s * 3, -10, 7),
                ],
                1.8,
                "Cherry",
                7,
                4,
            )
            line([(0, -8, 9), (s * 6, -14, -3), (s * 16, -14, -15), (s * 20, -9, -22)], 2, "Cherry", 7, 4)
    with space((0, 0, 327), rot(12, -24, -15)):
        # Twisted flutes on a hard-candy orb, not a printed circle.
        sections = []
        for j in range(0, 23, 2 if GAME else 1):
            t = j / 22
            lat = (t - 0.5) * pi * 0.98
            row = []
            for i in range(0, 48, 3 if GAME else 1):
                phase = tau * i / 48 + lat * 1.05
                r = 25.9 if i % 3 else 25.06
                row.append((r * cos(lat) * cos(phase), r * cos(lat) * sin(phase), 25 * sin(lat)))
            sections.append(row)
        colors = ["Berry", "Lemon", "Petal", "Mint", "Berry", "Icing", "Orange", "Petal"]
        loft(sections, lambda j, k: colors[((k - 1) // (1 if GAME else 3)) % 8])
        ring = [
            [
                (radius * cos(i * tau / 40), radius * sin(i * tau / 40), z)
                for i in range(0, 40, 2 if GAME else 1)
            ]
            for radius, z in [(25, -2.9), (27, -2.6), (27.65, -1.5), (27.65, 1.5), (27, 2.6), (25, 2.9)]
        ]
        loft(ring, "Berry")
        loft(
            [
                [
                    (27.8 * cos(i * tau / 40), 27.8 * sin(i * tau / 40), z)
                    for i in range(0, 40, 2 if GAME else 1)
                ]
                for z in [-0.65, 0.65]
            ],
            "Wafer",
        )
    band((0, 0, 348), (0, 0, 356), 8.8, "Orange", 1, 12)
    for x, y, z, h, r in [(0, 0, 351, 77, 13), (-7, 2, 353, 42, 8), (6, 1, 354, 45, 8)]:
        with space((x, y, z), rot(0, x * 1.28, x * 8)):
            loops = []
            for k, (f, w) in enumerate(
                [(0, 0.51), (0.14, 0.98), (0.31, 1.06), (0.47, 0.72), (0.57, 0.88), (1, 0.016)]
            ):
                loops.append(
                    [
                        (r * w * cos(tau * i / 7 + k * 0.25), r * w * sin(tau * i / 7 + k * 0.25), f * h)
                        for i in range(7)
                    ]
                )
            loft(
                loops,
                lambda j, k: ["Petal", "Berry", "Petal", "Icing", "Petal", "Wafer", "Petal"][(j + k) % 7],
            )


if __name__ == "__main__" and "--proof" in ARGS:
    build()
    proof()


CLIPS = {"Idle": 90, "Attack": 16, "Skill": 36, "Hit": 11, "Buff": 19, "Summon": 21, "Death": 22}


def rig(obj):
    data = bpy.data.armatures.new("Sentry")
    arm = bpy.data.objects.new("SieuLinhGac", data)
    bpy.context.collection.objects.link(arm)
    obj.select_set(False)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, pivot, length) in bones.items():
        b = data.edit_bones.new(name)
        b.head, b.tail = S * pivot, S * (pivot + Y * length)
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    data.display_type = "STICK"
    for name, ids in groups.items():
        obj.vertex_groups.new(name=name).add(ids, 1, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("Articulation", "ARMATURE").object = arm
    return arm


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def beat(t, peak, width):
    return ease(1 - abs(t - peak) / width)


def pose(clip, t):
    # Arms are articulated at shoulder, elbow and wrist. The staff shoulder
    # cancels the sway around the waist so the ferrule stays planted in Idle.
    values = {}

    def put(name, angles=O, delta=O, scale=(1, 1, 1)):
        axes = angles if isinstance(angles, Matrix) else rot(*angles)
        values[name] = (axes.to_quaternion(), V(delta) * S, scale)
        return axes

    phase = t * tau
    breath = sin(phase) if clip == "Idle" else 0
    turn = 1 - cos(phase) if clip == "Idle" else 0
    strike = beat(t, 0.43, 0.3) if clip == "Attack" else 0
    wind = beat(t, 0.17, 0.17) if clip == "Attack" else 0
    lift = beat(t, 0.48, 0.47) if clip == "Skill" else 0
    cast = beat(t, 0.67, 0.26) if clip == "Skill" else 0
    hit = beat(t, 0.28, 0.31) if clip in ("Hit", "Death") else 0
    buff = beat(t, 0.5, 0.48) if clip == "Buff" else 0
    land = beat(t, 0.73, 0.27) if clip == "Summon" else 0
    fall = ease((t - 0.2) / 0.8) if clip == "Death" else 0
    blink = max(hit, fall, beat(t, 0.57, 0.042) if clip == "Idle" else 0)
    size = 1 - 0.998 * ease((t - 0.40) / 0.6) if clip == "Death" else 1
    if clip == "Summon":
        size = 0.018 + 0.982 * ease(t / 0.53) + 0.085 * beat(t, 0.48, 0.26) - 0.055 * land
    put(
        "Root",
        (0, 0, 18 * fall - 24 * (1 - ease(t / 0.6)) if clip == "Summon" else 18 * fall),
        (0, 0, 0),
        (size, size, size),
    )
    bob = 1.7 * breath + 2 * lift + 3 * buff - 2.4 * land - 2 * hit - 5 * fall
    waist = V((0, 0, bob))
    chest = put(
        "Torso",
        (
            5 * strike - 4 * wind - 5 * hit - 3 * buff + 2 * land + 10 * fall,
            0.68 * breath + 3 * hit - 4 * lift + 7 * fall,
            -6 * strike + 4 * wind + 3 * hit + turn,
        ),
        waist,
    )
    put(
        "Head",
        (
            -2 * breath - 7 * lift + 7 * land - 5 * hit + 21 * fall,
            2.3 * breath + 5 * hit + 5 * buff,
            -3 * turn + 5 * strike - 6 * cast - 6 * fall,
        ),
    )
    put("Crest", (2 * breath + 6 * cast + 7 * hit, 2 * breath - 4 * lift, 0))
    put("Tongue", (5 * breath + 12 * hit, 7 * breath - 10 * strike, 0))
    for s, suf in [(-1, "R"), (1, "L")]:
        shut = max(blink, beat(t, 0.56, 0.17) if s > 0 and clip == "Buff" else 0)
        put(
            "Eye." + suf,
            (0, 0, 2 * breath),
            (0, 0, 0),
            (1 - 0.14 * shut, 1 - 0.81 * shut, 1 - 0.94 * shut),
        )
        put(
            "Brow." + suf,
            (0, s * (8 * buff - 18 * strike + 5 * hit), 0),
            (0, 0, 1.15 * breath + 2 * lift - 1.8 * shut - 2 * strike),
        )
    put(
        "Upper.L", (-3 * breath - 59 * strike + 17 * wind - 19 * lift + 13 * hit, -8 * buff - 6 * lift, 0)
    )
    put(
        "Forearm.L",
        (-4 * breath - 28 * strike - 17 * wind - 65 * buff - 20 * lift - 7 * land, 6 * hit, 0),
    )
    put("Hand.L", (4 * breath - 12 * buff + 8 * strike, 4 * breath, 4 * strike))
    shoulder = bones["Upper.R"][1] - bones["Torso"][1]
    target = rot(-16 * lift + 5 * cast, 6 * lift + 3 * hit, 0)
    offset = chest.transposed() @ (shoulder - waist) - shoulder
    put("Upper.R", chest.transposed() @ target, offset)
    fore = put("Forearm.R", (-25 * lift - 7 * buff - 4 * strike - 3 * hit, 0, 0))
    put("Sceptre", (target @ fore).transposed() @ rot(-11 * cast + 6 * lift, -7 * lift - 3 * strike, 0))
    return values


def actions(arm):
    ad = arm.animation_data_create()
    for clip, frames in CLIPS.items():
        ad.action = action = bpy.data.actions.new(clip)
        for f in range(frames + 1):
            for name, (q, xyz, scale) in pose(clip, f / frames).items():
                p = arm.pose.bones[name]
                p.rotation_mode = "QUATERNION"
                p.rotation_quaternion, p.location, p.scale = q, xyz, scale
                for prop in ["rotation_quaternion", "location", "scale"]:
                    p.keyframe_insert(data_path=prop, frame=f + 1, group=name)
        ad.action = None
        track = ad.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 1, action)
        track.mute = True
    for track in ad.nla_tracks:
        track.mute = False
    bpy.context.scene.frame_end = CLIPS["Idle"] + 1
    bpy.context.scene.frame_set(1)


def choose(arm, clip, f=1):
    for track in arm.animation_data.nla_tracks:
        track.mute = track.name != clip
    bpy.context.scene.frame_set(f)


def contacts(mesh):
    # A short-range occlusion pass on the exported solid colors; the studio
    # shader has real indirect lighting, so it leaves this attribute unused.
    import numpy as np
    from mathutils.bvhtree import BVHTree

    mesh.calc_loop_triangles()
    coords = [v.co.copy() for v in mesh.vertices]
    tree = BVHTree.FromPolygons(
        coords, [tri.vertices[:] for tri in mesh.loop_triangles], all_triangles=True
    )

    samples = 40
    directions = []
    for i in range(samples):
        a = i * pi * (3 - sqrt(5))
        z = (2 * i + 1) / samples - 1
        directions.append(V((cos(a) * sqrt(1 - z * z), sin(a) * sqrt(1 - z * z), z)))
    rgba = np.ones((len(coords), 4), dtype=np.float32)
    for v in mesh.vertices:
        n = v.normal
        base = coords[v.index] + n * (0.16 * S)
        occ = 0
        for d in directions:
            w = d.dot(n)
            if w <= 0:
                continue
            dist = tree.ray_cast(base, d, 11 * S)[3]
            if dist is not None:
                occ += w * (1 - dist / (11 * S))
        amount = min(0.88, occ * 4 / samples)
        rgba[v.index, :3] = (1 - 0.43 * amount, 1 - 0.53 * amount, 1 - 0.55 * amount)
    if GAME:
        # The game mesh is already built with fewer rings. Keep those intact so
        # the thin wafer lattice and sugar sticks survive at battle zoom.
        # Face corners preserve the hard color boundaries of the candy stripes.
        palette = np.array([m.diffuse_color[:] for m in mesh.materials], dtype=np.float32)
        rgba = np.array([rgba[i] * palette[p.material_index] for p in mesh.polygons for i in p.vertices])
        mesh.materials.clear()
        glaze = bpy.data.materials.new("Sentry")
        bsdf = glaze.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (1, 1, 1, 1)
        bsdf.inputs["Roughness"].default_value = 0.55
        mesh.materials.append(glaze)
        attr = mesh.color_attributes.new(name="Confectionery", type="BYTE_COLOR", domain="CORNER")
    else:
        attr = mesh.color_attributes.new(name="Contact", type="BYTE_COLOR", domain="POINT")
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def export(arm, obj, folder):
    folder.mkdir(exist_ok=True)
    contacts(obj.data)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(folder / "sieulinhgac.glb"),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_armature_object_remove=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
        export_anim_slide_to_zero=True,
        export_force_sampling=True,
        export_texcoords=False,
        export_vertex_color="ACTIVE",
    )


# The source scene has a separate, switchable photography collection.
def finish_materials(obj):
    for mat in obj.data.materials:
        nodes = mat.node_tree.nodes
        link = mat.node_tree.links.new
        shader = nodes.get("Principled BSDF")
        baked = mat.name in ["Cookie", "Crust", "Wafer", "Honey"]
        choc = mat.name in ["Ganache", "Milk", "Cocoa", "Fudge"]
        if not (baked or choc):
            shader.inputs["Coat Weight"].default_value = 0.24
            shader.inputs["Coat Roughness"].default_value = 0.19
            continue
        tex = nodes.new("ShaderNodeTexCoord")
        tex.location = (-1100, 0)
        noise = nodes.new("ShaderNodeTexNoise")
        noise.location = (-850, 0)
        noise.inputs["Scale"].default_value = 132 if baked else 77
        noise.inputs["Detail"].default_value = 3
        noise.inputs["Roughness"].default_value = 0.68
        link(tex.outputs["Object"], noise.inputs["Vector"])
        bump = nodes.new("ShaderNodeBump")
        bump.location = (-380, -230)
        bump.inputs["Strength"].default_value = 0.29 if baked else 0.08
        bump.inputs["Distance"].default_value = 0.003 if baked else 0.0018
        link(noise.outputs["Fac"], bump.inputs["Height"])
        link(bump.outputs["Normal"], shader.inputs["Normal"])
        tone = nodes.new("ShaderNodeValToRGB")
        tone.location = (-480, 100)
        for idx, mul in enumerate(
            [
                (0.78, 0.60, 0.42) if baked else (0.88, 0.8, 0.79),
                (1.095, 1.15, 1.18) if baked else (1.12, 1.09, 1.08),
            ]
        ):
            stop = tone.color_ramp.elements[idx]
            stop.position = [0.27, 0.69][idx]
            stop.color = tuple(mat.diffuse_color[j] * mul[j] for j in range(3)) + (1,)
        link(noise.outputs["Fac"], tone.inputs[0])
        link(tone.outputs[0], shader.inputs["Base Color"])


def studio(sc):
    collection = bpy.data.collections.new("Studio | display only")
    sc.collection.children.link(collection)

    def house(ob):
        collection.objects.link(ob)
        for c in list(ob.users_collection):
            if c != collection:
                c.objects.unlink(ob)
        return ob

    def decor(name, color, glow=0):
        mat = bpy.data.materials.new(name)
        bs = mat.node_tree.nodes["Principled BSDF"]
        bs.inputs["Base Color"].default_value = (*color, 1)
        bs.inputs["Roughness"].default_value = 0.45
        bs.inputs["Emission Color"].default_value = (*color, 1)
        bs.inputs["Emission Strength"].default_value = glow
        mat.diffuse_color = (*color, 1)
        return mat

    ice = decor("Opal", (0.30, 0.64, 0.88), 0.1)
    blue = decor("Porcelain", (0.075, 0.20, 0.40))
    navy = decor("Indigo", (0.036, 0.092, 0.21))
    cyan = decor("Blue light", (0.16, 0.86, 1), 2)
    gold = decor("Apricot light", (1, 0.59, 0.12), 2.7)
    sky = decor("Pastel sky", (0.365, 0.675, 0.97), 0.98)

    def disc(name, top, base, h, z, mat, bevel):
        bpy.ops.mesh.primitive_cone_add(
            vertices=128, radius1=base * S, radius2=top * S, depth=h * S, location=(0, 0, (z - h / 2) * S)
        )
        ob = house(bpy.context.object)
        ob.name = name
        ob.data.materials.append(mat)
        m = ob.modifiers.new("Turned rim", "BEVEL")
        m.width = bevel * S
        m.segments = 4
        ob.modifiers.new("Normals", "WEIGHTED_NORMAL")

    disc("Foot", 144, 144, 5, -22, navy, 1.6)
    disc("Rim", 137, 147, 23, -1, blue, 3.4)
    disc("Edge", 136, 138, 5, -0.65, navy, 1.35)
    disc("Light", 130, 131, 2, -0.27, cyan, 0.58)
    disc("Dais", 124, 124, 2, 0, ice, 0.63)
    for a in [10, 100, 190, 280]:
        arc = []
        for k in range(32):
            u = radians(a - 23 + 46 * k / 31)
            arc.append(V((143 * cos(u), 143 * sin(u), -15)) * S)
        curve_data = bpy.data.curves.new("Marker", "CURVE")
        curve_data.dimensions = "3D"
        curve_data.bevel_depth = 2.15 * S
        curve_data.bevel_resolution = 3
        curve_data.use_fill_caps = True
        path = curve_data.splines.new("POLY")
        path.points.add(len(arc) - 1)
        for pt, co in zip(path.points, arc):
            pt.co = (*co, 1)
        ob = bpy.data.objects.new("Light strip", curve_data)
        collection.objects.link(ob)
        ob.data.materials.append(gold)
    bpy.ops.mesh.primitive_plane_add(size=2000, location=(0, 0, -27 * S))
    plane = house(bpy.context.object)
    plane.name = "Backdrop"
    plane.data.materials.append(sky)
    world = bpy.data.worlds.new("Skylight")
    sc.world = world
    world.color = (0.40, 0.48, 0.65)

    def area(name, pos, energy, size, col):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size = energy, size
        light.shape = "DISK"
        light.color = col
        ob = bpy.data.objects.new(name, light)
        collection.objects.link(ob)
        ob.location = pos
        ob.rotation_euler = (V((0, 0, 0.98)) - ob.location).to_track_quat("-Z", "Y").to_euler()

    area("Softbox", (-2.5, -3.2, 4.5), 295, 3.1, (1, 0.83, 0.69))
    area("Silk", (3, -1.6, 2.6), 105, 3, (0.69, 0.81, 1))
    area("Strip", (-0.2, 2.4, 3.2), 300, 2.25, (1, 0.9, 0.83))
    area("Catchlight", (0.45, -3, 1.3), 28, 1.6, (1, 0.83, 0.78))
    cam = house(camera(sc))
    angle(cam, 19, 10, (-14, -9, 213), 540)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 42
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 5
    sc.cycles.diffuse_bounces = 3
    sc.render.resolution_x = 1440
    sc.render.resolution_y = 1800
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = -0.36
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.filepath = "//SieuLinhGac.png"
    return collection


def configure_device(sc):
    pref = bpy.context.preferences.addons["cycles"].preferences
    try:
        pref.compute_device_type = "OPTIX"
        for dev in pref.get_devices_for_type("OPTIX"):
            dev.use = dev.type == "OPTIX"
            if dev.use:
                sc.cycles.device = "GPU"
    except (TypeError, RuntimeError):
        sc.cycles.device = "CPU"


def render(sc, file):
    sc.render.filepath = str(OUT / file)
    bpy.ops.render.render(write_still=True)


def turntable(sc, arm):
    """Render two complete idle cycles with a camera orbit in the studio."""
    configure_device(sc)
    camera_obj = sc.camera
    if sc.cycles.device == "GPU":
        sc.cycles.denoiser = "OPTIX"
        sc.cycles.denoising_use_gpu = True
    sc.cycles.samples = 14
    sc.render.use_persistent_data = True
    sc.render.resolution_x = 768
    sc.render.resolution_y = 960
    sc.render.resolution_percentage = 100
    sc.render.image_settings.media_type = "VIDEO"
    sc.render.image_settings.file_format = "FFMPEG"
    sc.render.ffmpeg.format = "MPEG4"
    sc.render.ffmpeg.codec = "H264"
    sc.render.ffmpeg.constant_rate_factor = "HIGH"
    sc.render.filepath = str(OUT / "SieuLinhGac_360.mp4")
    sc.frame_start = 1
    sc.frame_end = 180
    arm.animation_data.nla_tracks["Idle"].strips[0].repeat = 2
    for frame in range(181):
        t = frame / 180
        angle(
            camera_obj,
            19 + 360 * t - 26 * sin(t * tau),
            10 + 2.6 * (1 - cos(t * tau)),
            (-7, -8, 213),
            548,
        )
        camera_obj.keyframe_insert(data_path="rotation_euler", frame=frame + 1)
        camera_obj.keyframe_insert(data_path="location", frame=frame + 1)
    bpy.ops.render.render(animation=True)


def main():
    global GAME, S
    GAME = True
    # Account for this card's XL game scale when it faces the opposite rank.
    S = 0.00270
    obj = build()
    arm = rig(obj)
    actions(arm)
    export(arm, obj, OUT / "Game")
    if "--game-only" in ARGS:
        return
    GAME = False
    S = 0.004
    obj = build()
    arm = rig(obj)
    actions(arm)
    export(arm, obj, OUT)
    choose(arm, "Idle")
    finish_materials(obj)
    sc = bpy.context.scene
    display = studio(sc)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = arm
    display.hide_viewport = True
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.shading.color_type = "MATERIAL"
            view.shading.show_cavity = True
            view.shading.cavity_type = "BOTH"
            view.overlay.show_overlays = False
            view.region_3d.view_location = (-0.07, 0, 0.91)
            view.region_3d.view_rotation = rot(82, 0, 14).to_quaternion()
            view.region_3d.view_distance = 3.5
            view.region_3d.view_perspective = "ORTHO"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "SieuLinhGac.blend"), compress=True)
    if "--render" in ARGS or "--draft" in ARGS:
        configure_device(sc)
        if "--draft" in ARGS:
            sc.render.resolution_percentage = 55
            sc.cycles.samples = 9
        render(sc, "SieuLinhGac.png")
    if "--spin" in ARGS:
        turntable(sc, arm)


if __name__ == "__main__" and not BLOCK and "--proof" not in ARGS:
    main()
