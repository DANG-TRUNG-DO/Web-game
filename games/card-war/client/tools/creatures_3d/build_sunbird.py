"""Build Chim Nắng Vàng / Sun Bird (Candy Faction — Hướng C Soft Cel + Ink) for Card War.

Run with Blender 5.3:
    blender -b --factory-startup --python build_sunbird.py [-- output_dir]

Modeling coordinates (1 unit = 1 pixel on the 5-view reference):
  +Z = up (Z = 0 is flat sole of both feet; display plinth stays out of GLB)
  -Y = front (beak faces -Y -> maps to +Z in Godot with export_yup=True)
  +X = character's left (viewer's right in front view)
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

UNIT = 0.0041

SUN_TOP = "faea93"
SUN_MID = "f5da70"
SUN_LOW = "e7c04d"
BELLY_CREAM = "fbf4d6"
WING_CREAM = "faf3d4"
CHEEK_BLUSH = "f4b4a8"
BEAK_TOP = "e9aa72"
BEAK_BOT = "dc955c"
BEAK_CREASE = "b57242"
FOOT_ORANGE = "e08c4f"
EYE_DARK = "2b1e16"
EYE_SHEEN = "5d4332"
EYE_WHITE = "ffffff"

P, F, COLORS, WEIGHTS, AO_GROUP = [], [], [], [], []
BONES = []
CACHE = {}

BODY_PIVOT = V((0.0, 4.0, 100.0))


def color(val):
    if isinstance(val, str):
        if val not in CACHE:
            CACHE[val] = V([c / 255.0 for c in bytes.fromhex(val)])
        return CACHE[val]
    return V(val)


def tint(a, b, t):
    return color(a).lerp(color(b), max(0.0, min(1.0, t)))


def bone(name, parent, pivot, length=15.0):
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


def interp_curve(samples, z):
    if z <= samples[0][0]:
        return samples[0][1:]
    if z >= samples[-1][0]:
        return samples[-1][1:]
    for i in range(len(samples) - 1):
        z0, z1 = samples[i][0], samples[i + 1][0]
        if z0 <= z <= z1:
            t = (z - z0) / max(1e-6, z1 - z0)
            p_prev = samples[max(i - 1, 0)]
            p0, p1 = samples[i], samples[i + 1]
            p_next = samples[min(i + 2, len(samples) - 1)]
            out = []
            for k in range(1, len(p0)):
                a, b, c, d = p_prev[k], p0[k], p1[k], p_next[k]
                out.append(
                    b
                    + 0.5
                    * t
                    * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
                )
            return tuple(out)
    return samples[-1][1:]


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


BODY_PROFILE = [
    (19.0, 0.0, 6.0, 6.0),
    (23.0, 28.0, -24.0, 36.0),
    (35.0, 50.0, -48.0, 58.0),
    (55.0, 64.0, -64.0, 74.0),
    (83.0, 71.0, -70.0, 79.0),
    (111.0, 69.5, -69.0, 75.0),
    (135.0, 63.0, -65.0, 64.0),
    (157.0, 53.5, -58.5, 48.0),
    (174.0, 38.0, -44.0, 29.0),
    (185.0, 19.0, -26.0, 8.0),
    (189.0, 0.0, -8.0, -8.0),
]


def sun_color(p):
    t = max(0.0, min(1.0, (p.z - 22.0) / 165.0))
    base = tint(SUN_LOW, SUN_MID, t * 1.8) if t < 0.55 else tint(SUN_MID, SUN_TOP, (t - 0.55) / 0.45)
    # Soft rosy peach blush directly on front cheeks (X ~ ±44, Y < -32, Z ~ 124)
    if p.y < -28.0:
        d_cheek = sqrt(((abs(p.x) - 44.0) / 14.0) ** 2 + ((p.z - 124.0) / 10.5) ** 2)
        if d_cheek < 1.0:
            blush = (1.0 - d_cheek * d_cheek) ** 1.4
            base = base.lerp(color(CHEEK_BLUSH), 0.65 * blush)
    return base


def build_body():
    """Plump butter-yellow canary body with rosy blush cheeks + cream-ivory belly oval."""
    n_seg = 64
    n_rings = 36
    rows = []
    z_min, z_max = BODY_PROFILE[0][0], BODY_PROFILE[-1][0]
    for j in range(1, n_rings):
        u = j / n_rings
        s = 0.5 * (1.0 - cos(pi * u))
        z = z_min + (z_max - z_min) * s
        rx, yf, yb = interp_curve(BODY_PROFILE, z)
        rx = max(0.5, rx)
        yc = 0.5 * (yf + yb)
        ry = max(0.5, 0.5 * (yb - yf))
        row = []
        for k in range(n_seg):
            a = tau * k / n_seg
            pt = V((rx * cos(a), yc + ry * sin(a), z))
            row.append(vertex(pt, sun_color(pt), "Body", "body"))
        rows.append(row)
    rings(rows, closed=False)

    v_bot = vertex(V((0.0, 6.0, z_min)), SUN_LOW, "Body", "body")
    for k in range(n_seg):
        F.append((v_bot, rows[0][k], rows[0][k - 1]))
    v_top = vertex(V((0.0, -8.0, z_max)), SUN_TOP, "Body", "body")
    for k in range(n_seg):
        F.append((v_top, rows[-1][k - 1], rows[-1][k]))

    # Smooth sculpted cream-ivory belly oval hugging the front-lower chest
    n_u = 48
    def project_belly(x, z, extrude):
        zc = max(20.0, min(184.0, z))
        rx, yf, yb = interp_curve(BODY_PROFILE, zc)
        yc = 0.5 * (yf + yb)
        ry = max(4.0, 0.5 * (yb - yf))
        nx = max(-0.92, min(0.92, x / max(6.0, rx)))
        sy = -sqrt(max(0.06, 1.0 - nx * nx))
        py = yc + ry * sy
        nrm = V((nx * 0.85, sy, (zc - 85.0) / 170.0)).normalized()
        return V((x, py, zc)) + nrm * extrude

    b_rows = []
    levels = [(1.00, -1.8), (1.00, 1.0), (0.94, 2.2), (0.76, 2.6), (0.45, 2.6)]
    for scl, ext in levels:
        row = []
        for k in range(n_u):
            a = tau * k / n_u
            ox = 53.0 * scl * cos(a)
            oz = 68.0 + 48.0 * scl * sin(a)
            row.append(vertex(project_belly(ox, oz, ext), BELLY_CREAM, "Body", "white"))
        b_rows.append(row)
    rings(b_rows, closed=False)
    vc = vertex(project_belly(0.0, 68.0, 2.5), BELLY_CREAM, "Body", "white")
    for k in range(n_u):
        F.append((vc, b_rows[-1][k - 1], b_rows[-1][k]))


def build_crest():
    """Two cute little asymmetric yellow head tufts (main taller plume + shorter back sprig)."""
    tufts = [
        # Main taller tuft curving gently up, back, and slightly to +X
        (
            [(0.0, -12.0, 184.0), (5.0, -2.0, 198.0), (11.5, 10.0, 210.0), (16.5, 20.0, 218.0)],
            [11.0, 11.5, 8.2, 1.2],
            [8.5, 9.0, 6.2, 0.9],
        ),
        # Smaller secondary sprig tucked slightly behind & right
        (
            [(4.5, -2.0, 182.0), (10.0, 10.0, 192.0), (16.5, 22.0, 198.5), (21.0, 30.0, 202.0)],
            [8.5, 8.2, 5.4, 1.0],
            [6.8, 6.4, 4.2, 0.8],
        ),
    ]

    def sample(arr, t):
        x = t * (len(arr) - 1)
        k = min(len(arr) - 2, int(x))
        return arr[k] + (x - k) * (arr[k + 1] - arr[k])

    n_sec = 12
    for ctrl, w_keys, h_keys in tufts:
        path = catmull_rom(ctrl, 5)
        rows = []
        ref_n = X
        for j, pt in enumerate(path):
            t = j / (len(path) - 1)
            tang = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            u_ax, v_ax, _ = basis(tang, ref_n)
            ref_n = v_ax
            bw, bt = sample(w_keys, t) * 0.5, sample(h_keys, t) * 0.5
            col = tint(SUN_MID, SUN_TOP, 0.4 + 0.6 * t)
            rows.append([vertex(pt + u_ax * (bw * cos(tau * k / n_sec)) + v_ax * (bt * sin(tau * k / n_sec)), col, "Crest", "body") for k in range(n_sec)])
        rings(rows, closed=True)


def build_beak():
    """Cute plump warm peach-orange canary beak."""
    upper_stations = [
        (-60.0, 128.0, 125.0, 155.0, 19.5),
        (-68.0, 128.2, 124.2, 153.5, 19.0),
        (-76.0, 128.6, 124.0, 149.8, 16.2),
        (-82.5, 129.0, 124.5, 144.2, 11.5),
        (-86.8, 129.2, 126.0, 138.0, 5.8),
        (-88.6, 129.2, 127.8, 132.8, 1.8),
    ]
    n_arc = 24
    u_rows = []
    for y, zbe, zbm, zt, hw in upper_stations:
        row = []
        for k in range(n_arc):
            u = k / n_arc
            if u <= 0.5:
                ang = u * 2.0 * pi
                px = hw * cos(ang)
                pz = zbe + (zt - zbe) * (sin(ang) ** 0.88)
                col = BEAK_TOP
            else:
                s = (u - 0.5) * 2.0
                px = hw * (2.0 * s - 1.0)
                cw = 1.0 - abs(2.0 * s - 1.0)
                pz = zbe + (zbm - zbe) * (cw ** 1.1)
                col = tint(BEAK_TOP, BEAK_CREASE, 0.36)
            row.append(vertex(V((px, y, pz)), col, "Body", "body"))
        u_rows.append(row)
    rings(u_rows, closed=True)

    lower_stations = [
        (-61.0, 111.5, 128.2, 16.0),
        (-69.0, 112.5, 128.0, 15.0),
        (-76.0, 115.0, 127.2, 12.2),
        (-80.5, 119.2, 126.2, 7.6),
        (-83.0, 123.5, 125.6, 2.2),
    ]
    l_rows = []
    for y, zb, zt, hw in lower_stations:
        row = []
        for k in range(n_arc):
            u = k / n_arc
            if u <= 0.5:
                s = u * 2.0
                px = hw * (1.0 - 2.0 * s)
                cw = 1.0 - abs(1.0 - 2.0 * s)
                pz = zt - 1.2 * cw
                col = BEAK_CREASE
            else:
                ang = pi + (u - 0.5) * 2.0 * pi
                px = hw * cos(ang)
                pz = zt + (zt - zb) * sin(ang)
                col = BEAK_BOT
            row.append(vertex(V((px, y, pz)), col, "Beak.Lower", "body"))
        l_rows.append(row)
    rings(l_rows, closed=True)


def build_eyes():
    """Glossy warm dark-brown eyes with bright white catchlights + yellow blink lids."""
    for side, suf in ((-1, "R"), (1, "L")):
        pos = V((side * 33.5, -55.0, 144.0))
        frame = rot_xyz(-4.0, 0.0, side * 26.0)

        def eye_col(q, _p):
            rim = max(0.0, -q.z - 0.45) * 0.45 if q.y < -0.2 else 0.0
            return tint(EYE_DARK, EYE_SHEEN, rim)

        orb(pos, (7.6, 4.4, 11.8), eye_col, "Body", n=20, m=12, frame=frame, ao_tag="eye")
        hl_off = V((-side * 1.4, -3.9, 3.8))
        orb(pos + frame @ hl_off, (2.8, 1.05, 3.6), EYE_WHITE, "Body", n=14, m=8, frame=frame, ao_tag="eye")
        lid_pos = pos + frame @ V((0.0, 4.4, 0.0))
        orb(lid_pos, (8.4, 4.8, 12.6), SUN_MID, f"Lid.{suf}", n=16, m=10, frame=frame, ao_tag="body")


def build_feathered_wings():
    """Two-tone sculpted yellow wings with 4 outer yellow feathers + distinct cream-white inner feather layer!"""
    # 1) Main yellow primary wing (4 sculpted feather lobes)
    def build_wing_layer(feathers, palm_spheres, voxel_sz, dec_ratio):
        bm = bmesh.new()
        root = V((58.0, 6.0, 116.0))
        for cx, cy, cz, rx, ry, rz in palm_spheres:
            mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
            bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1.0, matrix=mat)
        for ex, ey, ez, cr, tr in feathers:
            end = V((ex, ey, ez))
            vec = end - root
            for i in range(7):
                t = 0.25 + 0.75 * (i / 6.0)
                p = root.lerp(end, t) + V((0.0, -4.0 * sin(pi * t), 5.0 * sin(pi * t)))
                taper = 0.72 + 0.35 * sin(pi * (0.15 + 0.78 * (i / 6.0)))
                if i == 6:
                    taper = 0.56
                rot_m = X.rotation_difference(vec.normalized()).to_matrix().to_4x4()
                scl_m = Matrix.Diagonal((20.0 * taper, tr * taper, cr * taper, 1.0))
                bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0, matrix=Matrix.Translation(p) @ rot_m @ scl_m)
        tmp_mesh = bpy.data.meshes.new("_SunWingTmp")
        bm.to_mesh(tmp_mesh)
        bm.free()
        tmp_obj = bpy.data.objects.new("_SunWingTmp", tmp_mesh)
        bpy.context.collection.objects.link(tmp_obj)
        bpy.context.view_layer.objects.active = tmp_obj
        tmp_obj.select_set(True)
        rm = tmp_obj.modifiers.new("Remesh", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = voxel_sz
        rm.use_smooth_shade = True
        sm = tmp_obj.modifiers.new("Smooth", "SMOOTH")
        sm.factor = 0.5
        sm.iterations = 6
        dc = tmp_obj.modifiers.new("Decimate", "DECIMATE")
        dc.decimate_type = "COLLAPSE"
        dc.ratio = dec_ratio
        deps = bpy.context.evaluated_depsgraph_get()
        eval_obj = tmp_obj.evaluated_get(deps)
        eval_mesh = eval_obj.to_mesh()
        bm2 = bmesh.new()
        bm2.from_mesh(eval_mesh)
        bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces[:])
        verts = [(v.co.x, v.co.y, v.co.z) for v in bm2.verts]
        faces = [tuple(v.index for v in f.verts) for f in bm2.faces]
        bm2.free()
        eval_obj.to_mesh_clear()
        bpy.data.objects.remove(tmp_obj, do_unlink=True)
        bpy.data.meshes.remove(tmp_mesh, do_unlink=True)
        return verts, faces

    outer_v, outer_f = build_wing_layer(
        [
            (188.0, 26.0, 178.0, 18.0, 9.5),
            (177.0, 29.0, 152.0, 17.5, 9.5),
            (160.0, 31.0, 128.0, 16.5, 9.2),
            (136.0, 30.0, 108.0, 15.5, 9.0),
            (108.0, 24.0, 96.0, 15.0, 9.2),
        ],
        [
            (74.0, 8.0, 118.0, 24.0, 13.5, 24.0),
            (98.0, 13.0, 128.0, 26.0, 12.5, 24.0),
            (122.0, 18.0, 140.0, 24.0, 11.5, 22.0),
        ],
        2.4,
        0.15,
    )
    # 2) Cream-white inner scalloped covert layer nestled cleanly on the FRONT face of each wing!
    inner_v, inner_f = build_wing_layer(
        [
            (144.0, 11.0, 154.0, 14.5, 7.2),
            (134.0, 12.0, 132.0, 14.5, 7.2),
            (116.0, 11.0, 111.0, 14.0, 7.2),
        ],
        [
            (76.0, 2.0, 118.0, 20.0, 9.5, 19.0),
            (98.0, 6.0, 126.0, 21.0, 9.0, 18.0),
        ],
        2.4,
        0.18,
    )

    for layer_verts, layer_faces, is_cream in ((outer_v, outer_f, False), (inner_v, inner_f, True)):
        for side, suf in ((-1, "R"), (1, "L")):
            b0, b1 = f"Wing.{suf}.0", f"Wing.{suf}.1"
            base_idx = len(P)
            for vx, vy, vz in layer_verts:
                # Shift cream layer slightly forward (-Y) so it sits proudly on front of wing!
                pt = V((side * vx, vy - (4.5 if is_cream else 0.0), vz))
                u = max(0.0, min(1.0, (vx - 62.0) / 118.0))
                w1 = max(0.0, min(1.0, (u - 0.25) / 0.55))
                w1 = w1 * w1 * (3.0 - 2.0 * w1)
                col = WING_CREAM if is_cream else tint(SUN_LOW, SUN_TOP, max(0.0, min(1.0, (vz - 88.0) / 92.0)))
                vertex(pt, col, {b0: 1.0 - w1, b1: w1}, "white" if is_cream else "body")
            for poly in layer_faces:
                if side > 0:
                    F.append(tuple(base_idx + idx for idx in poly))
                else:
                    F.append(tuple(base_idx + idx for idx in reversed(poly)))


def build_tail():
    """Three-feather butter-yellow tail fan."""
    feathers = [
        (0.0, -24.0, 0.0, 72.0, 26.0, 10.5, (0.0, 66.0, 48.0)),
        (26.0, -28.0, -8.0, 60.0, 21.0, 9.0, (-8.0, 64.0, 46.0)),
        (-26.0, -28.0, 8.0, 60.0, 21.0, 9.0, (8.0, 64.0, 46.0)),
    ]
    w_prof = [0.38, 0.65, 0.88, 1.00, 0.94, 0.72, 0.40, 0.14]
    t_prof = [0.85, 0.95, 1.00, 0.92, 0.78, 0.58, 0.34, 0.12]
    n_sec = 16
    for yaw, pitch, roll, length, max_w, max_t, root_off in feathers:
        root = V(root_off)
        frame = rot_xyz(pitch, roll, yaw)
        rows = []
        for j in range(len(w_prof)):
            u = j / (len(w_prof) - 1)
            dy = length * u
            hw, ht = 0.5 * max_w * w_prof[j], 0.5 * max_t * t_prof[j]
            col = tint(SUN_LOW, SUN_TOP, 0.35 + 0.45 * u)
            rows.append([vertex(root + frame @ V((hw * cos(tau * k / n_sec), dy, ht * sin(tau * k / n_sec))), col, "Tail", "body") for k in range(n_sec)])
        rings(rows, closed=True)


def build_feet():
    """Warm apricot-orange 3-toed bird feet with dead-flat soles at Z = 0."""
    for side, suf in ((-1, "R"), (1, "L")):
        jname = f"Foot.{suf}"
        cx, cy = side * 26.0, 6.0
        leg_prof = [(23.0, 4.8), (15.0, 4.4), (9.0, 4.8), (4.5, 5.4), (0.0, 4.6)]
        n_l = 16
        l_rows = [[vertex(V((cx + lr * cos(tau * k / n_l), cy + lr * sin(tau * k / n_l), lz)), FOOT_ORANGE, jname, "body") for k in range(n_l)] for lz, lr in leg_prof]
        rings(l_rows, closed=True)

        def build_toe(tip_dx, tip_dy, w_base, h_base):
            sec_angles = [0.0, 0.3, 0.7, 1.15, 1.5708, 1.99, 2.44, 2.84, pi]
            dvec = V((tip_dx, tip_dy, 0.0))
            length = dvec.length
            fwd = dvec.normalized()
            right = V((-fwd.y, fwd.x, 0.0))
            stations = [(0.0, 0.88, 0.92), (0.30, 0.98, 0.96), (0.65, 0.82, 0.78), (0.90, 0.52, 0.48), (1.0, 0.16, 0.18)]
            t_rows = []
            origin = V((cx, cy, 0.0))
            for t, wm, hm in stations:
                center = origin + fwd * (length * t)
                w, h = w_base * wm, h_base * hm
                row = [vertex(center + right * (w * cos(ang)) + Z * max(0.0, h * sin(ang)), FOOT_ORANGE, jname, "body") for ang in sec_angles]
                row.append(vertex(center, FOOT_ORANGE, jname, "body"))
                t_rows.append(row)
            rings(t_rows, closed=True)

        build_toe(side * 15.0, -25.0, 4.0, 6.2)
        build_toe(-side * 4.5, -26.5, 3.8, 6.0)
        build_toe(side * 1.0, 17.0, 3.5, 5.4)


def bake_contact_ao(mesh):
    rgb = np.array(COLORS, dtype=np.float32)
    mesh.calc_loop_triangles()
    coords = [v.co.copy() for v in mesh.vertices]
    tris = [tri.vertices[:] for tri in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(coords, tris, all_triangles=True)

    samples = 48
    dirs = [V((cos(k * pi * (3.0 - sqrt(5.0))) * sqrt(max(0.0, 1.0 - ((2 * k + 1) / samples - 1.0) ** 2)), sin(k * pi * (3.0 - sqrt(5.0))) * sqrt(max(0.0, 1.0 - ((2 * k + 1) / samples - 1.0) ** 2)), (2 * k + 1) / samples - 1.0)) for k in range(samples)]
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
        amount = min(0.82, occ * 3.5 / samples)
        if tag == "white":
            rgb[v.index] *= np.array([1.0 - 0.14 * amount, 1.0 - 0.16 * amount, 1.0 - 0.14 * amount], dtype=np.float32)
        else:
            rgb[v.index] *= np.array([1.0 - 0.20 * amount, 1.0 - 0.26 * amount, 1.0 - 0.28 * amount], dtype=np.float32)

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def build_skeleton():
    bone("Root", None, (0.0, 0.0, 0.0), 22.0)
    bone("Body", "Root", BODY_PIVOT, 24.0)
    bone("Beak.Lower", "Body", (0.0, -64.0, 126.0), 12.0)
    bone("Crest", "Body", (0.0, -12.0, 184.0), 14.0)
    bone("Tail", "Body", (0.0, 66.0, 48.0), 16.0)
    for side, suf in ((-1, "R"), (1, "L")):
        bone(f"Foot.{suf}", "Root", (side * 26.0, 6.0, 20.0), 12.0)
        bone(f"Wing.{suf}.0", "Body", (side * 62.0, 6.0, 118.0), 18.0)
        bone(f"Wing.{suf}.1", f"Wing.{suf}.0", (side * 124.0, 18.0, 140.0), 18.0)
        bone(f"Lid.{suf}", "Body", (side * 33.5, -55.0, 144.0), 10.0)


def rig_model():
    P.clear(); F.clear(); COLORS.clear(); WEIGHTS.clear(); AO_GROUP.clear(); BONES.clear()
    build_skeleton()
    build_body()
    build_crest()
    build_beak()
    build_eyes()
    build_feathered_wings()
    build_tail()
    build_feet()

    arm = create_armature("SunBird", BONES)
    mesh = bpy.data.meshes.new("SunCanary")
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

    mat = bpy.data.materials.new("SunBirdGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.42
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("SunBird", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("SunBirdRig", "ARMATURE").object = arm
    print(f"[SunBird] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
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

    root_rot, root_off, root_scale = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], 1.0
    body_pitch = body_roll = body_yaw = body_bob = body_drift = 0.0
    squash = -0.022 * breathe
    wing_flap = 8.5 * sin(wave) if idle else 0.0
    wing_sweep = 4.0 * cos(wave) if idle else 0.0
    wing_tip = 10.0 * sin(wave - 0.5) if idle else 0.0
    crest_sway = 6.0 * sin(wave - 0.3) if idle else 0.0
    tail_wag = 7.0 * sin(wave + 0.4) if idle else 0.0
    chirp = foot_tuck = 0.0
    blink_l = beat(t, 0.28, 0.036) + beat(t, 0.84, 0.032) if idle else 0.0
    blink_r = blink_l

    if idle:
        body_bob = 2.8 * sin(wave)
        body_pitch = 2.4 * sin(wave)
        body_roll = 2.6 * sin(phase)
        body_yaw = 6.8 * sin(phase)
    elif clip == "Summon":
        fall, land, reb = 1.0 - ease(t / 0.62), beat(t, 0.64, 0.20), beat(t, 0.84, 0.16)
        root_scale = 0.25 + 0.75 * ease(t / 0.50)
        root_rot[2] = -36.0 * fall
        root_off[2] = 74.0 * fall + 5.0 * reb
        squash = 0.13 * land - 0.04 * reb
        wing_flap = 28.0 * sin(phase * 2.5) * fall + 20.0 * land
        wing_tip = 20.0 * sin(phase * 2.5 - 0.6) * fall + 14.0 * land
        crest_sway = -14.0 * fall + 12.0 * land
        chirp = 16.0 * reb
        foot_tuck = fall
        blink_l = blink_r = land
    elif clip == "Attack":
        wind, dart, rec = beat(t, 0.18, 0.18), beat(t, 0.48, 0.26), beat(t, 0.78, 0.22)
        root_off[2] = 38.0 * dart + 8.0 * rec
        body_drift = 15.0 * wind - 28.0 * dart
        body_pitch = -10.0 * wind + 18.0 * dart - 4.0 * rec
        squash = 0.08 * wind - 0.05 * dart + 0.06 * rec
        wing_flap = -20.0 * wind + 36.0 * sin(phase * 3.0) * dart
        wing_sweep = -14.0 * wind + 22.0 * dart
        wing_tip = 24.0 * dart
        crest_sway = -14.0 * wind + 18.0 * dart
        tail_wag = 16.0 * dart
        chirp = 20.0 * dart
        foot_tuck = dart
    elif clip == "Skill":
        lift = beat(t, 0.50, 0.45)
        root_rot[2] = 360.0 * ease((t - 0.10) / 0.76)
        root_off[2] = 56.0 * lift
        body_pitch = -12.0 * lift
        wing_flap = 32.0 * sin(phase * 4.0) * lift
        wing_tip = 24.0 * sin(phase * 4.0 - 0.7) * lift
        crest_sway = 14.0 * sin(phase * 3.0) * lift
        tail_wag = 18.0 * sin(phase * 3.0) * lift
        chirp = 22.0 * beat(t, 0.52, 0.30)
        foot_tuck = lift
    elif clip == "Buff":
        hop = beat(t, 0.46, 0.42)
        root_off[2] = 28.0 * hop
        root_scale = 1.0 + 0.08 * hop
        wing_flap = 28.0 * sin(phase * 2.0) * hop
        wing_tip = 18.0 * hop
        crest_sway = 14.0 * hop
        tail_wag = 20.0 * sin(phase * 2.0) * hop
        chirp = 18.0 * hop
        foot_tuck = 0.7 * hop
        blink_l = beat(t, 0.48, 0.22)
    elif clip == "Hit":
        shock, reb = beat(t, 0.28, 0.28), beat(t, 0.68, 0.30)
        root_off[2] = 18.0 * shock + 4.0 * reb
        body_drift = 20.0 * shock
        body_pitch = -16.0 * shock + 5.0 * reb
        body_roll = 10.0 * shock
        squash = 0.14 * shock - 0.04 * reb
        wing_flap = -26.0 * shock + 12.0 * reb
        crest_sway = -20.0 * shock
        chirp = 18.0 * shock
        foot_tuck = shock
        blink_l = blink_r = beat(t, 0.32, 0.36)
    elif clip == "Death":
        shock, drop = beat(t, 0.16, 0.16), ease((t - 0.18) / 0.82)
        root_scale = max(0.002, 1.0 - 0.998 * ease((t - 0.36) / 0.64))
        root_rot[2] = -58.0 * drop
        root_rot[1] = 36.0 * drop
        root_off[2] = 28.0 * shock + 14.0 * sin(pi * drop)
        body_pitch = -14.0 * shock + 26.0 * drop
        wing_flap = -22.0 * shock - 28.0 * drop
        foot_tuck = shock + drop
        blink_l = blink_r = ease(t / 0.18)

    key("Root", tuple(root_rot), tuple(root_off), (root_scale, root_scale, root_scale))
    key("Body", (body_pitch, body_roll, body_yaw), (0.0, body_drift, body_bob - 24.0 * squash), (1.0 + 0.32 * squash, 1.0 + 0.32 * squash, 1.0 - squash))
    for side, suf in ((-1, "R"), (1, "L")):
        key(f"Foot.{suf}", (28.0 * foot_tuck, 0.0, 0.0), (0.0, 3.0 * foot_tuck, 8.0 * foot_tuck))
        key(f"Wing.{suf}.0", (-3.0 * wing_flap / 20.0, side * wing_flap, -side * wing_sweep))
        key(f"Wing.{suf}.1", (0.0, side * wing_tip, -side * 0.45 * wing_sweep))
    key("Crest", (crest_sway, crest_sway * 0.4, 0.0))
    key("Tail", (tail_wag, 0.0, 3.5 * sin(phase) if idle else 0.0))
    key("Beak.Lower", (-chirp, 0.0, 0.0))
    for side, suf, bv in ((-1, "R", blink_r), (1, "L", blink_l)):
        shut = ease(bv / 0.55) if bv < 0.55 else 1.0
        slide = rot_xyz(-4.0, 0.0, side * 26.0) @ V((0.0, -4.6 * shut, 0.0))
        key(f"Lid.{suf}", offset=(slide.x, slide.y, slide.z))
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

    glb_path = Path(OUT_DIR) / "sunbird.glb"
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
    print(f"[SunBird] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")
    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "SunBird.blend"), compress=True)


if __name__ == "__main__":
    main()
