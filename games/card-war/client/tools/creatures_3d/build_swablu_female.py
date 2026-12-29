"""Build Swablu Nữ / Female Pink Swablu (Candy Faction — Hướng C Soft Cel + Ink) for Card War.

Run with Blender 5.3:
    blender -b --factory-startup --python build_swablu_female.py [-- output_dir]

Designed directly from the user's pink female Swablu illustration:
  - Pastel strawberry-milk pink plump egg-robin body (matching Swablu's Size L silhouette)
  - Two curly heart-spiral rose-berry head feathers curling gracefully into loops at the tips
  - Plush 3-lobed scalloped angelic white feather-cloud wings with gentle blush underside tint
  - Happy pastel blush-cream beak, glossy warm plum-brown eyes with bright white catchlights
  - 3-feather pastel pink fan tail & cute soft peach-pink feet planted flat on Z = 0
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

UNIT = 0.0044

PINK_TOP = "fdd5e0"
PINK_MID = "f8bfd0"
PINK_LOW = "eb9db5"
CHEEK_ROSY = "f59bb5"
CURL_BASE = "c97390"
CURL_TIP = "b05574"
WING_WHITE = "fdf8fa"
WING_BLUSH = "f4dce6"
BEAK_TOP = "f7dfd8"
BEAK_BOT = "e89aa5"
BEAK_CREASE = "b5687a"
FOOT_PEACH = "e5b3a7"
EYE_DARK = "361d28"
EYE_SHEEN = "6b3d50"
EYE_WHITE = "ffffff"

P, F, COLORS, WEIGHTS, AO_GROUP = [], [], [], [], []
BONES = []
CACHE = {}

BODY_PIVOT = V((0.0, 4.0, 88.0))


def color(val):
    if isinstance(val, str):
        if val not in CACHE:
            CACHE[val] = V([c / 255.0 for c in bytes.fromhex(val)])
        return CACHE[val]
    return V(val)


def tint(a, b, t):
    return color(a).lerp(color(b), max(0.0, min(1.0, t)))


def bone(name, parent, pivot, length=14.0):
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


def pink_body_color(p):
    t = max(0.0, min(1.0, (p.z - 28.0) / 130.0))
    base = tint(PINK_LOW, PINK_MID, t / 0.55) if t < 0.55 else tint(PINK_MID, PINK_TOP, (t - 0.55) / 0.45)
    # Subtle soft rosy cheek blush right below the outer eyes
    if p.y < -25.0:
        d = sqrt(((abs(p.x) - 36.0) / 13.0) ** 2 + ((p.z - 101.0) / 9.0) ** 2)
        if d < 1.0:
            base = base.lerp(color(CHEEK_ROSY), 0.45 * ((1.0 - d * d) ** 1.4))
    return base


def build_body():
    """Plump strawberry-pink egg-robin body matching Swablu's proportions + pink thigh cuffs."""
    profile = [
        (26.5, 0.0, 2.0, 2.0),
        (28.5, 22.5, -19.0, 28.0),
        (33.5, 35.0, -32.5, 42.5),
        (43.0, 47.0, -46.5, 54.5),
        (58.0, 56.0, -57.5, 62.5),
        (74.0, 60.0, -62.5, 64.5),
        (92.0, 59.5, -63.0, 62.5),
        (108.0, 55.2, -59.5, 56.0),
        (123.0, 49.2, -56.0, 47.0),
        (137.0, 42.0, -49.5, 36.0),
        (149.0, 31.0, -39.0, 21.5),
        (156.5, 17.5, -24.5, 6.5),
        (159.5, 0.0, -9.0, -9.0),
    ]
    n_seg = 58
    n_rings = 34
    rows = []
    z_min, z_max = profile[0][0], profile[-1][0]
    for j in range(1, n_rings):
        u = j / n_rings
        s = 0.5 * (1.0 - cos(pi * u))
        z = z_min + (z_max - z_min) * s
        rx, yf, yb = interp_curve(profile, z)
        rx = max(0.5, rx)
        yc = 0.5 * (yf + yb)
        ry = max(0.5, 0.5 * (yb - yf))
        row = []
        for k in range(n_seg):
            a = tau * k / n_seg
            pt = V((rx * cos(a), yc + ry * sin(a), z))
            row.append(vertex(pt, pink_body_color(pt), "Body", "body"))
        rows.append(row)
    rings(rows, closed=False)

    v_bot = vertex(V((0.0, 2.0, z_min)), PINK_LOW, "Body", "body")
    for k in range(n_seg):
        F.append((v_bot, rows[0][k], rows[0][k - 1]))
    v_top = vertex(V((0.0, -9.0, z_max)), PINK_TOP, "Body", "body")
    for k in range(n_seg):
        F.append((v_top, rows[-1][k - 1], rows[-1][k]))

    for side in (-1, 1):
        cx, cy = side * 23.5, 4.5
        cuff_profile = [(35.0, 14.2), (30.0, 12.2), (25.0, 9.4), (20.5, 6.8), (18.8, 5.8), (18.5, 4.2)]
        n_c = 20
        c_rows = [[vertex(V((cx + cr * cos(tau * k / n_c), cy + cr * 1.08 * sin(tau * k / n_c), cz)), PINK_LOW, "Body", "body") for k in range(n_c)] for cz, cr in cuff_profile]
        rings(c_rows, closed=True)


def build_curly_crest():
    """Two signature curly spiral rose-berry head feathers curling into adorable loops at the tips!"""
    for side, suf in ((-1, "R"), (1, "L")):
        b0, b1 = f"Crest.{suf}.0", f"Crest.{suf}.1"
        # Graceful sweeping arch out & up, then a tight 300-degree cute spiral curl at the tip!
        ctrl = [
            (side * 3.0, -13.0, 154.0),
            (side * 9.0, -10.0, 174.0),
            (side * 24.0, -4.0, 196.0),
            (side * 44.0, 2.0, 206.0),
            (side * 58.0, 5.0, 198.0),
            (side * 60.0, 6.0, 184.0),
            (side * 50.0, 5.5, 178.0),
            (side * 42.0, 4.5, 185.0),
            (side * 45.0, 4.0, 192.0),
        ]
        path = catmull_rom(ctrl, 6)
        n_sec = 12
        rows = []
        ref_n = Y
        for j, pt in enumerate(path):
            t = j / (len(path) - 1)
            tang = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            u_ax, v_ax, _ = basis(tang, ref_n)
            ref_n = v_ax
            # Taper smoothly from sturdy base stalk (r=3.2) to delicate curly tip (r=1.5)
            r = 3.2 - 1.6 * (t ** 0.85)
            w1 = max(0.0, min(1.0, (t - 0.25) / 0.45))
            w1 = w1 * w1 * (3.0 - 2.0 * w1)
            col = tint(CURL_BASE, CURL_TIP, t)
            rows.append([vertex(pt + r * (u_ax * cos(tau * k / n_sec) + v_ax * sin(tau * k / n_sec)), col, {b0: 1.0 - w1, b1: w1}, "body") for k in range(n_sec)])
        rings(rows, closed=True)
        orb(path[-1], 1.75, CURL_TIP, b1, n=10, m=6, ao_tag="body")


def build_angel_wings():
    """Plush 3-lobed smooth white feather-cloud wings matching Female Swablu's illustration!"""
    # Sculpt ONE smooth plump 3-lobed wing (+X) via overlapping smooth sculpted cushions -> Voxel Remesh -> Smooth -> Decimate!
    bm = bmesh.new()
    root = V((56.0, 4.0, 96.0))
    # 3 graceful scalloped soft lobes: grand sweeping top-outer lobe + plump mid lobe + cute lower lobe!
    lobes = [
        # (end_x, end_y, end_z, width_z, thick_y)
        (166.0, 26.0, 148.0, 26.0, 14.5),  # Grand smooth upper-outer lobe
        (146.0, 24.0, 114.0, 23.0, 14.0),  # Plush mid-outer scalloped lobe
        (116.0, 18.0, 86.0, 21.0, 13.5),   # Soft rounded lower lobe
    ]
    # Smooth central wing pillow mass
    for cx, cy, cz, rx, ry, rz in [
        (74.0, 8.0, 102.0, 24.0, 16.0, 24.0),
        (100.0, 14.0, 112.0, 28.0, 15.5, 27.0),
        (124.0, 20.0, 126.0, 28.0, 14.5, 25.0),
    ]:
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1.0, matrix=mat)

    for ex, ey, ez, wz, ty in lobes:
        end = V((ex, ey, ez))
        vec = end - root
        for i in range(6):
            t = 0.25 + 0.75 * (i / 5.0)
            p = root.lerp(end, t) + V((0.0, -3.5 * sin(pi * t), 4.0 * sin(pi * t)))
            taper = 0.76 + 0.28 * sin(pi * (0.18 + 0.72 * (i / 5.0)))
            if i == 5:
                taper = 0.78
            rot_m = X.rotation_difference(vec.normalized()).to_matrix().to_4x4()
            scl_m = Matrix.Diagonal((22.0 * taper, ty * taper, wz * taper, 1.0))
            bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1.0, matrix=Matrix.Translation(p) @ rot_m @ scl_m)

    tmp_mesh = bpy.data.meshes.new("_PinkSwabluWingTmp")
    bm.to_mesh(tmp_mesh)
    bm.free()

    tmp_obj = bpy.data.objects.new("_PinkSwabluWingTmp", tmp_mesh)
    bpy.context.collection.objects.link(tmp_obj)
    bpy.context.view_layer.objects.active = tmp_obj
    tmp_obj.select_set(True)

    rm = tmp_obj.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 2.5
    rm.use_smooth_shade = True

    sm = tmp_obj.modifiers.new("Smooth", "SMOOTH")
    sm.factor = 0.55
    sm.iterations = 8

    dc = tmp_obj.modifiers.new("Decimate", "DECIMATE")
    dc.decimate_type = "COLLAPSE"
    dc.ratio = 0.14

    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(deps)
    eval_mesh = eval_obj.to_mesh()

    bm2 = bmesh.new()
    bm2.from_mesh(eval_mesh)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces[:])
    w_verts = [(v.co.x, v.co.y, v.co.z) for v in bm2.verts]
    w_faces = [tuple(v.index for v in f.verts) for f in bm2.faces]
    bm2.free()

    eval_obj.to_mesh_clear()
    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.meshes.remove(tmp_mesh, do_unlink=True)

    for side, suf in ((-1, "R"), (1, "L")):
        b0, b1 = f"Wing.{suf}.0", f"Wing.{suf}.1"
        base_idx = len(P)
        for vx, vy, vz in w_verts:
            pt = V((side * vx, vy, vz))
            u = max(0.0, min(1.0, (vx - 60.0) / 110.0))
            w1 = max(0.0, min(1.0, (u - 0.25) / 0.55))
            w1 = w1 * w1 * (3.0 - 2.0 * w1)
            # Snow white top with gentle strawberry-blush tint along lower scalloped rim
            col = tint(WING_BLUSH, WING_WHITE, max(0.0, min(1.0, (vz - 72.0) / 60.0)))
            vertex(pt, col, {b0: 1.0 - w1, b1: w1}, "cloud")
        for poly in w_faces:
            if side > 0:
                F.append(tuple(base_idx + idx for idx in poly))
            else:
                F.append(tuple(base_idx + idx for idx in reversed(poly)))


def build_beak():
    """Plump blush-cream upper beak + cheerful strawberry-pink lower beak."""
    upper_stations = [
        (-52.0, 99.0, 97.5, 126.5, 20.8),
        (-59.0, 99.2, 96.5, 125.6, 20.4),
        (-66.5, 99.4, 95.8, 122.8, 18.4),
        (-73.0, 99.6, 95.3, 118.2, 14.6),
        (-77.8, 99.6, 95.5, 112.5, 10.0),
        (-80.8, 99.4, 96.4, 106.8, 5.5),
        (-82.2, 99.2, 97.8, 102.5, 1.6),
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
                pz = zbe + (zbm - zbe) * (cw ** 1.15)
                col = tint(BEAK_TOP, BEAK_CREASE, 0.36)
            row.append(vertex(V((px, y, pz)), col, "Body", "beak"))
        u_rows.append(row)
    rings(u_rows, closed=True)

    lower_stations = [
        (-52.5, 81.5, 99.0, 17.2),
        (-58.5, 82.0, 99.0, 16.4),
        (-65.0, 83.8, 98.4, 14.2),
        (-70.5, 87.2, 97.4, 10.4),
        (-74.2, 91.2, 96.4, 5.8),
        (-76.0, 94.2, 95.8, 1.8),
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
            row.append(vertex(V((px, y, pz)), col, "Beak.Lower", "beak"))
        l_rows.append(row)
    rings(l_rows, closed=True)


def build_eyes():
    """Glossy warm plum-brown vertical-oval eyes with bright catchlights + pink blink lids."""
    for side, suf in ((-1, "R"), (1, "L")):
        pos = V((side * 28.2, -46.8, 115.5))
        frame = rot_xyz(-4.0, 0.0, side * 26.0)

        def eye_col(q, _p):
            rim = max(0.0, -q.z - 0.45) * 0.45 if q.y < -0.2 else 0.0
            return tint(EYE_DARK, EYE_SHEEN, rim)

        orb(pos, (6.0, 4.1, 9.6), eye_col, "Body", n=20, m=12, frame=frame, ao_tag="eye")
        hl_off = V((-side * 1.15, -3.55, 3.35))
        orb(pos + frame @ hl_off, (2.35, 1.05, 2.85), EYE_WHITE, "Body", n=14, m=8, frame=frame, ao_tag="eye")
        lid_pos = pos + frame @ V((0.0, 3.7, 0.0))
        orb(lid_pos, (6.8, 4.5, 10.4), lambda _q, p: pink_body_color(p), f"Lid.{suf}", n=16, m=10, frame=frame, ao_tag="body")


def build_tail():
    """Three plump pastel-pink fan tail feathers matching Image 9 & Swablu."""
    feathers = [
        (0.0, -30.0, 0.0, 74.0, 25.0, 11.0, (0.0, 51.5, 56.0)),
        (30.0, -35.0, -10.0, 64.0, 20.5, 9.5, (-5.5, 50.0, 54.0)),
        (-30.0, -35.0, 10.0, 64.0, 20.5, 9.5, (5.5, 50.0, 54.0)),
    ]
    w_prof = [0.36, 0.62, 0.86, 1.00, 0.96, 0.78, 0.48, 0.14]
    t_prof = [0.85, 0.95, 1.00, 0.92, 0.80, 0.62, 0.38, 0.12]
    n_sec = 16
    for yaw, pitch, roll, length, max_w, max_t, root_off in feathers:
        root = V(root_off)
        frame = rot_xyz(pitch, roll, yaw)
        rows = []
        for j in range(len(w_prof)):
            u = j / (len(w_prof) - 1)
            dy = length * u
            dz = -3.0 * u * u
            hw, ht = 0.5 * max_w * w_prof[j], 0.5 * max_t * t_prof[j]
            col = tint(PINK_LOW, PINK_TOP, 0.35 + 0.40 * u)
            rows.append([vertex(root + frame @ V((hw * cos(tau * k / n_sec), dy, dz + ht * sin(tau * k / n_sec))), col, "Tail", "body") for k in range(n_sec)])
        rings(rows, closed=True)


def build_feet():
    """Cute peach-pink 3-toed bird feet sitting dead-flat on Z = 0."""
    for side, suf in ((-1, "R"), (1, "L")):
        jname = f"Foot.{suf}"
        cx, cy = side * 23.5, 5.0
        leg_prof = [(21.0, 4.35, 0.0), (15.0, 4.15, -0.3), (9.5, 4.35, -0.6), (5.8, 5.20, -0.8), (2.2, 5.30, -0.8), (0.0, 4.40, -0.8)]
        n_l = 16
        l_rows = [[vertex(V((cx + lr * cos(tau * k / n_l), cy + dy + lr * 1.05 * sin(tau * k / n_l), lz)), FOOT_PEACH, jname, "body") for k in range(n_l)] for lz, lr, dy in leg_prof]
        rings(l_rows, closed=True)

        def build_toe(tip_dx, tip_dy, w_base, h_base):
            sec_angles = [0.0, 0.25, 0.55, 1.0, 1.5708, 2.14, 2.59, 2.89, pi]
            dvec = V((tip_dx, tip_dy, 0.0))
            length = dvec.length
            fwd = dvec.normalized()
            right = V((-fwd.y, fwd.x, 0.0))
            stations = [(0.0, 0.85, 0.92), (0.22, 0.95, 0.95), (0.50, 0.88, 0.84), (0.76, 0.72, 0.68), (0.92, 0.48, 0.45), (1.0, 0.16, 0.18)]
            t_rows = []
            origin = V((cx, cy - 0.8, 0.0))
            for t, wm, hm in stations:
                center = origin + fwd * (length * t)
                w, h = w_base * wm, h_base * hm
                row = [vertex(center + right * (w * cos(ang)) + Z * max(0.0, h * sin(ang)), FOOT_PEACH, jname, "body") for ang in sec_angles]
                row.append(vertex(center, FOOT_PEACH, jname, "body"))
                t_rows.append(row)
            rings(t_rows, closed=True)

        build_toe(side * 13.5, -22.5, 3.7, 5.8)
        build_toe(-side * 4.0, -23.5, 3.6, 5.6)
        build_toe(side * 1.0, 15.5, 3.4, 5.1)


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
        amount = min(0.84, occ * 3.5 / samples)
        if tag == "cloud":
            rgb[v.index] *= np.array([1.0 - 0.12 * amount, 1.0 - 0.17 * amount, 1.0 - 0.11 * amount], dtype=np.float32)
        else:
            rgb[v.index] *= np.array([1.0 - 0.18 * amount, 1.0 - 0.26 * amount, 1.0 - 0.20 * amount], dtype=np.float32)

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def build_skeleton():
    bone("Root", None, (0.0, 0.0, 0.0), 22.0)
    bone("Body", "Root", BODY_PIVOT, 24.0)
    bone("Beak.Lower", "Body", (0.0, -56.0, 97.5), 12.0)
    bone("Tail", "Body", (0.0, 54.0, 52.0), 18.0)
    for side, suf in ((-1, "R"), (1, "L")):
        bone(f"Foot.{suf}", "Root", (side * 23.5, 5.0, 18.5), 12.0)
        bone(f"Wing.{suf}.0", "Body", (side * 54.0, 6.0, 95.0), 18.0)
        bone(f"Wing.{suf}.1", f"Wing.{suf}.0", (side * 108.0, 18.0, 114.0), 18.0)
        bone(f"Crest.{suf}.0", "Body", (side * 3.5, -13.0, 155.0), 14.0)
        bone(f"Crest.{suf}.1", f"Crest.{suf}.0", (side * 34.0, 0.0, 200.0), 14.0)
        bone(f"Lid.{suf}", "Body", (side * 28.2, -46.8, 115.5), 10.0)


def rig_model():
    P.clear(); F.clear(); COLORS.clear(); WEIGHTS.clear(); AO_GROUP.clear(); BONES.clear()
    build_skeleton()
    build_body()
    build_feet()
    build_beak()
    build_eyes()
    build_curly_crest()
    build_tail()
    build_angel_wings()

    arm = create_armature("SwabluFemale", BONES)
    mesh = bpy.data.meshes.new("SwabluFemaleBird")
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

    mat = bpy.data.materials.new("SwabluFemaleGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.42
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("SwabluFemale", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("SwabluFemaleRig", "ARMATURE").object = arm
    print(f"[SwabluFemale] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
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
    wing_flap = 8.0 * sin(wave) if idle else 0.0
    wing_sweep = 4.0 * cos(wave) if idle else 0.0
    wing_tip = 9.5 * sin(wave - 0.5) if idle else 0.0
    crest_sway = 6.5 * sin(wave - 0.35) if idle else 0.0
    tail_wag = 6.5 * sin(wave + 0.4) if idle else 0.0
    chirp = foot_tuck = 0.0
    blink_l = beat(t, 0.30, 0.036) + beat(t, 0.86, 0.032) if idle else 0.0
    blink_r = blink_l

    if idle:
        body_bob = 2.6 * sin(wave)
        body_pitch = 2.2 * sin(wave)
        body_roll = 2.8 * sin(phase)
        body_yaw = 6.5 * sin(phase)
    elif clip == "Summon":
        fall, land, reb = 1.0 - ease(t / 0.62), beat(t, 0.64, 0.20), beat(t, 0.84, 0.16)
        root_scale = 0.25 + 0.75 * ease(t / 0.50)
        root_rot[2] = -36.0 * fall
        root_off[2] = 74.0 * fall + 5.0 * reb
        squash = 0.13 * land - 0.04 * reb
        wing_flap = 26.0 * sin(phase * 2.5) * fall + 20.0 * land
        wing_tip = 20.0 * sin(phase * 2.5 - 0.6) * fall + 15.0 * land
        crest_sway = -14.0 * fall + 12.0 * land
        chirp = 16.0 * reb
        foot_tuck = fall
        blink_l = blink_r = land
    elif clip == "Attack":
        wind, dart, rec = beat(t, 0.18, 0.18), beat(t, 0.48, 0.26), beat(t, 0.78, 0.22)
        root_off[2] = 36.0 * dart + 8.0 * rec
        body_drift = 14.0 * wind - 28.0 * dart
        body_pitch = -10.0 * wind + 16.0 * dart - 4.0 * rec
        squash = 0.08 * wind - 0.05 * dart + 0.06 * rec
        wing_flap = -18.0 * wind + 34.0 * sin(phase * 3.0) * dart
        wing_sweep = -14.0 * wind + 22.0 * dart
        wing_tip = 24.0 * dart
        crest_sway = -14.0 * wind + 18.0 * dart
        tail_wag = 16.0 * dart
        chirp = 20.0 * dart
        foot_tuck = dart
    elif clip == "Skill":
        lift = beat(t, 0.50, 0.45)
        root_rot[2] = 360.0 * ease((t - 0.10) / 0.76)
        root_off[2] = 54.0 * lift
        body_pitch = -12.0 * lift
        wing_flap = 30.0 * sin(phase * 4.0) * lift
        wing_tip = 22.0 * sin(phase * 4.0 - 0.7) * lift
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
        key(f"Crest.{suf}.0", (crest_sway * 0.7, side * crest_sway * 0.4, 0.0))
        key(f"Crest.{suf}.1", (crest_sway * 1.2, side * crest_sway * 0.7, 0.0))
    key("Tail", (tail_wag, 0.0, 3.0 * sin(phase) if idle else 0.0))
    key("Beak.Lower", (-chirp, 0.0, 0.0))
    for side, suf, bv in ((-1, "R", blink_r), (1, "L", blink_l)):
        shut = ease(bv / 0.55) if bv < 0.55 else 1.0
        slide = rot_xyz(-4.0, 0.0, side * 26.0) @ V((0.0, -4.15 * shut, 0.0))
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

    glb_path = Path(OUT_DIR) / "swablu_female.glb"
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
    print(f"[SwabluFemale] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")
    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "SwabluFemale.blend"), compress=True)


if __name__ == "__main__":
    main()
