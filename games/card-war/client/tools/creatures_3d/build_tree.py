"""Cây Kẹo (tree) — Showcase Static 3D Model v3 (1★ Thường, L_size).

Refinements from v2 visual inspection:
1. Seamless back & hip silhouette (views 3 & 5): narrowed lower-back trunk depth and aligned rear leg
   hips so the back of the trunk flows smoothly into both legs with zero horizontal shelf, plus subtle
   organic back-trunk waist curve and upper-back fork caramel accents.
2. Zero floating parts: connected the pink sugar drop cleanly via a delicate stem tucked into the
   underside of the far-right lilac puff, and seated both lollipop sticks cleanly inside their puffs.
3. Unclipped lollipops & clearer chest snacks: shifted left mint lollipop slightly outward/forward so
   its full circular spiral clears the top-center pink puff; gave the diagonal chest caramel ribbon a
   graceful sinuous S-wave below a brighter, cleanly exposed tilted left-chest chocolate biscuit.
4. Smoother front cotton-candy puffs & golden waffle belly glow: upgraded front puff cores (12x7) and
   lollipop discs (n=20) while staying cleanly under 18,000 raw_tris (ZERO decimation).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP.
"""

import sys
from math import cos, degrees, pi, radians, sin, sqrt, tau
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
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    basis_from_forward,
)

# Palette tuned faithfully to tree_x.png
BARK_DEEP = "4b2815"
BARK_DARK = "65381e"
BARK_MID = "87502e"
BARK_HI = "aa6c42"

CARAMEL_DK = "c9731a"
CARAMEL = "ee9c2a"
CARAMEL_HI = "ffd162"

COOKIE_DK = "844a2a"
COOKIE_MID = "aa683f"
COOKIE_HI = "c8875b"
CHIP_DARK = "3b1a10"
CHIP_HI = "562b1c"
SMILE_DARK = "3a1a0f"

EYE_IRIS = "6e3d20"
EYE_RIM = "34170c"

WAFFLE_DK = "cf8940"
WAFFLE_GOLD = "f0b262"
WAFFLE_HI = "fad48a"

PRETZEL_DK = "9a501b"
PRETZEL_MID = "d17d2e"
PRETZEL_HI = "eca44d"

BISCUIT_EDGE = "522c1a"
BISCUIT_FACE = "885235"
BISCUIT_HI = "a66947"

MOSS_DK = "6d9b42"
MOSS_MID = "95c75f"
MOSS_HI = "bce287"
LEAF_DK = "5a8a36"
LEAF_HI = "90c45b"

PINK_SHADE = "dc82a2"
PINK_BASE = "f6a6c0"
PINK_HI = "fdd6e4"

MINT_SHADE = "8cb86f"
MINT_BASE = "b5dc94"
MINT_HI = "def1c6"

LILAC_SHADE = "a085bf"
LILAC_BASE = "cbb2e1"
LILAC_HI = "e7daf3"

FLOWER_BLUE = "6dc4ef"
FLOWER_BLUE_HI = "ade4ff"
FLOWER_YELLOW = "ffd95c"
FLOWER_PINK = "f687b0"
FLOWER_PINK_HI = "ffbad4"

LOLLI_MINT = "9cd377"
LOLLI_CREAM = "fff5d4"
LOLLI_ROSE = "eb6386"
LOLLI_GOLD = "ffd95e"

BEAN_BLUE = "62c6f0"
BEAN_YELLOW = "ffc845"
BEAN_RED = "ee586e"
BEAN_ORANGE = "f48a3b"


def add_fluted_bark_tube(
    g,
    path,
    radii,
    n=12,
    steps=2,
    ridge_freq=6,
    ridge_amp=0.068,
    phase=0.0,
    dark_col=BARK_DARK,
    mid_col=BARK_MID,
    hi_col=BARK_HI,
    taper_caps=False,
):
    """Organic wood-bark limb/trunk with vertical fluting, groove shading & optional domed ends."""
    pts = [V(p) for p in path]
    rads = radii if isinstance(radii, list) else [radii] * len(pts)
    rads = [V(r if isinstance(r, tuple) else (r, r)) for r in rads]
    if steps > 1:
        pts = spline(pts, steps)
        rads = spline(rads, steps)

    # Optionally add soft rounded bevel rings at both ends so zero flat sharp cylinder cut appears
    if taper_caps and len(pts) >= 2:
        t0 = (pts[1] - pts[0]).normalized()
        t1 = (pts[-1] - pts[-2]).normalized()
        p_start = pts[0] - t0 * (min(rads[0].x, rads[0].y) * 0.24)
        p_end = pts[-1] + t1 * (min(rads[-1].x, rads[-1].y) * 0.24)
        pts = [p_start] + pts + [p_end]
        rads = [rads[0] * 0.62] + rads + [rads[-1] * 0.62]

    rows = []
    axis = None
    for i, p in enumerate(pts):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        t = i / max(1, len(pts) - 1)
        w, h = rads[i]
        row = []
        for a in angles(n):
            flute = cos(ridge_freq * a + phase + t * 0.9)
            scale = 1.0 + ridge_amp * flute
            u, v = cos(a), sin(a)
            pos = p + (max(1.0, w * scale) * u * axis) + (max(1.0, h * scale) * v * other)
            ridge_k = 0.5 + 0.5 * flute
            col = tint(dark_col, mid_col, ridge_k)
            if ridge_k > 0.62:
                col = tint(col, hi_col, (ridge_k - 0.62) * 1.4)
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_biscuit_tablet(g, center, rot_mat, sx, sy, thick=13.5):
    """Crisp beveled dark-chocolate digestive biscuit (low-tri loft with pinholed front face)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    hx, hz = sx * 0.5, sy * 0.5
    ht = thick * 0.5
    # 8-point chamfered rectangle around local XZ plane, lofted along local Y (front = -Y)
    c_frac = 0.16
    outline = [
        (1.0 - c_frac, 1.0),
        (1.0, 1.0 - c_frac),
        (1.0, -(1.0 - c_frac)),
        (1.0 - c_frac, -1.0),
        (-(1.0 - c_frac), -1.0),
        (-1.0, -(1.0 - c_frac)),
        (-1.0, 1.0 - c_frac),
        (-(1.0 - c_frac), 1.0),
    ]
    layers = [
        (0.92, ht, BISCUIT_EDGE, False),
        (1.00, ht * 0.30, BISCUIT_EDGE, False),
        (1.00, -ht * 0.45, BISCUIT_EDGE, False),
        (0.88, -ht, BISCUIT_FACE, True),
    ]
    rows = []
    for sr, ly, col, use_uv in layers:
        row = []
        for ox, oz in outline:
            lx, lz = ox * hx * sr, oz * hz * sr
            uv = pastry(lx, lz, 17.0, holes=True) if use_uv else (0.5, 0.07)
            row.append(g.point(center + rm @ V((lx, ly, lz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_pretzel_knot(g, center, scale, rot_mat=None):
    """True 3-hole golden-brown Bavarian pretzel knot with central twist & coarse salt."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    r_dough = scale * 0.225

    # 1. Outer rounded-heart perimeter loop (local XZ plane, facing -Y)
    n_loop = 16
    outer_pts = []
    for i in range(n_loop):
        a = tau * i / n_loop
        x = scale * (1.06 * sin(a) - 0.10 * sin(2 * a))
        z = scale * (0.88 * cos(a) - 0.20 * cos(2 * a) + 0.06)
        y = scale * (0.04 * cos(2 * a))
        outer_pts.append(center + rm @ V((x, y, z)))
    g.tube(
        outer_pts,
        r_dough,
        lambda t, a: tint(PRETZEL_DK, PRETZEL_HI, 0.55 + 0.45 * sin(a)),
        "Root",
        n=5,
        loop=True,
    )

    # 2. Two diagonal inner dough arms crossing in the center with over/under twist
    arm_a = [
        V((-scale * 0.56, 0.0, -scale * 0.60)),
        V((-scale * 0.20, -scale * 0.13, -scale * 0.18)),
        V((0.0, -scale * 0.24, scale * 0.04)),
        V((scale * 0.26, -scale * 0.12, scale * 0.28)),
        V((scale * 0.60, 0.0, scale * 0.50)),
    ]
    arm_b = [
        V((scale * 0.56, 0.0, -scale * 0.60)),
        V((scale * 0.20, -scale * 0.02, -scale * 0.18)),
        V((0.0, -scale * 0.03, scale * 0.04)),
        V((-scale * 0.26, -scale * 0.12, scale * 0.28)),
        V((-scale * 0.60, 0.0, scale * 0.50)),
    ]
    for arm in (arm_a, arm_b):
        wpts = [center + rm @ p for p in arm]
        g.tube(
            wpts,
            [r_dough * 0.88, r_dough * 0.96, r_dough * 0.98, r_dough * 0.94, r_dough * 0.84],
            lambda t, a: tint(PRETZEL_MID, PRETZEL_HI, 0.45 + 0.45 * sin(a)),
            "Root",
            n=5,
            steps=1,
        )

    # 3. Crisp white coarse-salt grains on front (-Y) dough surface
    for sx, sy, sz in [(-0.80, -0.18, 0.44), (0.80, -0.18, 0.44), (0.0, -0.35, 0.04), (0.50, -0.18, -0.54)]:
        g.egg(center + rm @ V((sx * scale, sy * scale, sz * scale)), scale * 0.095, WHITE, "Root", 4, 3)


def add_caramel_drip(g, path, radii, end_bulb=True, n=5, steps=1):
    """Glossy golden-amber caramel drip strand with plump rounded liquid droplet bulb."""
    pts = [V(p) for p in path]
    g.tube(
        pts,
        radii,
        lambda t, a: tint(CARAMEL_DK, CARAMEL_HI, 0.55 + 0.35 * sin(a) - 0.12 * t),
        "Root",
        n=n,
        steps=steps,
    )
    if end_bulb:
        r_end = radii[-1] if isinstance(radii, list) else radii
        tip = pts[-1]
        g.egg(
            tip - V((0, 0, r_end * 0.28)),
            (r_end * 1.28, r_end * 1.05, r_end * 1.38),
            lambda q: tint(CARAMEL, CARAMEL_HI, smooth(q.z * 0.5 + 0.45 - q.y * 0.35)),
            "Root",
            6,
            4,
        )


def add_swirl_lollipop(g, stick_base, stick_tip, radius, col_a, col_b, rot_mat):
    """Crisp candy lollipop with smooth white stick and real 3D raised spiral on front & back."""
    base, tip = V(stick_base), V(stick_tip)
    g.tube([base, tip], [6.2, 5.6], WHITE, "Root", n=6, steps=1)
    center = tip + (rot_mat @ V((0, radius * 0.84, 0)))
    thick = 20.0
    g.disc(
        center,
        radius,
        radius,
        thick,
        lambda q: tint(col_b, WHITE, 0.25 * max(0.0, q.z / max(1.0, thick * 0.5))),
        "Root",
        rot=rot_mat,
        n=20,
    )
    # Raised 3D candy spiral on BOTH faces (+Z front and -Z back)
    n_pts = 20
    turns = 2.15
    for face_sign in (1.0, -1.0):
        s_pts = []
        s_rads = []
        for i in range(n_pts):
            t = i / (n_pts - 1)
            ang = face_sign * t * tau * turns + 0.35
            rad = radius * 0.83 * t
            lx = cos(ang) * rad
            ly = sin(ang) * rad
            lz = face_sign * (thick * 0.46)
            s_pts.append(center + rot_mat @ V((lx, ly, lz)))
            s_rads.append(radius * (0.118 + 0.025 * (1.0 - t)))
        g.tube(
            s_pts,
            s_rads,
            lambda t, a, ca=col_a, cb=col_b: tint(ca, cb, 0.16 * max(0.0, sin(a))),
            "Root",
            n=4,
            steps=1,
        )


def add_candy_flower(g, center, radius, petal_col, petal_hi, core_col, normal_dir, n_petals=6):
    """Plump 6-petal candy flower oriented cleanly onto its parent puff normal."""
    center = V(center)
    rm, _, _, fwd = basis_from_forward(normal_dir)
    g.egg(
        center + fwd * (radius * 0.16),
        (radius * 0.35, radius * 0.35, radius * 0.28),
        lambda q: tint(core_col, WHITE, 0.22 * max(0.0, q.z)),
        "Root",
        7,
        4,
        rot=rm,
    )
    for a in angles(n_petals):
        ca, sa = cos(a), sin(a)
        p_pos = center + rm @ V((ca * radius * 0.58, sa * radius * 0.58, radius * 0.06))
        p_rot = rm @ rotation(z=degrees(a))
        g.egg(
            p_pos,
            (radius * 0.41, radius * 0.28, radius * 0.21),
            lambda q, c0=petal_col, c1=petal_hi: tint(c0, c1, smooth(q.x * 0.5 + 0.5)),
            "Root",
            6,
            4,
            rot=p_rot,
        )


def add_pointed_leaf(g, base, tip, width=20.0, thick=5.5, roll_deg=0.0):
    """Sculpted tapered botanical leaf from base to pointed tip."""
    base, tip = V(base), V(tip)
    axis = tip - base
    ln = axis.length
    if ln < 1e-3:
        return
    tang = axis / ln
    ref = Y if abs(tang.y) < 0.85 else Z
    side = ref.cross(tang).normalized()
    up = tang.cross(side).normalized()
    cr, sr = cos(radians(roll_deg)), sin(radians(roll_deg))
    side_r = side * cr + up * sr
    up_r = -side * sr + up * cr

    stations = [
        (0.0, 0.16, 0.35, LEAF_DK),
        (0.32, 0.96, 0.95, LEAF_DK),
        (0.65, 0.78, 0.80, LEAF_HI),
        (1.0, 0.08, 0.22, LEAF_HI),
    ]
    rows = []
    for f, sw, st, col in stations:
        p = base.lerp(tip, f) + up_r * (sin(f * pi) * width * 0.12)
        hw = width * 0.5 * sw
        ht = thick * 0.5 * st
        rows.append(
            [
                g.point(p + side_r * hw, col, "Root"),
                g.point(p + up_r * ht, tint(col, WHITE, 0.12), "Root"),
                g.point(p - side_r * hw, col, "Root"),
                g.point(p - up_r * ht, tint(col, LEAF_DK, 0.28), "Root"),
            ]
        )
    g.loft(rows)


def add_jellybean(g, center, normal_dir, tilt_deg, col, scale=1.0):
    """Glossy curved jellybean resting snugly on a cotton-candy puff."""
    center = V(center)
    rm, _, _, fwd = basis_from_forward(normal_dir)
    rm = rm @ rotation(z=tilt_deg)
    rx, ry, rz = 16.5 * scale, 10.5 * scale, 10.0 * scale
    g.egg(
        center + fwd * (rz * 0.42),
        (rx, ry, rz),
        lambda q, c=col: tint(c, WHITE, 0.30 * smooth(q.z * 0.8 + 0.2)),
        "Root",
        7,
        4,
        rot=rm,
    )
    g.egg(
        center + rm @ V((-rx * 0.28, ry * 0.22, rz * 1.12)),
        (rx * 0.22, ry * 0.18, rz * 0.14),
        WHITE,
        "Root",
        4,
        3,
        rot=rm,
    )


def add_cotton_puff(g, center, rx, ry, rz, shade_col, base_col, hi_col, lobes, core_n=10, core_m=6):
    """Fluffy scalloped cotton-candy cloud cluster with smooth overlapping cloud lobes."""
    center = V(center)

    def puff_paint(q, sc=shade_col, bc=base_col, hc=hi_col):
        h = smooth(q.z * 0.62 + 0.50 - q.y * 0.18)
        c = tint(sc, bc, smooth(h * 1.35))
        return tint(c, hc, smooth((h - 0.55) * 2.1))

    g.egg(center, (rx, ry, rz), puff_paint, "Root", core_n, core_m)
    for ox, oy, oz, sx, sy, sz in lobes:
        g.egg(
            center + V((ox * rx, oy * ry, oz * rz)),
            (rx * sx, ry * sy, rz * sz),
            puff_paint,
            "Root",
            8,
            5,
        )


def build_trunk_and_roots(g):
    """Organic hourglass bark trunk with domed crown & seamless hips, stout A-stance legs & 10 grounded roots."""
    # --- Main Stout Organic Trunk (seamless back-to-hip taper + domed crown top, ZERO shelf!) ---
    add_fluted_bark_tube(
        g,
        [
            (0, 8, 178),
            (0, 10, 242),
            (0, 14, 336),
            (0, 14, 444),
            (0, 16, 534),
            (0, 20, 588),
        ],
        [
            (116, 78),
            (130, 102),
            (122, 100),
            (134, 106),
            (138, 104),
            (108, 86),
        ],
        n=14,
        steps=2,
        ridge_freq=7,
        ridge_amp=0.062,
        taper_caps=True,
    )

    # Smooth organic dome bridging the top of the trunk into the upper branch forks (zero flat tabletop!)
    g.egg(
        (0, 18, 566),
        (134, 100, 58),
        lambda q: tint(BARK_DARK, BARK_HI, smooth(q.z * 0.5 + 0.45)),
        "Root",
        12,
        6,
    )
    # Smoothly rounded pelvis/crotch wood bridge uniting torso cleanly into both legs
    g.egg(
        (0, 8, 204),
        (124, 86, 60),
        lambda q: tint(BARK_DEEP, BARK_MID, smooth(q.z * 0.5 + 0.5)),
        "Root",
        12,
        6,
    )
    # Organic wooden bark knot accent on the middle-back of the trunk so rear view has character
    g.ring((20, 114, 392), 20.0, 6.5, BARK_DARK, "Root", rot=rotation(x=90, z=10), n=12, m=5)
    g.egg((20, 112, 392), (14.0, 5.5, 14.0), BARK_DEEP, "Root", 8, 4)

    # --- Stout Bark Legs & Splayed Grounded Roots ---
    for s, _ in SIDES:
        # Leg flows seamlessly from rounded rear hip (Z=234) down to flared root-base at Z=18!
        add_fluted_bark_tube(
            g,
            [
                (s * 70, 14, 238),
                (s * 78, 12, 162),
                (s * 88, 8, 94),
                (s * 94, 4, 42),
                (s * 96, 4, 18),
            ],
            [
                (64, 62),
                (58, 56),
                (60, 56),
                (70, 62),
                (56, 50),
            ],
            n=10,
            steps=1,
            ridge_freq=5,
            ridge_amp=0.068,
            phase=s * 0.5,
            taper_caps=True,
        )

        # 5 sinuous splayed roots per foot — ALL root tips ground cleanly at Z ≈ 6..8 so ground=True seats flat!
        root_specs = [
            # (dx, dy, length, r_base, r_tip, curve_side)
            (s * 0.98, -0.22, 142, 27, 6.5, -0.16),  # Long outer-lateral root
            (s * 0.62, -0.82, 126, 24, 6.5, 0.14),   # Front-outer root
            (s * 0.04, -0.98, 110, 22, 6.0, -0.12),  # Front-center toe root
            (s * -0.45, -0.78, 96, 18, 5.5, 0.14),   # Inner-front curved tendril root
            (s * 0.54, 0.84, 122, 24, 6.5, 0.10),    # Rear stability root
        ]
        for dx, dy, ln, r0, r2, bend in root_specs:
            d = V((dx, dy, 0)).normalized()
            perp = V((-d.y, d.x, 0)) * (s * bend * ln)
            p0 = V((s * 94, 4, 52)) + d * 18.0
            p1 = p0 + d * (ln * 0.45) + perp * 0.45 + V((0, 0, -24))
            p2 = p0 + d * (ln * 0.78) + perp * 0.95 + V((0, 0, -41))
            p3 = p0 + d * ln + perp * 0.65 + V((0, 0, -44))
            g.tube(
                [p0, p1, p2, p3],
                [r0, r0 * 0.66, r0 * 0.36, r2],
                lambda t, a: tint(BARK_DARK, BARK_HI, 0.45 + 0.35 * sin(a) - 0.15 * t),
                "Root",
                n=5,
                steps=1,
            )
            g.egg(p3, (r2 * 1.05, r2 * 1.05, r2 * 0.85), BARK_MID, "Root", 5, 3)

        # Golden Pretzel mounted SNUGLY on front-outer KNEE
        knee_pos = V((s * 90, -46, 160))
        knee_rot = rotation(x=-6, y=s * 12, z=s * -14)
        add_pretzel_knot(g, knee_pos, 41.0, rot_mat=knee_rot)

        # Dark Chocolate Digestive Biscuit tucked flush along inner-front SHIN
        shin_pos = V((s * 48, -42, 92))
        shin_rot = rotation(x=-4, y=s * -8, z=s * 16)
        add_biscuit_tablet(g, shin_pos, shin_rot, 32.0, 54.0, thick=12.5)

        # Melted Caramel hugging the front-outer ankle smoothly down onto the outer root!
        add_caramel_drip(
            g,
            [
                (s * 108, -32, 128),
                (s * 116, -40, 92),
                (s * 130, -42, 54),
                (s * 156, -44, 26),
                (s * 176, -46, 13),
            ],
            [11.0, 9.2, 7.6, 6.4, 5.2],
            end_bulb=True,
            n=5,
            steps=1,
        )
        # Soft curved caramel puddle tucked snugly below the knee pretzel (flush against front leg!)
        add_caramel_drip(
            g,
            [
                (s * 84, -46, 132),
                (s * 92, -52, 104),
                (s * 98, -52, 78),
            ],
            [9.2, 7.8, 6.4],
            end_bulb=True,
            n=5,
            steps=1,
        )

    # --- Curved Golden Waffle-Cone Belly Patch (crisp diagonal waffle UV!) ---
    waffle_rows = []
    n_u = 9
    n_v = 7
    for iv in range(n_v):
        fv = iv / (n_v - 1)
        z = 198.0 + fv * 144.0
        half_w = 22.0 + 88.0 * (sin(fv * pi * 0.68) ** 0.70)
        row = []
        for iu in range(n_u):
            fu = (iu / (n_u - 1)) * 2.0 - 1.0
            x = fu * half_w
            bulge = sqrt(max(0.0, 1.0 - (fu * 0.84) ** 2))
            y = -86.0 - 31.0 * bulge * (0.65 + 0.35 * sin(fv * pi))
            col = tint(WAFFLE_DK, WAFFLE_HI, 0.42 + 0.44 * bulge + 0.14 * fv)
            uv = pastry(x, z - 260.0, 26.0, holes=False)
            row.append(g.point(V((x, y, z)), col, "Root", uv))
        waffle_rows.append(row)
    for a, b in zip(waffle_rows, waffle_rows[1:]):
        for i in range(n_u - 1):
            g.faces.append((a[i], a[i + 1], b[i + 1], b[i]))
    # Subtle bark rim framing lower V of waffle belly
    g.tube(
        [(-88, -94, 318), (-58, -110, 250), (0, -113, 200), (58, -110, 250), (88, -94, 318)],
        [6.5, 7.5, 8.0, 7.5, 6.5],
        BARK_DARK,
        "Root",
        n=5,
        steps=1,
    )

    # --- Chest Snacks (Asymmetric per tree_x.png!) ---
    # Viewer's LEFT (-X): clearly exposed tilted dark chocolate biscuit seated proud on upper-left chest
    add_biscuit_tablet(
        g,
        (-76, -108, 350),
        rotation(x=-6, y=22, z=-24),
        48.0,
        54.0,
        thick=14.5,
    )
    # Viewer's RIGHT (+X): chunky golden chest pretzel
    add_pretzel_knot(
        g,
        (68, -108, 316),
        40.0,
        rot_mat=rotation(x=-8, y=-12, z=18),
    )


def build_cookie_face_and_caramel(g):
    """Smoothly integrated bark hood framing warm bright cookie face, goofy eyes, and liquid caramel glaze."""
    face_c = V((0, -86, 466))

    # --- Smoothly Blended Bark Collar Framing the Cookie Cavity ---
    n_hood = 18
    hood_pts = []
    hood_rads = []
    for i in range(n_hood):
        a = tau * i / n_hood
        ca, sa = cos(a), sin(a)
        rx, rz = 114.0, 108.0
        wob = 1.0 + 0.04 * sin(5 * a)
        x = rx * wob * ca
        z = rz * wob * sa
        # Blend deeper into trunk at sides so side profile is smooth and integrated!
        y = -82.0 + 34.0 * (ca * ca) + 12.0 * max(0.0, sa)
        hood_pts.append(V((x, y, 466.0 + z)))
        hood_rads.append((26.0, 22.0))
    g.tube(
        hood_pts,
        hood_rads,
        lambda t, a: tint(BARK_DEEP, BARK_HI, 0.42 + 0.40 * sin(a)),
        "Root",
        n=6,
        loop=True,
    )

    # --- Melted Caramel Rim Framing Lower/Side Border of Cookie Face ---
    rim_pts = []
    rim_rads = []
    for i in range(13):
        deg = -194.0 + i * (208.0 / 12.0)
        a = radians(deg)
        ca, sa = cos(a), sin(a)
        x = 104.0 * ca
        z = 466.0 + 98.0 * sa
        y = -98.0 + 24.0 * (ca * ca)
        rim_pts.append(V((x, y, z)))
        rim_rads.append(10.5 + 5.0 * max(0.0, -sa))
    g.tube(
        rim_pts,
        rim_rads,
        lambda t, a: tint(CARAMEL_DK, CARAMEL_HI, 0.56 + 0.34 * sin(a)),
        "Root",
        n=6,
        steps=1,
    )

    # --- Warm Bright Baked Chocolate-Chip Cookie Face Dome ---
    g.egg(
        face_c,
        (106.0, 56.0, 102.0),
        lambda q: tint(
            COOKIE_DK,
            COOKIE_HI,
            smooth(0.90 - 0.50 * sqrt(q.x * q.x + q.z * q.z) + 0.24 * max(0.0, -q.y)),
        ),
        "Root",
        18,
        11,
        uv=lambda q: pastry(q.x, q.z, 34.0, holes=True),
    )

    def cookie_pt(x, z, lift=2.0):
        nx = x / 106.0
        nz = (z - 466.0) / 102.0
        rad2 = min(0.92, nx * nx + nz * nz)
        ny = -sqrt(max(0.04, 1.0 - rad2))
        pos = face_c + V((x, ny * 56.0, z - 466.0))
        norm = V((nx / 106.0, ny / 56.0, nz / 102.0)).normalized()
        return pos + norm * lift, norm

    # --- Tidy Dark Chocolate Chips Around Perimeter & Forehead ---
    chip_coords = [
        (0, 536, 5.8),
        (-40, 534, 5.6),
        (40, 534, 5.6),
        (0, 506, 5.2),
        (-76, 510, 5.8),
        (76, 510, 5.8),
        (-86, 468, 6.2),
        (86, 468, 6.2),
        (-76, 428, 5.8),
        (76, 428, 5.8),
        (-46, 398, 6.0),
        (0, 388, 6.2),
        (46, 398, 6.0),
    ]
    for cx, cz, cr in chip_coords:
        pos, norm = cookie_pt(cx, cz, lift=1.4)
        rm, _, _, _ = basis_from_forward(norm)
        g.egg(
            pos,
            (cr, cr * 0.92, cr * 0.62),
            lambda q: tint(CHIP_DARK, CHIP_HI, smooth(q.z * 0.6 + 0.4)),
            "Root",
            6,
            4,
            rot=rm,
        )

    # --- Warm Friendly Chestnut Eyes (add_goofy_eye — ZERO shell bleed!) ---
    for s, _ in SIDES:
        epos, _ = cookie_pt(s * 40.0, 476.0, lift=-4.0)
        look = V((s * 0.14, -0.98, 0.04)).normalized()
        rm_e, _, _, _ = basis_from_forward(look)
        g.ring(epos + look * 4.0, 22.8, 4.4, COOKIE_DK, "Root", rot=rm_e, n=14, m=5)
        add_goofy_eye(
            g,
            epos,
            21.8,
            EYE_IRIS,
            EYE_RIM,
            look,
            side_sign=s,
            iris_scale=0.58,
            dark_pupil=0.28,
            sclera_col="fffcf7",
            sclera_n=18,
            sclera_m=10,
        )

        # Cute curved pistachio-green frosting/moss eyebrows
        b0, _ = cookie_pt(s * 18.0, 509.0, lift=6.2)
        b1, _ = cookie_pt(s * 44.0, 517.0, lift=7.2)
        b2, _ = cookie_pt(s * 70.0, 503.0, lift=5.8)
        g.tube(
            [b0, b1, b2],
            [10.5, 13.5, 8.2],
            lambda t, a: tint(MOSS_DK, MOSS_HI, 0.50 + 0.42 * sin(a)),
            "Root",
            n=6,
            steps=2,
        )
        for fx, fz, fr in [(s * 30.0, 517.0, 8.0), (s * 54.0, 513.0, 7.2)]:
            fp, _ = cookie_pt(fx, fz, lift=8.5)
            g.egg(fp, (fr, fr * 0.72, fr * 0.72), MOSS_HI, "Root", 5, 3)

    # --- Sculpted Cookie Button Nose ---
    nose_p, _ = cookie_pt(0.0, 452.0, lift=10.0)
    g.egg(
        nose_p,
        (19.5, 17.5, 15.5),
        lambda q: tint(COOKIE_MID, COOKIE_HI, smooth(q.z * 0.5 + 0.5 - q.y * 0.3)),
        "Root",
        10,
        7,
    )
    for s, _ in SIDES:
        g.egg(nose_p + V((s * 12.2, 4.5, -3.5)), (8.2, 7.2, 6.2), COOKIE_MID, "Root", 6, 4)

    # --- Warm Friendly Closed Smile with Corner Dimples ---
    smile_pts = []
    for sx, sz in [(-38, 430), (-20, 420), (0, 416), (20, 420), (38, 430)]:
        sp, _ = cookie_pt(sx, sz, lift=4.5)
        smile_pts.append(sp)
    g.tube(smile_pts, [3.6, 4.8, 5.2, 4.8, 3.6], SMILE_DARK, "Root", n=5, steps=1)
    lip_p, _ = cookie_pt(0.0, 408.0, lift=3.5)
    g.egg(lip_p, (22.0, 7.2, 5.8), COOKIE_HI, "Root", 7, 4)
    for s, _ in SIDES:
        dp, _ = cookie_pt(s * 41.0, 432.0, lift=3.5)
        g.egg(dp, (4.4, 3.4, 6.4), SMILE_DARK, "Root", 5, 3)

    # --- Glossy Liquid Caramel Glaze Collar & Rounded Drips (hugging bark & waffle cleanly!) ---
    # 1. Iconic sinuous S-wave caramel ribbon curving gracefully BELOW the left chest biscuit & framing upper waffle
    add_caramel_drip(
        g,
        [
            (16, -112, 368),
            (-10, -118, 344),
            (-42, -118, 314),
            (-76, -112, 306),
            (-104, -96, 286),
            (-112, -88, 264),
        ],
        [13.5, 12.8, 11.8, 10.6, 9.2, 7.6],
        end_bulb=True,
        n=6,
        steps=1,
    )
    # 2. Plump rounded collar drips (soft liquid tongues hugging chest & waffle border)
    chest_drips = [
        ([(-88, -90, 404), (-96, -98, 378)], [11.5, 8.2]),
        ([(-46, -112, 376), (-48, -118, 342)], [12.5, 8.6]),
        ([(-12, -116, 368), (-14, -120, 326)], [12.5, 8.4]),
        ([(28, -112, 374), (32, -116, 336)], [12.0, 8.2]),
        ([(70, -104, 392), (78, -106, 354)], [11.5, 7.8]),
        # Cute hanging tongue off the S-wave caramel ribbon over the left-waffle arch
        ([(-56, -116, 312), (-60, -118, 286)], [10.0, 7.4]),
    ]
    for path, rads in chest_drips:
        add_caramel_drip(g, path, rads, end_bulb=True, n=5, steps=1)


def build_arms_and_hands(g):
    """Chunky bent bark arms with smooth shoulders, mossy caps, candy canes, flush wrist biscuits & 5-digit hands."""
    for s, _ in SIDES:
        # Rounded bark shoulder joint seamlessly uniting arm into torso side
        g.egg(
            (s * 116, 8, 402),
            (46, 44, 46),
            lambda q: tint(BARK_DARK, BARK_HI, smooth(q.z * 0.5 + 0.5)),
            "Root",
            9,
            6,
        )
        # Chunky organically bent gnarled bark arm
        add_fluted_bark_tube(
            g,
            [
                (s * 114, 8, 402),
                (s * 168, -2, 362),
                (s * 204, -12, 298),
                (s * 214, -16, 240),
            ],
            [
                (44, 40),
                (38, 35),
                (35, 32),
                (32, 28),
            ],
            n=9,
            steps=2,
            ridge_freq=5,
            ridge_amp=0.072,
            phase=s * 0.9,
        )

        # Pistachio-green mossy cushion hugging top, front & rear of each shoulder
        moss_blobs = [
            (126, -4, 438, 28, 26, 17),
            (150, -6, 424, 26, 24, 16),
            (172, -6, 404, 20, 19, 14),
            (136, 16, 430, 24, 22, 15),
        ]
        for mx, my, mz, rx, ry, rz in moss_blobs:
            g.egg(
                (s * mx, my, mz),
                (rx, ry, rz),
                lambda q: tint(MOSS_DK, MOSS_HI, smooth(q.z * 0.6 + 0.5)),
                "Root",
                7,
                5,
            )
        g.egg((s * 144, -24, 434), 4.6, FLOWER_PINK, "Root", 4, 3)
        g.egg((s * 162, -22, 418), 4.3, FLOWER_YELLOW, "Root", 4, 3)

        # Symmetrical red-and-white striped Mini Candy Cane emerging from upper-outer forearm
        cane_pts = [
            V((s * 192, -10, 344)),
            V((s * 204, -12, 388)),
            V((s * 216, -13, 422)),
            V((s * 234, -13, 434)),
            V((s * 250, -13, 422)),
            V((s * 254, -13, 398)),
        ]
        g.tube(
            cane_pts,
            [10.2, 10.2, 9.8, 9.4, 8.6, 6.8],
            WHITE,
            "Root",
            n=8,
            steps=2,
            stripe=22.0,
        )
        g.egg(cane_pts[-1], 6.8, "e03e52", "Root", 5, 3)

        # Caramel drips hugging the forearm smoothly below the candy cane
        add_caramel_drip(
            g,
            [
                (s * 188, -28, 354),
                (s * 198, -36, 322),
                (s * 204, -38, 294),
            ],
            [9.5, 8.0, 6.6],
            end_bulb=True,
            n=5,
            steps=1,
        )
        add_caramel_drip(
            g,
            [
                (s * 214, -24, 342),
                (s * 224, -28, 310),
            ],
            [8.2, 6.2],
            end_bulb=True,
            n=5,
            steps=1,
        )

        # Dark Chocolate Digestive Biscuit Wrist Bracer seated FLUSH on outer-front forearm
        add_biscuit_tablet(
            g,
            (s * 216, -34, 274),
            rotation(x=-6, y=s * -16, z=s * -30),
            44.0,
            28.0,
            thick=11.5,
        )

        # Expressive Wooden Hand Palm + 5 Articulated Curled Wooden Fingers
        palm_c = V((s * 214, -16, 228))
        g.egg(
            palm_c,
            (31.0, 23.0, 28.0),
            lambda q: tint(BARK_DARK, BARK_HI, smooth(-q.y * 0.5 + 0.5)),
            "Root",
            9,
            6,
        )
        finger_specs = [
            ((-22, -12, -10), (-36, -18, -28), (-32, -20, -48), 9.6, 5.0),
            ((-14, -12, -22), (-16, -16, -48), (-10, -18, -72), 9.2, 4.6),
            ((0, -10, -24), (2, -13, -54), (2, -14, -80), 9.6, 4.6),
            ((14, -4, -22), (20, -6, -50), (18, -6, -74), 8.8, 4.4),
            ((24, 4, -16), (34, 4, -38), (34, 4, -58), 7.8, 4.0),
        ]
        for b_off, m_off, t_off, r0, r2 in finger_specs:
            p0 = palm_c + V((s * b_off[0], b_off[1], b_off[2]))
            p1 = palm_c + V((s * m_off[0], m_off[1], m_off[2]))
            p2 = palm_c + V((s * t_off[0], t_off[1], t_off[2]))
            g.tube(
                [p0, p1, p2],
                [r0, (r0 + r2) * 0.54, r2],
                lambda t, a: tint(BARK_DARK, BARK_HI, 0.50 + 0.35 * sin(a)),
                "Root",
                n=5,
                steps=1,
            )
            g.egg(p2, r2 * 1.02, BARK_HI, "Root", 4, 3)


def build_branches_and_twigs(g):
    """Short chunky flared upper boughs cradling the low-slung canopy, plus leafy twigs & candy berries."""
    # Shorter, thicker gnarled boughs so puffs sit snugly just above the forehead crown like tree_x.png!
    boughs = [
        # Left inner bough -> cradles front-left pink puff
        ([(-46, 10, 548), (-82, -8, 624), (-118, -28, 692)], [(42, 36), (29, 26), (18, 16)]),
        # Left outer bough -> cradles far-left pink puff
        ([(-86, 12, 558), (-162, -2, 608), (-238, -10, 650)], [(36, 32), (24, 22), (16, 14)]),
        # Right inner bough -> cradles front-right mint puff
        ([(48, 10, 548), (84, -8, 626), (118, -26, 694)], [(42, 36), (29, 26), (18, 16)]),
        # Right outer bough -> cradles far-right lilac puff
        ([(88, 12, 558), (164, 0, 608), (236, -8, 648)], [(36, 32), (24, 22), (16, 14)]),
        # Center-rear thick trunk bough -> seamlessly extends trunk up into rear & crown canopy
        ([(0, 26, 546), (0, 58, 654), (0, 74, 744)], [(56, 46), (38, 32), (22, 20)]),
        # Rear-left & rear-right cradling boughs
        ([(-54, 32, 558), (-126, 68, 642), (-168, 82, 706)], [(34, 30), (22, 20), (15, 14)]),
        ([(56, 32, 558), (128, 68, 640), (170, 80, 704)], [(34, 30), (22, 20), (15, 14)]),
    ]
    for path, rads in boughs:
        add_fluted_bark_tube(g, path, rads, n=8, steps=2, ridge_freq=5, ridge_amp=0.062)

    # Forked secondary lateral twigs poking beneath the outer pink/lilac puffs
    twigs = [
        ([(-144, -4, 598), (-202, -16, 608), (-248, -20, 622)], [14, 9, 5]),
        ([(-136, -8, 588), (-190, -18, 566), (-228, -22, 550)], [11, 7.5, 4.2]),
        ([(146, -2, 596), (204, -14, 608), (248, -18, 620)], [14, 9, 5]),
        ([(138, -6, 586), (190, -16, 566), (228, -20, 548)], [11, 7.5, 4.2]),
    ]
    for path, rads in twigs:
        g.tube(path, rads, BARK_MID, "Root", n=5, steps=1)

    # Caramel pools & rounded drips in crown forks & outer branch elbows (front + subtle rear fork drip)
    crown_drips = [
        ([(-22, -68, 582), (14, -70, 584), (48, -56, 602)], [13.0, 11.5, 10.0], False),
        ([(-56, -58, 604), (-62, -68, 564)], [11.0, 7.0], True),
        ([(46, -60, 600), (50, -68, 562)], [10.8, 6.8], True),
        ([(-124, -22, 588), (-138, -30, 558), (-142, -32, 536)], [11.5, 8.6, 6.6], True),
        ([(126, -20, 588), (140, -28, 558), (144, -30, 534)], [11.5, 8.6, 6.6], True),
        # Subtle rear crown fork caramel glaze for back-view richness
        ([(-26, 106, 568), (-32, 116, 534)], [10.5, 6.8], True),
        ([(28, 106, 566), (34, 114, 538)], [10.0, 6.6], True),
    ]
    for path, rads, bulb in crown_drips:
        add_caramel_drip(g, path, rads, end_bulb=bulb, n=5, steps=1)

    # Leafy sprouts & dangling candy berries beneath lower twigs!
    add_pointed_leaf(g, (-204, -20, 560), (-248, -26, 538), width=18, thick=5, roll_deg=20)
    add_pointed_leaf(g, (-198, -18, 556), (-222, -24, 518), width=16, thick=4.5, roll_deg=-15)
    g.tube([(-188, -18, 564), (-188, -20, 540)], [3.2, 2.8], LEAF_DK, "Root", n=4)
    g.egg((-188, -20, 530), (11.5, 10.0, 14.5), lambda q: tint(BEAN_RED, WHITE, 0.25 * max(0.0, q.z)), "Root", 7, 4)

    add_pointed_leaf(g, (204, -18, 560), (248, -24, 536), width=18, thick=5, roll_deg=-20)
    add_pointed_leaf(g, (198, -16, 556), (222, -22, 516), width=16, thick=4.5, roll_deg=15)
    g.tube([(188, -16, 564), (188, -18, 540)], [3.2, 2.8], LEAF_DK, "Root", n=4)
    g.egg((188, -18, 530), (11.5, 10.0, 14.5), lambda q: tint(BEAN_BLUE, WHITE, 0.25 * max(0.0, q.z)), "Root", 7, 4)


def build_cotton_candy_canopy(g):
    """Lush cozy broad cotton-candy cloud dome seated snugly over the gnarled boughs, plus lollipops & flowers."""
    # Fuller overlapping lobes with smoother radii (less harsh pinch creases!)
    broad_lobes = [
        (-0.56, -0.14, 0.08, 0.68, 0.66, 0.64),
        (0.56, -0.12, 0.10, 0.68, 0.66, 0.64),
        (0.0, -0.16, 0.44, 0.72, 0.68, 0.62),
        (0.0, 0.26, -0.14, 0.72, 0.68, 0.66),
    ]
    side_lobes = [
        (-0.50, -0.10, 0.12, 0.66, 0.64, 0.62),
        (0.50, -0.10, 0.10, 0.66, 0.64, 0.62),
        (0.0, -0.12, 0.44, 0.68, 0.64, 0.60),
    ]

    # --- 1. Far-left pastel pink puff (-X low) ---
    add_cotton_puff(g, (-258, -12, 668), 92, 84, 78, PINK_SHADE, PINK_BASE, PINK_HI, side_lobes, core_n=12, core_m=7)
    # --- 2. Upper-left-back mint puff ---
    add_cotton_puff(g, (-192, 36, 784), 96, 88, 84, MINT_SHADE, MINT_BASE, MINT_HI, side_lobes, core_n=11, core_m=7)
    # --- 3. Front-left mid pink puff ---
    add_cotton_puff(g, (-126, -46, 738), 98, 88, 82, PINK_SHADE, PINK_BASE, PINK_HI, broad_lobes, core_n=12, core_m=7)
    # --- 4. Broad grand top-center pink crown dome ---
    add_cotton_puff(g, (6, 4, 858), 132, 114, 96, PINK_SHADE, PINK_BASE, PINK_HI, broad_lobes, core_n=12, core_m=7)
    # --- 5. Front-right mid mint puff ---
    add_cotton_puff(g, (118, -46, 744), 100, 88, 82, MINT_SHADE, MINT_BASE, MINT_HI, broad_lobes, core_n=12, core_m=7)
    # --- 6. Upper-right-back mint puff ---
    add_cotton_puff(g, (218, 34, 774), 92, 86, 82, MINT_SHADE, MINT_BASE, MINT_HI, side_lobes, core_n=11, core_m=7)
    # --- 7. Far-right pastel lilac puff (+X low) ---
    add_cotton_puff(g, (260, -10, 666), 92, 84, 78, LILAC_SHADE, LILAC_BASE, LILAC_HI, side_lobes, core_n=12, core_m=7)

    # --- 8. Lush Rear 3D Canopy Puffs (+Y back so side/3/4/back views form a rich full dome!) ---
    add_cotton_puff(g, (-136, 98, 720), 98, 92, 86, PINK_SHADE, PINK_BASE, PINK_HI, side_lobes)
    add_cotton_puff(g, (0, 116, 768), 114, 98, 92, MINT_SHADE, MINT_BASE, MINT_HI, side_lobes)
    add_cotton_puff(g, (136, 96, 718), 98, 90, 84, LILAC_SHADE, LILAC_BASE, LILAC_HI, side_lobes)

    # --- Two Signature Big Swirled Lollipops (100% unclipped, sticks cleanly rooted in puffs!) ---
    # Viewer's left (-X): Mint-green & warm-cream swirl emerging from front-left pink puff, clear of crown
    l_stick_base = V((-134, -72, 746))
    l_stick_tip = V((-160, -84, 808))
    l_rot = rotation(x=84, y=20, z=10)
    add_swirl_lollipop(g, l_stick_base, l_stick_tip, 50.0, LOLLI_MINT, LOLLI_CREAM, l_rot)

    # Viewer's right (+X): Strawberry-pink & sunny-yellow swirl rooted cleanly inside front-right mint puff
    r_stick_base = V((158, -56, 756))
    r_stick_tip = V((190, -70, 818))
    r_rot = rotation(x=84, y=-22, z=-10)
    add_swirl_lollipop(g, r_stick_base, r_stick_tip, 50.0, LOLLI_ROSE, LOLLI_GOLD, r_rot)

    # --- Plump 6-Petal Candy Flowers Seated Flush on Canopy Puffs ---
    # 1. Sky-blue flower on far-left pink puff
    add_candy_flower(
        g,
        (-268, -94, 678),
        36.0,
        FLOWER_BLUE,
        FLOWER_BLUE_HI,
        FLOWER_YELLOW,
        normal_dir=(-0.34, -0.92, 0.14),
    )
    # 2. Sunny-yellow flower on top-center pink crown puff (upper-right)
    add_candy_flower(
        g,
        (60, -104, 888),
        32.0,
        FLOWER_YELLOW,
        WHITE,
        FLOWER_PINK,
        normal_dir=(0.14, -0.94, 0.28),
    )
    # 3. Bubblegum-pink flower on front-right mint puff
    add_candy_flower(
        g,
        (122, -134, 758),
        38.0,
        FLOWER_PINK,
        FLOWER_PINK_HI,
        FLOWER_YELLOW,
        normal_dir=(0.14, -0.97, 0.14),
    )
    # 4. Back-center pink flower for adorable 360-degree view
    add_candy_flower(
        g,
        (0, 212, 782),
        36.0,
        FLOWER_PINK,
        FLOWER_PINK_HI,
        FLOWER_YELLOW,
        normal_dir=(0.0, 0.98, 0.18),
    )

    # --- Glossy Jellybeans Seated Cleanly on Puff Surfaces ---
    jellybeans = [
        # Front-left pink puff
        ((-176, -126, 720), (-0.36, -0.92, -0.08), 32, BEAN_BLUE, 1.05),
        ((-66, -130, 754), (0.08, -0.98, 0.10), -35, BEAN_YELLOW, 1.05),
        # Top-center pink crown puff
        ((-26, -102, 912), (-0.12, -0.92, 0.36), 36, BEAN_BLUE, 1.08),
        # Front-right mint puff
        ((54, -130, 760), (-0.22, -0.96, 0.12), -42, BEAN_RED, 1.05),
        ((176, -126, 728), (0.36, -0.92, -0.08), 28, BEAN_ORANGE, 1.05),
        # Far-right lilac puff
        ((274, -90, 706), (0.32, -0.92, 0.22), 16, BEAN_RED, 1.02),
        ((268, -94, 658), (0.30, -0.94, -0.06), -40, BEAN_YELLOW, 1.08),
        # Upper-right mint puff blue accent
        ((260, -24, 792), (0.48, -0.84, 0.24), 18, BEAN_BLUE, 0.82),
        # Back puffs jellybeans
        ((-146, 186, 736), (-0.25, 0.94, 0.18), 24, BEAN_YELLOW, 1.02),
        ((148, 182, 732), (0.28, 0.94, 0.16), -26, BEAN_BLUE, 1.02),
    ]
    for pos, norm, tilt, col, sc in jellybeans:
        add_jellybean(g, pos, norm, tilt, col, scale=sc)

    # Dangling pink sugar drop cleanly attached by a tiny stem to underside of far-right lilac puff!
    g.tube([(272, -32, 616), (274, -36, 592)], [3.2, 2.8], LILAC_SHADE, "Root", n=4)
    g.egg((274, -36, 582), (10.5, 9.5, 13.5), lambda q: tint(FLOWER_PINK, WHITE, 0.28 * max(0.0, q.z)), "Root", 7, 4)

    # --- Sculpted Botanical Leaves Framing the Cotton-Candy Canopy ---
    canopy_leaves = [
        ((-296, -22, 744), (-346, -28, 774), 21, 15),
        ((-286, -16, 756), (-318, -22, 808), 19, -10),
        ((96, -16, 922), (132, -24, 968), 23, -18),
        ((302, -18, 728), (352, -24, 760), 21, -15),
        ((292, -12, 742), (324, -18, 794), 19, 12),
        ((-260, 40, 828), (-302, 46, 862), 19, 15),
        ((278, 38, 814), (318, 44, 848), 19, -15),
    ]
    for b, t, w, roll in canopy_leaves:
        add_pointed_leaf(g, b, t, width=w, thick=5.5, roll_deg=roll)


def build():
    g = CandyShowcase("tree", unit=0.001, triangle_budget=18000)
    build_trunk_and_roots(g)
    build_cookie_face_and_caramel(g)
    build_arms_and_hands(g)
    build_branches_and_twigs(g)
    build_cotton_candy_canopy(g)
    g.export_showcase(target_height=1060, ground=True)


if __name__ == "__main__":
    build()
