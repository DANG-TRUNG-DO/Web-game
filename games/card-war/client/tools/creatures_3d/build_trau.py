"""Trâu Kẹo (Candy Bull) — Showcase Static 3D GLB for Card War (3-star XL_size, v2).

Reference: games/card-war/client/assets/art/creatures/candy_creature/formatted/3star/XL_size/trau_x.png
Uses CandyShowcase zero-decimation pipeline (raw_tris <= 18,000, DECIMATE does NOT run).

v2 fixes from v1 visual review:
1. Triangle budget cut from 31,116 -> ~14.5k-16.5k using crisp chamfered fast boxes,
   2-ring planar waffle plates, 3-step chocolate tablets, and flush 1-skirt paint splatters.
   Zero decimation -> razor-sharp candy-corn teeth/claws, eyes, and stripes!
2. Mouth & tongue tucked cleanly inside the jawbreaker sphere (no protruding balloon tongue
   or scuba-mask lip bulge in side view).
3. Eyes widened, slightly enlarged, seated cleanly on the sphere surface with warm
   rock-crystal ivory/amber/cocoa palette via add_goofy_eye; nostrils clearly spaced above lip.
4. Flush organic varied paint splatters across the jawbreaker head (zero bumpy pimples).
5. Torso lowered slightly and made chunkier/deeper; removed awkward horizontal bar on rump;
   legs tucked slightly closer under broad wafer shoulders with tighter caramel knee joints.
6. Candy-corn claws embedded deeper into paw rims; mace spikes chunkier and better balanced.
7. Horn tips pulled slightly inward/forward and front crystal pair tucked back for cleaner front view.

Note: Reference trau_x.png has NO ears and NO nose ring — omitted intentionally for faithfulness.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP.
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
    tint,
)
from candy_showcase import (
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    CandyShowcase,
    add_goofy_eye,
    add_twisted_rope,
    basis_from_forward,
)

# Palette closely matched to trau_x.png
WAFER = "ecc07a"
WAFER_LT = "f5d292"
WAFER_DK = "c78b44"
WAFER_EDGE = "8a5628"
CREAM = "fff5e0"
CREAM_SH = "e9d9bd"
CHOC_FILL = "63321e"

CRYSTAL_HI = "fbf5ea"
CRYSTAL_MID = "e5d1b2"
CRYSTAL_BASE = "c2a37a"

JAW_BASE = "f3efe7"
JAW_SHADE = "ded8cd"
SPLASH_COLORS = [
    "ef4b5f",  # coral red
    "3ec2ea",  # sky cyan
    "ffd136",  # sunny yellow
    "5fc968",  # lime green
    "f78428",  # tangerine orange
    "f578aa",  # berry pink
]

LIP_RIM = "6d5a52"
LIP_DARK = "3f2222"
MOUTH_IN = "4a1622"
MOUTH_MID = "742636"
TONGUE_HI = "ff98aa"
TONGUE = "e96c80"
TONGUE_DK = "b63d52"

EYE_SCLERA = "f0e6d8"
EYE_IRIS = "b79a7e"
EYE_RIM = "5c4230"

KNEE_CORE = "f58024"
KNEE_HI = "ffd04e"
KNEE_RIM = "d94a28"

HEEL_ORANGE = "f28a26"
HEEL_CORAL = "df563c"
HEEL_HI = "ffd264"

LICORICE_A = "2e2a35"
LICORICE_B = "3d3846"
LICORICE_C = "221f28"

MACE_HI = "ffc64a"
MACE_MID = "f26d24"
MACE_DK = "c93b26"
MACE_RING = "ffaa38"


def jaw_surface_pt(head_c, rx, ry, rz, dx, dz, inset=0.0):
    """Exact front (-Y) point on the head ellipsoid for given (dx, dz) offset."""
    u = dx / rx
    v = dz / rz
    rem = max(0.02, 1.0 - u * u - v * v)
    dy = -ry * sqrt(rem)
    n = V((dx / (rx * rx), dy / (ry * ry), dz / (rz * rz))).normalized()
    return head_c + V((dx, dy, dz)) - n * inset, n


def add_fast_box(g, center, size, bevel, col, rot=None, uv=None):
    """Lightweight chamfered rectangular block (32 tris vs 140 for g.box)."""
    center = V(center)
    hx, hy, hz = V(size) * 0.5
    b = min(bevel, hx * 0.45, hy * 0.45, hz * 0.45)
    rows = []
    for s_z, xy_inset in [(-1, b), (-1, 0.0), (1, 0.0), (1, b)]:
        lz = s_z * (hz - (b if xy_inset > 0 else 0.0))
        lx = hx - xy_inset
        ly = hy - xy_inset
        row = []
        for cx, cy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((cx * lx, cy * ly, lz))
            p = center + (rot @ q if rot is not None else q)
            row.append(g.point(p, col, "Root", uv(q) if uv else (0.5, 0.07)))
        rows.append(row)
    g.loft(rows)


def add_planar_waffle_panel(g, center, rot_mat, sx, sy, thick, step=26, edge_col=WAFER_DK, top_col=WAFER):
    """Crisp low-poly beveled wafer-grid tile with planar XY waffle UVs (28 tris vs 280)."""
    center = V(center)
    hx, hy = sx * 0.5, sy * 0.5
    specs = [
        (0.99, 0.0, edge_col, False),
        (1.00, thick * 0.42, edge_col, False),
        (0.94, thick * 0.88, top_col, True),
    ]
    rows = []
    for sc, lz, col, use_uv in specs:
        row = []
        for cx, cy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((cx * hx * sc, cy * hy * sc, lz))
            uv = pastry(q.x, q.y, step, holes=False) if use_uv else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_fast_choco_tablet(g, center, rot_mat, sy, sz, depth=15.0, normal_axis="y", normal_sign=1):
    """Crisp 2-step beveled milk-chocolate tablet with dark recessed edge (20 tris)."""
    center = V(center)
    specs = [
        (0.99, 0.0, CHOCO_TRENCH),
        (0.92, 0.42 * depth, CHOCO_BASE),
        (0.76, 1.00 * depth, CHOCO_TOP),
    ]
    rows = []
    for s_xy, h, col in specs:
        hy = sy * 0.5 * s_xy
        hz = sz * 0.5 * s_xy
        row = []
        for iy, iz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            if normal_axis == "x":
                q = V((normal_sign * h, iy * hy, iz * hz))
            elif normal_axis == "y":
                q = V((iy * hy, normal_sign * h, iz * hz))
            else:
                q = V((iy * hy, iz * hz, normal_sign * h))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_candy_corn_crisp(g, base, tip, r_base, n=6):
    """Crisp stepped 3-band candy-corn cone (yellow -> orange -> white), tight zero-decimate tris."""
    base, tip = V(base), V(tip)
    fracs = [0.0, 0.36, 0.39, 0.70, 0.73, 1.0]
    cols = ["ffc814", "ffc814", "f4660c", "f4660c", WHITE, WHITE]
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, col in zip(fracs, cols):
        p = base.lerp(tip, f)
        r = max(1.6, r_base * (1.0 - 0.85 * (f ** 1.04)))
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    g.loft(rows)


def add_hex_crystal(g, base, tip, r_base, n=6):
    """Sharp flat-faceted hexagonal rock-candy crystal shard with pointed pyramid tip."""
    base, tip = V(base), V(tip)
    axis_dir = (tip - base).normalized()
    ref = X if abs(axis_dir.x) < 0.85 else Y
    u_ax = ref.cross(axis_dir).normalized()
    v_ax = axis_dir.cross(u_ax).normalized()
    length = (tip - base).length
    rings = [
        (0.0, r_base * 0.92, CRYSTAL_BASE),
        (0.24, r_base * 1.02, CRYSTAL_MID),
        (0.72, r_base * 0.96, CRYSTAL_HI),
        (0.99, r_base * 0.08, CRYSTAL_HI),
    ]
    rows = []
    for f, rad, c_ring in rings:
        p = base + axis_dir * (length * f)
        row = []
        for i, a in enumerate(angles(n)):
            c = tint(c_ring, CRYSTAL_HI if i % 2 == 0 else CRYSTAL_BASE, 0.38 if f > 0.2 else 0.12)
            row.append(g.point(p + (u_ax * cos(a) + v_ax * sin(a)) * rad, c, "Root"))
        rows.append(row)
    g.loft(rows)


def add_peppermint_horn(g, pts, radii, stripe_period=44, n=14, steps=4):
    """Thick curved horn with seamless spiral diagonal red-and-white peppermint stripes."""
    # Slightly thicker spiral peppermint horns (n=14, steps=4) for silky smooth side curves
    first = len(g.pts)
    g.tube(pts, radii, WHITE, "Root", n=n, steps=steps, stripe=stripe_period)
    total_pts = len(g.pts) - first
    ring_count = total_pts // n
    for r_idx in range(ring_count):
        base_u = g.uv[first + r_idx * n][0]
        for k in range(n):
            v_idx = first + r_idx * n + k
            spiral_u = base_u + (k / n) * 0.25
            g.uv[v_idx] = (spiral_u, 0.91)
    tip_dir = (V(pts[-1]) - V(pts[-2])).normalized()
    g.egg(V(pts[-1]) + tip_dir * (radii[-1] * 0.20), radii[-1] * 0.90, "f24c5d", "Root", 8, 5)


def add_flush_splatter(g, surf_pt, normal, r_u, r_v, col, tilt_deg=0.0, n=6):
    """Flush ultra-light oval paint splatter embedded tightly into the jawbreaker sphere (18 tris)."""
    mat, _, _, fwd = basis_from_forward(normal)
    rm = mat @ rotation(z=tilt_deg)
    rows = []
    for sc, dz in [(1.02, -3.6), (0.96, 1.3)]:
        row = []
        for a in angles(n):
            q = V((r_u * sc * cos(a), r_v * sc * sin(a), dz))
            row.append(g.point(surf_pt + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_choco_bar_segment(g, p_top, p_bot, width_x, depth_y, rows_n, cols_n=2, out_sign=1):
    """Rectangular chocolate-bar limb segment wrapped in crisp beveled tablets on all 4 faces."""
    p_top, p_bot = V(p_top), V(p_bot)
    seg_dir = (p_bot - p_top).normalized()
    fwd_ref = V((0, -1, 0))
    lat = fwd_ref.cross(seg_dir).normalized()
    if lat.x * out_sign < 0:
        lat = -lat
    fwd = seg_dir.cross(lat).normalized()
    if fwd.y > 0:
        fwd = -fwd
        lat = -lat
    up_v = -seg_dir
    lat = fwd.cross(up_v).normalized()
    fwd = up_v.cross(lat).normalized()
    rot_m = Matrix((lat, fwd, up_v)).transposed()

    center = (p_top + p_bot) * 0.5
    seg_len = (p_top - p_bot).length

    add_fast_box(g, center, (width_x, depth_y, seg_len), 6.0, CHOCO_TRENCH, rot=rot_m)

    pad_z = 7.0
    usable_z = max(20.0, seg_len - pad_z * 2.0)
    cell_h = usable_z / rows_n
    tab_h = cell_h * 0.90

    # Broad front (-Y) and back (+Y) faces
    tab_w_fb = (width_x - 8.0) / cols_n * 0.92
    for r in range(rows_n):
        lz = -usable_z * 0.5 + (r + 0.5) * cell_h
        for c in range(cols_n):
            lx = -(width_x - 8.0) * 0.5 + (c + 0.5) * ((width_x - 8.0) / cols_n)
            for sy_sign in (-1, 1):
                tc = center + rot_m @ V((lx, sy_sign * (depth_y * 0.5 - 3.0), lz))
                add_fast_choco_tablet(
                    g, tc, rot_m, tab_w_fb, tab_h, depth=14.0, normal_axis="y", normal_sign=sy_sign
                )

    # Outer & inner side faces (+X/-X)
    tab_w_lr = (depth_y - 8.0) / cols_n * 0.92
    for r in range(rows_n):
        lz = -usable_z * 0.5 + (r + 0.5) * cell_h
        for c in range(cols_n):
            ly = -(depth_y - 8.0) * 0.5 + (c + 0.5) * ((depth_y - 8.0) / cols_n)
            for sx_sign in (-1, 1):
                tc = center + rot_m @ V((sx_sign * (width_x * 0.5 - 3.0), ly, lz))
                add_fast_choco_tablet(
                    g, tc, rot_m, tab_w_lr, tab_h, depth=14.0, normal_axis="x", normal_sign=sx_sign
                )


def add_caramel_knee(g, pos, out_sign=1, col_core=KNEE_CORE, col_rim=KNEE_RIM):
    """Compact glowing amber-orange hard-candy knee joint with golden center band."""
    pos = V(pos)
    rm = rotation(y=out_sign * 5)
    g.egg(
        pos,
        (46, 46, 37),
        lambda q: KNEE_HI if abs(q.z) < 0.18 else (col_core if q.z > -0.24 else col_rim),
        "Root",
        12,
        6,
        rot=rm,
    )
    g.ring(pos, 41, 8.5, col_rim, "Root", rot=rm, n=12, m=5)


def add_waffle_paw(g, ankle_pos, out_sign=1, heel_col=HEEL_ORANGE):
    """Broad golden waffle-grid hoof paw grounded at Z=0 with caramel heel & 3 candy-corn claws."""
    ax, ay, az = ankle_pos
    foot_c = V((ax + out_sign * 4, ay - 22, 46))

    # Chocolate cuff embedding ankle cleanly into waffle dome
    g.egg(V((ax, ay, 76)), (48, 46, 26), CHOCO_DARK, "Root", 10, 5)

    def paw_uv(off):
        return pastry(off.x, off.y, 19, holes=False)

    g.egg(
        foot_c,
        (80, 90, 48),
        lambda q: tint(WAFER_DK, WAFER_LT, smooth(q.z * 0.8 + 0.35)),
        "Root",
        14,
        8,
        uv=paw_uv,
        shape=0.88,
    )

    # Flat sole pad resting squarely on Z=0
    rows = []
    for sc, lz in [(0.96, 0.0), (1.00, 14.0)]:
        rows.append([
            g.point(V((foot_c.x + 74 * sc * cos(a), foot_c.y + 82 * sc * sin(a), lz)), WAFER_DK, "Root")
            for a in angles(12)
        ])
    g.loft(rows)

    # Glossy caramel/coral hard-candy heel cushion curving around back-outer rim
    heel_c = foot_c + V((out_sign * 34, 46, -4))
    g.egg(
        heel_c,
        (54, 50, 40),
        lambda q: HEEL_HI if (q.z > 0.32 and q.y > 0.0) else heel_col,
        "Root",
        10,
        6,
        rot=rotation(z=-out_sign * 22),
    )
    g.egg(heel_c + V((out_sign * 19, 25, 20)), 8.5, "fff4d6", "Root", 6, 4)

    # 3 chunky fanned candy-corn claws deeply embedded into front wafer rim, kissing Z=0
    for dx, dy, yaw_deg in [(-40, -50, -24), (0, -64, 0), (40, -50, 24)]:
        ang = radians(yaw_deg)
        dir_xy = V((sin(ang), -cos(ang), 0)).normalized()
        base = foot_c + V((dx, dy, -10))
        tip = base + dir_xy * 68 + V((0, 0, -28))
        tip.z = max(6.0, tip.z)
        add_candy_corn_crisp(g, base, tip, 22.0, n=6)


def build_torso(g):
    """Chunky layered wafer-biscuit torso tilted front-UP (-13° around +X)."""
    t_center = V((0, 32, 472))
    t_rot = rotation(x=-13)

    def T(lx, ly, lz):
        return t_center + t_rot @ V((lx, ly, lz))

    def R_local(x=0, y=0, z=0):
        return t_rot @ rotation(x=x, y=y, z=z)

    # --- SECTION A: FRONT LAYERED CHEST CUBE (ly: -190 .. -40) ---
    add_fast_box(g, T(0, -115, 42), (372, 152, 188), 9, WAFER_DK, rot=t_rot)
    add_planar_waffle_panel(g, T(0, -189, 42), R_local(x=90), 348, 166, 12, step=26, top_col=WAFER)
    add_planar_waffle_panel(g, T(0, -115, 134), R_local(), 348, 136, 12, step=26, top_col=WAFER_LT)
    for sx in (-1, 1):
        add_planar_waffle_panel(
            g, T(sx * 184, -115, 42), R_local(y=sx * 90), 166, 136, 12, step=26, top_col=WAFER
        )

    # Horizontal stacked filling layers underneath the front chest wafer cube
    belly_layers = [
        (-58, 20, 358, 142, CREAM, False),
        (-76, 18, 354, 138, CHOC_FILL, False),
        (-94, 18, 350, 134, CREAM, False),
        (-116, 28, 356, 140, WAFER, True),
        (-138, 18, 342, 128, CREAM, False),
        (-154, 18, 336, 122, CHOC_FILL, False),
        (-170, 22, 330, 118, WAFER_DK, True),
    ]
    for lz, th, w, d, col, is_wafer in belly_layers:
        add_fast_box(g, T(0, -114, lz), (w, d, th), 4, col, rot=t_rot)
        if is_wafer:
            add_planar_waffle_panel(
                g, T(0, -114 - d * 0.5 + 1, lz), R_local(x=90), w - 16, th - 4, 6, step=20, top_col=col
            )
            for sx in (-1, 1):
                add_planar_waffle_panel(
                    g, T(sx * (w * 0.5 - 1), -114, lz), R_local(y=sx * 90), th - 4, d - 14, 6, step=20, top_col=col
                )

    # --- SECTION B: ICONIC VERTICAL SANDWICH SEAM (ly: -40 .. +18) ---
    for ly, th, w, h, z_off, col in [
        (-30, 22, 360, 298, -18, CREAM),
        (-9, 22, 352, 290, -18, CHOC_FILL),
        (11, 20, 356, 292, -18, CREAM),
    ]:
        add_fast_box(g, T(0, ly, z_off), (w, th, h), 4, col, rot=t_rot)

    # --- SECTION C: MIDDLE GOLDEN WAFER BLOCK (ly: +18 .. +138) ---
    add_fast_box(g, T(0, 78, -18), (348, 122, 292), 9, WAFER_DK, rot=t_rot)
    add_planar_waffle_panel(g, T(0, 78, 126), R_local(), 326, 108, 12, step=26, top_col=WAFER_LT)
    add_planar_waffle_panel(g, T(0, 78, -162), R_local(x=180), 326, 108, 12, step=26, top_col=WAFER_DK)
    for sx in (-1, 1):
        add_planar_waffle_panel(
            g, T(sx * 172, 78, -18), R_local(y=sx * 90), 270, 108, 12, step=26, top_col=WAFER
        )

    # Thin vertical divider between middle & rear wafer slabs
    add_fast_box(g, T(0, 144, -22), (332, 14, 274), 3, CHOC_FILL, rot=t_rot)
    add_fast_box(g, T(0, 155, -22), (336, 10, 276), 3, CREAM, rot=t_rot)

    # --- SECTION D: REAR GOLDEN WAFER BLOCK (ly: +158 .. +272) ---
    add_fast_box(g, T(0, 215, -26), (324, 114, 270), 9, WAFER_DK, rot=t_rot)
    add_planar_waffle_panel(g, T(0, 215, 107), R_local(), 300, 98, 12, step=26, top_col=WAFER_LT)
    add_planar_waffle_panel(g, T(0, 215, -159), R_local(x=180), 300, 98, 12, step=26, top_col=WAFER_DK)
    for sx in (-1, 1):
        add_planar_waffle_panel(
            g, T(sx * 160, 215, -26), R_local(y=sx * 90), 248, 98, 12, step=26, top_col=WAFER
        )
    # Clean rear rump waffle plate (no awkward floating slot bar)
    add_planar_waffle_panel(g, T(0, 270, -26), R_local(x=-90), 300, 246, 12, step=26, top_col=WAFER)

    # --- ROCK-CANDY CRYSTAL CLUSTER & WAFER DORSAL FINS ---
    # Front-side crystal pair tucked slightly back so front view stays crisp around crown
    for sx in (-1, 1):
        add_hex_crystal(g, T(sx * 76, -68, 102), T(sx * 112, -80, 276), 30, n=6)
    # Huge main central crystal spire + side wing crystals
    add_hex_crystal(g, T(0, -14, 98), T(0, 18, 372), 56, n=6)
    for sx in (-1, 1):
        add_hex_crystal(g, T(sx * 72, -18, 94), T(sx * 118, 0, 286), 35, n=6)
    # Tall backward-leaning secondary spire
    add_hex_crystal(g, T(0, 92, 94), T(0, 172, 326), 46, n=6)
    # Rear rump small crystal spire
    add_hex_crystal(g, T(0, 206, 84), T(0, 272, 232), 32, n=6)

    # Angled wafer dorsal fins tucked cleanly between/behind crystals
    fin_main_rot = R_local(x=-46)
    add_fast_box(g, T(0, 130, 140), (30, 130, 124), 5, WAFER_EDGE, rot=fin_main_rot)
    for sx in (-1, 1):
        add_planar_waffle_panel(
            g,
            T(0, 130, 140) + fin_main_rot @ V((sx * 14, 0, 0)),
            fin_main_rot @ rotation(y=sx * 90),
            106,
            114,
            8,
            step=22,
            top_col=WAFER_DK,
        )
    fin_front_rot = R_local(x=-24)
    add_fast_box(g, T(0, -56, 130), (28, 78, 78), 4, WAFER_EDGE, rot=fin_front_rot)
    for sx in (-1, 1):
        add_planar_waffle_panel(
            g,
            T(0, -56, 130) + fin_front_rot @ V((sx * 13, 0, 0)),
            fin_front_rot @ rotation(y=sx * 90),
            64,
            64,
            7,
            step=20,
            top_col=WAFER_DK,
        )

    return T(0, 240, -40)


def build_head(g):
    """Oversized speckled jawbreaker sphere head, carved-in roaring mouth, crystal eyes, horns."""
    head_c = V((0, -238, 578))
    rx, ry, rz = 166.0, 154.0, 154.0

    # Short neck collar embedding head cleanly into front wafer chest
    g.egg(V((0, -155, 558)), (118, 66, 112), CREAM_SH, "Root", 12, 7)

    # Soft subtle pastel smudges baked into smooth porcelain-cream jawbreaker sphere
    def jaw_col(q):
        val = sin(q.x * 13.7 + q.y * 9.3 + q.z * 17.1) * cos(q.x * 7.9 - q.z * 11.3)
        if val > 0.72:
            return tint(JAW_BASE, SPLASH_COLORS[0], 0.42)
        if val < -0.74:
            return tint(JAW_BASE, SPLASH_COLORS[1], 0.42)
        return tint(JAW_SHADE, JAW_BASE, smooth(q.z * 0.55 + 0.55))

    g.egg(head_c, (rx, ry, rz), jaw_col, "Root", 24, 14)

    # Flush organic varied paint splatters across front/crown/cheeks
    splatters = [
        (-28, 114, 11, 8, 0, 18),
        (20, 126, 14, 9, 1, -24),
        (56, 108, 8, 7, 2, 30),
        (-66, 102, 13, 8, 3, -14),
        (-4, 94, 9, 8, 4, 8),
        (92, 72, 13, 9, 5, 25),
        (-96, 68, 11, 9, 1, -35),
        (-44, 82, 7, 6, 2, 42),
        (46, 84, 9, 6, 0, -16),
        (-114, 22, 12, 9, 0, 18),
        (116, 18, 11, 9, 1, -12),
        (-130, -24, 10, 8, 2, 30),
        (128, -30, 13, 8, 4, -22),
        (-104, -64, 9, 8, 5, 10),
        (106, -60, 11, 7, 3, -30),
        (-80, -100, 9, 7, 1, 20),
        (82, -98, 10, 8, 0, -18),
        (136, 48, 9, 7, 3, 15),
        (-136, 46, 9, 7, 4, -15),
        (108, -10, 7, 6, 2, 5),
        (-106, -8, 7, 6, 5, -5),
        (36, 138, 10, 7, 0, 0),
        (-38, 134, 8, 7, 4, 12),
        # Extra tiny temple/cheek confetti flecks matching trau_x.png density
        (-86, 42, 6, 5, 2, 14),
        (88, 38, 6, 5, 0, -20),
        (-122, -4, 6, 5, 1, 35),
        (124, -6, 6, 5, 3, -28),
        (-18, 72, 6, 5, 5, 10),
        (22, 74, 5, 5, 1, -12),
    ]
    for dx, dz, ru, rv, c_idx, tilt in splatters:
        if (dx / rx) ** 2 + (dz / rz) ** 2 < 0.88:
            pt, nrm = jaw_surface_pt(head_c, rx, ry, rz, dx, dz, inset=0.0)
            add_flush_splatter(g, pt, nrm, ru, rv, SPLASH_COLORS[c_idx], tilt_deg=tilt, n=6)

    # Back & top splatters for cohesive rear/3/4 views
    for dx, dz, ru, rv, c_idx in [
        (0, 148, 14, 10, 0),
        (-68, 134, 10, 8, 1),
        (74, 128, 11, 8, 2),
        (-146, 50, 11, 9, 3),
        (148, 44, 12, 8, 5),
        (-148, -28, 10, 8, 0),
        (145, -34, 11, 9, 1),
        (-95, 100, 9, 7, 4),
        (98, 96, 10, 7, 2),
    ]:
        d = V((dx, 85 if abs(dx) < 120 else 25, dz)).normalized()
        pt = head_c + V((d.x * rx, d.y * ry, d.z * rz))
        add_flush_splatter(g, pt, d, ru, rv, SPLASH_COLORS[c_idx], tilt_deg=20, n=6)

    # --- CARVED-IN ROARING MOUTH (cavity tilted +18° to hug lower sphere curve!) ---
    mouth_z = -46.0
    mouth_rot = rotation(x=18)
    mouth_c = head_c + V((0, -98, mouth_z))
    # Deep maroon interior cavity aligned with the curved lower sphere face
    g.egg(mouth_c + V((0, -2, 0)), (98, 36, 68), MOUTH_IN, "Root", 16, 8, rot=mouth_rot)
    # Warm shaded inner throat back
    g.egg(mouth_c + V((0, -12, 2)), (78, 28, 50), MOUTH_MID, "Root", 12, 6, rot=mouth_rot)

    # Chunky cocoa-taupe lip rim cleanly wrapping the curved sphere opening
    lip_pts = []
    for a in angles(22):
        ca, sa = cos(a), sin(a)
        w_mod = 1.0 + 0.14 * max(0.0, -sa)
        lx = 98 * w_mod * ca
        lz = 64 * sa + 5 * (ca * ca)
        pt_s, _ = jaw_surface_pt(head_c, rx, ry, rz, lx, mouth_z + lz, inset=2.0)
        lip_pts.append(pt_s)
    g.tube(
        lip_pts,
        [14.5 for _ in lip_pts],
        lambda t, a: LIP_DARK if sin(a) > 0.25 else LIP_RIM,
        "Root",
        n=7,
        loop=True,
    )

    # Plush pink tongue curving upward BEHIND the lower teeth, inside the mouth cavity
    tongue_c = mouth_c + V((0, -14, -18))
    g.egg(
        tongue_c,
        (54, 34, 26),
        lambda q: TONGUE_DK if (abs(q.x) < 0.13 and q.z > 0.15) else (TONGUE_HI if q.z > 0.42 else TONGUE),
        "Root",
        12,
        7,
        rot=rotation(x=22),
    )

    # 7 Upper + 7 Lower crisp stepped 3-band candy-corn teeth cleanly in front of throat cavity
    for i in range(-3, 4):
        frac = i / 3.0
        ux = 70 * frac
        uz = mouth_z + 55 * sqrt(max(0.08, 1.0 - frac * frac * 0.78))
        u_base, _ = jaw_surface_pt(head_c, rx, ry, rz, ux, uz, inset=2.0)
        t_len = 42 if abs(i) == 2 else (33 if abs(i) == 1 else 28)
        u_tip = u_base + V((ux * -0.05, -8, -t_len))
        add_candy_corn_crisp(g, u_base, u_tip, 15.0 if abs(i) == 2 else 12.0, n=6)

        lx = 74 * frac
        lz = mouth_z - 52 * sqrt(max(0.08, 1.0 - frac * frac * 0.74))
        l_base, l_n = jaw_surface_pt(head_c, rx, ry, rz, lx, lz, inset=-3.0)
        lt_len = 44 if abs(i) == 2 else (34 if abs(i) == 0 else 38)
        l_tip = l_base + V((lx * -0.04, -18, lt_len))
        add_candy_corn_crisp(g, l_base, l_tip, 14.5 if abs(i) == 2 else 11.5, n=6)

    # --- CRYSTAL-AMBER EYES (add_goofy_eye) & NOSTRILS ---
    for s, _ in SIDES:
        eye_pt, eye_n = jaw_surface_pt(head_c, rx, ry, rz, s * 74, 64, inset=12.0)
        look = (eye_n + V((s * 0.06, -0.35, 0.08))).normalized()
        add_goofy_eye(
            g,
            eye_pt,
            26.5,
            EYE_IRIS,
            EYE_RIM,
            look,
            side_sign=s,
            iris_scale=0.46,
            dark_pupil=0.16,
            sclera_col=EYE_SCLERA,
            sclera_n=18,
            sclera_m=10,
        )
        # Tiny dark oval nostrils cleanly spaced between eyes and above upper lip rim
        nos_pt, _ = jaw_surface_pt(head_c, rx, ry, rz, s * 22, 46, inset=1.5)
        g.egg(nos_pt, (6.5, 5.5, 7.5), LIP_DARK, "Root", 7, 4)

    # --- MASSIVE UPWARD-CURVING PEPPERMINT CANDY-CANE BULL HORNS ---
    for s, _ in SIDES:
        horn_pts = [
            head_c + V((s * 102, -14, 72)),
            head_c + V((s * 164, -26, 94)),
            head_c + V((s * 212, -38, 148)),
            head_c + V((s * 226, -48, 214)),
            head_c + V((s * 204, -56, 276)),
            head_c + V((s * 160, -60, 310)),
        ]
        horn_rads = [54, 46, 38, 30, 22, 14]
        add_peppermint_horn(g, horn_pts, horn_rads, stripe_period=42, n=14, steps=4)


def build_legs(g):
    """4 heavy segmented chocolate-bar pillar legs tucked cleanly under shoulders + waffle paws."""
    specs = [
        (-1, (-180, -72, 412), (-216, -132, 240), (-226, -152, 68), HEEL_CORAL),
        (1, (180, -72, 412), (216, -132, 240), (226, -152, 68), HEEL_ORANGE),
        (-1, (-166, 198, 382), (-196, 222, 232), (-202, 230, 68), HEEL_ORANGE),
        (1, (166, 198, 382), (196, 222, 232), (202, 230, 68), HEEL_CORAL),
    ]
    for s, hip, knee, ankle, heel_col in specs:
        hip_v, knee_v, ankle_v = V(hip), V(knee), V(ankle)
        g.egg(hip_v + V((-s * 22, 0, 0)), (48, 52, 48), CHOCO_DARK, "Root", 8, 5)
        add_choco_bar_segment(
            g, hip_v + V((0, 0, 18)), knee_v + V((0, 0, 20)), 92, 92, rows_n=3, cols_n=2, out_sign=s
        )
        add_caramel_knee(g, knee_v, out_sign=s)
        add_choco_bar_segment(
            g, knee_v + V((0, 0, -14)), ankle_v + V((0, 0, 14)), 94, 94, rows_n=2, cols_n=2, out_sign=s
        )
        add_waffle_paw(g, ankle_v, out_sign=s, heel_col=heel_col)


def build_tail(g, anchor):
    """Black braided licorice rope tail curving into a chunky spiky amber-orange mace ball."""
    a = V(anchor)
    tail_pts = [
        a,
        a + V((0, 92, -38)),
        a + V((0, 188, -18)),
        a + V((0, 248, 68)),
        a + V((0, 240, 174)),
        a + V((0, 218, 252)),
        a + V((0, 234, 304)),
    ]
    tail_rads = [28, 25, 23, 21, 19, 18, 18]
    add_twisted_rope(
        g,
        tail_pts,
        tail_rads,
        [LICORICE_A, LICORICE_B, LICORICE_C],
        turns=6.0,
        steps=3,
        n=5,
        shade_col="16141a",
    )

    mace_c = tail_pts[-1] + V((0, 8, 24))
    mace_r = 78.0
    g.egg(
        mace_c,
        mace_r,
        lambda q: MACE_HI if q.z > 0.45 else (MACE_MID if q.z > -0.22 else MACE_DK),
        "Root",
        16,
        10,
    )
    ring_rot = rotation(x=18, y=-12)
    g.ring(mace_c, mace_r * 0.98, 13.0, MACE_RING, "Root", rot=ring_rot, n=16, m=6)

    # 10 chunky conical spikes embedded solidly inside mace sphere
    spike_dirs = [V((0, 0, 1)), V((0, 0, -1))]
    for lat_z, count, phase in [(0.46, 4, 0.0), (-0.42, 4, pi / 4.0)]:
        r_xy = sqrt(1.0 - lat_z * lat_z)
        for i in range(count):
            ang = phase + tau * i / count
            spike_dirs.append(V((r_xy * cos(ang), r_xy * sin(ang), lat_z)).normalized())
    for d in spike_dirs:
        g.cone(
            mace_c + d * (mace_r * 0.78),
            mace_c + d * (mace_r * 1.46),
            22.0,
            4.0,
            lambda t, a: tint(MACE_DK, MACE_HI, t),
            "Root",
            n=6,
            steps=1,
        )


def build():
    g = CandyShowcase("trau", triangle_budget=18000)
    tail_anchor = build_torso(g)
    t_torso = g.raw_triangles()
    build_head(g)
    t_head = g.raw_triangles() - t_torso
    build_legs(g)
    t_legs = g.raw_triangles() - t_torso - t_head
    build_tail(g, tail_anchor)
    t_tail = g.raw_triangles() - t_torso - t_head - t_legs
    print(f"[trau] Triangle breakdown: torso={t_torso}, head={t_head}, legs={t_legs}, tail={t_tail}, total={g.raw_triangles()}")
    g.export_showcase(target_height=1100, ground=True)


if __name__ == "__main__":
    build()
