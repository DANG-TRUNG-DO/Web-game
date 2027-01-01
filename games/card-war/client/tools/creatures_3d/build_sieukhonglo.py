"""Siêu Khổng Lồ (sieukhonglo) — Showcase Static 3D Model v3 (4-star Legendary).

Fixes from v1 visual inspection:
1. Leg front chocolate bar armor: fixed front_rot from rotation(x=-90) (+Y, backward!)
   to rotation(x=+90) (-Y, straight forward!) so beveled tablets pop boldly on all 4 legs.
2. Leg hip/shoulder blend: raised leg tops deeper into rounded torso and added plump
   gingerbread shoulder/thigh caps eliminating flat cylinder seams; thickened feet & toes.
3. Tail dollops: rebuilt as full, chunky, fluted chocolate swirls & pink frosted rosettes
   wrapping boldly across top & upper flanks of tail (not recessed/tiny) with crisp sprinkles
   and embedded spine gumdrops + visible waffle-grid underside tiles.
4. Neck marshmallow ribs: thickened Z cushion (29 -> 36mm) so sky-blue/pink/cream pillows
   nestle snugly with zero dark gaps; thickened horizontal candy-cane back bands (5 bands)
   and slightly richer side candy buttons; refined neck-base collar seating.
5. Torso armor: tightened shoulder waffle -> chocolate bar transition; added crisp hip
   candy-cane arch wrapping cleanly over top-front edge of vertical hip biscuit; bumped
   white icing squiggle thickness for razor clarity.
6. Head & eyes: softer, sweeter eye framing (slightly deeper, smaller sclera, calmer
   dark pupil + sky-blue iris ring); fuller scalloped icing cap bangs; wider happy smile;
   better seated round cookie cheek blush discs.
7. Zero Decimation: trimmed invisible tiny highlight eggs & excess ring segments so
   raw_tris lands strictly <= 18,000 with razor-sharp colors & stripes!

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) pitches +Z to -Y.
"""

import sys
from math import copysign, cos, pi, sin, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import SPRINKLES
from candy_showcase import (
    BISCUIT,
    BISCUIT_LT,
    WHITE,
    CandyShowcase,
    Matrix,
    V,
    X,
    Y,
    Z,
    add_candy_cane,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sprinkle_pill,
    angles,
    basis_from_forward,
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)

# Palette closely matched to sieukhonglo_x.webp
GINGER = "d08c47"
GINGER_LT = "e5a75e"
GINGER_DK = "a2622a"

WAFFLE = "e8ae58"
WAFFLE_LT = "f3c679"
WAFFLE_EDGE = "a8682c"

GRAHAM = "e3a75a"
GRAHAM_LT = "f0be74"
GRAHAM_EDGE = "a6662c"

CREAM_PINK = "f49ab9"
CREAM_PINK_LT = "ffc3d7"
CREAM_WHITE = "fff7ec"
MARSH_BLUE = "93dce9"
MARSH_PINK = "f7a8c2"
MARSH_CREAM = "fff4ce"

MOUTH_DARK = "6a2330"
TONGUE_LT = "ff9eb8"
NOSTRIL_DK = "7d441d"
CHEEK_COOKIE = "be7838"

CHOCO_SWIRL = "6e3f25"
CHOCO_SWIRL_DK = "452314"

GEMS = [
    ("f05650", "ffa09c"),  # coral red
    ("5ac266", "a6ebb0"),  # emerald green
    ("4caae8", "9fd9ff"),  # sky blue
    ("ffc62e", "ffea96"),  # golden yellow
    ("f482b4", "ffc4de"),  # berry pink
    ("f78d30", "ffcc94"),  # tangerine orange
    ("9d74e6", "d1baff"),  # grape purple
]

TORSO_C = V((0, 44, 456))
TORSO_R = (178.0, 266.0, 168.0)
TORSO_SHAPE = 0.90
TORSO_ROT = rotation(x=-16)  # slopes UP toward front shoulders (-Y)


def torso_surface(dx, dy, dz, embed=0.0):
    """Return (world_pos, world_normal, tangent_basis) on the torso superellipsoid.
    tangent_basis has local +Z = outward normal, local +Y = spine-aligned (+Y).
    """
    d = V((dx, dy, dz)).normalized()
    s = TORSO_SHAPE
    q_unit = V((copysign(abs(d.x) ** s, d.x), copysign(abs(d.y) ** s, d.y), copysign(abs(d.z) ** s, d.z)))
    q = V((q_unit.x * TORSO_R[0], q_unit.y * TORSO_R[1], q_unit.z * TORSO_R[2]))
    n_local = V((q.x / (TORSO_R[0] ** 2), q.y / (TORSO_R[1] ** 2), q.z / (TORSO_R[2] ** 2))).normalized()
    n_world = (TORSO_ROT @ n_local).normalized()
    p_world = TORSO_C + TORSO_ROT @ q - n_world * embed
    spine_y = (TORSO_ROT @ Y).normalized()
    if abs(n_world.dot(spine_y)) > 0.92:
        spine_y = (TORSO_ROT @ Z).normalized()
    x_axis = spine_y.cross(n_world).normalized()
    y_axis = n_world.cross(x_axis).normalized()
    mat = Matrix((x_axis, y_axis, n_world)).transposed()
    return p_world, n_world, mat


def frame_on_curve(pts, idx, ref_side=X):
    """Return (pos, tangent, forward, side) along a 3D spline."""
    p = pts[idx]
    prev_p = pts[max(0, idx - 1)]
    next_p = pts[min(len(pts) - 1, idx + 1)]
    tang = (next_p - prev_p).normalized()
    side = ref_side.normalized()
    side = (side - tang * side.dot(tang)).normalized()
    fwd = tang.cross(side).normalized()
    return p, tang, fwd, side


def add_gem(g, pos, rot_mat, rx, ry, rz, col_base, col_hi, n=8, m=4):
    """Lightweight glossy gumdrop with baked vertex-color specular crown (zero extra egg tris!)."""
    pos = V(pos)
    rm = rot_mat if rot_mat is not None else rotation()

    def gem_col(q):
        base = tint(col_base, col_hi, smooth(q.z * 0.72 + 0.36))
        # Soft glossy highlight patch on upper-front-left quadrant
        spec = max(0.0, q.z * 0.65 - q.y * 0.55 + q.x * 0.35)
        if spec > 0.80:
            base = tint(base, "ffffff", smooth((spec - 0.80) / 0.18) * 0.82)
        return base

    g.egg(pos, (rx, ry, rz), gem_col, "Root", n, m, rot=rm, shape=0.86)


def add_beveled_tile(g, center, mat, sx, sy, th, edge_col, top_col, uv_fn=None, corner=0.14):
    """Ultra-crisp 3-ring chamfered rectangular pastry tile (local +Z = outward normal, ~44 tris)."""
    center = V(center)
    hx, hy = sx * 0.5, sy * 0.5
    c = min(hx, hy) * corner
    profile = [
        (0.99, 0.0, edge_col, False),
        (1.02, th * 0.48, edge_col, False),
        (0.88, th * 1.00, top_col, True),
    ]
    rows = []
    for sr, hz, col, use_uv in profile:
        pts_xy = [
            (hx - c, hy),
            (-hx + c, hy),
            (-hx, hy - c),
            (-hx, -hy + c),
            (-hx + c, -hy),
            (hx - c, -hy),
            (hx, -hy + c),
            (hx, hy - c),
        ]
        row = []
        for lx, ly in pts_xy:
            q = V((lx * sr, ly * sr, hz))
            uv = uv_fn(q) if (use_uv and uv_fn is not None) else (0.5, 0.07)
            row.append(g.point(center + mat @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_scored_graham(g, center, mat, sx, sy, th):
    """Iconic 4-quadrant square graham-cracker sandwich with creamy pink filling."""
    graham_uv = lambda q: pastry(q.x, q.y, 26, holes=True)
    add_beveled_tile(g, center, mat, sx * 0.94, sy * 0.94, th * 0.34, GRAHAM_EDGE, GRAHAM, graham_uv)
    add_beveled_tile(
        g,
        center + (mat @ Z) * (th * 0.24),
        mat,
        sx * 0.99,
        sy * 0.99,
        th * 0.30,
        CREAM_PINK,
        CREAM_PINK_LT,
    )
    top_z = (mat @ Z) * (th * 0.46)
    qx, qy = sx * 0.47, sy * 0.47
    ox, oy = sx * 0.255, sy * 0.255
    for sx_i in (-1, 1):
        for sy_i in (-1, 1):
            p = center + top_z + mat @ V((sx_i * ox, sy_i * oy, 0))
            add_beveled_tile(g, p, mat, qx, qy, th * 0.56, GRAHAM_EDGE, GRAHAM_LT, graham_uv, corner=0.10)


def add_tail_swirl(g, center, mat, rx, ry, height, col_base, col_hi, flutes=6, n=14, m=6):
    """Full, plump fluted chocolate swirl or pink frosting rosette arching OVER the tail.
    Local +Z = upward normal, local X = tail width, local Y = along tail.
    Starts slightly below center so it wraps cleanly down the tail flanks!
    """
    center = V(center)
    rows = []
    for j in range(m):
        t = j / max(1, m - 1)  # 0 (wrapped base) -> 1 (rounded top crown)
        # Wide rounded belly near base, gentle taper toward plush top
        if t < 0.35:
            scale = 0.88 + 0.20 * sin(t / 0.35 * pi * 0.5)
        else:
            u = (t - 0.35) / 0.65
            scale = 1.08 * cos(u * pi * 0.46)
        scale = max(0.28, scale)
        lz = -height * 0.48 + height * 1.12 * t
        twist = t * 1.9
        col = tint(col_base, col_hi, smooth(t * 0.90))
        row = []
        for a in angles(n):
            flute = 1.0 + 0.14 * (1.0 - t * 0.55) * cos(flutes * (a + twist))
            q = V((rx * scale * flute * cos(a), ry * scale * flute * sin(a), lz))
            row.append(g.point(center + mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def build_torso(g):
    g.egg(
        TORSO_C,
        TORSO_R,
        lambda q: tint(GINGER_DK, GINGER_LT, smooth(q.z * 0.6 + 0.45)),
        "Root",
        n=18,
        m=10,
        rot=TORSO_ROT,
        shape=TORSO_SHAPE,
    )

    waffle_uv = lambda q: pastry(q.x, q.y, 24, holes=False)
    graham_uv = lambda q: pastry(q.x, q.y, 26, holes=True)

    # --- Upper Front Shoulder Waffle Tiles (2 rows x 2 cols per side) ---
    for sx in (-1, 1):
        for dx, dy, dz, w, h in [
            (0.40, -0.58, 0.72, 96, 84),
            (0.66, -0.42, 0.58, 90, 82),
            (0.40, -0.22, 0.88, 96, 82),
            (0.66, -0.12, 0.70, 90, 80),
        ]:
            p, n, mat = torso_surface(sx * dx, dy, dz, embed=10.0)
            add_beveled_tile(g, p, mat, w, h, 24.0, WAFFLE_EDGE, WAFFLE_LT, waffle_uv)

    # --- Mid-to-Rear Back Dark Milk-Chocolate Bar Armor + Sprinkles + White Icing Wave ---
    for sx in (-1, 1):
        for dy, dz in [(0.10, 0.90), (0.34, 0.82), (0.58, 0.68)]:
            p, n, mat = torso_surface(sx * 0.36, dy, dz, embed=8.0)
            add_chocolate_tablet(g, p, mat, 82, 74, depth=22, normal_axis="z", normal_sign=1)
            for sp_i, (ox, oy) in enumerate([(-16, -12), (14, 10), (0, 20)]):
                sp_p = p + n * 24.5 + mat @ V((ox, oy, 0))
                sp_d = mat @ V((12, 6 if sp_i % 2 else -6, 0))
                add_sprinkle_pill(g, sp_p, sp_d, SPRINKLES[(sp_i + int(dy * 10)) % len(SPRINKLES)], r=3.8, n=4)

        lower_wave = []
        for dy, dz in [(0.08, 0.70), (0.33, 0.64), (0.56, 0.50)]:
            p, n, mat = torso_surface(sx * 0.64, dy, dz, embed=8.0)
            add_chocolate_tablet(g, p, mat, 82, 74, depth=22, normal_axis="z", normal_sign=1)
            for ox, oy in [(-15, -26), (15, 0), (-15, 26)]:
                lower_wave.append(p + n * 26.0 + mat @ V((ox, oy, 0)))
        g.tube(lower_wave, 5.8, CREAM_WHITE, "Root", n=6, steps=2)

    # --- Chest Graham Biscuit Armor ---
    for sx in (-1, 1):
        for dx, dy, dz, w, h in [
            (0.24, -0.92, 0.08, 86, 78),
            (0.54, -0.80, 0.06, 80, 74),
            (0.28, -0.86, -0.26, 80, 72),
        ]:
            p, n, mat = torso_surface(sx * dx, dy, dz, embed=10.0)
            add_beveled_tile(g, p, mat, w, h, 22.0, GRAHAM_EDGE, GRAHAM_LT, graham_uv)

    # --- Belly / Under-Flank Biscuit Tiles ---
    for sx in (-1, 1):
        for dy, dz in [(-0.08, -0.44), (0.28, -0.42)]:
            p, n, mat = torso_surface(sx * 0.80, dy, dz, embed=10.0)
            add_beveled_tile(g, p, mat, 88, 88, 22.0, GRAHAM_EDGE, GRAHAM, graham_uv)

    # --- Iconic Flank Armor ---
    for sx in (-1, 1):
        # 1. Shoulder round waffle cookie sandwich (pink cream center!)
        sp, sn, smat = torso_surface(sx * 0.94, -0.40, 0.08, embed=12.0)
        g.disc(sp, 78, 78, 16, GRAHAM, "Root", rot=smat, n=14)
        g.disc(sp + sn * 11, 76, 76, 16, CREAM_PINK, "Root", rot=smat, n=14)
        g.disc(sp + sn * 24, 82, 82, 20, WAFFLE_LT, "Root", rot=smat, n=16, uv=waffle_uv)

        # 2. Big mid-flank 4-quadrant square graham cracker sandwich
        fp, fn, fmat = torso_surface(sx * 0.98, 0.14, -0.02, embed=10.0)
        add_scored_graham(g, fp, fmat, 136, 136, 36.0)

        # 3. Vertical rectangular hip biscuit plate + candy-cane hip arch wrapping over top-front edge
        hp, hn, hmat = torso_surface(sx * 0.90, 0.60, -0.10, embed=10.0)
        add_beveled_tile(g, hp, hmat, 136, 82, 26.0, GRAHAM_EDGE, GRAHAM_LT, graham_uv)

        arch_pts = []
        for i in range(9):
            ang = pi * (0.02 + 0.92 * (i / 8.0))
            p_a, n_a, _ = torso_surface(
                sx * (0.86 + 0.12 * sin(ang)),
                0.56 - 0.25 * cos(ang),
                0.06 + 0.30 * sin(ang),
                embed=-20.0,
            )
            arch_pts.append(p_a)
        g.tube(arch_pts, 15.0, WHITE, "Root", n=6, steps=2, stripe=24)

    # --- Spine Gumdrop Gems along the back ridge ---
    spine_stations = [
        (-0.34, 0.94, 0),
        (-0.08, 0.99, 1),
        (0.18, 0.98, 2),
        (0.42, 0.90, 3),
        (0.64, 0.76, 4),
        (0.82, 0.56, 5),
    ]
    for dy, dz, gi in spine_stations:
        p, n, mat = torso_surface(0.0, dy, dz, embed=4.0)
        cb, ch = GEMS[gi % len(GEMS)]
        add_gem(g, p + n * 10.0, mat, 22, 32, 18, cb, ch, n=8, m=5)


def build_neck(g):
    neck_pts = [
        V((0, -148, 540)),
        V((0, -214, 668)),
        V((0, -242, 810)),
        V((0, -244, 956)),
        V((0, -266, 1084)),
        V((0, -306, 1170)),
    ]
    neck_r = [98, 79, 67, 58, 51, 47]

    g.tube(
        neck_pts,
        neck_r,
        lambda t, a: tint(GINGER_DK, GINGER_LT, smooth(cos(a) * 0.4 + 0.6)),
        "Root",
        n=12,
        steps=3,
    )

    smooth_pts = spline(neck_pts, 3)
    smooth_r = [v.x for v in spline([V((r, 0, 0)) for r in neck_r], 3)]

    # 1. Lush stacked pastel marshmallow front cushions (thickened to nestle snugly with zero dark gaps!)
    marsh_cols = [MARSH_BLUE, MARSH_PINK, MARSH_CREAM]
    for i in range(1, len(smooth_pts) - 1):
        p, tang, fwd, side = frame_on_curve(smooth_pts, i)
        if fwd.y > 0:
            fwd = -fwd
        r = smooth_r[i]
        mat = Matrix((side, fwd, tang)).transposed()
        col = marsh_cols[i % 3]
        col_hi = tint(col, "ffffff", 0.36)
        g.egg(
            p + fwd * (r * 0.44),
            (r * 0.90, r * 0.68, 36.0),
            lambda q, cb=col, ch=col_hi: tint(cb, ch, smooth(q.y * 0.6 + 0.45)),
            "Root",
            n=10,
            m=5,
            rot=mat,
        )

    # 2. Thick candy-cane collar looping cleanly around the base of the neck
    collar_pts = []
    for i in range(15):
        ang = tau * i / 14.0
        collar_pts.append(V((cos(ang) * 120.0, -152.0 + sin(ang) * 100.0, 540.0 + sin(ang) * 44.0)))
    g.tube(collar_pts, 15.0, WHITE, "Root", n=7, steps=1, stripe=26, loop=True)

    # 3. Crisp red-and-white candy-cane piping ropes running up left & right borders
    for sx in (-1, 1):
        pipe_pts = []
        for i in range(len(smooth_pts)):
            p, tang, fwd, side = frame_on_curve(smooth_pts, i)
            if fwd.y > 0:
                fwd = -fwd
            r = smooth_r[i]
            pipe_pts.append(p + side * (sx * r * 0.87) + fwd * (r * 0.22))
        g.tube(pipe_pts, 11.0, WHITE, "Root", n=6, steps=1, stripe=28)

    # 4. Five horizontal candy-cane striped bands across the gingerbread back half
    for i in (2, 5, 8, 11, 13):
        if i >= len(smooth_pts) - 1:
            continue
        p, tang, fwd, side = frame_on_curve(smooth_pts, i)
        if fwd.y > 0:
            fwd = -fwd
        r = smooth_r[i]
        band_pts = []
        for k in range(7):
            ang = pi * (k / 6.0)
            dir_v = cos(ang) * side - sin(ang) * fwd
            band_pts.append(p + dir_v * (r * 1.00))
        g.tube(band_pts, 9.0, WHITE, "Root", n=5, steps=1, stripe=22)

    # 5. Back spine gumdrops & side candy dots embedded cleanly onto neck surface
    for i in range(1, len(smooth_pts) - 1, 2):
        p, tang, fwd, side = frame_on_curve(smooth_pts, i)
        if fwd.y > 0:
            fwd = -fwd
        r = smooth_r[i]
        back_n = (-fwd).normalized()
        g_mat, _, _, _ = basis_from_forward(back_n)
        cb, ch = GEMS[i % len(GEMS)]
        add_gem(g, p + back_n * (r * 0.92 + 6.0), g_mat, 14, 18, 17, cb, ch, n=8, m=4)

    for i in (2, 4, 6, 7, 9, 10, 12, 13):
        if i >= len(smooth_pts) - 1:
            continue
        p, tang, fwd, side = frame_on_curve(smooth_pts, i)
        if fwd.y > 0:
            fwd = -fwd
        r = smooth_r[i]
        for sx in (-1, 1):
            n_s = (side * sx - fwd * 0.24).normalized()
            cb, ch = GEMS[(i + (1 if sx > 0 else 4)) % len(GEMS)]
            add_gem(g, p + n_s * (r * 0.95), None, 13.5, 13.5, 13.5, cb, ch, n=6, m=4)


def build_head(g):
    head_c = V((0, -340, 1208))
    head_rot = rotation(x=6)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    g.egg(
        hp(0, 0, 0),
        (68, 76, 62),
        lambda q: tint(GINGER, BISCUIT_LT, smooth(q.z * 0.65 + 0.45)),
        "Root",
        n=16,
        m=9,
        rot=head_rot,
    )
    g.egg(
        hp(0, -68, -12),
        (48, 52, 38),
        lambda q: tint(GINGER, BISCUIT_LT, smooth(q.z * 0.6 + 0.5)),
        "Root",
        n=12,
        m=7,
        rot=head_rot,
    )
    for sx in (-1, 1):
        g.egg(hp(sx * 20, -110, -2), (6.5, 5.5, 8.0), NOSTRIL_DK, "Root", 6, 4, rot=head_rot)
    for fx, fy, fz, fc in [
        (-16, -84, 18, "b95d74"),
        (18, -82, 19, "a65e32"),
        (-6, -94, 14, "e0708e"),
        (8, -74, 24, "b06a30"),
        (-24, -68, 22, "c2627c"),
    ]:
        g.egg(hp(fx, fy, fz), 4.2, fc, "Root", 6, 3)

    # Wider happy smiling mouth + pink tongue + rounded lower jaw
    g.egg(hp(0, -60, -34), (42, 42, 22), MOUTH_DARK, "Root", 10, 5, rot=head_rot)
    g.egg(hp(0, -66, -36), (32, 34, 13), TONGUE_LT, "Root", 10, 4, rot=head_rot)
    g.egg(hp(0, -54, -47), (40, 42, 14), BISCUIT, "Root", 10, 5, rot=head_rot)

    # Softer, sweeter cartoon eyes nestled neatly on head sides
    for sx in (-1, 1):
        add_goofy_eye(
            g,
            hp(sx * 42, -34, 15),
            18.5,
            iris_col="3ea5e8",
            iris_rim="1d5888",
            look_dir=head_rot @ V((sx * 0.52, -0.84, 0.08)),
            side_sign=sx,
            iris_scale=0.56,
            dark_pupil=0.38,
            sclera_n=16,
            sclera_m=9,
        )
        c_pos = hp(sx * 58, -6, -16)
        c_rot = head_rot @ rotation(y=sx * 86)
        g.disc(c_pos, 23, 23, 12, CHEEK_COOKIE, "Root", rot=c_rot, n=12, uv=lambda q: pastry(q.x, q.y, 16, holes=True))

    # --- Pale pink-white dripping icing cap + scalloped bangs + sprinkles ---
    g.egg(
        hp(0, -8, 39),
        (62, 71, 34),
        lambda q: tint(CREAM_PINK_LT, CREAM_WHITE, smooth(q.z * 0.8 + 0.35)),
        "Root",
        n=14,
        m=7,
        rot=head_rot,
    )
    for dx, dy, dz, r in [
        (-45, -43, 19, 12.0),
        (-22, -61, 19, 12.0),
        (0, -68, 18, 13.0),
        (22, -61, 19, 12.0),
        (45, -43, 19, 12.0),
        (-54, -14, 18, 12.5),
        (54, -14, 18, 12.5),
        (-48, 22, 20, 12.5),
        (48, 22, 20, 12.5),
    ]:
        g.egg(hp(dx, dy, dz), (r, r * 0.9, r * 1.18), CREAM_WHITE, "Root", 6, 4)

    for i, (lx, ly, lz) in enumerate([
        (-24, -38, 61),
        (2, -48, 57),
        (26, -34, 61),
        (-34, -4, 63),
        (32, -2, 63),
        (0, -14, 68),
    ]):
        add_sprinkle_pill(
            g,
            hp(lx, ly, lz),
            head_rot @ V((12, 5 if i % 2 else -5, 0)),
            SPRINKLES[i % len(SPRINKLES)],
            r=3.8,
            n=4,
        )

    add_candy_cane(g, hp(-24, 12, 54), head_rot @ rotation(y=-20, z=160), scale=0.68, r_base=14.0, stripe_period=20)
    add_candy_cane(g, hp(24, 12, 54), head_rot @ rotation(y=20, z=20), scale=0.68, r_base=14.0, stripe_period=20)


def build_legs(g):
    leg_specs = [
        # (sx, y_pos, top_z, is_front)
        (-1, -112, 412, True),
        (1, -112, 412, True),
        (-1, 188, 382, False),
        (1, 188, 382, False),
    ]
    graham_uv = lambda q: pastry(q.x, q.y, 20, holes=True)
    # CRITICAL: rotation(x=+90) maps local +Z -> world -Y (FORWARD!) and local +Y -> world +Z (UP!)
    front_rot = rotation(x=90)

    for sx, ly, top_z, is_front in leg_specs:
        lx = sx * 124.0
        # Rounded gingerbread shoulder/thigh dome seamlessly blending leg into barrel torso
        g.egg(V((lx, ly + 10, top_z - 16)), (62, 64, 62), GINGER, "Root", n=10, m=5)

        # Stout pillar leg
        g.tube(
            [V((lx, ly, top_z)), V((lx, ly - 4, 190)), V((lx, ly, 42))],
            [62, 52, 56],
            GINGER,
            "Root",
            n=10,
            steps=2,
        )

        # Front dark milk-chocolate bar armor tablets facing FORWARD (-Y)!
        for cz in (306, 248, 150, 96):
            if not is_front and cz == 306:
                continue
            add_chocolate_tablet(
                g,
                V((lx, ly - 48, cz)),
                front_rot,
                76,
                55,
                depth=21,
                normal_axis="z",
                normal_sign=1,
            )

        # Knee collar
        if is_front:
            k_pts = [V((lx + cos(a) * 57, ly - 3 + sin(a) * 57, 198)) for a in angles(11)]
            g.tube(k_pts, 12.0, WHITE, "Root", n=6, steps=1, stripe=24, loop=True)
            g.disc(
                V((lx + sx * 54, ly - 16, 198)),
                28,
                28,
                16,
                GRAHAM_LT,
                "Root",
                rot=rotation(y=sx * 88),
                n=10,
                uv=graham_uv,
            )
        else:
            g.ring(V((lx, ly - 2, 196)), 54, 12, GRAHAM, "Root", n=12, m=5)
            add_gem(g, V((lx + sx * 54, ly - 24, 196)), None, 14, 14, 14, CREAM_PINK, CREAM_PINK_LT, n=6, m=4)

        # Outer oval pinhole biscuit pad on lower leg
        pad_rot = rotation(y=sx * 90)
        g.egg(
            V((lx + sx * 52, ly, 124)),
            (58, 38, 22),
            GRAHAM_LT,
            "Root",
            n=10,
            m=5,
            rot=pad_rot,
            uv=graham_uv,
        )

        # Ankle trim
        if is_front:
            g.ring(V((lx, ly - 6, 62)), 56, 11, CREAM_WHITE, "Root", n=12, m=5)
        else:
            a_pts = [V((lx + cos(a) * 56, ly - 4 + sin(a) * 56, 62)) for a in angles(11)]
            g.tube(a_pts, 11.0, WHITE, "Root", n=6, steps=1, stripe=22, loop=True)

        # Wide grounded flat-bottomed cookie foot (Z=0 flat bottom!)
        fc = V((lx, ly - 14, 0))
        foot_rows = []
        for sr, lz, col in [
            (0.98, 0.0, GINGER_DK),
            (1.04, 18.0, GINGER),
            (0.96, 42.0, GINGER_LT),
            (0.76, 56.0, GINGER_LT),
        ]:
            row = []
            for a in angles(12):
                front_b = 1.18 if sin(a) < 0 else 0.90
                row.append(g.point(fc + V((66 * sr * cos(a), 76 * sr * front_b * sin(a), lz)), col, "Root"))
            foot_rows.append(row)
        g.loft(foot_rows)

        # 3 plump glossy rainbow gumdrop toes fanned cleanly along front edge
        toe_cols = [GEMS[0], GEMS[1], GEMS[3]] if is_front else [GEMS[2], GEMS[4], GEMS[3]]
        for ti, tx in enumerate((-34, 0, 34)):
            cb, ch = toe_cols[ti]
            t_pos = fc + V((tx, -70 + abs(tx) * 0.24, 17))
            add_gem(g, t_pos, rotation(x=-10, z=tx * -0.5), 20, 25, 19, cb, ch, n=8, m=4)


def build_tail(g):
    tail_pts = [
        V((0, 266, 380)),
        V((0, 378, 314)),
        V((0, 488, 262)),
        V((0, 594, 238)),
        V((0, 690, 246)),
        V((0, 766, 274)),
    ]
    tail_r = [94, 70, 52, 36, 23, 10]
    g.tube(
        tail_pts,
        tail_r,
        lambda t, a: tint(GINGER_DK, GINGER_LT, smooth(cos(a) * 0.35 + 0.5)),
        "Root",
        n=12,
        steps=3,
    )

    smooth_pts = spline(tail_pts, 3)
    smooth_r = [v.x for v in spline([V((r, 0, 0)) for r in tail_r], 3)]
    waffle_uv = lambda q: pastry(q.x, q.y, 18, holes=False)

    # Big, plump, iconic alternating dark chocolate swirl & pink frosted dollops wrapping OVER tail!
    dollop_fracs = [
        (0.14, False, 88, 72, 82),
        (0.30, True, 76, 66, 72),
        (0.46, False, 64, 58, 62),
        (0.62, True, 52, 50, 52),
        (0.76, False, 40, 42, 42),
        (0.89, True, 30, 32, 32),
    ]
    for i, (frac, is_pink, rx, ry, h) in enumerate(dollop_fracs):
        idx = min(len(smooth_pts) - 1, int(round(frac * (len(smooth_pts) - 1))))
        p, tang, fwd, side = frame_on_curve(smooth_pts, idx)
        up = fwd if fwd.z > 0 else -fwd
        mat = Matrix((side, tang, up)).transposed()
        r_loc = smooth_r[idx]

        # Seat center slightly lower so fluted dollops drape boldly down tail flanks, edge-to-edge!
        dp = p + up * (r_loc * 0.44)
        if is_pink:
            add_tail_swirl(g, dp, mat, rx, ry, h, CREAM_PINK, CREAM_PINK_LT, flutes=5, n=12, m=6)
            for k, ang in enumerate((0.35, 1.9, 3.6, 5.1)):
                sp_local = V((cos(ang) * rx * 0.86, sin(ang) * ry * 0.86, h * 0.14))
                add_sprinkle_pill(
                    g,
                    dp + mat @ sp_local,
                    mat @ V((8, 6, 4)),
                    SPRINKLES[(i + k) % len(SPRINKLES)],
                    r=3.6,
                    n=4,
                )
        else:
            add_tail_swirl(g, dp, mat, rx, ry, h, CHOCO_SWIRL_DK, CHOCO_SWIRL, flutes=6, n=14, m=6)

        # Seat colorful gumdrop solidly into the top crest of its own dollop!
        cb, ch = GEMS[(i + 2) % len(GEMS)]
        gp = dp + up * (h * 0.62)
        add_gem(g, gp, mat, rx * 0.28, ry * 0.42, rx * 0.24, cb, ch, n=8, m=4)

    # Golden waffle-grid underside tiles along the lower tail curve
    for frac, sx, sy in [(0.20, 86, 62), (0.42, 68, 52), (0.64, 50, 42), (0.82, 34, 30)]:
        idx = min(len(smooth_pts) - 1, int(round(frac * (len(smooth_pts) - 1))))
        p, tang, fwd, side = frame_on_curve(smooth_pts, idx)
        down = -fwd if fwd.z > 0 else fwd
        mat = Matrix((side, tang, down)).transposed()
        r_loc = smooth_r[idx]
        add_beveled_tile(g, p + down * (r_loc * 0.78), mat, sx, sy, 14.0, WAFFLE_EDGE, WAFFLE, waffle_uv)

    p_tip, tang_t, fwd_t, side_t = frame_on_curve(smooth_pts, len(smooth_pts) - 1)
    up_t = fwd_t if fwd_t.z > 0 else -fwd_t
    mat_t = Matrix((side_t, tang_t, up_t)).transposed()
    add_gem(g, p_tip + up_t * 10.0, mat_t, 12, 16, 12, GEMS[0][0], GEMS[0][1], n=7, m=4)


def build():
    g = CandyShowcase("sieukhonglo", triangle_budget=18000)
    build_torso(g)
    build_neck(g)
    build_head(g)
    build_legs(g)
    build_tail(g)
    g.export_showcase(target_height=1320, ground=True)


if __name__ == "__main__":
    build()
