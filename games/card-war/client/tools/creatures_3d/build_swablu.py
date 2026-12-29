"""Build Swablu (Candy Faction — Hướng C Soft Cel + Ink) for Card War.

Run with Blender 5.3:
    blender -b --factory-startup --python build_swablu.py [-- output_dir]

Coordinate system in modeling units (1 unit = 1 pixel on the 5-view reference):
  +Z = up (Z = 0 is the flat sole of both feet; display plinth stays out of GLB)
  -Y = front (beak faces -Y -> maps to +Z in Godot with glTF export_yup=True)
  +X = character's left (viewer's right from front view)
"""

import itertools
import math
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

# Scale calibrated for Size L (modelScaleLevel=15 -> Creature3DHost scale ~1.467):
# Unscaled wingspan 345 * 0.0044 = 1.52m, height 218 * 0.0044 = 0.96m.
UNIT = 0.0044

# Color palette (sRGB hex, calibrated for Hướng C candy_soft_cel.gdshader)
SKY_TOP = "8ed4f5"
SKY_MID = "74c3ec"
SKY_LOW = "5cb0de"
CREST_BASE = "6ebce8"
CREST_TIP = "94daf8"
TAIL_COL = "72c2eb"
CLOUD_WHITE = "f5f7fb"
BEAK_COL = "edf0f4"
BEAK_CREASE = "a5b3c6"
FOOT_COL = "d6dfe9"
EYE_BLACK = "141822"
EYE_SHEEN = "3f556e"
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
    """Smooth piecewise cubic Hermite (Catmull-Rom) lookup of (rx, y_front, y_back) vs z."""
    if z <= samples[0][0]:
        return samples[0][1:]
    if z >= samples[-1][0]:
        return samples[-1][1:]
    for i in range(len(samples) - 1):
        z0 = samples[i][0]
        z1 = samples[i + 1][0]
        if z0 <= z <= z1:
            t = (z - z0) / max(1e-6, z1 - z0)
            p_prev = samples[max(i - 1, 0)]
            p0 = samples[i]
            p1 = samples[i + 1]
            p_next = samples[min(i + 2, len(samples) - 1)]
            out = []
            for k in range(1, len(p0)):
                a, b, c, d = p_prev[k], p0[k], p1[k], p_next[k]
                val = b + 0.5 * t * (
                    c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))
                )
                out.append(val)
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


def body_color(p):
    """Subtle pastel sky-blue gradient matching both the 5-view figure and card art."""
    t = max(0.0, min(1.0, (p.z - 28.0) / 130.0))
    if t < 0.55:
        return tint(SKY_LOW, SKY_MID, t / 0.55)
    return tint(SKY_MID, SKY_TOP, (t - 0.55) / 0.45)


def build_body():
    """Plump egg-robin torso + head lofted directly from measured front & side contours."""
    # Measured (z, half_width_x, y_front, y_back) in reference pixels (Z = 278 - y_img)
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
    n_seg = 56
    n_rings = 34
    rows = []

    # Sample rings smoothly using cosine spacing near poles for even triangles
    z_min, z_max = profile[0][0], profile[-1][0]
    for j in range(1, n_rings):
        u = j / n_rings
        # Cosine-biased z for smooth rounded dome and belly poles
        s = 0.5 * (1.0 - cos(pi * u))
        z = z_min + (z_max - z_min) * s
        rx, yf, yb = interp_curve(profile, z)
        rx = max(0.5, rx)
        yc = 0.5 * (yf + yb)
        ry = max(0.5, 0.5 * (yb - yf))
        row = []
        for k in range(n_seg):
            a = tau * k / n_seg
            ca, sa = cos(a), sin(a)
            # Subtle plumpness on front cheeks and back rump (superellipse exponent ~1.96)
            px = rx * ca
            py = yc + ry * sa
            pt = V((px, py, z))
            row.append(vertex(pt, body_color(pt), "Body", "body"))
        rows.append(row)

    rings(rows, closed=False)

    # Bottom and top smooth poles
    p_bot = V((0.0, 2.0, z_min))
    v_bot = vertex(p_bot, body_color(p_bot), "Body", "body")
    for k in range(n_seg):
        F.append((v_bot, rows[0][k], rows[0][k - 1]))

    p_top = V((0.0, -9.0, z_max))
    v_top = vertex(p_top, body_color(p_top), "Body", "body")
    for k in range(n_seg):
        F.append((v_top, rows[-1][k - 1], rows[-1][k]))

    # Short blue feathered thigh cuffs under the belly (smooth conical stubs)
    for side in (-1, 1):
        cx, cy = side * 23.5, 4.5
        cuff_profile = [
            (35.0, 14.5),
            (30.0, 12.6),
            (25.0, 9.6),
            (20.5, 6.8),
            (18.8, 5.8),
            (18.5, 4.2),
        ]
        c_rows = []
        n_c = 20
        for cz, cr in cuff_profile:
            row = []
            for k in range(n_c):
                a = tau * k / n_c
                pt = V((cx + cr * cos(a), cy + cr * 1.08 * sin(a), cz))
                row.append(vertex(pt, body_color(pt), "Body", "body"))
            c_rows.append(row)
        rings(c_rows, closed=True)


def build_feet():
    """Short pale-pearl tarsus legs + 3-toed bird feet with dead-flat soles at Z = 0."""
    for side, suf in ((-1, "R"), (1, "L")):
        jname = f"Foot.{suf}"
        cx, cy = side * 23.5, 5.0
        # Leg stalk (tarsus) from inside thigh cuff down to ankle hub
        leg_profile = [
            (21.0, 4.35, 0.0),
            (15.0, 4.15, -0.3),
            (9.5, 4.35, -0.6),
            (5.8, 5.20, -0.8),
            (2.2, 5.30, -0.8),
            (0.0, 4.40, -0.8),
        ]
        n_l = 16
        l_rows = []
        for lz, lr, dy in leg_profile:
            row = []
            for k in range(n_l):
                a = tau * k / n_l
                pt = V((cx + lr * cos(a), cy + dy + lr * 1.05 * sin(a), lz))
                row.append(vertex(pt, FOOT_COL, jname, "foot"))
            l_rows.append(row)
        rings(l_rows, closed=True)

        # Helper to loft a flat-soled rounded bird toe from ankle hub to toe tip
        def build_toe(tip_dx, tip_dy, w_base, h_base):
            # 10 cross-section points: flat bottom at Z=0, arched rounded dorsal ridge
            sec_angles = [0.0, 0.25, 0.55, 1.0, 1.5708, 2.14, 2.59, 2.89, pi]
            # Normalize direction
            dvec = V((tip_dx, tip_dy, 0.0))
            length = dvec.length
            fwd = dvec.normalized()
            right = V((-fwd.y, fwd.x, 0.0))
            # Longitudinal stations: (t along toe, width_mul, height_mul)
            stations = [
                (0.00, 0.85, 0.92),
                (0.22, 0.95, 0.95),
                (0.50, 0.88, 0.84),
                (0.76, 0.72, 0.68),
                (0.92, 0.48, 0.45),
                (1.00, 0.16, 0.18),
            ]
            t_rows = []
            origin = V((cx, cy - 0.8, 0.0))
            for t, wm, hm in stations:
                center = origin + fwd * (length * t)
                w = w_base * wm
                h = h_base * hm
                row = []
                # Flat bottom corners + smooth arch over top
                for ang in sec_angles:
                    lx = w * cos(ang)
                    lz = max(0.0, h * sin(ang))
                    pt = center + right * lx + Z * lz
                    row.append(vertex(pt, FOOT_COL, jname, "foot"))
                # Add one mid-bottom point at Z=0 so bottom face is cleanly convex & flat
                pt_mid = center + Z * 0.0
                row.append(vertex(pt_mid, FOOT_COL, jname, "foot"))
                t_rows.append(row)
            rings(t_rows, closed=True)

        # Outer front toe (splayed slightly outward), inner front toe (straight/slightly inward), rear toe
        build_toe(side * 13.5, -22.5, 3.7, 5.8)
        build_toe(-side * 4.0, -23.5, 3.6, 5.6)
        build_toe(side * 1.0, 15.5, 3.4, 5.1)


def build_beak():
    """Plump rounded cream-white bird beak: sculpted blunt upper dome + tucked lower chin cup."""
    # Upper beak: loft smooth rounded dome arches from face interior (Y=-52) to plush blunt tip (Y=-82)
    # Station tuple: (y, z_bottom_edge, z_bottom_mid, z_top, half_w)
    upper_stations = [
        (-52.0, 99.0, 97.5, 126.5, 21.0),
        (-59.0, 99.2, 96.5, 125.6, 20.6),
        (-66.5, 99.4, 95.8, 122.8, 18.6),
        (-73.0, 99.6, 95.3, 118.2, 14.8),
        (-77.8, 99.6, 95.5, 112.5, 10.2),
        (-80.8, 99.4, 96.4, 106.8, 5.6),
        (-82.2, 99.2, 97.8, 102.5, 1.6),
    ]
    n_arc = 24
    u_rows = []
    for y, zb_edge, zb_mid, zt, hw in upper_stations:
        row = []
        # Upper arch (k = 0..12 from +X around top to -X) + slightly V-dipped bottom rim (k = 13..23)
        for k in range(n_arc):
            u = k / n_arc
            if u <= 0.5:
                ang = u * 2.0 * pi  # 0 (+X) -> pi/2 (top) -> pi (-X)
                px = hw * cos(ang)
                # Smooth plump arch
                arch_z = sin(ang) ** 0.88
                pz = zb_edge + (zt - zb_edge) * arch_z
                col = BEAK_COL
            else:
                # Bottom lip going from -X (u=0.5) through center tip (u=0.75) to +X (u=1.0)
                s = (u - 0.5) * 2.0  # 0..1
                px = hw * (2.0 * s - 1.0)
                center_w = 1.0 - abs(2.0 * s - 1.0)
                # Gentle rounded V dip at center of beak lip
                pz = zb_edge + (zb_mid - zb_edge) * (center_w ** 1.15)
                # Subtle crease tint right along the underside lip
                col = tint(BEAK_COL, BEAK_CREASE, 0.38)
            row.append(vertex(V((px, y, pz)), col, "Body", "beak"))
        u_rows.append(row)
    rings(u_rows, closed=True)

    # Lower beak: cute rounded semicircular chin cup tucked neatly beneath upper beak
    # Pivoted on Beak.Lower bone so Swablu can chirp in Attack / Skill / Buff!
    lower_stations = [
        (-52.5, 81.5, 99.0, 17.5),
        (-58.5, 82.0, 99.0, 16.8),
        (-65.0, 83.8, 98.4, 14.5),
        (-70.5, 87.2, 97.4, 10.6),
        (-74.2, 91.2, 96.4, 6.0),
        (-76.0, 94.2, 95.8, 1.8),
    ]
    l_rows = []
    for y, zb, zt, hw in lower_stations:
        row = []
        for k in range(n_arc):
            u = k / n_arc
            if u <= 0.5:
                # Flat-ish top rim nestled under upper beak
                s = u * 2.0  # 0 (+X) -> 1 (-X)
                px = hw * (1.0 - 2.0 * s)
                center_w = 1.0 - abs(1.0 - 2.0 * s)
                pz = zt - 1.2 * center_w
                col = tint(BEAK_COL, BEAK_CREASE, 0.52)
            else:
                # Rounded U chin from -X around bottom to +X
                ang = pi + (u - 0.5) * 2.0 * pi  # pi (-X) -> 3pi/2 (bottom) -> 2pi (+X)
                px = hw * cos(ang)
                pz = zt + (zt - zb) * sin(ang)
                col = tint(BEAK_COL, BEAK_CREASE, 0.08)
            row.append(vertex(V((px, y, pz)), col, "Beak.Lower", "beak"))
        l_rows.append(row)
    rings(l_rows, closed=True)


def build_eyes():
    """Glossy black vertical-oval eyes with crisp symmetric white catchlights + hidden blink lids."""
    for side, suf in ((-1, "R"), (1, "L")):
        # Position hugging the curved front-side face contour
        pos = V((side * 28.2, -46.8, 115.5))
        # Outward yaw so eye sits flush against the rounded egg head
        frame = rot_xyz(-4.0, 0.0, side * 26.0)

        # Main glossy black eye oval (slightly subtle cool sheen on lower rim)
        def eye_col(q, _p):
            # q.y < 0 is outward face toward viewer; q.z < 0 is lower half
            rim_sheen = max(0.0, -q.z - 0.45) * 0.45 if q.y < -0.2 else 0.0
            return tint(EYE_BLACK, EYE_SHEEN, rim_sheen)

        orb(pos, (5.8, 4.1, 9.4), eye_col, "Body", n=20, m=12, frame=frame, ao_tag="eye")

        # Crisp white specular catchlight on upper-inner quadrant (facing slightly toward beak & top)
        # Local coordinates: -side*1.2 shifts toward nose/beak symmetrically on both eyes!
        hl_local = V((-side * 1.15, -3.55, 3.25))
        orb(
            pos + frame @ hl_local,
            (2.25, 1.05, 2.75),
            EYE_WHITE,
            "Body",
            n=14,
            m=8,
            frame=frame,
            ao_tag="eye",
        )

        # Matching sky-blue curved eyelid parked slightly recessed inside the head,
        # slides forward along local -Y during blink keyframes to cover the eye cleanly.
        lid_pos = pos + frame @ V((0.0, 3.6, 0.0))
        orb(
            lid_pos,
            (6.5, 4.5, 10.1),
            lambda _q, p: body_color(p),
            f"Lid.{suf}",
            n=16,
            m=10,
            frame=frame,
            ao_tag="body",
        )


def build_crest():
    """Two graceful, sculpted, ribbon-like curved blue head feathers sweeping up, out, and back."""
    for side, suf in ((-1, "R"), (1, "L")):
        b0 = f"Crest.{suf}.0"
        b1 = f"Crest.{suf}.1"
        ctrl = [
            (side * 3.0, -13.5, 154.0),
            (side * 8.5, -8.5, 173.5),
            (side * 22.0, 4.0, 194.0),
            (side * 42.5, 20.5, 209.5),
            (side * 59.5, 33.5, 215.8),
            (side * 68.5, 40.5, 217.5),
        ]
        path = catmull_rom(ctrl, 6)
        # Sculpted flattened-blade widths & thicknesses along normalized arc length t
        w_keys = [5.8, 9.0, 12.6, 13.0, 10.4, 6.0, 1.0]
        h_keys = [5.2, 6.8, 7.2, 6.2, 4.4, 2.4, 0.6]

        def sample_list(arr, t):
            x = t * (len(arr) - 1)
            k = min(len(arr) - 2, int(x))
            return arr[k] + (x - k) * (arr[k + 1] - arr[k])

        n_sec = 14
        rows = []
        # Reference normal keeps blade broad face angled smoothly outward/upward
        ref_n = V((0.0, 0.65, -0.76)).normalized()
        for j, pt in enumerate(path):
            t = j / (len(path) - 1)
            tang = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            # Broad axis lies in the sweep plane (roughly front-to-back & slightly tilted)
            u_ax, v_ax, _ = basis(tang, ref_n)
            ref_n = v_ax
            bw = sample_list(w_keys, t) * 0.5
            bt = sample_list(h_keys, t) * 0.5
            # Smooth 2-bone blend from base -> tip
            w1 = max(0.0, min(1.0, (t - 0.25) / 0.55))
            w1 = w1 * w1 * (3.0 - 2.0 * w1)
            weights = {b0: 1.0 - w1, b1: w1}
            col = tint(CREST_BASE, CREST_TIP, t ** 0.85)
            row = []
            for k in range(n_sec):
                a = tau * k / n_sec
                # Subtle diamond-almond blade section (plump center, softly pinched leading/trailing edges)
                ca, sa = cos(a), sin(a)
                off = u_ax * (bw * ca) + v_ax * (bt * sa * (0.85 + 0.15 * abs(sa)))
                row.append(vertex(pt + off, col, weights, "body"))
            rows.append(row)
        rings(rows, closed=True)


def build_tail():
    """Three plump tear-drop rounded tail feathers fanning visibly outward from the lower back rump.

    Note: In right-handed Z rotation, rotating +Y by +yaw points toward -X, and -yaw points toward +X!
    """
    feathers = [
        # (yaw_deg, pitch_deg, roll_deg, length, max_w, max_t, root_offset)
        (0.0, -30.0, 0.0, 74.0, 25.0, 11.0, (0.0, 51.5, 56.0)),
        (30.0, -35.0, -10.0, 64.0, 20.5, 9.5, (-5.5, 50.0, 54.0)),
        (-30.0, -35.0, 10.0, 64.0, 20.5, 9.5, (5.5, 50.0, 54.0)),
    ]
    # Teardrop feather width and thickness curves
    w_prof = [0.36, 0.62, 0.86, 1.00, 0.96, 0.78, 0.48, 0.14]
    t_prof = [0.85, 0.95, 1.00, 0.92, 0.80, 0.62, 0.38, 0.12]
    n_sec = 16

    for yaw, pitch, roll, length, max_w, max_t, root_off in feathers:
        root = V(root_off)
        # Local +Y points along the feather backward from the rump
        frame = rot_xyz(pitch, roll, yaw)
        rows = []
        n_st = len(w_prof)
        for j in range(n_st):
            u = j / (n_st - 1)
            # Slight downward droop near the rounded tip
            dy = length * u
            dz = -3.2 * (u * u)
            hw = 0.5 * max_w * w_prof[j]
            ht = 0.5 * max_t * t_prof[j]
            col = tint(SKY_LOW, CREST_TIP, 0.35 + 0.35 * u)
            row = []
            for k in range(n_sec):
                a = tau * k / n_sec
                local = V((hw * cos(a), dy, dz + ht * sin(a)))
                row.append(vertex(root + frame @ local, col, "Tail", "body"))
            rows.append(row)
        rings(rows, closed=True)


def build_cloud_wing_mesh():
    """Sculpt ONE continuous, pillowy, watertight cumulus cloud wing (+X side) via Voxel Remesh + Smooth + Decimate.

    Returns (verts_list, faces_list) in modeling units so we can mirror cleanly for both sides!
    """
    # Plush, bold cumulus puff domes matching all 5 reference views:
    # (cx, cy, cz, rx, ry, rz) on +X wing (root X=55 -> tip X=174; gentle +12° rise & modest rearward sweep)
    puffs = [
        # Inner core spine (ensures 100% solid watertight union)
        (72.0, 6.0, 93.0, 24.5, 24.5, 22.5),
        (104.0, 16.0, 102.0, 26.5, 25.5, 24.0),
        (134.0, 28.0, 113.0, 26.0, 24.5, 23.0),
        # Shoulder / inner row (X ~ 63..74)
        (64.0, -10.0, 98.0, 19.0, 18.0, 18.0),
        (69.0, 8.0, 110.0, 20.5, 20.0, 19.0),
        (68.0, 3.0, 77.0, 21.5, 21.0, 19.5),
        (73.0, 24.0, 94.0, 20.0, 19.5, 18.5),
        # Inner-mid cumulus domes (X ~ 94..105)
        (95.0, -12.0, 100.0, 23.0, 21.5, 21.0),
        (98.0, 12.0, 119.0, 24.5, 23.5, 22.5),
        (97.0, 9.0, 78.5, 24.0, 22.5, 21.5),
        (103.0, 33.0, 103.0, 23.5, 22.5, 21.5),
        # Outer-mid cumulus domes (X ~ 124..136)
        (126.0, 0.0, 109.0, 23.5, 22.0, 21.5),
        (128.0, 22.0, 128.0, 26.0, 24.5, 23.5),
        (126.0, 20.0, 89.5, 23.5, 22.5, 21.5),
        (133.0, 44.0, 113.0, 24.0, 22.5, 21.5),
        # Grand outer wingtip domes (X ~ 146..174, top Z ~ 153 < head top 159!)
        (153.0, 36.0, 129.0, 25.0, 24.5, 24.0),
        (146.0, 16.0, 117.0, 21.5, 20.5, 20.5),
        (146.0, 34.0, 103.0, 21.5, 21.0, 20.0),
        (152.0, 50.0, 121.0, 20.5, 20.5, 19.5),
    ]

    bm = bmesh.new()
    for cx, cy, cz, rx, ry, rz in puffs:
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1.0, matrix=mat)
    tmp_mesh = bpy.data.meshes.new("_CloudWingTmp")
    bm.to_mesh(tmp_mesh)
    bm.free()

    tmp_obj = bpy.data.objects.new("_CloudWingTmp", tmp_mesh)
    bpy.context.collection.objects.link(tmp_obj)
    bpy.context.view_layer.objects.active = tmp_obj
    tmp_obj.select_set(True)

    # 1. Voxel Remesh into one watertight seamless cumulus shell
    rm = tmp_obj.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 2.5
    rm.use_smooth_shade = True

    # 2. Gentle smooth rounds the puff seams into velvety pillowy creases
    sm = tmp_obj.modifiers.new("Smooth", "SMOOTH")
    sm.factor = 0.52
    sm.iterations = 7

    # 3. Clean decimate for crisp silhouette & lean WebGL triangle budget (~2,800 tris per wing)
    dc = tmp_obj.modifiers.new("Decimate", "DECIMATE")
    dc.decimate_type = "COLLAPSE"
    dc.ratio = 0.14

    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(deps)
    eval_mesh = eval_obj.to_mesh()

    # Recalc normals cleanly via bmesh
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


def append_wings():
    """Attach both sculpted cumulus cloud wings with smooth 2-bone wing-flex weights."""
    w_verts, w_faces = build_cloud_wing_mesh()
    for side, suf in ((-1, "R"), (1, "L")):
        b0 = f"Wing.{suf}.0"
        b1 = f"Wing.{suf}.1"
        base_idx = len(P)
        for vx, vy, vz in w_verts:
            pt = V((side * vx, vy, vz))
            # Smooth wing flex blend from shoulder (x=55) to wingtip (x=175)
            u = max(0.0, min(1.0, (vx - 62.0) / 96.0))
            w1 = max(0.0, min(1.0, (u - 0.25) / 0.55))
            w1 = w1 * w1 * (3.0 - 2.0 * w1)
            weights = {b0: 1.0 - w1, b1: w1}
            # Very subtle warm-cool tint lift toward top-tip of cloud so it never looks flat
            col = tint("eef2f9", CLOUD_WHITE, max(0.0, min(1.0, (vz - 75.0) / 70.0)))
            vertex(pt, col, weights, "cloud")
        for poly in w_faces:
            if side > 0:
                F.append(tuple(base_idx + idx for idx in poly))
            else:
                F.append(tuple(base_idx + idx for idx in reversed(poly)))


def bake_contact_ao(mesh):
    """Bake soft short-range contact AO into linear vertex colors using Blender's BVHTree."""
    rgb = np.array(COLORS, dtype=np.float32)
    mesh.calc_loop_triangles()
    coords = [v.co.copy() for v in mesh.vertices]
    tris = [tri.vertices[:] for tri in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(coords, tris, all_triangles=True)

    # 48 evenly distributed Fibonacci sphere ray directions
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
        amount = min(0.85, occ * 3.6 / samples)
        if tag == "cloud":
            # Airy cool sky-lavender shadow in cloud dimples (never muddy grey!)
            rgb[v.index] *= np.array(
                [1.0 - 0.16 * amount, 1.0 - 0.12 * amount, 1.0 - 0.04 * amount], dtype=np.float32
            )
        elif tag == "beak":
            rgb[v.index] *= np.array(
                [1.0 - 0.20 * amount, 1.0 - 0.17 * amount, 1.0 - 0.10 * amount], dtype=np.float32
            )
        elif tag == "foot":
            rgb[v.index] *= np.array(
                [1.0 - 0.22 * amount, 1.0 - 0.19 * amount, 1.0 - 0.11 * amount], dtype=np.float32
            )
        else:
            # Rich sky-cobalt shadow tint under wings, beak, tail, and thighs
            rgb[v.index] *= np.array(
                [1.0 - 0.28 * amount, 1.0 - 0.20 * amount, 1.0 - 0.09 * amount], dtype=np.float32
            )

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def build_skeleton():
    """Define Swablu's anatomical rig: Root -> Body + planted Feet, 2-bone Wings & Crest, Tail, Beak, Lids."""
    bone("Root", None, (0.0, 0.0, 0.0), 22.0)
    bone("Body", "Root", BODY_PIVOT, 24.0)
    bone("Beak.Lower", "Body", (0.0, -56.0, 97.5), 12.0)
    bone("Tail", "Body", (0.0, 54.0, 52.0), 18.0)
    for side, suf in ((-1, "R"), (1, "L")):
        bone(f"Foot.{suf}", "Root", (side * 23.5, 5.0, 18.5), 12.0)
        bone(f"Wing.{suf}.0", "Body", (side * 54.0, 6.0, 95.0), 18.0)
        bone(f"Wing.{suf}.1", f"Wing.{suf}.0", (side * 108.0, 24.0, 110.0), 18.0)
        bone(f"Crest.{suf}.0", "Body", (side * 3.5, -13.0, 155.0), 14.0)
        bone(f"Crest.{suf}.1", f"Crest.{suf}.0", (side * 26.0, 7.0, 196.0), 14.0)
        bone(f"Lid.{suf}", "Body", (side * 28.2, -46.8, 115.5), 10.0)


def rig_model():
    P.clear()
    F.clear()
    COLORS.clear()
    WEIGHTS.clear()
    AO_GROUP.clear()
    BONES.clear()

    build_skeleton()
    build_body()
    build_feet()
    build_beak()
    build_eyes()
    build_crest()
    build_tail()
    append_wings()

    arm = create_armature("Swablu", BONES)
    mesh = bpy.data.meshes.new("SwabluCloudBird")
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

    mat = bpy.data.materials.new("SwabluGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.42
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    paint.location = (-460, 200)
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("Swablu", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")

    obj.parent = arm
    obj.modifiers.new("SwabluRig", "ARMATURE").object = arm
    print(f"[Swablu] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
    return arm, obj


CLIPS = {
    "Idle": 90,
    "Summon": 18,
    "Attack": 18,
    "Skill": 32,
    "Buff": 18,
    "Hit": 12,
    "Death": 22,
}


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def beat(t, peak, span):
    return ease(1.0 - abs(t - peak) / span)


def choreography(clip, t):
    """Planted-foot cheerful Idle + airy flapping aerial Attack/Skill/Summon/Buff/Hit/Death."""
    pose = {}

    def key(name, rot=(0.0, 0.0, 0.0), offset=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
        pose[name] = (rot, offset, scale)

    phase = tau * t
    idle = clip == "Idle"
    wave = phase * (2.0 if idle else 1.0)
    breathe = 0.5 * (1.0 - cos(wave)) if idle else 0.0

    # Motion channels
    root_rot = [0.0, 0.0, 0.0]
    root_off = [0.0, 0.0, 0.0]
    root_scale = 1.0
    body_pitch = 0.0
    body_roll = 0.0
    body_yaw = 0.0
    body_bob = 0.0
    body_drift = 0.0
    squash = -0.022 * breathe
    wing_flap = 7.5 * sin(wave) if idle else 0.0
    wing_sweep = 4.0 * cos(wave) if idle else 0.0
    wing_tip = 9.0 * sin(wave - 0.55) if idle else 0.0
    crest_sway = 5.5 * sin(wave - 0.35) if idle else 0.0
    tail_wag = 6.0 * sin(wave + 0.4) if idle else 0.0
    chirp = 0.0
    foot_tuck = 0.0
    blink_l = beat(t, 0.30, 0.036) + beat(t, 0.86, 0.032) if idle else 0.0
    blink_r = blink_l

    if idle:
        body_bob = 2.6 * sin(wave)
        body_pitch = 2.2 * sin(wave)
        body_roll = 2.4 * sin(phase)
        body_yaw = 6.5 * sin(phase)
    elif clip == "Summon":
        fall = 1.0 - ease(t / 0.62)
        land = beat(t, 0.64, 0.20)
        rebound = beat(t, 0.84, 0.16)
        root_scale = 0.25 + 0.75 * ease(t / 0.50)
        root_rot[2] = -36.0 * fall
        root_off[2] = 74.0 * fall + 5.0 * rebound
        squash = 0.13 * land - 0.04 * rebound
        body_pitch = -10.0 * fall + 6.0 * land
        wing_flap = 26.0 * sin(phase * 2.5) * fall + 20.0 * land - 8.0 * rebound
        wing_tip = 20.0 * sin(phase * 2.5 - 0.6) * fall + 15.0 * land
        crest_sway = -14.0 * fall + 12.0 * land
        tail_wag = 14.0 * land
        chirp = 14.0 * rebound
        foot_tuck = fall
        blink_l = blink_r = land
    elif clip == "Attack":
        wind = beat(t, 0.18, 0.18)
        dart = beat(t, 0.48, 0.26)
        recover = beat(t, 0.78, 0.22)
        root_off[2] = 36.0 * dart + 8.0 * recover
        body_drift = 14.0 * wind - 28.0 * dart
        body_pitch = -10.0 * wind + 16.0 * dart - 4.0 * recover
        body_yaw = 8.0 * wind - 6.0 * dart
        squash = 0.08 * wind - 0.05 * dart + 0.06 * recover
        wing_flap = -18.0 * wind + 34.0 * sin(phase * 3.0) * dart - 10.0 * recover
        wing_sweep = -14.0 * wind + 22.0 * dart
        wing_tip = 24.0 * dart
        crest_sway = -14.0 * wind + 18.0 * dart
        tail_wag = -12.0 * wind + 16.0 * dart
        chirp = 20.0 * dart
        foot_tuck = dart
    elif clip == "Skill":
        lift = beat(t, 0.50, 0.45)
        spin = ease((t - 0.10) / 0.76)
        root_rot[2] = 360.0 * spin
        root_off[2] = 54.0 * lift
        body_pitch = -12.0 * lift
        body_roll = 10.0 * sin(phase * 2.0) * lift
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
        body_pitch = -8.0 * hop
        wing_flap = 28.0 * sin(phase * 2.0) * hop
        wing_tip = 18.0 * hop
        crest_sway = 12.0 * hop
        tail_wag = 20.0 * sin(phase * 2.0) * hop
        chirp = 16.0 * hop
        foot_tuck = 0.7 * hop
        blink_l = beat(t, 0.48, 0.22)  # cute wink!
    elif clip == "Hit":
        shock = beat(t, 0.28, 0.28)
        rebound = beat(t, 0.68, 0.30)
        root_off[2] = 18.0 * shock + 4.0 * rebound
        body_drift = 20.0 * shock
        body_pitch = -16.0 * shock + 5.0 * rebound
        body_roll = 10.0 * shock - 4.0 * rebound
        body_yaw = 10.0 * shock
        squash = 0.14 * shock - 0.04 * rebound
        wing_flap = -26.0 * shock + 12.0 * rebound
        wing_sweep = -16.0 * shock
        crest_sway = -20.0 * shock + 8.0 * rebound
        tail_wag = -16.0 * shock
        chirp = 18.0 * shock
        foot_tuck = shock
        blink_l = blink_r = beat(t, 0.32, 0.36)
    elif clip == "Death":
        shock = beat(t, 0.16, 0.16)
        drop = ease((t - 0.18) / 0.82)
        root_scale = max(0.002, 1.0 - 0.998 * ease((t - 0.36) / 0.64))
        root_rot[2] = -58.0 * drop
        root_rot[1] = 36.0 * drop
        root_off[2] = 28.0 * shock + 14.0 * sin(pi * drop)
        body_pitch = -14.0 * shock + 26.0 * drop
        wing_flap = -22.0 * shock - 28.0 * drop
        wing_tip = -18.0 * drop
        crest_sway = -22.0 * drop
        tail_wag = -16.0 * drop
        foot_tuck = shock + drop
        blink_l = blink_r = ease(t / 0.18)

    # Apply Root
    key("Root", tuple(root_rot), tuple(root_off), (root_scale, root_scale, root_scale))

    # Apply Body (squash anchored near feet so feet stay planted in Idle)
    key(
        "Body",
        (body_pitch, body_roll, body_yaw),
        (0.0, body_drift, body_bob - 24.0 * squash),
        (1.0 + 0.32 * squash, 1.0 + 0.32 * squash, 1.0 - squash),
    )

    # Feet stay firmly planted in Idle (foot_tuck == 0) and tuck smoothly when airborne!
    for side, suf in ((-1, "R"), (1, "L")):
        key(
            f"Foot.{suf}",
            (28.0 * foot_tuck, 0.0, 0.0),
            (0.0, 3.0 * foot_tuck, 8.0 * foot_tuck),
        )

    # Wings (inner + outer flex for plush billowing cloud motion)
    for side, suf in ((-1, "R"), (1, "L")):
        key(f"Wing.{suf}.0", (-3.0 * wing_flap / 20.0, side * wing_flap, -side * wing_sweep))
        key(f"Wing.{suf}.1", (0.0, side * wing_tip, -side * 0.45 * wing_sweep))

    # Head feathers (springy two-stage follow-through)
    for side, suf in ((-1, "R"), (1, "L")):
        key(f"Crest.{suf}.0", (crest_sway * 0.7, side * crest_sway * 0.4, 0.0))
        key(f"Crest.{suf}.1", (crest_sway * 1.1, side * crest_sway * 0.65, 0.0))

    # Tail & Beak
    key("Tail", (tail_wag, 0.0, 3.0 * sin(phase) if idle else 0.0))
    key("Beak.Lower", (-chirp, 0.0, 0.0))

    # Eyelid blink slides along the eye's local outward normal (-Y rotated by ±26° Z)
    for side, suf, b_val in ((-1, "R", blink_r), (1, "L", blink_l)):
        shut = ease(b_val / 0.55) if b_val < 0.55 else 1.0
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


def main(stem="swablu", source_name="Swablu"):
    reset_scene()
    arm, obj = rig_model()
    actions(arm)
    sc = bpy.context.scene
    sc.frame_end = CLIPS["Idle"] + 1
    sc.frame_set(1)

    glb_path = Path(OUT_DIR) / f"{stem}.glb"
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
    print(f"[Swablu] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")

    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        sc.view_settings.view_transform = "Standard"
        bpy.context.preferences.filepaths.save_version = 0
        blend_path = dest / f"{source_name}.blend"
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)
        print(f"[Swablu] Saved editable source: {blend_path}")


if __name__ == "__main__":
    main()
