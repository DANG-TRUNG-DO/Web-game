"""Ngựa Kẹo (horse) — Showcase Static 3D Model v3 (1★ Thường, M_size).

Zero-decimation CandyShowcase build (raw_tris <= 18,000) polished through v1 -> v2 -> v3 5-view QA:
1. Radiant smiling face matched to horse_x.png: larger warm sky-teal irises (`add_goofy_eye`) with
   soft curved dark-brown upper lash arches, bright prominent rosy strawberry blush cheeks sitting
   cleanly on the outer cheeks (zero clipping!), cute pillowy white nose-bridge marshmallow, and
   warm upturned open smile with coral-pink tongue.
2. Iconic crown: chunky golden waffle-cone unicorn horn standing proudly ahead of a plump,
   coiled 3-tier piped whipped-cream dollop, flanked by pointed cream/rose-pink ears.
3. Silky, lush S-waved pastel rainbow mane (root-tucked cleanly, flowing behind cheeks and flaring
   into charming curled shoulder locks in pink, butter-yellow, sky-blue, mint, and lilac).
4. Crisp candy-armor torso: clean separation between lower pink chest marshmallow & broad inverted-
   trapezoid golden waffle chest shield, proud angled shoulder waffle plates right under the helical
   red/white peppermint collar, tailored biscuit belly wrap, upper-flank waffle pads, strawberry-pink
   saddle with rear croup wafer tile, and beveled 2x3 milk-chocolate bars on both hindquarters.
5. Articulated dual-stick candy legs (cocoa wafer rolls, peppermint canes, orange-caramel & golden
   butterscotch sticks, diagonal rear-thigh wafer plates) with scalloped white frosting anklets,
   3 beveled chocolate hooves & signature back-left fluted chocolate cupcake hoof grounded at Z=0.
6. Fluffy billowing pastel cotton-candy cloud plume wrapping a vibrant arched rainbow ribbon tail
   with a sassy upward-curled pastel tip.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) tilts front (-Y) UP; rotation(x=+deg) tilts front (-Y) DOWN.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from mathutils import Matrix

from candy_sculpt import (
    SIDES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    WAFER_STICK,
    CandyShowcase,
    add_chocolate_tablet,
    add_goofy_eye,
    basis_from_forward,
)

# Palette closely matched to horse_x.png
CREAM_HI = "fff7ea"
CREAM = "f8e4c4"
CREAM_WARM = "e8c596"
CREAM_SHADE = "cfa272"

MUZZLE_HI = "fff9ef"
MUZZLE_BASE = "f4dfc2"
NOSTRIL_COL = "683a26"
MOUTH_DARK = "5a202c"
TONGUE_COL = "ec6b84"
TONGUE_HI = "ff9eb4"

BLUSH_BASE = "f47296"
BLUSH_HI = "ffb0c6"
EAR_INNER = "e6849c"
EAR_INNER_DK = "c05a74"

MARSH_WHITE = "fffaf3"
MARSH_WHITE_SH = "e7d6c2"
MARSH_PINK = "f9c4d6"
MARSH_PINK_SH = "de9eb4"

WAFFLE_GOLD = "e8ab5b"
WAFFLE_EDGE = "a4652a"
WAFFLE_HORN = "e3a04d"
WAFFLE_HORN_DK = "b27028"

SADDLE_PINK = "ef7898"
SADDLE_PINK_HI = "ffa9c2"

WHIP_HI = "fffdf8"
WHIP_BASE = "f7ecda"
WHIP_SHADE = "dfd0b4"

PEPPERMINT_TOP = "fffaf4"
PEPPERMINT_SHADE = "efd0d4"

CARAMEL_BASE = "e67442"
CARAMEL_HI = "ffa470"
GOLD_STICK = "ffd864"

LASH_COL = "341616"
EYE_IRIS = "3696be"
EYE_RIM = "1a4763"

# Pastel rainbow palette
MANE_PINK = "f692ba"
MANE_PINK_HI = "ffc4de"
MANE_YELLOW = "ffe278"
MANE_BLUE = "78cef5"
MANE_MINT = "8ee0b4"
MANE_LILAC = "c4a0ec"
MANE_SHADE = "b484a6"

TAIL_RIBBON_COLS = [
    "f48260",  # warm coral-orange
    "ffe070",  # butter yellow
    "74ccf5",  # sky blue
    "b490e6",  # soft violet
]


def helical_stripe_tube(
    g,
    path,
    r,
    n=7,
    steps=1,
    period=26.0,
    twist_turns=1.0,
    col_fn=None,
    v_coord=0.91,
    cap_start=True,
    cap_end=True,
):
    """Seam-free helical striped tube (v_coord=0.91 peppermint red/white, v_coord=0.021 wafer roll)."""
    pts = list(map(V, path))
    radii = r if isinstance(r, list) else [r] * len(pts)
    radii = [V(a if isinstance(a, tuple) else (a, a)) for a in radii]
    if steps > 1:
        pts = spline(pts, steps)
        radii = spline(radii, steps)

    rows = []
    length = 0.0
    axis = None
    m_rings = len(pts)
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        after = pts[min(m_rings - 1, i + 1)]
        tangent = (after - prev).normalized()
        if axis is None:
            axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
        else:
            axis = axis - tangent * axis.dot(tangent)
            if axis.length < 1e-4:
                axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
        axis.normalize()
        other = tangent.cross(axis)
        w, h = radii[i]
        t = i / max(1, m_rings - 1)
        row = []
        for k in range(n + 1):
            frac = k / n
            a = tau * frac
            ca, sa = cos(a), sin(a)
            pos = p + max(0.35, w) * ca * axis + max(0.35, h) * sa * other
            col = (
                col_fn(t, a)
                if col_fn is not None
                else tint(PEPPERMINT_SHADE, PEPPERMINT_TOP, smooth(sa * 0.5 + 0.55))
            )
            u = (length / period + twist_turns * frac) / 8.0
            row.append(g.point(pos, col, "Root", (u, v_coord)))
        rows.append(row)

    for a_row, b_row in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((a_row[k], a_row[k + 1], b_row[k + 1], b_row[k]))
    if cap_start:
        g.faces.append(tuple(rows[0][n - 1 :: -1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:n]))


def add_light_wafer_slab(
    g,
    center,
    rot_mat,
    sx,
    sy,
    th,
    grid_step=16.0,
    top_col=WAFFLE_GOLD,
    edge_col=WAFFLE_EDGE,
    taper_bottom=1.0,
):
    """Tri-efficient bevelled golden waffle plate (~44 tris). Local +Z is the outward textured face."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    hx, hy, hz = sx * 0.5, sy * 0.5, th * 0.5
    cham = min(5.0, hx * 0.28, hy * 0.28)
    levels = [
        (-hz, 0.88, edge_col, False),
        (-hz * 0.48, 1.00, edge_col, False),
        (hz * 0.52, 1.00, top_col, True),
        (hz, 0.90, top_col, True),
    ]
    rows = []
    for lz, sc, col, use_uv in levels:
        x_top = hx * sc
        x_bot = hx * sc * taper_bottom
        yy = hy * sc
        c_t = min(cham * sc, x_top * 0.45)
        c_b = min(cham * sc, x_bot * 0.45)
        pts_2d = [
            (x_top - c_t, yy),
            (x_top, yy - c_t),
            (x_bot, -yy + c_b),
            (x_bot - c_b, -yy),
            (-x_bot + c_b, -yy),
            (-x_bot, -yy + c_b),
            (-x_top, yy - c_t),
            (-x_top + c_t, yy),
        ]
        row = []
        for px, py in pts_2d:
            uv = pastry(px, py, grid_step, holes=False) if use_uv else (0.5, 0.07)
            row.append(g.point(center + rm @ V((px, py, lz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_frosting_anklet(g, center, r_major=26.0, r_minor=7.2, lobes=8):
    """Single-loft scalloped piped white frosting ruffle encircling top of hoof."""
    center = V(center)
    n = lobes * 2
    rows = []
    for i in range(n):
        a = tau * i / n
        ca, sa = cos(a), sin(a)
        lobe_sc = 1.18 if i % 2 == 0 else 0.86
        row = []
        for b in angles(6):
            cb, sb = cos(b), sin(b)
            r = r_major * (0.94 + 0.08 * (1 if i % 2 == 0 else -1)) + (r_minor * lobe_sc) * cb
            pz = (r_minor * lobe_sc * 1.12) * sb + (1.5 if i % 2 == 0 else -1.0)
            col = tint(WHIP_SHADE, WHIP_HI, smooth(sb * 0.5 + 0.58))
            row.append(g.point(center + V((r * ca, r * sa, pz)), col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)


def add_choco_block_hoof(g, ground_center, yaw_deg=0.0):
    """Beveled trapezoidal milk-chocolate candy hoof grounded cleanly at Z=0."""
    c = V(ground_center)
    rm = rotation(z=yaw_deg)
    levels = [
        (0.0, 31.0, 34.0, CHOCO_DARK),
        (6.0, 34.5, 37.5, CHOCO_BASE),
        (36.0, 27.0, 29.5, CHOCO_MID),
        (46.0, 23.0, 25.0, CHOCO_TOP),
        (52.0, 19.5, 21.0, CHOCO_TOP),
    ]
    rows = []
    for lz, hx, hy, col in levels:
        pts_2d = [
            (hx, hy * 0.54),
            (hx * 0.58, hy),
            (-hx * 0.58, hy),
            (-hx, hy * 0.54),
            (-hx, -hy * 0.54),
            (-hx * 0.58, -hy),
            (hx * 0.58, -hy),
            (hx, -hy * 0.54),
        ]
        rows.append([g.point(c + rm @ V((px, py, lz)), col, "Root") for px, py in pts_2d])
    g.loft(rows)


def add_cupcake_hoof(g, ground_center, n_flutes=11):
    """Fluted chocolate Reese's / cupcake-liner hoof (back-left leg signature!) grounded at Z=0."""
    c = V(ground_center)
    n = n_flutes * 2
    levels = [
        (0.0, 26.0, CHOCO_DARK, False),
        (5.0, 28.5, CHOCO_BASE, True),
        (40.0, 35.0, CHOCO_MID, True),
        (48.0, 36.0, CHOCO_TOP, True),
        (52.0, 30.0, CHOCO_TOP, False),
    ]
    rows = []
    for lz, rad, col, fluted in levels:
        row = []
        for i in range(n):
            a = tau * i / n
            sc = (1.0 + (0.072 if i % 2 == 0 else -0.058)) if fluted else 1.0
            c_use = tint(col, CHOCO_DARK, 0.30) if (fluted and i % 2 == 1) else col
            row.append(g.point(c + V((rad * sc * cos(a), rad * sc * sin(a), lz)), c_use, "Root"))
        rows.append(row)
    g.loft(rows)


def build_torso(g):
    """Compact plump pony torso with waffle chest/shoulder armor, biscuit belly wrap, pink saddle & 2x3 chocolate bars."""
    tc = V((0, 12, 344))
    trot = rotation(x=-5)

    def tp(x, y, z):
        return tc + trot @ V((x, y, z))

    # 1) Plump smooth vanilla-cream core torso
    g.egg(
        tc,
        (106, 170, 96),
        lambda q: tint(CREAM_WARM, CREAM_HI, smooth(q.z * 0.55 + 0.45)),
        "Root",
        22,
        13,
        rot=trot,
    )
    g.egg(
        tp(0, -112, -6),
        (90, 72, 82),
        lambda q: tint(CREAM_WARM, CREAM_HI, smooth(q.z * 0.5 + 0.48)),
        "Root",
        14,
        9,
        rot=trot,
    )
    g.egg(
        tp(0, 110, 4),
        (96, 76, 86),
        lambda q: tint(CREAM_WARM, CREAM_HI, smooth(q.z * 0.55 + 0.45)),
        "Root",
        14,
        9,
        rot=trot,
    )

    # 2) Tailored golden baked biscuit / sponge belly wrap (tucked neatly beneath the upper flank waffle pads!)
    band_rows = []
    y_slices = [(-60, 0.96), (-38, 1.032), (0, 1.044), (38, 1.032), (60, 0.96)]
    for ly, sc in y_slices:
        frac_y = ly / 170.0
        env = sqrt(max(0.15, 1.0 - frac_y * frac_y))
        rx = 106.0 * env * sc
        rz = 96.0 * env * sc
        row = []
        for a in angles(18):
            ca, sa = cos(a), sin(a)
            # Smoothly tuck top crest inside the core so NO dark biscuit lip pokes above the saddle!
            z_mod = rz * sa * (0.86 if sa > 0.55 else 1.0)
            q = V((rx * ca, ly, z_mod))
            col = tint(BISCUIT_RIM, BISCUIT_LT, smooth(sa * 0.45 + 0.52))
            uv = pastry(ly, a * 58.0, 26.0, holes=True)
            row.append(g.point(tp(q.x, q.y, q.z), col, "Root", uv))
        band_rows.append(row)
    g.loft(band_rows)

    # 3) Upper-flank horizontal golden waffle pads bordering the top of the biscuit belly wrap
    for sx, _ in SIDES:
        pad_c = tp(sx * 99, 2, 44)
        out_dir = trot @ V((sx * 0.90, 0.0, 0.44))
        mat_p, _, _, _ = basis_from_forward(out_dir)
        add_light_wafer_slab(g, pad_c, mat_p, 108, 60, 15, grid_step=15.0)

    # 4) Strawberry-pink saddle pad on mid-back + golden wafer tile on rear croup
    g.egg(
        tp(0, 0, 92),
        (76, 62, 22),
        lambda q: tint(SADDLE_PINK, SADDLE_PINK_HI, smooth(q.z * 0.65 + 0.35)),
        "Root",
        16,
        8,
        rot=trot,
    )
    g.ring(tp(0, 0, 92), 68, 7.5, BISCUIT_RIM, "Root", rot=trot, n=18, m=5)
    add_light_wafer_slab(g, tp(0, 94, 86), trot @ rotation(x=14), 66, 52, 13, grid_step=14.0)

    # 5) Broad inverted-trapezoid golden waffle CHEST SHIELD sitting cleanly BELOW the lower pink marshmallow!
    chest_n = trot @ V((0.0, -0.82, -0.57))
    chest_mat, _, _, _ = basis_from_forward(chest_n)
    add_light_wafer_slab(g, tp(0, -158, -56), chest_mat, 106, 64, 15, grid_step=14.0, taper_bottom=0.40)

    # Proud angled rectangular golden SHOULDER WAFER PLATES right beneath the peppermint collar!
    for sx, _ in SIDES:
        sh_n = trot @ V((sx * 0.78, -0.58, 0.24))
        sh_mat, _, _, _ = basis_from_forward(sh_n)
        sh_rot = sh_mat @ rotation(z=sx * 32)
        add_light_wafer_slab(g, tp(sx * 84, -104, 18), sh_rot, 96, 52, 15, grid_step=14.0)

    # 6) Iconic 2x3 dark/milk chocolate bar mounted flush on BOTH hindquarters (±X)!
    for sx, _ in SIDES:
        bar_c = tp(sx * 95, 110, -6)
        bar_rot = trot @ rotation(z=sx * -13) @ rotation(y=sx * 8)
        hx, hy, hz = 8.0, 39.0, 49.0
        b_rows = [
            [
                g.point(bar_c + bar_rot @ V((-sx * hx, sy * hy, sz * hz)), CHOCO_TRENCH, "Root")
                for sy, sz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]
            ],
            [
                g.point(bar_c + bar_rot @ V((sx * hx, sy * hy, sz * hz)), CHOCO_TRENCH, "Root")
                for sy, sz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]
            ],
        ]
        g.loft(b_rows)
        for r_i in range(3):
            for c_i in range(2):
                ly = -18 + c_i * 36
                lz = -30 + r_i * 30
                sq_p = bar_c + bar_rot @ V((sx * 6.5, ly, lz))
                add_chocolate_tablet(
                    g,
                    sq_p,
                    bar_rot,
                    31,
                    26,
                    depth=13,
                    normal_axis="x",
                    normal_sign=sx,
                )

    return tc, trot


def build_legs_and_hooves(g, tc, trot):
    """Articulated dual-stick candy legs with diagonal rear-thigh wafers, frosting cuffs, 3 choco hooves & 1 cupcake hoof."""

    def tp(x, y, z):
        return tc + trot @ V((x, y, z))

    # 1) FRONT-RIGHT LEG (-X)
    fr_hip = tp(-62, -116, -42)
    fr_knee = V((-66, -134, 174))
    fr_ankle = V((-66, -138, 52))
    fr_hoof = V((-66, -138, 0))
    helical_stripe_tube(
        g, [fr_hip + V((-4, -12, 16)), fr_knee + V((-4, -11, -3))], 13.5, n=8, steps=1, period=19.0, v_coord=0.021,
        col_fn=lambda t, a: WAFER_STICK,
    )
    helical_stripe_tube(
        g, [fr_hip + V((9, 12, 18)), fr_knee + V((7, 11, -3))], 12.5, n=8, steps=1, period=21.0, v_coord=0.91,
    )
    helical_stripe_tube(
        g, [fr_knee + V((-5, -9, 6)), fr_ankle + V((-5, -8, -5))], 13.0, n=8, steps=1, period=18.0, v_coord=0.021,
        col_fn=lambda t, a: WAFER_STICK,
    )
    g.tube(
        [fr_knee + V((8, 9, 6)), fr_ankle + V((8, 8, -5))],
        [12.0, 12.0],
        lambda t, a: tint(CREAM_WARM, WHIP_HI, smooth(sin(a) * 0.5 + 0.55)),
        "Root",
        n=8,
    )
    g.egg(fr_knee, (19, 20, 10), CREAM, "Root", 8, 5)
    add_frosting_anklet(g, fr_ankle + V((0, 0, -1)), r_major=25.5, r_minor=7.0, lobes=8)
    add_choco_block_hoof(g, fr_hoof, yaw_deg=-10.0)

    # 2) FRONT-LEFT LEG (+X)
    fl_hip = tp(62, -108, -42)
    fl_knee = V((66, -120, 174))
    fl_ankle = V((66, -124, 52))
    fl_hoof = V((66, -124, 0))
    helical_stripe_tube(
        g, [fl_hip + V((2, -12, 18)), fl_knee + V((2, -11, -3))], 14.0, n=8, steps=1, period=18.0, v_coord=0.021,
        col_fn=lambda t, a: WAFER_STICK,
    )
    helical_stripe_tube(
        g, [fl_hip + V((-9, 13, 20)), fl_knee + V((-6, 12, -3))], 13.0, n=8, steps=1, period=20.0, v_coord=0.91,
    )
    g.tube(
        [fl_knee + V((4, -9, 6)), fl_ankle + V((4, -8, -5))],
        [14.0, 13.5],
        lambda t, a: tint(CARAMEL_BASE, CARAMEL_HI, smooth(cos(a) * 0.45 + 0.55)),
        "Root",
        n=9,
    )
    helical_stripe_tube(
        g, [fl_knee + V((-7, 10, 6)), fl_ankle + V((-7, 9, -5))], 12.6, n=8, steps=1, period=19.0, v_coord=0.91,
    )
    g.egg(fl_knee, (20, 21, 10), CREAM, "Root", 8, 5)
    add_frosting_anklet(g, fl_ankle + V((0, 0, -1)), r_major=26.5, r_minor=7.2, lobes=8)
    add_choco_block_hoof(g, fl_hoof, yaw_deg=10.0)

    def add_rear_thigh_wafer(hip_p, hock_p, sx):
        p0 = hip_p + V((sx * 2, -14, 14))
        p1 = hock_p + V((sx * 2, -12, -2))
        mid = p0.lerp(p1, 0.5)
        tang = (p1 - p0).normalized()
        out_n = V((sx * 0.96, -0.24, 0.0)).normalized()
        out_n = (out_n - tang * out_n.dot(tang)).normalized()
        side_x = tang.cross(out_n).normalized()
        rm = Matrix((side_x, tang, out_n)).transposed()
        add_light_wafer_slab(g, mid, rm, 38.0, (p1 - p0).length, 14.0, grid_step=14.0)

    # 3) BACK-RIGHT LEG (-X)
    br_hip = tp(-64, 102, -38)
    br_hock = V((-68, 134, 176))
    br_ankle = V((-68, 126, 52))
    br_hoof = V((-68, 126, 0))
    add_rear_thigh_wafer(br_hip, br_hock, -1)
    helical_stripe_tube(
        g, [br_hip + V((6, 14, 16)), br_hock + V((6, 10, -3))], 13.0, n=8, steps=1, period=20.0, v_coord=0.91,
    )
    g.tube(
        [br_hock + V((-4, -9, 6)), br_ankle + V((-4, -8, -5))],
        [13.2, 12.8],
        lambda t, a: tint(CHOCO_MID, BISCUIT, smooth(cos(a) * 0.4 + 0.5)),
        "Root",
        n=8,
    )
    helical_stripe_tube(
        g, [br_hock + V((7, 10, 6)), br_ankle + V((7, 9, -5))], 12.4, n=8, steps=1, period=19.0, v_coord=0.91,
    )
    g.egg(br_hock, (19, 21, 10), CREAM, "Root", 8, 5)
    add_frosting_anklet(g, br_ankle + V((0, 0, -1)), r_major=25.5, r_minor=7.0, lobes=8)
    add_choco_block_hoof(g, br_hoof, yaw_deg=-8.0)

    # 4) BACK-LEFT LEG (+X) — hero butterscotch stick + fluted chocolate cupcake hoof!
    bl_hip = tp(64, 110, -38)
    bl_hock = V((68, 144, 176))
    bl_ankle = V((68, 136, 52))
    bl_hoof = V((68, 136, 0))
    add_rear_thigh_wafer(bl_hip, bl_hock, 1)
    helical_stripe_tube(
        g, [bl_hip + V((-6, 14, 16)), bl_hock + V((-6, 10, -3))], 13.0, n=8, steps=1, period=20.0, v_coord=0.91,
    )
    helical_stripe_tube(
        g, [bl_hock + V((4, -9, 6)), bl_ankle + V((4, -8, -5))], 13.8, n=8, steps=1, period=18.0, v_coord=0.021,
        col_fn=lambda t, a: GOLD_STICK,
    )
    helical_stripe_tube(
        g, [bl_hock + V((-7, 10, 6)), bl_ankle + V((-7, 9, -5))], 12.6, n=8, steps=1, period=19.0, v_coord=0.91,
    )
    g.egg(bl_hock, (20, 22, 10), CREAM, "Root", 8, 5)
    add_frosting_anklet(g, bl_ankle + V((0, 0, -1)), r_major=28.5, r_minor=7.5, lobes=9)
    add_cupcake_hoof(g, bl_hoof, n_flutes=11)


def build_neck_and_collar(g, tc, trot):
    """Cute compact pony neck with plump stacked pink/white marshmallows and draped peppermint collar."""

    def tp(x, y, z):
        return tc + trot @ V((x, y, z))

    neck_base = tp(0, -114, 42)
    neck_mid = V((0, -138, 466))
    neck_top = V((0, -148, 560))

    g.tube(
        [neck_base + V((0, 8, -22)), neck_base + V((0, -4, 16)), neck_mid, neck_top],
        [(76, 82), (68, 74), (58, 64), (56, 60)],
        lambda t, a: tint(CREAM_WARM, CREAM_HI, smooth(cos(a) * 0.4 + 0.55)),
        "Root",
        n=13,
        steps=2,
    )

    # Stacked pillowy marshmallows — lower pink marshmallow sits cleanly ABOVE the waffle chest shield!
    marsh_specs = [
        (V((0, -180, 366)), (38, 25, 21), -10, MARSH_PINK, MARSH_PINK_SH),   # upper chest pink marshmallow
        (V((0, -184, 438)), (36, 25, 20), -5, MARSH_WHITE, MARSH_WHITE_SH),  # mid white marshmallow
        (V((0, -188, 480)), (35, 24, 19), -2, MARSH_PINK, MARSH_PINK_SH),    # upper pink marshmallow
        (V((0, -190, 518)), (32, 22, 16), 4, MARSH_WHITE, MARSH_WHITE_SH),   # top cream marshmallow under chin
    ]
    for mc, mrad, mx, col, sh in marsh_specs:
        g.egg(
            mc,
            mrad,
            lambda q, c=col, s=sh: tint(s, c, smooth(q.z * 0.5 + (-q.y) * 0.35 + 0.55)),
            "Root",
            12,
            7,
            rot=rotation(x=mx),
            shape=0.76,
        )

    # Draped red/white helical peppermint candy-cane collar curving cleanly around base of neck!
    collar_pts = []
    n_c = 14
    for i in range(n_c + 1):
        a = tau * i / n_c
        ca, sa = cos(a), sin(a)
        front_w = max(0.0, -sa)
        rx = 76.0 + 13.0 * front_w
        ry = 78.0 + 14.0 * front_w
        cx = rx * ca
        cy = -122.0 + ry * sa
        cz = 434.0 - 40.0 * (front_w ** 1.35)
        collar_pts.append(V((cx, cy, cz)))
    helical_stripe_tube(
        g,
        collar_pts,
        14.5,
        n=8,
        steps=2,
        period=24.0,
        twist_turns=1.0,
        v_coord=0.91,
        cap_start=False,
        cap_end=False,
    )

    return neck_top


def build_head_and_mane(g, neck_top):
    """Radiant chibi pony head, prominent rosy blush cheeks, big sparkling eyes, waffle horn, coiled cream swirl & lush mane."""
    hc = neck_top + V((0, -14, 80))
    hrot = rotation(x=-4)

    def hp(x, y, z):
        return hc + hrot @ V((x, y, z))

    # 1) Plump sculpted pony cranium + rounded cheeks
    g.egg(
        hc,
        (114, 120, 116),
        lambda q: tint(CREAM_WARM, CREAM_HI, smooth(q.z * 0.52 + (-q.y) * 0.25 + 0.45)),
        "Root",
        24,
        14,
        rot=hrot,
    )
    for sx, _ in SIDES:
        g.egg(
            hp(sx * 64, -44, -28),
            (54, 62, 54),
            lambda q: tint(CREAM_WARM, CREAM, smooth(q.z * 0.5 + 0.5)),
            "Root",
            12,
            7,
            rot=hrot,
        )

    # 2) Soft rounded creamy-white pony muzzle + warm upturned smiling open mouth + tongue!
    g.egg(
        hp(0, -110, -34),
        (72, 58, 48),
        lambda q: tint(MUZZLE_BASE, MUZZLE_HI, smooth(q.z * 0.55 + (-q.y) * 0.35 + 0.5)),
        "Root",
        18,
        11,
        rot=hrot @ rotation(x=6),
    )
    g.egg(hp(0, -132, -21), (58, 36, 24), MUZZLE_HI, "Root", 14, 8, rot=hrot)
    for sx, _ in SIDES:
        g.egg(
            hp(sx * 22, -163, -17),
            (8.2, 5.0, 6.0),
            NOSTRIL_COL,
            "Root",
            8,
            5,
            rot=hrot @ rotation(z=sx * 22),
        )

    # Cheerful wide U-shaped smile cavity + pink tongue + curved upper smile rim
    g.egg(hp(0, -135, -56), (48, 28, 23), MOUTH_DARK, "Root", 14, 8, rot=hrot @ rotation(x=8))
    g.egg(
        hp(0, -143, -63),
        (34, 20, 13),
        lambda q: tint(TONGUE_COL, TONGUE_HI, smooth((-q.y) * 0.5 + 0.45)),
        "Root",
        10,
        6,
        rot=hrot @ rotation(x=6),
    )
    g.egg(hp(0, -124, -77), (48, 34, 15), MUZZLE_BASE, "Root", 12, 6, rot=hrot)
    smile_rim = [
        hp(-54, -122, -32),
        hp(-38, -148, -44),
        hp(0, -159, -42),
        hp(38, -148, -44),
        hp(54, -122, -32),
    ]
    g.tube(smile_rim, [5.4, 6.0, 5.8, 6.0, 5.4], MUZZLE_HI, "Root", n=6, steps=2)

    # 3) Neat pillowy white MARSHMALLOW square resting right on the nose bridge!
    g.egg(
        hp(0, -110, 10),
        (31, 24, 20),
        lambda q: tint(MARSH_WHITE_SH, MARSH_WHITE, smooth(q.z * 0.55 + (-q.y) * 0.35 + 0.55)),
        "Root",
        14,
        8,
        rot=hrot @ rotation(x=-24),
        shape=0.70,
    )

    # 4) BIG sparkling sky-teal cartoon eyes (`add_goofy_eye`) + warm lashes + PROMINENT ROSY BLUSH CHEEKS!
    for sx, _ in SIDES:
        eye_c = hp(sx * 68, -80, 22)
        look_dir = hrot @ V((sx * 0.42, -0.90, 0.05))
        # r=38.0, iris_scale=0.46 => rim_r/r=0.512, seat=32.65 => iris_top=38.85 > 38.0 (ZERO sclera poke-through!)
        add_goofy_eye(
            g,
            eye_c,
            38.0,
            EYE_IRIS,
            EYE_RIM,
            look_dir,
            side_sign=sx,
            iris_scale=0.46,
            dark_pupil=0.25,
            sclera_col="fffaff",
            sclera_n=18,
            sclera_m=11,
        )
        # Soft dark-brown upper eyelid hugging the upper sclera rim + 2 upturned lashes
        _, r_v, u_v, f_v = basis_from_forward(look_dir)
        lid_pts = [
            eye_c + f_v * 21.0 + u_v * 24.0 + r_v * (-sx * 25.0),
            eye_c + f_v * 26.0 + u_v * 31.5 + r_v * (sx * 4.0),
            eye_c + f_v * 22.0 + u_v * 23.0 + r_v * (sx * 30.0),
            eye_c + f_v * 15.0 + u_v * 30.5 + r_v * (sx * 42.0),
        ]
        g.tube(lid_pts, [4.0, 5.2, 4.6, 1.5], LASH_COL, "Root", n=6, steps=2)
        g.tube(
            [
                eye_c + f_v * 18.0 + u_v * 12.5 + r_v * (sx * 33.0),
                eye_c + f_v * 13.0 + u_v * 19.0 + r_v * (sx * 44.0),
            ],
            [3.6, 1.3],
            LASH_COL,
            "Root",
            n=5,
            steps=1,
        )

        # Tiny arched warm-tan eyebrow peeking neatly above eye
        g.tube(
            [hp(sx * 46, -104, 66), hp(sx * 68, -96, 72), hp(sx * 88, -82, 65)],
            [3.0, 4.2, 2.5],
            CREAM_SHADE,
            "Root",
            n=5,
            steps=1,
        )

        # PROMINENT rosy strawberry-pink blush circles sitting PROUD on outer cheek surface (zero clipping!)
        blush_n = hrot @ V((sx * 0.68, -0.73, -0.05))
        blush_mat, _, _, _ = basis_from_forward(blush_n)
        blush_pos = hp(sx * 90, -86, -26) + blush_n * 8.0
        g.egg(
            blush_pos,
            (28, 26, 13),
            lambda q: tint(BLUSH_BASE, BLUSH_HI, smooth(q.y * 0.55 + q.z * 0.35 + 0.42)),
            "Root",
            14,
            7,
            rot=blush_mat,
        )

    # 5) Pointed cream pony ears with rose-pink inner hollows
    for sx, _ in SIDES:
        ear_base = hp(sx * 84, -4, 88)
        ear_tip = hp(sx * 124, 0, 194)
        g.tube(
            [ear_base, ear_base.lerp(ear_tip, 0.5) + V((sx * 6, 4, 0)), ear_tip],
            [(32, 22), (27, 17), (5, 4)],
            lambda t, a: tint(CREAM_WARM, CREAM_HI, smooth(t * 0.5 + 0.4)),
            "Root",
            n=9,
            steps=2,
        )
        in_base = hp(sx * 83, -17, 96)
        in_tip = hp(sx * 115, -11, 174)
        g.tube(
            [in_base, in_base.lerp(in_tip, 0.5) + V((sx * 3, -2, 0)), in_tip],
            [(18, 8), (15, 6), (3, 2)],
            lambda t, a: tint(EAR_INNER_DK, EAR_INNER, smooth(t * 0.6 + 0.3)),
            "Root",
            n=7,
            steps=2,
        )

    # 6) Chunky golden WAFFLE-CONE Unicorn Horn + Plump coiled 3-tier WHIPPED-CREAM Dollop behind it!
    horn_base = hp(0, -48, 96)
    horn_tip = hp(0, -76, 276)
    horn_rows = []
    n_h = 14
    tang = (horn_tip - horn_base).normalized()
    ax = X
    ot = tang.cross(ax).normalized()
    for i in range(8):
        t = i / 7.0
        p = horn_base.lerp(horn_tip, t)
        rad = max(3.6, 45.0 * (1.0 - 0.92 * (t ** 0.95)))
        row = []
        for a in angles(n_h):
            pos = p + (cos(a) * ax + sin(a) * ot) * rad
            col = tint(WAFFLE_HORN_DK, WAFFLE_HORN, smooth(t * 0.32 + (-sin(a)) * 0.35 + 0.5))
            uv = pastry(a * 28.0, t * 165.0, 19.0, holes=False)
            row.append(g.point(pos, col, "Root", uv))
        horn_rows.append(row)
    g.loft(horn_rows)
    g.egg(horn_tip, 4.0, WAFFLE_HORN, "Root", 6, 4)

    # Plump, rounded 3-tier piped soft-serve WHIPPED-CREAM dollop (shorter & cozier than horn!)
    wc_base = hp(0, 24, 90)
    wc_levels = [
        # (dz, r_xy, flute_amp, x_shift, y_shift)
        (0.0, 56.0, 0.06, 0.0, 0.0),
        (18.0, 58.0, 0.11, 0.0, 0.0),
        (36.0, 44.0, 0.08, -1.0, 2.0),
        (54.0, 46.0, 0.12, -2.0, 3.0),
        (72.0, 32.0, 0.09, -1.0, 4.0),
        (88.0, 30.0, 0.11, 1.0, 5.0),
        (106.0, 15.0, 0.06, 5.0, 8.0),
        (120.0, 5.5, 0.0, 11.0, 14.0),
    ]
    wc_rows = []
    n_wc = 14
    for idx_w, (dz, rad, famp, xs, ys) in enumerate(wc_levels):
        twist = idx_w * 0.50
        row = []
        for k in range(n_wc):
            a = tau * k / n_wc
            sc = 1.0 + famp * cos(6.0 * a + twist)
            q = V((xs + rad * sc * cos(a), ys + rad * sc * sin(a), dz))
            col = tint(WHIP_SHADE, WHIP_HI, smooth(0.55 + 0.35 * cos(6.0 * a + twist) + idx_w * 0.04))
            row.append(g.point(wc_base + hrot @ q, col, "Root"))
        wc_rows.append(row)
    g.loft(wc_rows)
    g.egg(wc_base + hrot @ V((12.0, 15.0, 122.0)), 5.2, WHIP_HI, "Root", 6, 4)

    # 7) SILKY ORGANIC S-WAVED PASTEL RAINBOW MANE (bumped n=8 for plush smooth shading!)
    def add_mane_lock(local_pts, radii, col, n=8, steps=2):
        world_pts = [hp(*p) for p in local_pts]
        g.tube(
            world_pts,
            radii,
            lambda t, a, c=col: tint(c, MANE_SHADE, 0.20 * max(0.0, -sin(a))),
            "Root",
            n=n,
            steps=steps,
        )

    # A) Forehead Sweeping Bangs (framing horn base & brows with dreamy curled tips!)
    add_mane_lock(
        [(18, -32, 110), (-16, -86, 102), (-86, -86, 76), (-134, -62, 42), (-158, -42, 66)],
        [18, 30, 32, 22, 6],
        MANE_PINK,
    )
    add_mane_lock(
        [(8, -42, 98), (-34, -96, 86), (-98, -90, 56), (-134, -74, 34)],
        [14, 22, 22, 8],
        MANE_YELLOW,
    )
    add_mane_lock(
        [(-14, -42, 106), (34, -94, 92), (82, -88, 66), (104, -66, 76)],
        [15, 25, 22, 8],
        MANE_BLUE,
    )
    add_mane_lock(
        [(10, -28, 114), (62, -72, 106), (106, -42, 82), (120, -18, 56)],
        [18, 26, 24, 12],
        MANE_PINK_HI,
    )

    # B) Lush S-Waved Side Curtains (sweeping cleanly BEHIND prominent rosy cheeks & flaring out into shoulder curls!)
    for sx, _ in SIDES:
        add_mane_lock(
            [
                (sx * 42, -6, 108),
                (sx * 112, 18, 58),
                (sx * 140, 26, -16),
                (sx * 124, -18, -108),
                (sx * 112, -46, -182),
                (sx * 138, -62, -196),
            ],
            [18, 30, 35, 31, 21, 6],
            MANE_PINK if sx > 0 else MANE_PINK_HI,
        )
        add_mane_lock(
            [
                (sx * 36, 22, 106),
                (sx * 102, 48, 52),
                (sx * 128, 56, -26),
                (sx * 110, 12, -118),
                (sx * 98, -14, -194),
                (sx * 124, -30, -206),
            ],
            [18, 29, 32, 28, 19, 6],
            MANE_YELLOW,
        )
        add_mane_lock(
            [
                (sx * 30, 50, 98),
                (sx * 88, 76, 38),
                (sx * 112, 84, -44),
                (sx * 94, 42, -134),
                (sx * 88, 14, -206),
                (sx * 112, -4, -214),
            ],
            [17, 27, 30, 26, 17, 6],
            MANE_BLUE,
        )
        add_mane_lock(
            [
                (sx * 24, 72, 82),
                (sx * 68, 98, 16),
                (sx * 88, 100, -68),
                (sx * 78, 62, -152),
                (sx * 98, 40, -204),
            ],
            [16, 26, 28, 22, 8],
            MANE_MINT,
        )
        add_mane_lock(
            [
                (sx * 48, 56, 72),
                (sx * 106, 86, 2),
                (sx * 126, 78, -82),
                (sx * 106, 34, -158),
                (sx * 126, 16, -172),
            ],
            [16, 26, 27, 20, 6],
            MANE_LILAC,
        )

    # C) Seamless Rounded Back-of-Head & Back-of-Neck Mane Crest
    add_mane_lock(
        [(0, 42, 108), (0, 102, 62), (0, 122, -22), (0, 106, -118), (0, 82, -198)],
        [24, 38, 40, 34, 14],
        MANE_PINK,
    )
    add_mane_lock(
        [(-26, 52, 98), (-34, 104, 42), (-36, 118, -42), (-28, 98, -134), (-20, 74, -206)],
        [20, 30, 32, 26, 11],
        MANE_YELLOW,
    )
    add_mane_lock(
        [(26, 52, 98), (34, 104, 42), (36, 118, -42), (28, 98, -134), (20, 74, -206)],
        [20, 30, 32, 26, 11],
        MANE_BLUE,
    )


def build_tail(g, tc, trot):
    """Joyful high-arched rainbow ribbon tail hugged by a billowing pastel cotton-candy cloud plume with sassy curl tip!"""
    root = tc + trot @ V((0, 162, 36))

    # Higher, rounder S-curve arch dropping cleanly & curling tightly upward into a charming hook tip!
    spine_pts = [
        root + V((0, -12, -4)),
        root + V((0, 52, 72)),
        root + V((4, 136, 68)),
        root + V((8, 190, -18)),
        root + V((4, 174, -126)),
        root + V((0, 214, -198)),
        root + V((-4, 282, -176)),
        root + V((-6, 294, -118)),
    ]

    # 1) Vibrant inner 4-color rainbow stripe ribbon clearly visible beneath the cloud arch!
    for idx, col in enumerate(TAIL_RIBBON_COLS):
        dz = (1.5 - idx) * 14.0
        dy = (idx - 1.5) * 6.0
        pts = [
            p + V((0, dy * (1.0 - 0.52 * (i / (len(spine_pts) - 1))), dz * (1.0 - 0.44 * (i / (len(spine_pts) - 1)))))
            for i, p in enumerate(spine_pts)
        ]
        rads = [13, 18, 20, 19, 17, 14, 11, 5]
        g.tube(
            pts,
            rads,
            lambda t, a, c=col: tint(c, MANE_SHADE, 0.14 * max(0.0, -sin(a))),
            "Root",
            n=7,
            steps=2,
        )

    # 2) COHESIVE BILLOWY PASTEL COTTON-CANDY CLOUD PLUME!
    def pastel_cloud_col(t, a):
        stops = [MANE_PINK_HI, MANE_PINK, MANE_YELLOW, MANE_BLUE, MANE_LILAC, MANE_PINK]
        pos = max(0.0, min(1.0, t)) * (len(stops) - 1)
        idx0 = min(len(stops) - 2, int(pos))
        frac = pos - idx0
        base = tint(stops[idx0], stops[idx0 + 1], frac)
        return tint(base, WHIP_HI, 0.24 * smooth(sin(a) * 0.5 + 0.5))

    outer_pts = [
        root + V((0, 4, 38)),
        root + V((0, 68, 114)),
        root + V((4, 162, 112)),
        root + V((8, 234, 24)),
        root + V((4, 232, -88)),
        root + V((0, 246, -182)),
        root + V((-4, 298, -176)),
        root + V((-6, 306, -114)),
    ]
    dense_cloud = spline(outer_pts, 3)
    cloud_rads = []
    m_c = len(dense_cloud)
    for i in range(m_c):
        t = i / max(1, m_c - 1)
        env = sin(pi * (0.14 + 0.82 * t))
        billow = 1.0 + 0.26 * sin(t * pi * 8.0)
        r_xy = max(8.0, (48.0 * env + 8.0) * billow)
        r_z = max(8.0, (45.0 * env + 7.0) * billow)
        cloud_rads.append((r_xy, r_z))
    g.tube(dense_cloud, cloud_rads, pastel_cloud_col, "Root", n=10, steps=1)

    # Integrated side-fluff cloud braids hugging left & right cheeks of the main cloud plume!
    for sx, col_shift in [(-1, 0.12), (1, -0.10)]:
        side_pts = [
            root + V((sx * 26, 34, 84)),
            root + V((sx * 40, 136, 94)),
            root + V((sx * 42, 210, 6)),
            root + V((sx * 34, 206, -104)),
            root + V((sx * 22, 240, -172)),
            root + V((sx * 8, 290, -152)),
        ]
        sd = spline(side_pts, 2)
        sr = []
        for i in range(len(sd)):
            t = i / max(1, len(sd) - 1)
            env = sin(pi * (0.12 + 0.82 * t))
            billow = 1.0 + 0.24 * cos(t * pi * 7.0 + sx)
            sr.append(max(7.0, (34.0 * env + 6.0) * billow))
        g.tube(
            sd,
            sr,
            lambda t, a, sh=col_shift: pastel_cloud_col(t + sh, a),
            "Root",
            n=8,
            steps=1,
        )


def build():
    g = CandyShowcase("horse", unit=0.001, triangle_budget=18000)

    tc, trot = build_torso(g)
    build_legs_and_hooves(g, tc, trot)
    neck_top = build_neck_and_collar(g, tc, trot)
    build_head_and_mane(g, neck_top)
    build_tail(g, tc, trot)

    g.export_showcase(target_height=980, ground=True)


if __name__ == "__main__":
    build()
