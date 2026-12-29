"""Build Rowlet (Candy Faction — Hướng C Soft Cel + Ink) for Card War.

Run with Blender 5.3:
    blender -b --factory-startup --python build_rowlet.py [-- output_dir]

Modeling coordinates (1 unit = 1 pixel on the 5-view reference):
  +Z = up (Z = 0 is flat sole of both feet; display plinth stays out of GLB)
  -Y = front (beak faces -Y -> maps to +Z in Godot with export_yup=True)
  +X = character's left (viewer's right in front view)
"""

import itertools
import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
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

# Size L (modelScaleLevel=15 -> scale ~1.467): H=244*0.00415=1.01m, W=212*0.00415=0.88m
UNIT = 0.00415

# Color palette (sRGB hex, sampled from 5-view reference)
TAN_TOP = "e3c29c"
TAN_MID = "d6af86"
TAN_LOW = "c5996e"
BELLY_WHITE = "f4f2ec"
MASK_WHITE = "f8f6f2"
BEAK_TOP = "f4f2ed"
BEAK_BOT = "de8240"
BEAK_SHADOW = "b5612c"
LEAF_BRIGHT = "67c69d"
LEAF_MID = "51b38a"
LEAF_DARK = "3b8f6d"
FOOT_ORANGE = "dc7e3f"
EYE_DARK = "2b1f19"
EYE_SHEEN = "574337"
EYE_WHITE = "ffffff"

P, F, COLORS, WEIGHTS, AO_GROUP = [], [], [], [], []
BONES = []
CACHE = {}

BODY_PIVOT = V((0.0, 4.0, 126.0))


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


# Shared outer body contour (z, rx, y_front, y_back) measured from Front & Side grids
BODY_PROFILE = [
    (16.0, 0.0, 4.0, 4.0),
    (19.0, 32.0, -24.0, 34.0),
    (30.0, 56.0, -48.0, 58.0),
    (48.0, 76.0, -68.0, 76.0),
    (74.0, 90.0, -82.0, 88.0),
    (110.0, 97.5, -88.0, 93.0),
    (148.0, 97.0, -87.0, 91.0),
    (182.0, 89.5, -79.5, 83.5),
    (210.0, 73.5, -64.5, 68.5),
    (229.0, 49.0, -42.0, 47.0),
    (240.0, 24.0, -18.5, 24.5),
    (244.0, 0.0, 3.0, 3.0),
]


def body_surface_point(z, angle):
    rx, yf, yb = interp_curve(BODY_PROFILE, z)
    rx = max(0.5, rx)
    yc = 0.5 * (yf + yb)
    ry = max(0.5, 0.5 * (yb - yf))
    return V((rx * cos(angle), yc + ry * sin(angle), z))


def tan_grad(z):
    t = max(0.0, min(1.0, (z - 55.0) / 185.0))
    if t < 0.5:
        return tint(TAN_LOW, TAN_MID, t * 2.0)
    return tint(TAN_MID, TAN_TOP, (t - 0.5) * 2.0)


def build_body():
    """Smooth plump white underbody + sculpted tan upper feather coat with wavy scalloped lower hem."""
    # 1. Inner white lower belly bowl (only up to Z=125 so it NEVER pokes through the tan crown!)
    n_seg = 64
    n_rings = 22
    rows = []
    z_min, z_max = BODY_PROFILE[0][0], BODY_PROFILE[-1][0]
    z_belly_top = 128.0
    for j in range(1, n_rings):
        u = j / n_rings
        s = 0.5 * (1.0 - cos(pi * u))
        z = z_min + (z_belly_top - z_min) * s
        row = []
        for k in range(n_seg):
            a = tau * k / n_seg
            pt = body_surface_point(z, a)
            inset = 0.94 if z > 86.0 else 1.0
            pt = V((pt.x * inset, pt.y * inset, pt.z))
            row.append(vertex(pt, BELLY_WHITE, "Body", "white"))
        rows.append(row)
    rings(rows, closed=False)

    v_bot = vertex(V((0.0, 4.0, z_min)), BELLY_WHITE, "Body", "white")
    for k in range(n_seg):
        F.append((v_bot, rows[0][k], rows[0][k - 1]))
    v_top = vertex(V((0.0, 3.0, z_belly_top)), BELLY_WHITE, "Body", "white")
    for k in range(n_seg):
        F.append((v_top, rows[-1][k - 1], rows[-1][k]))

    # 2. Outer tan plumage hood/coat covering head, chest, sides, and back down to scalloped feather hem!
    # Angle convention: a = -pi/2 is front (-Y), a = +pi/2 is back (+Y), a = 0/+pi are sides (+X/-X)
    def hem_z(a):
        # Front chest hem dips gently under bowtie (~76), sides & back dip lower (~64) with crisp feather scallops!
        front_w = max(0.0, -sin(a)) ** 1.5
        base = 63.0 + 18.0 * front_w
        # 10 cute downward-pointed feather scallops around the circumference
        scallop = 7.5 * abs(sin(5.0 * a + pi * 0.5))
        return base + scallop

    n_coat_seg = 80
    n_coat_rings = 24
    c_rows = []
    # Tuck bottom edge smoothly inward by 3.5 units to give real sculpted plumage thickness!
    thick_profile = [
        (-0.02, -3.5),  # tucked inside white belly
        (0.00, 0.8),    # rounded lip of scallop hem
        (0.03, 2.2),    # plush outer feather coat
    ]
    for frac, rad_off in thick_profile:
        row = []
        for k in range(n_coat_seg):
            a = tau * k / n_coat_seg
            hz = hem_z(a) + frac * 120.0
            base_pt = body_surface_point(hz, a)
            nrm = V((cos(a), sin(a), 0.0)).normalized()
            pt = base_pt + nrm * rad_off
            row.append(vertex(pt, tan_grad(hz), "Body", "body"))
        c_rows.append(row)

    for j in range(1, n_coat_rings):
        u = j / n_coat_rings
        row = []
        for k in range(n_coat_seg):
            a = tau * k / n_coat_seg
            hz = hem_z(a) + 3.6
            # Blend smoothly from scalloped hem to crown pole z_max
            s = 1.0 - cos(0.5 * pi * u)
            z = hz + (z_max - hz) * s
            base_pt = body_surface_point(z, a)
            rad_off = 2.2 * (1.0 - 0.65 * s)
            nrm = V((cos(a), sin(a), 0.15 * s)).normalized()
            pt = base_pt + nrm * rad_off
            row.append(vertex(pt, tan_grad(z), "Body", "body"))
        c_rows.append(row)

    rings(c_rows, closed=False)
    v_crown = vertex(V((0.0, 3.0, z_max + 0.15)), TAN_TOP, "Body", "body")
    for k in range(n_coat_seg):
        F.append((v_crown, c_rows[-1][k - 1], c_rows[-1][k]))


def build_facial_disc():
    """Rowlet's iconic white heart/infinity-shaped owl facial mask hugging the front face."""
    # Two large overlapping creamy-white circular discs (centered at X=±36, Z=154, R=47)
    # projected cleanly onto the curved front body surface with plush 4.5-unit rounded pillow thickness!
    n_u = 72
    outline_2d = []
    # Trace the exact outer perimeter of the union of two circles (cx=±34.5, cz=154, r=47.5)
    # Circle intersections are at x=0, z = 154 ± sqrt(47.5^2 - 34.5^2) = 154 ± 32.6 -> z=186.6 & z=121.4
    ang_span = atan2(32.6, 34.5)  # ~0.757 rad
    # Right lobe (+X) from bottom cleft (-pi + ang_span) counter-clockwise around +X to top cleft (pi - ang_span)
    half_n = n_u // 2
    for i in range(half_n):
        t = i / half_n
        th = (-pi + ang_span) + t * (tau - 2.0 * ang_span)
        x = 34.5 + 47.5 * cos(th)
        z = 154.0 + 47.5 * sin(th)
        outline_2d.append((x, z))
    # Left lobe (-X) from top cleft (+ang_span) counter-clockwise around -X to bottom cleft (tau - ang_span)
    for i in range(half_n):
        t = i / half_n
        th = ang_span + t * (tau - 2.0 * ang_span)
        x = -34.5 + 47.5 * cos(th)
        z = 154.0 + 47.5 * sin(th)
        outline_2d.append((x, z))

    def project_onto_front(x, z, extrude):
        rx, yf, yb = interp_curve(BODY_PROFILE, max(30.0, min(238.0, z)))
        yc = 0.5 * (yf + yb)
        ry = max(10.0, 0.5 * (yb - yf))
        nx = max(-0.94, min(0.94, x / max(10.0, rx + 2.2)))
        sy = -sqrt(max(0.05, 1.0 - nx * nx))
        py = yc + (ry + 2.2) * sy
        nrm = V((nx * 0.85, sy, (z - 140.0) / 260.0)).normalized()
        return V((x, py, z)) + nrm * extrude

    # Build concentric rings from embedded back rim -> plump rounded white face cushion -> center
    cx_m, cz_m = 0.0, 154.0
    levels = [
        (1.00, -2.5),
        (1.01, 1.5),
        (0.96, 4.2),
        (0.84, 5.2),
        (0.62, 5.4),
        (0.32, 4.8),
    ]
    m_rows = []
    for scl, ext in levels:
        row = []
        for ox, oz in outline_2d:
            px = cx_m + (ox - cx_m) * scl
            pz = cz_m + (oz - cz_m) * scl
            pt = project_onto_front(px, pz, ext)
            row.append(vertex(pt, MASK_WHITE, "Body", "white"))
        m_rows.append(row)
    rings(m_rows, closed=False)
    v_center = vertex(project_onto_front(0.0, 154.0, 4.4), MASK_WHITE, "Body", "white")
    for k in range(len(outline_2d)):
        F.append((v_center, m_rows[-1][k - 1], m_rows[-1][k]))


def build_beak():
    """Rowlet's signature tall creamy-white upper beak shield + cute orange lower chin beak."""
    # Upper beak (bright creamy-white vertical oval dome curving smoothly down to rounded point)
    # Station: (y, z_bot_edge, z_bot_mid, z_top, half_w)
    upper_stations = [
        (-74.0, 150.0, 146.0, 193.0, 19.5),
        (-84.0, 150.5, 145.0, 190.5, 19.2),
        (-92.0, 151.0, 144.5, 184.5, 16.5),
        (-98.5, 151.5, 145.0, 176.0, 12.2),
        (-103.0, 152.0, 146.8, 166.5, 7.0),
        (-105.0, 152.5, 150.0, 158.0, 2.2),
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
                pz = zbe + (zt - zbe) * (sin(ang) ** 0.85)
                col = BEAK_TOP
            else:
                s = (u - 0.5) * 2.0
                px = hw * (2.0 * s - 1.0)
                cw = 1.0 - abs(2.0 * s - 1.0)
                pz = zbe + (zbm - zbe) * (cw ** 1.1)
                col = tint(BEAK_TOP, "d8d4cc", 0.35)
            row.append(vertex(V((px, y, pz)), col, "Body", "white"))
        u_rows.append(row)
    rings(u_rows, closed=True)

    # Lower beak (tangerine-orange rounded cup nestled below upper beak, pivoted on Beak.Lower!)
    lower_stations = [
        (-76.0, 127.0, 151.0, 16.8),
        (-85.0, 127.5, 150.8, 16.2),
        (-92.0, 130.5, 149.5, 13.4),
        (-97.0, 135.5, 148.0, 9.2),
        (-100.2, 141.0, 146.8, 4.4),
        (-101.5, 144.2, 146.2, 1.4),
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
                pz = zt - 1.5 * cw
                col = BEAK_SHADOW
            else:
                ang = pi + (u - 0.5) * 2.0 * pi
                px = hw * cos(ang)
                pz = zt + (zt - zb) * sin(ang)
                col = BEAK_BOT
            row.append(vertex(V((px, y, pz)), col, "Beak.Lower", "body"))
        l_rows.append(row)
    rings(l_rows, closed=True)


def build_eyes():
    """Big bold dark-chocolate owl eyes with crisp white vertical-oval highlight + white blink lids."""
    for side, suf in ((-1, "R"), (1, "L")):
        pos = V((side * 42.5, -79.5, 154.5))
        frame = rot_xyz(-4.0, 0.0, side * 26.0)

        def eye_col(q, _p):
            rim = max(0.0, -q.z - 0.45) * 0.45 if q.y < -0.2 else 0.0
            return tint(EYE_DARK, EYE_SHEEN, rim)

        orb(pos, (13.4, 5.4, 21.4), eye_col, "Body", n=22, m=12, frame=frame, ao_tag="eye")
        # Big signature white highlight oval right in upper-inner face of each eye!
        hl_off = V((-side * 1.4, -4.85, 2.4))
        orb(pos + frame @ hl_off, (4.6, 1.35, 7.6), EYE_WHITE, "Body", n=14, m=8, frame=frame, ao_tag="eye")

        # Hidden white facial-disc eyelid slides out cleanly on blinks
        lid_pos = pos + frame @ V((0.0, 5.4, 0.0))
        orb(lid_pos, (14.4, 5.8, 22.4), MASK_WHITE, f"Lid.{suf}", n=16, m=10, frame=frame, ao_tag="white")


def build_bowtie():
    """Rowlet's signature mint-green two-leaf bowtie resting on the upper chest."""
    # Center knot
    orb(V((0.0, -87.0, 88.0)), (10.5, 7.5, 10.5), LEAF_DARK, "Bowtie", n=14, m=10, ao_tag="body")

    # Two symmetrical plump leaf blades curving slightly around the chest contour
    w_prof = [0.28, 0.72, 0.96, 1.00, 0.88, 0.62, 0.24]
    t_prof = [0.70, 0.92, 1.00, 0.95, 0.80, 0.56, 0.20]
    n_sec = 18
    for side in (-1, 1):
        rows = []
        n_st = len(w_prof)
        for j in range(n_st):
            u = j / (n_st - 1)
            lx = side * (6.0 + 52.0 * u)
            # Gentle curve hugging chest roundness + subtle lively upward flare
            ly = -88.0 + 14.5 * (u * u)
            lz = 88.0 + 4.5 * sin(pi * u) - 2.0 * u
            hh = 17.5 * w_prof[j]
            ht = 8.2 * t_prof[j]
            row = []
            for k in range(n_sec):
                a = tau * k / n_sec
                ca, sa = cos(a), sin(a)
                # Subtle center vein crease along front/back center (sa ~ 0)
                vein = 1.0 - 0.16 * (1.0 - abs(sa)) ** 3
                pt = V((lx, ly + ht * ca * vein, lz + hh * sa))
                col = tint(LEAF_DARK, LEAF_BRIGHT, 0.35 + 0.55 * (0.5 + 0.5 * sa))
                row.append(vertex(pt, col, "Bowtie", "body"))
            rows.append(row)
        rings(rows, closed=True)


def build_wings():
    """Sculpted folded tan owl wings blending seamlessly at the shoulder with scalloped bottom tips!"""
    for side, suf in ((-1, "R"), (1, "L")):
        jname = f"Wing.{suf}"
        n_chord = 24
        n_span = 16
        rows = []
        n_ring = n_chord * 2
        for j in range(n_span):
            u = j / (n_span - 1)  # 0 tucked smoothly inside shoulder -> 1 scalloped tips at Z=48
            row = []
            for k in range(n_ring):
                is_outer = k < n_chord
                v = (k / (n_chord - 1)) if is_outer else (1.0 - (k - n_chord) / (n_chord - 1))
                # Arch smoothly from rounded shoulder top into broad mid-flank and scalloped tips
                chord_w = 14.0 + 44.0 * sin(pi * (0.08 + 0.78 * u)) ** 0.72
                yc = 8.0 + 10.0 * u
                py = yc + (v - 0.5) * 2.0 * chord_w
                # Rounded upper arch (no flat horizontal shelf!) + 3 scalloped lobes along lower edge
                top_arch = 16.0 * (1.0 - u) * (1.0 - sin(pi * v))
                scallop_dip = 12.5 * (u ** 1.9) * abs(sin(3.0 * pi * v))
                pz = 166.0 - 108.0 * u - top_arch - scallop_dip
                rx, _, _ = interp_curve(BODY_PROFILE, max(30.0, min(230.0, pz)))
                y_norm = max(-0.88, min(0.88, (py - 4.0) / 92.0))
                flank_x = (rx + 1.4) * sqrt(max(0.12, 1.0 - 0.72 * y_norm * y_norm))
                # Smooth blend-in at shoulder (u < 0.25 tucks gently into tan body so ZERO hard top ledge!)
                shoulder_fade = min(1.0, (u / 0.30) ** 1.6)
                edge_t = sin(pi * v) ** 0.58
                tip_t = sin(pi * (0.05 + 0.90 * u)) ** 0.50
                thick = 11.0 * shoulder_fade * edge_t * tip_t
                recess = -3.2 * (1.0 - shoulder_fade)
                px = side * (flank_x + recess + (thick if is_outer else -2.0) + 4.0 * (u ** 1.6))
                if not is_outer and 0.28 < u < 0.85 and 0.20 < v < 0.80:
                    col = LEAF_MID
                else:
                    col = tan_grad(pz)
                row.append(vertex(V((px, py, pz)), col, jname, "body"))
            rows.append(row)
        rings(rows, closed=True)


def build_tail():
    """Three-leaf mint-green tail fan emerging from the lower back rump."""
    feathers = [
        (0.0, -44.0, 0.0, 58.0, 26.0, 10.5, (0.0, 72.0, 58.0)),
        (26.0, -48.0, -10.0, 50.0, 21.0, 9.0, (-12.0, 69.0, 56.0)),
        (-26.0, -48.0, 10.0, 50.0, 21.0, 9.0, (12.0, 69.0, 56.0)),
    ]
    w_prof = [0.42, 0.72, 0.95, 1.00, 0.90, 0.65, 0.22]
    t_prof = [0.85, 0.98, 1.00, 0.92, 0.75, 0.52, 0.18]
    n_sec = 16
    for yaw, pitch, roll, length, max_w, max_t, root_off in feathers:
        root = V(root_off)
        frame = rot_xyz(pitch, roll, yaw)
        rows = []
        for j in range(len(w_prof)):
            u = j / (len(w_prof) - 1)
            dy = length * u
            hw = 0.5 * max_w * w_prof[j]
            ht = 0.5 * max_t * t_prof[j]
            col = tint(LEAF_DARK, LEAF_BRIGHT, 0.35 + 0.45 * u)
            row = []
            for k in range(n_sec):
                a = tau * k / n_sec
                local = V((hw * cos(a), dy, ht * sin(a)))
                row.append(vertex(root + frame @ local, col, "Tail", "body"))
            rows.append(row)
        rings(rows, closed=True)


def build_feet():
    """Chubby orange owl feet with two splayed front toes + short rear toe, dead-flat sole at Z = 0."""
    for side, suf in ((-1, "R"), (1, "L")):
        jname = f"Foot.{suf}"
        cx, cy = side * 32.0, 2.0
        # Short stout ankle joint tucked right under white belly
        leg_prof = [
            (20.0, 10.2),
            (13.0, 9.2),
            (8.0, 9.8),
            (4.0, 10.4),
            (0.0, 9.0),
        ]
        n_l = 16
        l_rows = []
        for lz, lr in leg_prof:
            row = []
            for k in range(n_l):
                a = tau * k / n_l
                row.append(vertex(V((cx + lr * cos(a), cy + lr * sin(a), lz)), FOOT_ORANGE, jname, "body"))
            l_rows.append(row)
        rings(l_rows, closed=True)

        def build_toe(tip_dx, tip_dy, w_base, h_base):
            sec_angles = [0.0, 0.3, 0.7, 1.15, 1.5708, 1.99, 2.44, 2.84, pi]
            dvec = V((tip_dx, tip_dy, 0.0))
            length = dvec.length
            fwd = dvec.normalized()
            right = V((-fwd.y, fwd.x, 0.0))
            stations = [
                (0.00, 0.90, 0.94),
                (0.30, 1.00, 0.98),
                (0.62, 0.88, 0.86),
                (0.86, 0.62, 0.60),
                (1.00, 0.20, 0.22),
            ]
            t_rows = []
            origin = V((cx, cy, 0.0))
            for t, wm, hm in stations:
                center = origin + fwd * (length * t)
                w, h = w_base * wm, h_base * hm
                row = []
                for ang in sec_angles:
                    pt = center + right * (w * cos(ang)) + Z * max(0.0, h * sin(ang))
                    row.append(vertex(pt, FOOT_ORANGE, jname, "body"))
                row.append(vertex(center, FOOT_ORANGE, jname, "body"))
                t_rows.append(row)
            rings(t_rows, closed=True)

        # Two plump front owl toes + short back heel toe
        build_toe(side * 22.0, -34.0, 8.0, 12.2)
        build_toe(-side * 7.5, -36.0, 7.8, 12.0)
        build_toe(side * 2.0, 22.0, 7.2, 10.5)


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
    eps = 0.24 * UNIT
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
            rgb[v.index] *= np.array([1.0 - 0.15 * amount, 1.0 - 0.16 * amount, 1.0 - 0.12 * amount], dtype=np.float32)
        else:
            rgb[v.index] *= np.array([1.0 - 0.26 * amount, 1.0 - 0.28 * amount, 1.0 - 0.22 * amount], dtype=np.float32)

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def build_skeleton():
    bone("Root", None, (0.0, 0.0, 0.0), 24.0)
    bone("Body", "Root", BODY_PIVOT, 28.0)
    bone("Beak.Lower", "Body", (0.0, -82.0, 146.0), 12.0)
    bone("Bowtie", "Body", (0.0, -87.0, 88.0), 14.0)
    bone("Tail", "Body", (0.0, 72.0, 58.0), 16.0)
    for side, suf in ((-1, "R"), (1, "L")):
        bone(f"Foot.{suf}", "Root", (side * 32.0, 2.0, 22.0), 14.0)
        bone(f"Wing.{suf}", "Body", (side * 90.0, 6.0, 158.0), 18.0)
        bone(f"Lid.{suf}", "Body", (side * 42.5, -79.5, 154.5), 10.0)


def rig_model():
    P.clear(); F.clear(); COLORS.clear(); WEIGHTS.clear(); AO_GROUP.clear(); BONES.clear()
    build_skeleton()
    build_body()
    build_facial_disc()
    build_beak()
    build_eyes()
    build_bowtie()
    build_wings()
    build_tail()
    build_feet()

    arm = create_armature("Rowlet", BONES)
    mesh = bpy.data.meshes.new("RowletOwl")
    mesh.from_pydata([V(p) * UNIT for p in P], [], F)
    mesh.update()

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()

    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.set_sharp_from_angle(angle=radians(56))
    mesh.update()

    bake_contact_ao(mesh)

    mat = bpy.data.materials.new("RowletGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.45
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("Rowlet", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("RowletRig", "ARMATURE").object = arm
    print(f"[Rowlet] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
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
    squash = -0.024 * breathe
    wing_open = 2.5 * (0.5 + 0.5 * sin(wave)) if idle else 0.0
    bowtie_wiggle = 4.0 * sin(wave) if idle else 0.0
    tail_wag = 5.0 * sin(wave) if idle else 0.0
    hoot = 0.0
    foot_tuck = 0.0
    blink_l = beat(t, 0.28, 0.036) + beat(t, 0.84, 0.032) if idle else 0.0
    blink_r = blink_l

    if idle:
        body_bob = 2.4 * sin(wave)
        body_roll = 3.2 * sin(phase)
        body_yaw = 8.0 * sin(phase)  # cute owl head-look sway!
    elif clip == "Summon":
        fall = 1.0 - ease(t / 0.62)
        land = beat(t, 0.64, 0.20)
        rebound = beat(t, 0.84, 0.16)
        root_scale = 0.25 + 0.75 * ease(t / 0.48)
        root_rot[2] = -32.0 * fall
        root_off[2] = 76.0 * fall + 6.0 * rebound
        squash = 0.15 * land - 0.04 * rebound
        wing_open = 68.0 * fall + 28.0 * land
        hoot = 18.0 * rebound
        foot_tuck = fall
        blink_l = blink_r = land
    elif clip == "Attack":
        wind = beat(t, 0.18, 0.18)
        swoop = beat(t, 0.48, 0.26)
        recover = beat(t, 0.78, 0.22)
        root_off[2] = 42.0 * swoop + 8.0 * recover
        body_drift = 16.0 * wind - 30.0 * swoop
        body_pitch = -10.0 * wind + 18.0 * swoop - 4.0 * recover
        squash = 0.09 * wind - 0.06 * swoop + 0.07 * recover
        wing_open = 18.0 * wind + 82.0 * swoop * (0.75 + 0.25 * sin(phase * 4.0))
        bowtie_wiggle = 16.0 * swoop
        tail_wag = 18.0 * swoop
        hoot = 22.0 * swoop
        foot_tuck = swoop
    elif clip == "Skill":
        lift = beat(t, 0.50, 0.44)
        root_rot[2] = 360.0 * ease((t - 0.08) / 0.78)
        root_off[2] = 56.0 * lift
        body_pitch = -12.0 * lift
        wing_open = 78.0 * lift * (0.7 + 0.3 * sin(phase * 4.0))
        bowtie_wiggle = 20.0 * sin(phase * 4.0) * lift
        tail_wag = 18.0 * lift
        hoot = 24.0 * beat(t, 0.50, 0.28)
        foot_tuck = lift
    elif clip == "Buff":
        hop = beat(t, 0.46, 0.42)
        root_off[2] = 28.0 * hop
        root_scale = 1.0 + 0.09 * hop
        wing_open = 58.0 * hop
        bowtie_wiggle = 22.0 * sin(phase * 3.0) * hop
        hoot = 16.0 * hop
        foot_tuck = 0.6 * hop
        blink_l = beat(t, 0.48, 0.22)
    elif clip == "Hit":
        shock = beat(t, 0.28, 0.28)
        rebound = beat(t, 0.68, 0.30)
        root_off[2] = 18.0 * shock + 4.0 * rebound
        body_drift = 22.0 * shock
        body_pitch = -18.0 * shock + 5.0 * rebound
        body_roll = 12.0 * shock
        squash = 0.16 * shock - 0.04 * rebound
        wing_open = 56.0 * shock
        hoot = 20.0 * shock
        foot_tuck = shock
        blink_l = blink_r = beat(t, 0.32, 0.36)
    elif clip == "Death":
        shock = beat(t, 0.16, 0.16)
        drop = ease((t - 0.18) / 0.82)
        root_scale = max(0.002, 1.0 - 0.998 * ease((t - 0.36) / 0.64))
        root_rot[2] = -54.0 * drop
        root_rot[1] = 34.0 * drop
        root_off[2] = 26.0 * shock + 14.0 * sin(pi * drop)
        body_pitch = -14.0 * shock + 28.0 * drop
        wing_open = 48.0 * shock + 20.0 * drop
        foot_tuck = shock + drop
        blink_l = blink_r = ease(t / 0.18)

    key("Root", tuple(root_rot), tuple(root_off), (root_scale, root_scale, root_scale))
    key(
        "Body",
        (body_pitch, body_roll, body_yaw),
        (0.0, body_drift, body_bob - 26.0 * squash),
        (1.0 + 0.32 * squash, 1.0 + 0.32 * squash, 1.0 - squash),
    )
    for side, suf in ((-1, "R"), (1, "L")):
        key(f"Foot.{suf}", (26.0 * foot_tuck, 0.0, 0.0), (0.0, 4.0 * foot_tuck, 10.0 * foot_tuck))
        # Open wings cleanly outward around Y axis (side*wing_open lifts bottom edge outward & upward!)
        key(f"Wing.{suf}", (-8.0 * (wing_open / 70.0), -side * wing_open, -side * 12.0 * (wing_open / 70.0)))
    key("Bowtie", (bowtie_wiggle * 0.4, bowtie_wiggle, 0.0))
    key("Tail", (tail_wag, 0.0, 4.0 * sin(phase) if idle else 0.0))
    key("Beak.Lower", (-hoot, 0.0, 0.0))
    for side, suf, bv in ((-1, "R", blink_r), (1, "L", blink_l)):
        shut = ease(bv / 0.55) if bv < 0.55 else 1.0
        slide = rot_xyz(-4.0, 0.0, side * 26.0) @ V((0.0, -5.6 * shut, 0.0))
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

    glb_path = Path(OUT_DIR) / "rowlet.glb"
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
    print(f"[Rowlet] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")
    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "Rowlet.blend"), compress=True)


if __name__ == "__main__":
    main()
