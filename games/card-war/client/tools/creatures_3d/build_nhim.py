"""Nhím Kẹo (nhim) — Showcase Static 3D Model v2 (1-star Thường, M_size).

Zero-decimation CandyShowcase rebuild (raw_tris <= 18,000) closely matched to nhim_x.png:
- Plump seated warm-caramel hedgehog with soft cream belly, wide chubby cheeks,
  clean unobstructed pink-cupped ears, natural spiky chocolate forehead widow's peak
  (NO protruding visor), delicate arched eyebrows, glossy dark-chocolate button nose,
  cute ':3' smile, soft peach blush, and clean forward-stacked lens-cap eyes.
- Front paws hugging a sculpted heart-shaped glossy red strawberry with embedded
  golden seeds, 6-leaf green calyx crown, and curved woody stem.
- Grounded seated hind feet with soles facing forward (-Y), each showing 1 large
  metacarpal pad and 4 distinct oval toe pads; chocolate coat wraps smoothly down
  the back to the floor (NO protruding rear tan pedestal).
- Lush dark-chocolate quill mantle with ~165 surface-derived layered quills,
  12 diagonal-striped Pirouette wafer-roll sticks with dark cocoa hollow cores,
  and 95+ surface-tangent pastel sprinkles and sugar pearls (ZERO floating parts).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    rotation,
    smooth,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    basis_from_forward,
)

# Palette closely matched to nhim_x.png
CHOC_DEEP = "3b1a0c"
CHOC_DARK = "4e2513"
CHOC_BASE = "65331b"
CHOC_MID = "7c4325"
CHOC_TIP = "945836"
SUGAR_DUST = "bd9274"

FUR_DARK = "8a5230"
FUR_MID = "b87e52"
FUR_TAN = "dba97a"
FUR_CREAM = "efd3ad"
FUR_BELLY_HI = "f6e1c2"

EAR_RIM = "6e3c20"
EAR_PINK = "e8a08d"
EAR_PINK_DEEP = "bf7060"
BLUSH = "eb9684"

PAW_DARK = "7d482a"
PAW_SOLE_RIM = "592e18"
PAW_PAD = "e49f8d"
PAW_PAD_HI = "f0b6a6"

BERRY_DARK = "ab1822"
BERRY_BASE = "e22c36"
BERRY_HI = "ff5f5f"
BERRY_SEED = "ffd864"
LEAF_DARK = "3f8628"
LEAF_BASE = "58a836"
LEAF_HI = "82cf4e"
STEM_COL = "6e522b"

# Bright candy sprinkle palette matching nhim_x.png
NHIM_SPRINKLES = [
    "58c2f0",  # sky blue
    "f482ae",  # pastel pink
    "ffd652",  # butter yellow
    "66d196",  # mint green
    "fff2dc",  # cream white
    "f25e6c",  # coral red
]

# Parametric chocolate quill dome constants (mm)
DOME_C = V((0.0, 38.0, 338.0))
DOME_RX = 258.0
DOME_RY = 222.0
DOME_RZ = 286.0


def dome_surface(d):
    """Exact point, outward normal, and tangent basis on the pear-shaped chocolate dome."""
    u = V(d).normalized()
    dx, dy, dz = u.x, u.y, u.z

    def eval_pt(vx, vy, vz):
        # Gentle pear fullness around lower-mid flanks, tapering cleanly toward top crown
        pear = 1.0 - 0.09 * vz - 0.05 * vz * vz
        ry_scale = 1.03 if vy > 0.0 else 0.96
        x = DOME_C.x + vx * DOME_RX * pear
        y = DOME_C.y + vy * DOME_RY * ry_scale * pear
        z = DOME_C.z + vz * DOME_RZ
        # Smoothly bring bottom rump down to grounded flat cushion (Z >= 6) so back sits solidly!
        if z < 74.0:
            t = (74.0 - z) / 84.0
            z = 74.0 - 66.0 * (1.0 - (1.0 / (1.0 + t * 1.45)))
        return V((x, y, z))

    p = eval_pt(dx, dy, dz)
    ref = Z if abs(dz) < 0.92 else X
    t1_dir = ref.cross(u).normalized()
    t2_dir = u.cross(t1_dir).normalized()
    eps = 0.015
    u1 = (u + t1_dir * eps).normalized()
    u2 = (u + t2_dir * eps).normalized()
    dp1 = eval_pt(u1.x, u1.y, u1.z) - p
    dp2 = eval_pt(u2.x, u2.y, u2.z) - p
    n = dp1.cross(dp2)
    if n.length < 1e-6:
        n = u
    else:
        n.normalize()
        if n.dot(u) < 0.0:
            n = -n
    t1 = dp1.normalized()
    t2 = n.cross(t1).normalized()
    return p, n, t1, t2


def in_front_opening(p, pad=0.0):
    """Returns True if point p on the dome lies inside the tan face/belly/ear cutout."""
    if p.y > -24.0:
        return False
    # Natural widow's peak V-dip at center forehead (dips to ~502, rises to 532 above ears)
    peak_z = 502.0 + 30.0 * smooth(abs(p.x) / 96.0)
    if p.z > 315.0:
        nx = p.x / (152.0 + pad)
        nz = (p.z - 412.0) / (118.0 + pad)
        if p.z < peak_z + pad and (nx * nx + nz * nz) < 1.0:
            return True
    if p.z <= 345.0:
        nx = p.x / (162.0 + pad)
        nz = (p.z - 196.0) / (178.0 + pad)
        if (nx * nx + nz * nz) < 1.0:
            return True
    # Clear ear cutout zones so ears sit completely unobstructed!
    for s in (-1.0, 1.0):
        ex = (p.x - s * 124.0) / (50.0 + pad * 0.5)
        ez = (p.z - 492.0) / (50.0 + pad * 0.5)
        if p.y < -40.0 and (ex * ex + ez * ez) < 1.0:
            return True
    return False


def add_curved_quill(g, base, mid, tip, r_base, c_base, c_mid, c_tip, n=5):
    """Sleek 3-ring curved tapered chocolate quill (used on prominent silhouette halo)."""
    pts = [V(base), V(mid), V(tip)]
    rads = [r_base, r_base * 0.56, max(1.6, r_base * 0.12)]
    cols = [c_base, c_mid, c_tip]
    rows = []
    tang0 = (pts[1] - pts[0]).normalized()
    axis = (X if abs(tang0.x) < 0.9 else Y).cross(tang0).normalized()
    for i, (p, r, col) in enumerate(zip(pts, rads, cols)):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    g.loft(rows)


def add_spike_quill(g, base, tip, r_base, c_base, c_tip, n=5):
    """Crisp lightweight 2-ring tapered quill cone (16 tris) for dense back/mid coat."""
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    r_tip = max(1.5, r_base * 0.12)
    rows = [
        [g.point(base + (cos(a) * axis + sin(a) * other) * r_base, c_base, "Root") for a in angles(n)],
        [g.point(tip + (cos(a) * axis + sin(a) * other) * r_tip, c_tip, "Root") for a in angles(n)],
    ]
    g.loft(rows)


def add_wafer_roll(g, d_vec, out_len=74.0, embed=34.0, r_base=15.2, r_tip=14.4):
    """Crisp diagonal-striped Pirouette wafer roll embedded into the chocolate dome."""
    p_surf, n_surf, _, _ = dome_surface(d_vec)
    dir_v = (n_surf * 0.65 + V(d_vec).normalized() * 0.35).normalized()
    p0 = p_surf - dir_v * embed
    p1 = p_surf + dir_v * (out_len * 0.52)
    p2 = p_surf + dir_v * out_len
    g.wafer_stick([p0, p1, p2], [r_base, (r_base + r_tip) * 0.5, r_tip], stripe_period=21, n=8, steps=2)
    # Dark chocolate hollow-core tip ring so wafer looks authentically rolled
    mat, _, _, _ = basis_from_forward(dir_v)
    g.disc(p2 + dir_v * 0.7, r_tip * 0.64, r_tip * 0.64, 3.4, CHOC_DEEP, "Root", rot=mat, n=8)


def build_chocolate_dome(g):
    """Sculpted dark-chocolate quill coat base + flush forehead hairline transition."""
    n_lon, n_lat = 24, 14
    rows = []
    for j in range(1, n_lat):
        lat = pi * j / n_lat - pi * 0.5
        clat, slat = cos(lat), sin(lat)
        row = []
        for a in angles(n_lon):
            d = V((cos(a) * clat, sin(a) * clat, slat))
            p, _, _, _ = dome_surface(d)
            base_c = tint(CHOC_DEEP, CHOC_BASE, smooth(slat * 0.65 + 0.45))
            if slat > 0.58:
                frost = smooth((slat - 0.58) / 0.42) * (0.48 if d.y < 0.25 else 0.28)
                base_c = tint(base_c, SUGAR_DUST, frost)
            row.append(g.point(p, base_c, "Root"))
        rows.append(row)
    p_bot, _, _, _ = dome_surface(-Z)
    p_top, _, _, _ = dome_surface(Z)
    bot_idx = g.point(p_bot, CHOC_DEEP, "Root")
    top_idx = g.point(p_top, tint(CHOC_MID, SUGAR_DUST, 0.46), "Root")
    for a_row, b_row in zip(rows, rows[1:]):
        for i in range(n_lon):
            g.faces.append((a_row[i - 1], a_row[i], b_row[i], b_row[i - 1]))
    for i in range(n_lon):
        g.faces.append((bot_idx, rows[0][i], rows[0][i - 1]))
        g.faces.append((top_idx, rows[-1][i - 1], rows[-1][i]))

    # Smooth flush upper-crown chocolate cap bridging dome cleanly to upper forehead behind the ears!
    # Populated with lush crown quills & sprinkles right below so there is ZERO bald band!
    crown_c = V((0.0, -44.0, 490.0))
    crown_r = (142.0, 128.0, 80.0)
    crown_rot = rotation(x=-14)
    g.egg(
        crown_c,
        crown_r,
        lambda q: tint(CHOC_DARK, tint(CHOC_MID, SUGAR_DUST, 0.42), smooth(q.z * 0.65 + 0.45)),
        "Root",
        16,
        10,
        rot=crown_rot,
    )

    def crown_pt_norm(ux, uy, uz):
        u = V((ux, uy, uz)).normalized()
        rx, ry, rz = crown_r
        q = V((u.x * rx, u.y * ry, u.z * rz))
        p = crown_c + crown_rot @ q
        n_loc = V((u.x / rx, u.y / ry, u.z / rz)).normalized()
        n = (crown_rot @ n_loc).normalized()
        ref = Z if abs(n.z) < 0.92 else X
        t1 = ref.cross(n).normalized()
        t2 = n.cross(t1).normalized()
        return p, n, t1, t2

    # Soft flush-seated forehead widow's-peak chocolate fur tufts (hugging the forehead cleanly!)
    widow_tufts = [
        # (x, y_base, z_base, dx, dy, dz, r_base)
        (0.0, -162.0, 520.0, 0.0, -24.0, -38.0, 16.0),     # central widow's peak V-tuft!
        (-15.0, -160.0, 526.0, -9.0, -21.0, -28.0, 13.5),
        (15.0, -160.0, 526.0, 9.0, -21.0, -28.0, 13.5),
        (-34.0, -154.0, 532.0, -13.0, -18.0, -21.0, 12.8),
        (34.0, -154.0, 532.0, 13.0, -18.0, -21.0, 12.8),
        (-56.0, -146.0, 534.0, -16.0, -14.0, -16.0, 12.2),
        (56.0, -146.0, 534.0, 16.0, -14.0, -16.0, 12.2),
        (-78.0, -134.0, 530.0, -18.0, -10.0, -10.0, 11.5),
        (78.0, -134.0, 530.0, 18.0, -10.0, -10.0, 11.5),
    ]
    for bx, by, bz, dx, dy, dz, rb in widow_tufts:
        b = V((bx, by, bz))
        t = b + V((dx, dy, dz))
        add_spike_quill(g, b, t, rb, CHOC_DARK, CHOC_MID, n=5)

    # Dense short-to-medium layered quills covering the entire front-top forehead crown cap!
    # Eliminates any smooth bald beanie look and matches the fluffy spiky sugar-dusted crown of nhim_x.png!
    crown_quill_specs = [
        # Row 1: right behind widow's peak hairline
        (-0.56, -0.68, 0.48, 30.0),
        (-0.36, -0.76, 0.54, 34.0),
        (-0.14, -0.78, 0.60, 36.0),
        (0.0, -0.76, 0.65, 38.0),
        (0.14, -0.78, 0.60, 36.0),
        (0.36, -0.76, 0.54, 34.0),
        (0.56, -0.68, 0.48, 30.0),
        # Row 2: mid forehead crown
        (-0.62, -0.44, 0.65, 38.0),
        (-0.42, -0.52, 0.74, 42.0),
        (-0.20, -0.54, 0.82, 44.0),
        (0.0, -0.52, 0.85, 45.0),
        (0.20, -0.54, 0.82, 44.0),
        (0.42, -0.52, 0.74, 42.0),
        (0.62, -0.44, 0.65, 38.0),
        # Row 3: upper crown merging seamlessly into main dome quills
        (-0.52, -0.22, 0.82, 46.0),
        (-0.26, -0.26, 0.93, 48.0),
        (0.0, -0.24, 0.97, 50.0),
        (0.26, -0.26, 0.93, 48.0),
        (0.52, -0.22, 0.82, 46.0),
    ]
    for i, (ux, uy, uz, qlen) in enumerate(crown_quill_specs):
        p, n, _, _ = crown_pt_norm(ux, uy, uz)
        qdir = (n * 0.75 + V((ux * 0.16, -0.05, 0.35))).normalized()
        c_tip = tint(CHOC_TIP, SUGAR_DUST, 0.50 if i % 2 == 0 else 0.25)
        add_spike_quill(g, p - n * 12.0, p + qdir * qlen, 12.2, CHOC_DARK, c_tip, n=5)

    # Bright colorful sprinkles & white powdered-sugar pearls nestled right across the forehead crown!
    crown_sprinkles = [
        (-0.48, -0.60, 0.64, 0.55),
        (-0.28, -0.66, 0.70, -0.85),
        (-0.08, -0.68, 0.73, 0.45),
        (0.12, -0.66, 0.74, 1.25),
        (0.32, -0.62, 0.71, -0.65),
        (0.50, -0.56, 0.66, 0.80),
        (-0.36, -0.40, 0.84, 1.05),
        (-0.12, -0.42, 0.90, -0.40),
        (0.16, -0.40, 0.90, 0.70),
        (0.38, -0.38, 0.84, -1.10),
    ]
    for i, (ux, uy, uz, ang) in enumerate(crown_sprinkles):
        p, n, t1, t2 = crown_pt_norm(ux, uy, uz)
        tang = (cos(ang) * t1 + sin(ang) * t2).normalized()
        center = p + n * 6.0
        half = tang * 12.5
        col = NHIM_SPRINKLES[(i + 1) % len(NHIM_SPRINKLES)]
        g.tube([center - half, center + half], [4.5, 4.5], col, "Root", n=5)

    # Tiny white powdered-sugar dots dusting the front crown (matches nhim_x.png sugar sparkle!)
    crown_sugar = [
        (-0.42, -0.66, 0.62),
        (-0.18, -0.72, 0.67),
        (0.04, -0.64, 0.77),
        (0.24, -0.70, 0.68),
        (0.44, -0.62, 0.65),
        (-0.26, -0.48, 0.84),
        (0.02, -0.46, 0.89),
        (0.28, -0.46, 0.84),
        (-0.54, -0.50, 0.68),
        (0.54, -0.50, 0.68),
    ]
    for ux, uy, uz in crown_sugar:
        p, n, _, _ = crown_pt_norm(ux, uy, uz)
        g.egg(p + n * 4.5, 3.6, WHITE, "Root", 5, 3)


def build_quills(g):
    """Dense, lush layered chocolate quills derived strictly from the dome surface + normal."""
    # 1. Prominent outer silhouette halo ring (curved 3-ring quills for crisp spiky front outline!)
    halo_count = 36
    for i in range(halo_count):
        ang = -pi * 0.76 + (i / (halo_count - 1)) * (pi * 1.52)
        dx = sin(ang)
        dz = cos(ang)
        dy = -0.16 if dz > -0.25 else -0.10
        d = V((dx, dy, dz)).normalized()
        p, n, _, _ = dome_surface(d)
        if in_front_opening(p, pad=-14.0) or p.z < 36.0:
            continue
        qlen = 56.0 + 13.0 * (i % 3 == 0) - 8.0 * max(0.0, -dz)
        qrad = 14.5 + 2.2 * (i % 2)
        qdir = (n * 0.80 + V((dx * 0.24, 0.10, dz * 0.22))).normalized()
        base = p - n * 16.0
        mid = p + qdir * (qlen * 0.48)
        tip = p + qdir * qlen + V((0, 7.0, 0))
        c_tip = tint(CHOC_TIP, SUGAR_DUST, 0.44) if dz > 0.65 else (CHOC_TIP if i % 2 == 0 else CHOC_MID)
        add_curved_quill(g, base, mid, tip, qrad, CHOC_DEEP, CHOC_BASE, c_tip, n=5)

    # 2. Inner front-framing crown & cheek-side spikes (2-ring crisp spikes)
    inner_halo = 24
    for i in range(inner_halo):
        ang = -pi * 0.72 + (i / (inner_halo - 1)) * (pi * 1.44)
        dx = sin(ang)
        dz = cos(ang)
        dy = -0.42 if dz > 0.30 else -0.32
        d = V((dx, dy, dz)).normalized()
        p, n, _, _ = dome_surface(d)
        if in_front_opening(p, pad=8.0) or p.z < 46.0:
            continue
        qlen = 44.0 + 8.0 * (i % 2)
        qdir = (n * 0.74 + V((dx * 0.18, -0.06, dz * 0.22))).normalized()
        base = p - n * 15.0
        tip = p + qdir * qlen
        c_tip = tint(CHOC_MID, SUGAR_DUST, 0.38) if dz > 0.58 else CHOC_MID
        add_spike_quill(g, base, tip, 12.8, CHOC_DARK, c_tip, n=5)

    # 3. Full 3D staggered rings wrapping top crown, sides, and entire back dome!
    ring_specs = [
        (76, 8, 56, 14.5),
        (58, 14, 62, 15.2),
        (40, 18, 66, 15.8),
        (22, 20, 68, 16.2),
        (4, 20, 66, 15.8),
        (-14, 18, 60, 15.2),
        (-32, 15, 52, 14.5),
        (-48, 11, 44, 13.5),
    ]
    for r_idx, (elev_deg, count, qlen, qrad) in enumerate(ring_specs):
        el = radians(elev_deg)
        cel, sel = cos(el), sin(el)
        for i in range(count):
            az = radians((i / count) * 360.0 + r_idx * 17.5)
            dx = sin(az) * cel
            dy = cos(az) * cel
            dz = sel
            p, n, _, _ = dome_surface((dx, dy, dz))
            if in_front_opening(p, pad=12.0) or p.z < 36.0:
                continue
            rake = V((dx * 0.12, 0.22, 0.10 if dz > -0.2 else -0.06))
            qdir = (n + rake).normalized()
            vlen = qlen * (0.90 + 0.22 * ((i * 7 + r_idx * 3) % 5) / 4.0)
            base = p - n * 16.0
            tip = p + qdir * vlen
            if elev_deg >= 55:
                c_tip = tint(CHOC_TIP, SUGAR_DUST, 0.38 if i % 2 == 0 else 0.18)
            else:
                c_tip = CHOC_TIP if (i + r_idx) % 2 == 0 else CHOC_MID
            c_base = CHOC_DEEP if (i + r_idx) % 2 == 0 else CHOC_DARK
            add_spike_quill(g, base, tip, qrad, c_base, c_tip, n=5)


def build_wafer_rolls(g):
    """12 diagonal-striped chocolate/cream Pirouette wafer sticks poking out of the quills."""
    wafer_specs = [
        # (dx, dy, dz, out_len, r_base)
        # Front silhouette halo — matched directly to nhim_x.png!
        (-0.36, -0.20, 0.91, 80.0, 15.8),   # Top-left crown (11 o'clock)
        (0.36, -0.20, 0.91, 80.0, 15.8),    # Top-right crown (1 o'clock)
        (-0.74, -0.16, 0.65, 72.0, 15.0),   # Upper-left (10 o'clock)
        (0.86, -0.16, 0.48, 74.0, 15.2),    # Upper-right (2 o'clock)
        (-0.96, -0.14, 0.24, 74.0, 15.2),   # Mid-left (9:30)
        (0.98, -0.10, -0.10, 72.0, 15.0),   # Mid-right (3:30)
        (-0.96, -0.12, -0.12, 66.0, 14.5),  # Lower-mid-left (8:30)
        (-0.84, -0.10, -0.44, 66.0, 14.6),  # Lower-left (7:30)
        # Back & 3/4 dome wafer sticks (gracefully asymmetric — no center rear bullseye!)
        (0.0, 0.56, 0.83, 74.0, 15.4),
        (-0.62, 0.66, 0.42, 70.0, 15.0),
        (0.62, 0.66, 0.42, 70.0, 15.0),
        (-0.36, 0.88, -0.14, 68.0, 14.8),
        (0.40, 0.86, 0.06, 68.0, 14.8),
    ]
    for dx, dy, dz, olen, rb in wafer_specs:
        add_wafer_roll(g, (dx, dy, dz), out_len=olen, embed=36.0, r_base=rb, r_tip=rb * 0.94)


def build_sprinkles_and_pearls(g):
    """Surface-tangent colorful candy sprinkles & sugar pearls embedded cleanly on the dome."""
    # 1. Prominent front-halo & crown sprinkles clearly visible right in the front view!
    front_dirs = [
        # Forehead crown cluster (right above brow & between top wafer sticks)
        (-0.32, -0.54, 0.78, 0.40),
        (-0.16, -0.58, 0.80, -0.65),
        (0.02, -0.54, 0.84, 0.85),
        (0.18, -0.58, 0.79, 1.25),
        (0.34, -0.52, 0.78, -0.45),
        (-0.46, -0.44, 0.77, 0.95),
        (0.46, -0.44, 0.77, -0.95),
        (-0.08, -0.34, 0.94, 0.25),
        (0.22, -0.32, 0.92, -1.10),
        # Left flank halo (pulled nicely forward so they sparkle brightly in front view!)
        (-0.80, -0.46, 0.38, 0.55),
        (-0.86, -0.44, 0.24, -0.75),
        (-0.89, -0.44, 0.08, 0.90),
        (-0.89, -0.44, -0.08, -0.50),
        (-0.86, -0.44, -0.24, 0.70),
        (-0.82, -0.42, -0.38, -0.85),
        (-0.74, -0.44, -0.52, 1.15),
        (-0.78, -0.56, 0.28, -0.30),
        (-0.82, -0.54, 0.02, 0.45),
        (-0.80, -0.54, -0.22, -0.65),
        # Right flank halo
        (0.80, -0.46, 0.38, -0.55),
        (0.86, -0.44, 0.22, 0.75),
        (0.89, -0.44, 0.06, -0.90),
        (0.89, -0.44, -0.10, 0.50),
        (0.86, -0.44, -0.26, -0.70),
        (0.82, -0.42, -0.40, 0.85),
        (0.74, -0.44, -0.54, -1.15),
        (0.78, -0.56, 0.28, 0.30),
        (0.82, -0.54, 0.02, -0.45),
        (0.80, -0.54, -0.22, 0.65),
        # Outer ear-temple framing
        (-0.70, -0.48, 0.52, -0.40),
        (0.70, -0.48, 0.52, 0.40),
    ]
    for i, (dx, dy, dz, ang) in enumerate(front_dirs):
        p, n, t1, t2 = dome_surface((dx, dy, dz))
        if in_front_opening(p, pad=2.0):
            continue
        tang = (cos(ang) * t1 + sin(ang) * t2).normalized()
        center = p + n * 7.8
        half = tang * 14.0
        col = NHIM_SPRINKLES[i % len(NHIM_SPRINKLES)]
        g.tube([center - half, center + half], [4.7, 4.7], col, "Root", n=5)

    # 2. Back & side dome sprinkles (44 evenly spread via golden angle!)
    golden = 2.39996323
    count = 44
    for i in range(count):
        z_u = 0.88 - 1.38 * ((i + 0.5) / count)
        r_xy = sqrt(max(0.02, 1.0 - z_u * z_u))
        az = i * golden
        dx = sin(az) * r_xy
        dy = cos(az) * r_xy
        if dy < -0.28:
            dy = abs(dy) * 0.72 + 0.28
        p, n, t1, t2 = dome_surface((dx, dy, z_u))
        if in_front_opening(p, pad=8.0) or p.z < 58.0:
            continue
        ang = (i * 1.37) % tau
        tang = (cos(ang) * t1 + sin(ang) * t2).normalized()
        center = p + n * 7.0
        half = tang * 14.0
        col = NHIM_SPRINKLES[(i + 2) % len(NHIM_SPRINKLES)]
        g.tube([center - half, center + half], [4.8, 4.8], col, "Root", n=5)

    # 3. Tiny glossy sugar pearls & powdered-sugar specks nestled across crown & flanks
    pearl_count = 32
    for i in range(pearl_count):
        z_u = 0.94 - 1.38 * ((i + 0.3) / pearl_count)
        r_xy = sqrt(max(0.02, 1.0 - z_u * z_u))
        az = i * golden + 1.15
        dx = sin(az) * r_xy
        dy = cos(az) * r_xy
        p, n, _, _ = dome_surface((dx, dy, z_u))
        if in_front_opening(p, pad=6.0) or p.z < 64.0:
            continue
        col = WHITE if (z_u > 0.55 or i % 3 == 0) else NHIM_SPRINKLES[(i * 3 + 1) % len(NHIM_SPRINKLES)]
        g.egg(p + n * 5.2, 4.6 if col != WHITE else 3.8, col, "Root", 5, 3)


def build_body_and_belly(g):
    """Plump seated warm-caramel torso with pale cream belly patch (tucked cleanly inside dome back!)."""
    # Main torso egg (positioned forward enough to show full belly, tucked neatly inside chocolate dome behind!)
    g.egg(
        (0, -64, 214),
        (166, 134, 186),
        lambda q: tint(
            FUR_DARK,
            FUR_MID,
            smooth((-q.y * 0.65 + 0.45) * (0.75 + 0.25 * q.z)),
        ),
        "Root",
        20,
        12,
        shape=0.92,
    )
    # Big soft creamy-tan belly oval on front (grounded smoothly between feet!)
    g.egg(
        (0, -118, 194),
        (124, 92, 136),
        lambda q: tint(FUR_TAN, FUR_BELLY_HI, smooth((1.0 - abs(q.x) * 0.85) * (-q.y * 0.5 + 0.65))),
        "Root",
        18,
        11,
        shape=0.92,
    )
    # Smooth lower belly floor cushion strictly forward between hind feet (NEVER protruding out the back!)
    g.egg(
        (0, -96, 62),
        (114, 82, 48),
        lambda q: tint(FUR_MID, FUR_TAN, smooth(-q.y * 0.5 + 0.5)),
        "Root",
        14,
        8,
        shape=0.86,
    )
    # Warm shoulder fur puffs bridging head/cheeks to arms smoothly
    for s, _ in SIDES:
        g.egg(
            (s * 116, -104, 296),
            (68, 60, 72),
            lambda q: tint(FUR_DARK, FUR_MID, smooth(-q.y * 0.5 + 0.5)),
            "Root",
            12,
            8,
        )


def build_head_and_face(g):
    """Chubby cute hedgehog face with open forehead, unobstructed ears, big glossy eyes, nose, and ':3' smile."""
    # Main head cranium dome (slightly taller forehead so eyebrows & face breathe cleanly!)
    g.egg(
        (0, -88, 422),
        (148, 126, 124),
        lambda q: tint(
            FUR_MID,
            FUR_CREAM,
            smooth((-q.y * 0.70 + 0.35) * (1.0 - 0.38 * abs(q.x))),
        ),
        "Root",
        20,
        12,
        shape=0.94,
    )
    # Soft chubby lower-cheek puffs blended smoothly into head and shoulders
    for s, _ in SIDES:
        g.egg(
            (s * 66, -118, 386),
            (92, 82, 74),
            lambda q: tint(FUR_MID, FUR_CREAM, smooth(-q.y * 0.65 + 0.45)),
            "Root",
            14,
            9,
        )
        # 3 cute fuzzy fur tufts along each cheek edge (like nhim_x.png)
        for tz, tlen, ty in [(404, 24, -122), (384, 28, -124), (364, 22, -120)]:
            b = V((s * 142, ty, tz))
            t = b + V((s * tlen, -6, -7))
            add_spike_quill(g, b, t, 10.5, FUR_MID, FUR_CREAM, n=5)

    # Prominent unobstructed rounded hedgehog ears perched right at upper corners of tan face!
    for s, _ in SIDES:
        ear_c = V((s * 124, -112, 492))
        ear_rot = rotation(x=-6, y=s * -24, z=s * 16)
        # Outer dark-chocolate-brown ear rim
        g.egg(
            ear_c,
            (42, 23, 44),
            lambda q: tint(EAR_RIM, FUR_DARK, smooth(q.z * 0.5 + 0.5)),
            "Root",
            14,
            9,
            rot=ear_rot,
        )
        # Warm peach-pink inner ear cup
        g.egg(
            ear_c + ear_rot @ V((0, -14.5, -2)),
            (29, 13, 31),
            lambda q: tint(EAR_PINK_DEEP, EAR_PINK, smooth(q.z * 0.5 + 0.55)),
            "Root",
            12,
            7,
            rot=ear_rot,
        )
        # Subtle deeper ear hollow
        g.egg(
            ear_c + ear_rot @ V((0, -21.5, -8)),
            (15, 7, 16),
            EAR_PINK_DEEP,
            "Root",
            8,
            5,
            rot=ear_rot,
        )

    # Glossy big cartoon dark-brown eyes using CandyShowcase.add_goofy_eye!
    # Seated neatly into eye sockets (y=-182), gentler inward look (-s*0.10) with larger rich dark-brown iris
    # so the white sclera forms a delicate cute outer crescent just like nhim_x.png!
    for s, _ in SIDES:
        eye_c = V((s * 65, -181, 424))
        look_dir = V((-s * 0.10, -0.994, 0.03))
        add_goofy_eye(
            g,
            eye_c,
            r=33.0,
            iris_col="4a2210",
            iris_rim="241008",
            look_dir=look_dir,
            side_sign=1,
            iris_scale=0.63,
            dark_pupil=0.36,
            sclera_col="fffcf7",
            sclera_n=18,
            sclera_m=10,
        )
        # Delicate arched cocoa eyebrow cleanly visible in the open tan forehead fur!
        g.tube(
            [
                (s * 48, -198, 472),
                (s * 66, -193, 477),
                (s * 84, -181, 470),
            ],
            [3.0, 4.0, 2.8],
            EAR_RIM,
            "Root",
            n=5,
            steps=2,
        )
        # Soft rosy peach blush ovals seated gently flush on chubby cheeks
        g.egg(
            (s * 102, -186, 386),
            (27, 9, 14.5),
            lambda q: tint(FUR_TAN, BLUSH, smooth(1.0 - (q.x * q.x + q.z * q.z) * 0.55)),
            "Root",
            10,
            6,
            rot=rotation(x=6, z=s * 28),
        )

    # Soft protruding cream muzzle mound
    g.egg(
        (0, -194, 386),
        (54, 38, 35),
        lambda q: tint(FUR_TAN, FUR_BELLY_HI, smooth(-q.y * 0.6 + 0.55)),
        "Root",
        14,
        9,
    )
    # Glossy dark-chocolate button nose + crisp specular highlight
    g.egg(
        (0, -231, 400),
        (22.5, 14, 13.5),
        lambda q: tint(CHOC_DEEP, CHOC_MID, smooth(q.z * 0.65 + 0.35)),
        "Root",
        12,
        8,
    )
    g.egg((-6.5, -242, 405), (7.0, 3.0, 3.8), "d8baa4", "Root", 7, 4, rot=rotation(y=-15))

    # Cute ':3' / 'w' smile with short vertical philtrum stem under nose!
    g.tube(
        [(0, -231, 391), (0, -233, 375)],
        [3.5, 3.7],
        CHOC_DEEP,
        "Root",
        n=5,
    )
    for s, _ in SIDES:
        g.tube(
            [
                (0, -232, 375),
                (s * 15, -231, 367),
                (s * 31, -225, 371),
                (s * 43, -217, 381),
            ],
            [3.7, 4.1, 3.9, 3.2],
            CHOC_DEEP,
            "Root",
            n=5,
            steps=2,
        )
        g.egg((s * 45, -215, 382), (4.8, 3.6, 4.0), CHOC_DEEP, "Root", 5, 3)


def build_arms_and_strawberry(g):
    """Two fuzzy caramel-brown arms with little mitten paws hugging a plump glossy red strawberry."""
    berry_c = V((0.0, -226.0, 244.0))
    berry_rot = rotation(x=9)

    berry_profile = [
        (60.0, 15.0, 13.0),
        (55.0, 45.0, 40.0),
        (38.0, 62.0, 53.0),
        (15.0, 65.0, 55.0),
        (-11.0, 56.0, 48.0),
        (-36.0, 41.0, 36.0),
        (-57.0, 24.0, 21.0),
        (-70.0, 9.5, 8.5),
    ]
    n_b = 14
    rows = []
    for zl, rx, ry in berry_profile:
        row = []
        zn = (zl + 72.0) / 132.0
        for a in angles(n_b):
            ca, sa = cos(a), sin(a)
            q = V((ca * rx, sa * ry, zl))
            p = berry_c + berry_rot @ q
            hi = smooth((-sa * 0.55 - ca * 0.35 + zn * 0.65) * 0.9)
            col = tint(BERRY_DARK, BERRY_BASE, smooth(zn * 0.65 + (-sa) * 0.45 + 0.30))
            col = tint(col, BERRY_HI, hi * 0.54)
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Glossy bright highlight spot on upper-left cheek of strawberry
    g.egg(
        berry_c + berry_rot @ V((-27.0, -44.0, 28.0)),
        (12.5, 5.5, 16.5),
        "ffa29a",
        "Root",
        7,
        4,
        rot=berry_rot @ rotation(y=-18, z=28),
    )

    # Golden-yellow strawberry seeds seated directly on the exact lofted berry surface!
    seed_rings = [
        (34.0, 61.0, 52.5, [-72, -44, -15, 15, 44, 72]),
        (11.0, 63.8, 54.0, [-84, -56, -28, 0, 28, 56, 84]),
        (-15.0, 54.0, 46.2, [-66, -34, 0, 34, 66]),
        (-38.0, 39.5, 34.5, [-46, -15, 15, 46]),
        (-55.0, 24.5, 21.5, [-24, 24]),
    ]
    for zl, rx, ry, degs in seed_rings:
        for deg in degs:
            rad = radians(deg)
            sx = sin(rad) * rx
            sy = -cos(rad) * ry
            n_dir = V((sin(rad) / rx, -cos(rad) / ry, -0.004)).normalized()
            sp = berry_c + berry_rot @ (V((sx, sy, zl)) + n_dir * 1.4)
            s_rot = berry_rot @ rotation(z=deg)
            g.egg(sp, (3.4, 2.2, 5.2), BERRY_SEED, "Root", 5, 3, rot=s_rot)

    # Green leafy calyx crown (6 pointed curved sepals hugging the strawberry shoulders!)
    for i in range(6):
        ang = radians(i * 60.0 + 18.0)
        ca, sa = cos(ang), sin(ang)
        p0 = berry_c + berry_rot @ V((ca * 4.0, sa * 4.0, 59.0))
        p1 = berry_c + berry_rot @ V((ca * 27.0, sa * 25.0, 67.0))
        p2 = berry_c + berry_rot @ V((ca * 50.0, sa * 44.0, 55.0))
        p3 = berry_c + berry_rot @ V((ca * 61.0, sa * 52.0, 44.0))
        g.tube(
            [p0, p1, p2, p3],
            [(11.5, 5.0), (13.5, 4.8), (8.2, 3.6), (2.2, 2.0)],
            lambda t, a: tint(LEAF_DARK, LEAF_HI, smooth(t * 0.7 + sin(a) * 0.3)),
            "Root",
            n=5,
            normal=berry_rot @ Z,
        )
    g.egg(berry_c + berry_rot @ V((0, 0, 63)), (12, 12, 8), LEAF_DARK, "Root", 7, 4, rot=berry_rot)
    g.tube(
        [
            berry_c + berry_rot @ V((0, 0, 64)),
            berry_c + berry_rot @ V((6, -2, 80)),
            berry_c + berry_rot @ V((19, -5, 96)),
            berry_c + berry_rot @ V((34, -8, 105)),
        ],
        [6.0, 5.0, 4.4, 3.8],
        STEM_COL,
        "Root",
        n=5,
        steps=2,
    )

    # --- Front Arms & Little Hugging Paws ---
    for s, _ in SIDES:
        arm_path = [
            V((s * 144, -96, 290)),
            V((s * 142, -152, 264)),
            V((s * 108, -200, 244)),
            V((s * 62, -220, 238)),
        ]
        g.tube(
            arm_path,
            [(40, 36), (34, 31), (29, 27), (26, 24)],
            lambda t, a: tint(FUR_DARK, FUR_MID, smooth(sin(a) * 0.4 + 0.55 - t * 0.2)),
            "Root",
            n=9,
            steps=2,
        )
        paw_c = V((s * 58, -224, 238))
        g.egg(
            paw_c,
            (28, 24, 24),
            lambda q: tint(PAW_DARK, FUR_MID, smooth(q.z * 0.5 + 0.45)),
            "Root",
            9,
            6,
            rot=rotation(z=s * -16),
        )
        for fz, fx_off in [(10, -14), (0, -17), (-10, -14)]:
            g.egg(
                paw_c + V((s * fx_off, -10, fz)),
                (10.5, 9.5, 8.2),
                PAW_DARK,
                "Root",
                6,
                4,
            )


def build_hind_feet(g):
    """Seated plump hind feet grounded flat at Z=0, soles facing forward with 1 heel pad + 4 toe pads."""
    for s, _ in SIDES:
        foot_c = V((s * 116, -142, 74))
        rot_f = rotation(x=-11, y=s * 6, z=s * -24)

        g.egg(
            foot_c,
            (58, 46, 74),
            lambda q: tint(PAW_DARK, FUR_MID, smooth(q.z * 0.45 + 0.45)),
            "Root",
            14,
            9,
            rot=rot_f,
            shape=0.90,
        )
        g.egg(
            V((s * 124, -104, 96)),
            (54, 50, 60),
            FUR_DARK,
            "Root",
            10,
            7,
        )
        g.egg(
            foot_c + rot_f @ V((0, -34, -2)),
            (44, 14, 56),
            PAW_SOLE_RIM,
            "Root",
            12,
            7,
            rot=rot_f,
        )
        g.egg(
            foot_c + rot_f @ V((0, -40, -18)),
            (25, 11, 25),
            lambda q: tint(PAW_PAD, PAW_PAD_HI, smooth(-q.y * 0.5 + 0.5)),
            "Root",
            10,
            6,
            rot=rot_f,
        )
        toe_specs = [
            (-26.0, 17.0, 22.0, 8.2, 11.5),
            (-9.5, 29.0, 8.0, 8.6, 12.8),
            (9.5, 29.0, -8.0, 8.6, 12.8),
            (26.0, 17.0, -22.0, 8.2, 11.5),
        ]
        for tx, tz, roll_y, rx, rz in toe_specs:
            t_rot = rot_f @ rotation(y=roll_y)
            g.egg(
                foot_c + rot_f @ V((tx, -41.5, tz)),
                (rx, 9.0, rz),
                PAW_PAD,
                "Root",
                8,
                5,
                rot=t_rot,
            )


def build():
    g = CandyShowcase("nhim", unit=0.001, triangle_budget=18000)

    build_chocolate_dome(g)
    build_quills(g)
    build_wafer_rolls(g)
    build_sprinkles_and_pearls(g)
    build_body_and_belly(g)
    build_head_and_face(g)
    build_arms_and_strawberry(g)
    build_hind_feet(g)

    g.export_showcase(target_height=760, ground=True)


if __name__ == "__main__":
    build()
