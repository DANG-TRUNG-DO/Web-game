"""Build Bé Mây Kẹo / Cloudy (Candy Faction — Hướng C Soft Cel + Ink) for Card War.

Run with Blender 5.3:
    blender -b --factory-startup --python build_cloudy.py [-- output_dir]

Modeling coordinates (1 unit = 1 pixel on the 5-view reference):
  +Z = up (Z = 0 is flat sole of both shoes; display plinth stays out of GLB)
  -Y = front (smiling face faces -Y -> maps to +Z in Godot with export_yup=True)
  +X = character's left (arm angled down); -X = character's right (arm raised waving!)
"""

import itertools
import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rig_utils import OUT_DIR, create_armature, reset_scene

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))

# Size L (modelScaleLevel=15 -> scale ~1.467): H=248*0.0041=1.02m, W=296*0.0041=1.21m
UNIT = 0.0041

CLOUD_TOP = "f7f9fc"
CLOUD_BOT = "edf2f9"
STRIPE_SKY = "4e9ce0"
STRIPE_NAVY = "3c4c8e"
SHOE_BLUE = "4b9ae0"
FACE_BLACK = "161a24"
EYE_WHITE = "ffffff"

P, F, COLORS, WEIGHTS, AO_GROUP = [], [], [], [], []
BONES = []
CACHE = {}

BODY_PIVOT = V((0.0, 0.0, 146.0))


def color(val):
    if isinstance(val, str):
        if val not in CACHE:
            CACHE[val] = V([c / 255.0 for c in bytes.fromhex(val)])
        return CACHE[val]
    return V(val)


def tint(a, b, t):
    return color(a).lerp(color(b), max(0.0, min(1.0, t)))


def bone(name, parent, pivot, length=16.0):
    start = V(pivot) * UNIT
    BONES.append({"name": name, "parent": parent, "head": start, "tail": start + Y * length * UNIT})
    return name


def vertex(point, col, joint, ao_tag="body"):
    point = V(point)
    i = len(P)
    P.append((point.x, point.y, point.z))
    c = color(col)
    COLORS.append((c.x, c.y, c.z))
    WEIGHTS.append(joint(point) if callable(joint) else joint)
    AO_GROUP.append(ao_tag)
    return i


def connect(a, b):
    n = len(a)
    for i in range(n):
        F.append((a[i - 1], a[i], b[i], b[i - 1]))


def rings(rows, closed=True):
    for a, b in itertools.pairwise(rows):
        connect(a, b)
    if closed:
        F.append(tuple(rows[0][::-1]))
        F.append(tuple(rows[-1]))


def rot_xyz(rx=0.0, ry=0.0, rz=0.0):
    return Euler((radians(rx), radians(ry), radians(rz)), "XYZ").to_matrix()


def basis(axis, normal=Y):
    w = V(axis).normalized()
    if abs(w.dot(normal)) > 0.995:
        normal = X if abs(w.x) < 0.98 else Z
    u = normal.cross(w).normalized()
    return u, w.cross(u), w


def catmull_rom(ctrl, steps):
    pts = [V(p) for p in ctrl]
    out = []
    for i, (b, c) in enumerate(itertools.pairwise(pts)):
        a = pts[max(i - 1, 0)]
        d = pts[min(i + 2, len(pts) - 1)]
        for k in range(steps):
            t = k / steps
            out.append(
                b
                + 0.5
                * t
                * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
            )
    return out + [pts[-1]]


def orb(center, radii, col, joint, n=18, m=12, frame=None, ao_tag="body"):
    rx, ry, rz = radii if hasattr(radii, "__len__") else (radii,) * 3
    c = V(center)
    rows = []
    for j in range(1, m):
        lat = -pi / 2 + j * pi / m
        row = []
        for k in range(n):
            a = tau * k / n
            q = V((cos(a) * cos(lat), sin(a) * cos(lat), sin(lat)))
            off = V((q.x * rx, q.y * ry, q.z * rz))
            p = c + (frame @ off if frame else off)
            cv = col(q, p) if callable(col) else col
            row.append(vertex(p, cv, joint, ao_tag))
        rows.append(row)
    rings(rows, closed=False)
    for sign, row in ((-1, rows[0]), (1, rows[-1])):
        q = Z * sign
        off = V((0, 0, sign * rz))
        p = c + (frame @ off if frame else off)
        cv = col(q, p) if callable(col) else col
        pole = vertex(p, cv, joint, ao_tag)
        for i in range(n):
            F.append((pole, row[i - 1], row[i]) if sign > 0 else (pole, row[i], row[i - 1]))


def striped_tube(ctrl, radius, weights_fn, n_sec=16, steps=6, band_len=11.5, phase_off=0.0):
    """Smooth striped noodle limb with crisp alternating sky-blue and indigo-navy bands!"""
    path = catmull_rom(ctrl, steps)
    # Build crisp stripe segments by duplicating boundary rings with distinct vertex colors
    dists = [0.0]
    for a, b in itertools.pairwise(path):
        dists.append(dists[-1] + (b - a).length)
    total_len = max(1e-5, dists[-1])

    ref_n = Y
    frames = []
    for j, pt in enumerate(path):
        tang = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
        u_ax, v_ax, _ = basis(tang, ref_n)
        ref_n = v_ax
        frames.append((pt, u_ax, v_ax))

    def band_color(d):
        idx = int((d + phase_off) / band_len) % 2
        return STRIPE_SKY if idx == 0 else STRIPE_NAVY

    # For each segment j -> j+1, emit clean rings colored uniformly per stripe so bands are sharp!
    for j in range(len(path) - 1):
        d_mid = 0.5 * (dists[j] + dists[j + 1])
        col = band_color(d_mid)
        r_a = radius(dists[j] / total_len) if callable(radius) else radius
        r_b = radius(dists[j + 1] / total_len) if callable(radius) else radius
        w_a = weights_fn(dists[j] / total_len)
        w_b = weights_fn(dists[j + 1] / total_len)
        pt_a, ua, va = frames[j]
        pt_b, ub, vb = frames[j + 1]
        ring_a = [
            vertex(pt_a + r_a * (ua * cos(tau * k / n_sec) + va * sin(tau * k / n_sec)), col, w_a, "body")
            for k in range(n_sec)
        ]
        ring_b = [
            vertex(pt_b + r_b * (ub * cos(tau * k / n_sec) + vb * sin(tau * k / n_sec)), col, w_b, "body")
            for k in range(n_sec)
        ]
        connect(ring_a, ring_b)
        if j == 0:
            F.append(tuple(ring_a[::-1]))
        if j == len(path) - 2:
            F.append(tuple(ring_b))


def build_cloud_body():
    """Sculpt Cloudy's iconic asymmetric billowing cumulus body via Voxel Remesh + Smooth + Decimate."""
    # Traced directly from grid_strip_cloudy.png (Front X=114..326 centered at 222; Side Y=-64..+66; Z=60..248)
    puffs = [
        # Core pillowy face & center volume (keeps front face plump & smooth for eyes + smile!)
        (0.0, -14.0, 148.0, 62.0, 48.0, 58.0),
        (0.0, 14.0, 148.0, 66.0, 46.0, 60.0),
        # Grand slightly-right-of-center top crown dome (Z top ~ 248!)
        (16.0, 4.0, 208.0, 44.0, 40.0, 42.0),
        # Upper-left crown dome
        (-36.0, 4.0, 198.0, 40.0, 38.0, 38.0),
        # Upper-right shoulder puff
        (60.0, 6.0, 180.0, 37.0, 36.0, 36.0),
        # Mid-left cheek puff (viewer's left = -X)
        (-70.0, 2.0, 168.0, 34.0, 34.0, 34.0),
        (-74.0, 2.0, 130.0, 38.0, 38.0, 36.0),
        # Mid-right cheek puff (viewer's right = +X)
        (72.0, 4.0, 134.0, 38.0, 38.0, 37.0),
        # Lower scalloped bottom clouds (3 big pillows along underside!)
        (-48.0, 6.0, 96.0, 36.0, 36.0, 32.0),
        (4.0, 4.0, 92.0, 42.0, 40.0, 34.0),
        (50.0, 6.0, 98.0, 36.0, 36.0, 32.0),
        # Back billowing puffs (matches 3_side & 5_back lush depth!)
        (-28.0, 32.0, 174.0, 38.0, 34.0, 38.0),
        (32.0, 32.0, 178.0, 38.0, 34.0, 38.0),
        (-34.0, 34.0, 124.0, 38.0, 34.0, 36.0),
        (34.0, 34.0, 126.0, 38.0, 34.0, 36.0),
        (0.0, 36.0, 152.0, 42.0, 34.0, 42.0),
    ]

    bm = bmesh.new()
    for cx, cy, cz, rx, ry, rz in puffs:
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
        bmesh.ops.create_uvsphere(bm, u_segments=22, v_segments=14, radius=1.0, matrix=mat)
    tmp_mesh = bpy.data.meshes.new("_CloudyBodyTmp")
    bm.to_mesh(tmp_mesh)
    bm.free()

    tmp_obj = bpy.data.objects.new("_CloudyBodyTmp", tmp_mesh)
    bpy.context.collection.objects.link(tmp_obj)
    bpy.context.view_layer.objects.active = tmp_obj
    tmp_obj.select_set(True)

    rm = tmp_obj.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 3.2
    rm.use_smooth_shade = True

    sm = tmp_obj.modifiers.new("Smooth", "SMOOTH")
    sm.factor = 0.52
    sm.iterations = 7

    dc = tmp_obj.modifiers.new("Decimate", "DECIMATE")
    dc.decimate_type = "COLLAPSE"
    dc.ratio = 0.14

    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(deps)
    eval_mesh = eval_obj.to_mesh()

    bm2 = bmesh.new()
    bm2.from_mesh(eval_mesh)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces[:])
    base_idx = len(P)
    for v in bm2.verts:
        pt = v.co
        col = tint(CLOUD_BOT, CLOUD_TOP, max(0.0, min(1.0, (pt.z - 65.0) / 160.0)))
        vertex(pt, col, "Body", "cloud")
    for poly in bm2.faces:
        F.append(tuple(base_idx + v.index for v in poly.verts))
    bm2.free()

    eval_obj.to_mesh_clear()
    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.meshes.remove(tmp_mesh, do_unlink=True)


def build_face():
    """Two glossy jet-black bead eyes + cute curved tubular smile + hidden white blink lids."""
    for side, suf in ((-1, "R"), (1, "L")):
        pos = V((side * 30.0, -58.0, 150.0))
        orb(pos, (6.8, 5.2, 7.2), FACE_BLACK, "Body", n=16, m=10, ao_tag="eye")
        # Tiny glossy specular catchlight on upper-inner face
        orb(pos + V((-side * 1.4, -4.6, 2.2)), (1.7, 0.9, 1.8), EYE_WHITE, "Body", n=10, m=6, ao_tag="eye")
        # White blink lid tucked behind eye inside cloud
        orb(pos + V((0.0, 5.5, 0.0)), (7.4, 5.6, 7.8), CLOUD_TOP, f"Lid.{suf}", n=14, m=8, ao_tag="cloud")

    # Cute smiling mouth arc (tube of radius 2.9 curving gently down)
    smile_ctrl = [
        (-13.5, -60.2, 139.0),
        (-7.0, -62.2, 134.8),
        (0.0, -62.8, 133.4),
        (7.0, -62.2, 134.8),
        (13.5, -60.2, 139.0),
    ]
    path = catmull_rom(smile_ctrl, 5)
    n_sec = 10
    rows = []
    ref_n = Y
    for j, pt in enumerate(path):
        tang = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
        u_ax, v_ax, _ = basis(tang, ref_n)
        ref_n = v_ax
        r = 2.85
        rows.append([vertex(pt + r * (u_ax * cos(tau * k / n_sec) + v_ax * sin(tau * k / n_sec)), FACE_BLACK, "Body", "eye") for k in range(n_sec)])
    rings(rows, closed=True)
    # Rounded end caps on smile corners
    for end_pt in (path[0], path[-1]):
        orb(end_pt, 2.85, FACE_BLACK, "Body", n=10, m=6, ao_tag="eye")


def build_arms():
    """Asymmetric striped noodle arms: RIGHT arm (-X) raised waving hello, LEFT arm (+X) down-outward."""
    # RIGHT ARM (-X): raised waving!
    r_ctrl = [
        (-92.0, 4.0, 130.0),
        (-112.0, 2.0, 134.0),
        (-129.0, 0.0, 148.0),
        (-137.0, -2.0, 168.0),
        (-139.0, -3.0, 182.0),
    ]

    def w_arm_r(t):
        u = max(0.0, min(1.0, (t - 0.25) / 0.50))
        u = u * u * (3.0 - 2.0 * u)
        return {"Arm.R.0": 1.0 - u, "Arm.R.1": u}

    striped_tube(r_ctrl, 8.0, w_arm_r, n_sec=16, steps=6, band_len=11.0, phase_off=2.0)
    # Cute rounded sky-blue mitten hand + thumb at top of right waving arm
    orb(V((-140.0, -3.5, 188.0)), (9.2, 8.0, 12.0), SHOE_BLUE, "Arm.R.1", n=16, m=10, frame=rot_xyz(0, 14, 0), ao_tag="body")
    orb(V((-131.5, -4.5, 186.5)), (5.4, 4.8, 7.2), SHOE_BLUE, "Arm.R.1", n=12, m=8, frame=rot_xyz(0, -34, 0), ao_tag="body")

    # LEFT ARM (+X): arched outward & downward!
    l_ctrl = [
        (92.0, 4.0, 130.0),
        (114.0, 3.0, 124.0),
        (130.0, 1.0, 110.0),
        (138.0, -1.0, 92.0),
        (140.0, -2.0, 80.0),
    ]

    def w_arm_l(t):
        u = max(0.0, min(1.0, (t - 0.25) / 0.50))
        u = u * u * (3.0 - 2.0 * u)
        return {"Arm.L.0": 1.0 - u, "Arm.L.1": u}

    striped_tube(l_ctrl, 8.0, w_arm_l, n_sec=16, steps=6, band_len=11.0, phase_off=2.0)
    # Cute rounded sky-blue mitten hand + thumb at bottom of left arm
    orb(V((140.5, -2.5, 74.0)), (9.2, 8.0, 12.0), SHOE_BLUE, "Arm.L.1", n=16, m=10, frame=rot_xyz(0, -10, 0), ao_tag="body")
    orb(V((132.5, -3.5, 76.5)), (5.4, 4.8, 7.2), SHOE_BLUE, "Arm.L.1", n=12, m=8, frame=rot_xyz(0, 36, 0), ao_tag="body")


def build_legs_and_shoes():
    """Striped noodle legs + plump sky-blue rounded shoes sitting dead-flat on Z = 0."""
    for side, suf in ((-1, "R"), (1, "L")):
        leg_ctrl = [
            (side * 37.0, 4.0, 74.0),
            (side * 40.5, 2.0, 52.0),
            (side * 41.5, 4.5, 32.0),
            (side * 39.5, 5.5, 12.0),
        ]

        def w_leg(t, s=suf):
            # Upper half follows Body subtly; ankle/foot anchored to Foot so feet stay planted in Idle!
            u = max(0.0, min(1.0, (t - 0.15) / 0.65))
            u = u * u * (3.0 - 2.0 * u)
            return {"Body": 1.0 - u, f"Foot.{s}": u}

        striped_tube(leg_ctrl, 8.4, w_leg, n_sec=16, steps=5, band_len=10.5, phase_off=5.0)

        # Rounded sky-blue cartoon shoe with flat sole on Z = 0.0, pointing slightly forward & outward!
        foot_cx = side * 39.5
        foot_cy = 5.5
        yaw = side * -10.0  # slight natural outward toe angle
        dvec = V((-sin(radians(yaw)), -cos(radians(yaw)), 0.0))
        right = V((-dvec.y, dvec.x, 0.0))
        sec_angles = [0.0, 0.25, 0.6, 1.05, 1.5708, 2.09, 2.54, 2.89, pi]
        # Shoe stations from heel (-11 behind ankle) to plump rounded toe (+27 ahead of ankle)
        stations = [
            (-11.0, 4.2, 6.5),
            (-6.5, 9.2, 13.5),
            (0.0, 10.6, 15.8),
            (10.0, 10.4, 15.2),
            (20.0, 9.4, 13.2),
            (26.0, 6.6, 9.2),
            (29.0, 2.5, 3.8),
        ]
        origin = V((foot_cx, foot_cy, 0.0))
        s_rows = []
        for dist, hw, hh in stations:
            center = origin + dvec * dist
            row = []
            for ang in sec_angles:
                pt = center + right * (hw * cos(ang)) + Z * max(0.0, hh * sin(ang))
                row.append(vertex(pt, SHOE_BLUE, f"Foot.{suf}", "body"))
            row.append(vertex(center, SHOE_BLUE, f"Foot.{suf}", "body"))
            s_rows.append(row)
        rings(s_rows, closed=True)


def bake_contact_ao(mesh):
    rgb = np.array(COLORS, dtype=np.float32)
    mesh.calc_loop_triangles()
    coords = [v.co.copy() for v in mesh.vertices]
    tris = [tri.vertices[:] for tri in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(coords, tris, all_triangles=True)

    samples = 48
    dirs = []
    for k in range(samples):
        a = k * pi * (3.0 - sqrt(5.0))
        z = (2 * k + 1) / samples - 1.0
        r = sqrt(max(0.0, 1.0 - z * z))
        dirs.append(V((cos(a) * r, sin(a) * r, z)))

    max_dist = 24.0 * UNIT
    eps = 0.22 * UNIT
    for v in mesh.vertices:
        tag = AO_GROUP[v.index]
        if tag == "eye":
            continue
        n = v.normal
        origin = coords[v.index] + n * eps
        occ = 0.0
        for d in dirs:
            w = d.dot(n)
            if w <= 0.0:
                continue
            hit = tree.ray_cast(origin, d, max_dist)
            if hit[3] is not None:
                occ += w * (1.0 - hit[3] / max_dist)
        amount = min(0.84, occ * 3.6 / samples)
        if tag == "cloud":
            rgb[v.index] *= np.array([1.0 - 0.16 * amount, 1.0 - 0.12 * amount, 1.0 - 0.04 * amount], dtype=np.float32)
        else:
            rgb[v.index] *= np.array([1.0 - 0.24 * amount, 1.0 - 0.22 * amount, 1.0 - 0.14 * amount], dtype=np.float32)

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def build_skeleton():
    bone("Root", None, (0.0, 0.0, 0.0), 22.0)
    bone("Body", "Root", BODY_PIVOT, 26.0)
    bone("Arm.R.0", "Body", (-92.0, 4.0, 130.0), 18.0)
    bone("Arm.R.1", "Arm.R.0", (-129.0, 0.0, 148.0), 16.0)
    bone("Arm.L.0", "Body", (92.0, 4.0, 130.0), 18.0)
    bone("Arm.L.1", "Arm.L.0", (130.0, 1.0, 110.0), 16.0)
    for side, suf in ((-1, "R"), (1, "L")):
        bone(f"Foot.{suf}", "Root", (side * 39.5, 5.5, 12.0), 14.0)
        bone(f"Lid.{suf}", "Body", (side * 30.0, -58.0, 150.0), 10.0)


def rig_model():
    P.clear(); F.clear(); COLORS.clear(); WEIGHTS.clear(); AO_GROUP.clear(); BONES.clear()
    build_skeleton()
    build_cloud_body()
    build_face()
    build_arms()
    build_legs_and_shoes()

    arm = create_armature("Cloudy", BONES)
    mesh = bpy.data.meshes.new("CloudyBuddy")
    mesh.from_pydata([V(p) * UNIT for p in P], [], F)
    mesh.update()

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()

    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.set_sharp_from_angle(angle=radians(58))
    mesh.update()

    bake_contact_ao(mesh)

    mat = bpy.data.materials.new("CloudyGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.44
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("Cloudy", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("CloudyRig", "ARMATURE").object = arm
    print(f"[Cloudy] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
    return arm, obj


CLIPS = {"Idle": 90, "Summon": 18, "Attack": 18, "Skill": 32, "Buff": 18, "Hit": 12, "Death": 22}


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def beat(t, peak, span):
    return ease(1.0 - abs(t - peak) / span)


def choreography(clip, t):
    pose = {}

    def key(name, rot=(0.0, 0.0, 0.0), offset=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
        pose[name] = (rot, offset, scale)

    phase = tau * t
    idle = clip == "Idle"
    wave = phase * (2.0 if idle else 1.0)
    breathe = 0.5 * (1.0 - cos(wave)) if idle else 0.0

    root_rot = [0.0, 0.0, 0.0]
    root_off = [0.0, 0.0, 0.0]
    root_scale = 1.0
    body_pitch = body_roll = body_yaw = body_bob = body_drift = 0.0
    squash = -0.025 * breathe
    wave_r = 14.0 * sin(wave) if idle else 0.0
    sway_l = 8.0 * sin(wave + 0.8) if idle else 0.0
    foot_lift_l = foot_lift_r = 0.0
    blink_l = beat(t, 0.34, 0.036) + beat(t, 0.86, 0.032) if idle else 0.0
    blink_r = blink_l

    if idle:
        body_bob = 3.2 * sin(wave)
        body_roll = 3.8 * sin(phase)
        body_yaw = 5.0 * sin(phase)
    elif clip == "Summon":
        fall = 1.0 - ease(t / 0.60)
        land = beat(t, 0.62, 0.20)
        rebound = beat(t, 0.82, 0.16)
        root_scale = 0.22 + 0.78 * ease(t / 0.48)
        root_rot[2] = -36.0 * fall
        root_off[2] = 72.0 * fall + 8.0 * rebound
        squash = 0.16 * land - 0.05 * rebound
        wave_r = 28.0 * sin(phase * 3.0)
        sway_l = -26.0 * fall + 18.0 * land
        foot_lift_l = foot_lift_r = 12.0 * fall
        blink_l = blink_r = land
    elif clip == "Attack":
        wind = beat(t, 0.18, 0.18)
        bump = beat(t, 0.48, 0.26)
        recover = beat(t, 0.78, 0.22)
        root_off[2] = 28.0 * bump + 6.0 * recover
        body_drift = 16.0 * wind - 28.0 * bump
        body_pitch = -12.0 * wind + 20.0 * bump - 4.0 * recover
        squash = 0.10 * wind - 0.06 * bump + 0.08 * recover
        wave_r = -20.0 * wind + 34.0 * bump
        sway_l = 24.0 * wind - 38.0 * bump
        foot_lift_l = 16.0 * bump
        foot_lift_r = 10.0 * bump
    elif clip == "Skill":
        hop = beat(t, 0.50, 0.44)
        root_rot[2] = 360.0 * ease((t - 0.08) / 0.78)
        root_off[2] = 48.0 * hop
        wave_r = 32.0 * sin(phase * 4.0) * hop
        sway_l = -32.0 * sin(phase * 4.0) * hop
        foot_lift_l = foot_lift_r = 14.0 * hop
    elif clip == "Buff":
        hop = beat(t, 0.46, 0.42)
        root_off[2] = 30.0 * hop
        root_scale = 1.0 + 0.09 * hop
        wave_r = 34.0 * sin(phase * 3.0) * hop
        sway_l = -28.0 * hop
        foot_lift_l = foot_lift_r = 10.0 * hop
        blink_l = beat(t, 0.48, 0.22)
    elif clip == "Hit":
        shock = beat(t, 0.28, 0.28)
        rebound = beat(t, 0.68, 0.30)
        root_off[2] = 16.0 * shock + 4.0 * rebound
        body_drift = 22.0 * shock
        body_pitch = -18.0 * shock + 5.0 * rebound
        body_roll = 12.0 * shock
        squash = 0.16 * shock - 0.05 * rebound
        wave_r = -32.0 * shock
        sway_l = 32.0 * shock
        foot_lift_l = foot_lift_r = 12.0 * shock
        blink_l = blink_r = beat(t, 0.32, 0.36)
    elif clip == "Death":
        shock = beat(t, 0.16, 0.16)
        drop = ease((t - 0.18) / 0.82)
        root_scale = max(0.002, 1.0 - 0.998 * ease((t - 0.36) / 0.64))
        root_rot[2] = -52.0 * drop
        root_rot[1] = 32.0 * drop
        root_off[2] = 24.0 * shock + 14.0 * sin(pi * drop)
        body_pitch = -12.0 * shock + 26.0 * drop
        wave_r = -35.0 * drop
        sway_l = 35.0 * drop
        blink_l = blink_r = ease(t / 0.18)

    key("Root", tuple(root_rot), tuple(root_off), (root_scale, root_scale, root_scale))
    key(
        "Body",
        (body_pitch, body_roll, body_yaw),
        (0.0, body_drift, body_bob - 24.0 * squash),
        (1.0 + 0.30 * squash, 1.0 + 0.30 * squash, 1.0 - squash),
    )
    key("Arm.R.0", (0.0, wave_r * 0.5, 0.0))
    key("Arm.R.1", (0.0, wave_r * 1.1, 0.0))
    key("Arm.L.0", (0.0, sway_l * 0.5, 0.0))
    key("Arm.L.1", (0.0, sway_l * 1.1, 0.0))
    key("Foot.L", (22.0 * (foot_lift_l / 14.0), 0.0, 0.0), (0.0, 0.0, foot_lift_l))
    key("Foot.R", (22.0 * (foot_lift_r / 14.0), 0.0, 0.0), (0.0, 0.0, foot_lift_r))
    for side, suf, bv in ((-1, "R", blink_r), (1, "L", blink_l)):
        shut = ease(bv / 0.55) if bv < 0.55 else 1.0
        key(f"Lid.{suf}", offset=(0.0, -6.2 * shut, 0.0))
    return pose


def actions(arm):
    ad = arm.animation_data_create()
    for clip, frames in CLIPS.items():
        act = bpy.data.actions.new(clip)
        ad.action = act
        for f in range(frames + 1):
            for name, (rot, off, scl) in choreography(clip, f / frames).items():
                pb = arm.pose.bones[name]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = tuple(map(radians, rot))
                pb.location = V(off) * UNIT
                pb.scale = scl
                for prop in ("rotation_euler", "location", "scale"):
                    pb.keyframe_insert(data_path=prop, frame=f + 1, group=name)
        ad.action = None
        tr = ad.nla_tracks.new()
        tr.name = clip
        tr.mute = True
        tr.strips.new(clip, 1, act)
    for tr in ad.nla_tracks:
        tr.mute = False


def main():
    reset_scene()
    arm, obj = rig_model()
    actions(arm)
    sc = bpy.context.scene
    sc.frame_end = CLIPS["Idle"] + 1
    sc.frame_set(1)

    glb_path = Path(OUT_DIR) / "cloudy.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
        export_anim_slide_to_zero=True,
        export_force_sampling=True,
        export_texcoords=False,
        export_vertex_color="ACTIVE",
    )
    print(f"[Cloudy] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")
    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "Cloudy.blend"), compress=True)


if __name__ == "__main__":
    main()
