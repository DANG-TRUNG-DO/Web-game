"""Rồng Kẹo (rong) — Showcase Static 3D Model v4 (2★ Hiếm, L_size).

Zero-decimation CandyShowcase rebuild matched closely to rong_x.png:
- Graceful diagonal S-curved Eastern candy dragon (no wings) with compact ~1:1 silhouette
- True diagonal pastel rainbow candy stripes along neck/chest (replaces horizontal rings)
- Plump interlocking marshmallow belly scutes & chunky curated gummy/wafer patchwork
- Bright golden waffle-grid flank plaques + wrapped cellophane candies + dorsal gumdrop spikes
- Red sprinkle-dusted dragon head, wide open jaw with candy-cane lips, fangs, pink tongue,
  and fuller fluffy pink chin beard
- Peppermint swirl eyes cleanly layered on add_goofy_eye (green/white RIGHT -X, red/white LEFT +X)
- Crisp diagonal orange-and-white striped branched antlers on candy-corn collars, central
  3-band candy-corn horn, golden wafer-grid ears, fuller pink eyebrows & cheek mane,
  proud cheek rosette swirl clusters, and flowing red-and-white candy-cane whiskers
- Giant crisp rainbow-swirl lollipop tail with upward-back curling pink icing flame crest
- Expressive raised front-right waving claw hand (-X) with vertical splayed fingers, planted
  front-left candy-cane leg (+X), and planted rear waffle-cone legs, all flush at Z=0.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; +deg pitches DOWN.
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    SPRINKLES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    clamp,
    color,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CandyShowcase,
    add_candy_corn,
    add_goofy_eye,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_waffle_tile,
    basis_from_forward,
)

# ── Palette matched to rong_x.png ──────────────────────────────────────────────
HEAD_RED = "df3c4e"
HEAD_HI = "f45d6d"
HEAD_DARK = "9e2131"
NOSE_RED = "ef3a4d"
NOSE_HI = "ff8796"
MOUTH_DARK = "4a1421"
TONGUE_PINK = "f67ca0"
TONGUE_LT = "ffabc4"

PINK_MANE = "f7a8c5"
PINK_LIGHT = "ffd6e5"

MARSH_CREAM = "fdf1e2"
MARSH_PINK = "f8adc4"
MARSH_YEL = "ffe17c"

GUMMY_YEL = "ffd045"
GUMMY_GRN = "56c981"
GUMMY_RED = "ec4c63"
GUMMY_BLU = "4eb4ee"
GUMMY_PNK = "f88fbd"
GUMMY_ORG = "ff8e3c"
GUMMY_PRP = "a76ae3"

# Brighter toasted golden wafer palette so diamond waffle pattern pops!
WAFER_GOLD = "e8ae62"
WAFER_RIM = "9c5c2c"

NECK_STRIPE_COLS = [
    color("fff7ea"),  # cream white
    color("e84a5e"),  # candy red
    color("fff7ea"),  # cream white
    color("52b9f0"),  # sky blue
    color("fff7ea"),  # cream white
    color("ffd44a"),  # lemon yellow
]

DORSAL_COLORS = [
    ("ec4c63", "ff99a8"),  # red
    ("ff8e3c", "ffc896"),  # orange
    ("ffd045", "fff09e"),  # yellow
    ("58cc7b", "adf0bc"),  # green
    ("4eb4ee", "a6defa"),  # blue
    ("a76ae3", "d6b5f7"),  # purple
    ("f878ac", "ffc2dc"),  # pink
]

CLAW_COLORS = [
    "ea3d55",  # red
    "ffc938",  # yellow
    "4cb8ec",  # blue
    "64cf7d",  # green
    "f67eb0",  # pink
    "ff8c38",  # orange
]

RAINBOW_LOLLI = [
    color("f44d82"),  # berry pink
    color("ff922e"),  # tangerine
    color("ffde38"),  # lemon yellow
    color("4ed477"),  # mint green
    color("3caef2"),  # sky blue
    color("fff7ea"),  # cream separator
]


def build_spine_sampler(ctrl_pts, ctrl_rads, steps=3):
    pts = spline([V(p) for p in ctrl_pts], steps)
    rads = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_rads], steps)]
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = cum[-1]

    ups = []
    prev_up = V((0, -0.45, 1.0)).normalized()
    for i in range(len(pts)):
        p_prev = pts[max(0, i - 1)]
        p_next = pts[min(len(pts) - 1, i + 1)]
        tang = (p_next - p_prev).normalized()
        blend = prev_up.lerp(Z, 0.25)
        if abs(blend.dot(tang)) > 0.90:
            blend = prev_up
        up = (blend - tang * blend.dot(tang)).normalized()
        if up.length < 1e-4:
            up = prev_up
        ups.append(up)
        prev_up = up

    def sample(frac):
        s = clamp(frac) * total
        idx = 0
        for i in range(len(cum) - 1):
            if cum[i + 1] >= s:
                idx = i
                break
        else:
            idx = len(cum) - 2
        seg = max(1e-5, cum[idx + 1] - cum[idx])
        u = (s - cum[idx]) / seg
        pos = pts[idx].lerp(pts[idx + 1], u)
        rad = rads[idx] + (rads[idx + 1] - rads[idx]) * u
        tang = (pts[idx + 1] - pts[idx]).normalized()
        up = ups[idx].lerp(ups[idx + 1], u).normalized()
        left = tang.cross(up).normalized()
        up = left.cross(tang).normalized()
        return pos, tang, left, up, rad

    return pts, rads, cum, total, sample


def add_diagonal_striped_tube(g, pts, rads, palette, n=12, stripe_mm=145.0, twist=1.0):
    """Smooth tube painted with TRUE diagonal spiraling candy stripes in vertex colors."""
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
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
        r = rads[i]
        row = []
        for a in angles(n):
            phase = ((cum[i] / stripe_mm) + twist * (a / tau)) % 1.0
            idx = int(phase * len(palette)) % len(palette)
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r, palette[idx], "Root"))
        rows.append(row)
    g.loft(rows)


def add_waffle_tube(g, path, radii, n=9, steps=2, step_mm=22.0, base_col="e9b266", shade_col="bb7838"):
    """Tube with golden waffle-cone grid UV cleanly mapped along circumference and length."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = [v.x for v in (spline([V((r, 0, 0)) for r in radii], steps) if steps > 1 else [V((r, 0, 0)) for r in radii])]
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = max(1.0, cum[-1])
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
        r = rads[i]
        v_coord = 0.32 + max(-0.125, min(0.125, (cum[i] - total * 0.5) / (16.0 * step_mm)))
        row = []
        for a in angles(n):
            u_coord = 0.5 + (r * a) / (16.0 * step_mm)
            col = tint(shade_col, base_col, 0.55 + 0.45 * sin(a))
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root", (u_coord, v_coord)))
        rows.append(row)
    g.loft(rows)


def add_swirl_cap(g, center, mat, r_xy, thick, col_a, col_b, arms=3, twist=7.5, n_ang=20, n_rad=3):
    """Crisp peppermint pinwheel spiral disc oriented with mat local +Z = look_dir."""
    center = V(center)
    h = thick * 0.5

    def swirl_c(lx, ly):
        r = sqrt(lx * lx + ly * ly) / max(1.0, r_xy)
        ang = atan2(ly, lx)
        wave = sin(arms * ang + r * twist)
        return col_a if wave >= 0.0 else col_b

    rows = []
    for s_r, lz in [(0.92, -h), (1.0, 0.0), (0.98, h)]:
        row = []
        for a in angles(n_ang):
            lx, ly = r_xy * s_r * cos(a), r_xy * s_r * sin(a)
            row.append(g.point(center + mat @ V((lx, ly, lz)), swirl_c(lx, ly), "Root"))
        rows.append(row)
    for ir in range(n_rad - 1, 0, -1):
        sr = 0.98 * (ir / n_rad)
        row = []
        for a in angles(n_ang):
            lx, ly = r_xy * sr * cos(a), r_xy * sr * sin(a)
            row.append(g.point(center + mat @ V((lx, ly, h + 0.35 * (1.0 - sr))), swirl_c(lx, ly), "Root"))
        rows.append(row)
    g.loft(rows)


def add_rainbow_lollipop(g, center, mat, radius, thick=48, n_ang=36, n_rad=6):
    """Crisp vivid rainbow-swirl lollipop disc on BOTH faces."""
    center = V(center)
    h = thick * 0.5

    def rainbow_col(lx, ly):
        r = sqrt(lx * lx + ly * ly) / max(1.0, radius)
        ang = atan2(ly, lx)
        # Tight vibrant spiral bands with crisp separation
        phase = ((ang / tau) + r * 1.15) % 1.0
        idx = int(phase * len(RAINBOW_LOLLI)) % len(RAINBOW_LOLLI)
        return RAINBOW_LOLLI[idx]

    rows = []
    for ir in range(1, n_rad):
        sr = ir / n_rad
        lz = -h * (1.0 + 0.14 * (1.0 - sr * sr))
        row = []
        for a in angles(n_ang):
            lx, ly = radius * sr * cos(a), radius * sr * sin(a)
            row.append(g.point(center + mat @ V((lx, ly, lz)), rainbow_col(lx, ly), "Root"))
        rows.append(row)
    for sr, lz in [(0.96, -h), (1.02, -h * 0.5), (1.02, h * 0.5), (0.96, h)]:
        row = []
        for a in angles(n_ang):
            lx, ly = radius * sr * cos(a), radius * sr * sin(a)
            row.append(g.point(center + mat @ V((lx, ly, lz)), rainbow_col(lx, ly), "Root"))
        rows.append(row)
    for ir in range(n_rad - 1, 0, -1):
        sr = ir / n_rad
        lz = h * (1.0 + 0.14 * (1.0 - sr * sr))
        row = []
        for a in angles(n_ang):
            lx, ly = radius * sr * cos(a), radius * sr * sin(a)
            row.append(g.point(center + mat @ V((lx, ly, lz)), rainbow_col(lx, ly), "Root"))
        rows.append(row)
    g.loft(rows)


def add_dorsal_spike(g, base_pos, up_dir, tang_dir, radius, height, col_base, col_hi):
    b = V(base_pos)
    u = V(up_dir).normalized()
    t = V(tang_dir).normalized()
    axis_dir = (u + t * 0.34).normalized()
    mat, _, _, f_v = basis_from_forward(axis_dir)
    c = b + f_v * (height * 0.34)
    g.egg(
        c,
        (radius * 0.88, radius * 1.18, height * 0.68),
        lambda q, cb=col_base, ch=col_hi: tint(cb, ch, smooth(q.z * 0.75 + 0.35)),
        "Root",
        n=8,
        m=5,
        rot=mat,
        shape=0.88,
    )


def add_wrapped_candy(g, center, rot_mat, body_r, body_len, body_col, stripe_col=WHITE, wrap_col="f7f2f5"):
    center = V(center)
    u_dir = rot_mat @ X
    g.egg(
        center,
        (body_len * 0.56, body_r, body_r * 0.82),
        lambda q, bc=body_col, sc=stripe_col: sc if sin(q.x * 8.5 + q.y * 4.0) > 0.32 else bc,
        "Root",
        n=10,
        m=6,
        rot=rot_mat,
        shape=0.88,
    )
    for s in (-1, 1):
        pinch = center + u_dir * (s * body_len * 0.46)
        flare = center + u_dir * (s * (body_len * 0.46 + 28))
        g.cone(pinch, flare, body_r * 0.28, body_r * 0.72, wrap_col, "Root", n=7)


def add_rosette_candy(g, center, mat, r, col_a=GUMMY_RED, col_b=WHITE):
    add_swirl_cap(g, center, mat, r, r * 0.72, col_a, col_b, arms=3, twist=6.8, n_ang=14, n_rad=2)


def add_striped_antler_branch(g, path, radii, col_a="ff7c22", col_b=WHITE, n=9, steps=3, bands=7):
    """Crisp orange-and-white diagonal banded antler tube (high ring density, zero smear)."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = [v.x for v in (spline([V((r, 0, 0)) for r in radii], steps) if steps > 1 else [V((r, 0, 0)) for r in radii])]
    rows = []
    axis = None
    total_pts = max(1, len(pts) - 1)
    for i, p in enumerate(pts):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        r = rads[i]
        t_frac = i / total_pts
        row = []
        for a in angles(n):
            # Crisp diagonal bands stepping cleanly along tube + slight spiral offset
            phase = (t_frac * bands * 0.5 + 0.35 * (a / tau)) % 1.0
            c = col_a if phase < 0.52 else col_b
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r, c, "Root"))
        rows.append(row)
    g.loft(rows)


def add_mane_tuft(g, base, tip, r_base, up_bias=0.0, col_base=PINK_MANE, col_tip=PINK_LIGHT, n=7):
    base, tip = V(base), V(tip)
    mid = base.lerp(tip, 0.52) + Z * up_bias
    g.tube(
        [base, mid, tip],
        [r_base, r_base * 0.80, 4.0],
        lambda t, a: tint(col_base, col_tip, smooth(t * 0.95 + 0.1 * sin(a))),
        "Root",
        n=n,
        steps=2,
    )


def add_planted_dragon_foot(g, ankle, fwd_dir, claws_cols, radius=25):
    """Golden biscuit foot resting FLUSH at Z=0 with splayed toes and colorful claws."""
    ankle = V(ankle)
    fwd = V((fwd_dir[0], fwd_dir[1], 0.0)).normalized()
    right = fwd.cross(Z).normalized()
    pad_c = V((ankle.x, ankle.y, 18.0)) + fwd * 22.0
    rot_m = rotation(z=atan2(fwd.y, fwd.x) * 180.0 / pi + 90.0)
    g.egg(
        pad_c,
        (radius * 1.40, radius * 1.48, 18.0),
        lambda q: tint(BISCUIT_RIM, BISCUIT_LT, smooth(q.z * 0.65 + 0.45)),
        "Root",
        n=10,
        m=5,
        rot=rot_m,
    )
    for i, deg in enumerate([-36.0, 0.0, 36.0]):
        ang = radians(deg)
        td = (fwd * cos(ang) + right * sin(ang)).normalized()
        t_base = pad_c + td * (radius * 0.78)
        t_knuckle = V((t_base.x + td.x * 34.0, t_base.y + td.y * 34.0, 14.0))
        claw_tip = V((t_knuckle.x + td.x * 30.0, t_knuckle.y + td.y * 30.0, 4.0))
        g.tube([t_base, t_knuckle], [13.5, 11.5], BISCUIT, "Root", n=6)
        g.cone(t_knuckle - td * 4.0, claw_tip, 11.0, 2.6, claws_cols[i % len(claws_cols)], "Root", n=6)
    d_base = pad_c - fwd * (radius * 0.90) + Z * 2.0
    d_tip = V((d_base.x - fwd.x * 26.0, d_base.y - fwd.y * 26.0, 5.0))
    g.cone(d_base, d_tip, 10.0, 2.6, claws_cols[-1], "Root", n=6)


def add_raised_dragon_hand(g, wrist, claws_cols):
    """Expressive upright waving dragon claw hand facing forward-left (-Y, -X)."""
    wrist = V(wrist)
    palm_fwd = V((-0.42, -0.86, 0.28)).normalized()
    palm_up = V((0.08, 0.28, 0.95)).normalized()
    palm_side = palm_fwd.cross(palm_up).normalized()
    palm_up = palm_side.cross(palm_fwd).normalized()
    rot_m = Matrix((palm_side, palm_fwd, palm_up)).transposed()

    palm_c = wrist + palm_fwd * 8.0 + palm_up * 10.0
    g.egg(
        palm_c,
        (28, 20, 29),
        lambda q: tint(BISCUIT_RIM, BISCUIT_LT, smooth(q.z * 0.5 + 0.55)),
        "Root",
        n=10,
        m=5,
        rot=rot_m,
    )
    # 4 splayed curving upright fingers + sharp colorful claws!
    finger_specs = [
        # (side_off, up_off, fwd_dir_local, claw_col)
        (-0.85, 0.72, V((-0.65, -0.65, 0.55)), claws_cols[0]),  # upper outer
        (-0.22, 0.92, V((-0.25, -0.78, 0.85)), claws_cols[1]),  # top index
        (0.55, 0.55, V((0.35, -0.82, 0.52)), claws_cols[2]),    # middle-front
        (0.82, -0.35, V((0.55, -0.75, -0.25)), claws_cols[3]),  # lower thumb
    ]
    for sx, uz, ldir, cc in finger_specs:
        fd = (palm_side * ldir.x + palm_fwd * (-ldir.y) + palm_up * ldir.z).normalized()
        # Note: make fingers clearly project forward/upward/outward
        f_base = palm_c + palm_side * (sx * 24.0) + palm_up * (uz * 20.0)
        f_knuckle = f_base + fd * 28.0
        f_tip = f_knuckle + (fd + palm_fwd * 0.55 - palm_up * 0.25).normalized() * 30.0
        g.tube([f_base, f_knuckle], [11.5, 9.5], BISCUIT, "Root", n=6)
        g.cone(f_knuckle - fd * 3.0, f_tip, 9.5, 2.2, cc, "Root", n=6)


def build():
    g = CandyShowcase("rong", unit=0.001, triangle_budget=18000)

    # ── 1. Graceful Sinuous S-Curved Spine (slightly more compact along Y!) ───
    spine_ctrl = [
        V((0, -196, 618)),    # 0: skull base / upper neck
        V((8, -154, 512)),    # 1: smooth sweeping neck curve
        V((18, -120, 392)),   # 2: graceful diagonal chest sweep
        V((8, -110, 265)),    # 3: rounded chest curve
        V((-8, -28, 186)),    # 4: low belly bend
        V((-14, 72, 240)),    # 5: rising belly arch
        V((10, 174, 336)),    # 6: mid-back arch peak
        V((22, 270, 272)),    # 7: rear hip descent
        V((2, 344, 198)),     # 8: rear tail loop trough
        V((-22, 412, 228)),   # 9: tail sweeping upward
        V((-28, 456, 326)),   # 10: tail vertical climb
        V((-16, 448, 438)),   # 11: tail lollipop stem base
    ]
    spine_rads = [52, 62, 70, 76, 74, 68, 66, 58, 49, 41, 31, 21]
    pts, rads, cum, total, sample = build_spine_sampler(spine_ctrl, spine_rads, steps=4)

    # True DIAGONAL pastel rainbow stripes on neck/chest (0..45%) + rich red rear core!
    split_idx = int(len(pts) * 0.45)
    add_diagonal_striped_tube(
        g, pts[: split_idx + 2], rads[: split_idx + 2], NECK_STRIPE_COLS, n=18, stripe_mm=138.0, twist=1.0
    )
    g.tube(
        pts[split_idx - 1 :],
        rads[split_idx - 1 :],
        lambda t, a: tint(HEAD_DARK, HEAD_RED, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=12,
        steps=1,
    )

    # Golden waffle-cone tail collar right beneath the lollipop stem
    stem_base = pts[-1] - V((0, 0, 22))
    stem_top = pts[-1] + V((0, 0, 86))
    add_waffle_tube(g, [stem_base, stem_base.lerp(stem_top, 0.5), stem_top], [25, 20, 15], n=9, steps=1)
    g.egg(stem_base + V((0, 0, 8)), (30, 30, 13), PINK_LIGHT, "Root", n=10, m=5)

    # ── 2. Giant Crisp Rainbow-Swirl Lollipop Tail Tip! ───────────────────────
    lolli_c = stem_top + V((4, -4, 102))
    lolli_mat = rotation(x=90, z=-64)
    add_rainbow_lollipop(g, lolli_c, lolli_mat, radius=120, thick=48, n_ang=38, n_rad=6)

    # Playful pink icing swirl flame crest whipping UP & BACK (+Y, +Z)!
    crest_dir_x = lolli_mat @ X  # note: points mostly (-Y) toward head!
    crest_dir_z = lolli_mat @ Y  # points straight UP (+Z)!
    crest_back = -crest_dir_x    # points BACKWARD (+Y) away from head!
    crest_base = lolli_c + crest_dir_z * 98 + crest_back * -8
    g.tube(
        [
            crest_base - crest_back * 26,
            crest_base + crest_dir_z * 32 + crest_back * 16,
            crest_base + crest_dir_z * 58 + crest_back * 58,
            crest_base + crest_dir_z * 78 + crest_back * 96,
        ],
        [32, 26, 16, 4.5],
        lambda t, a: tint("f05a8e", "ffd0de", smooth(t * 0.8 + 0.25 * sin(a))),
        "Root",
        n=8,
        steps=2,
    )

    # ── 3. Plush Interlocking Marshmallow Belly Scutes ────────────────────────
    belly_specs = [
        (0.06, MARSH_YEL, 1.24, 0.96),
        (0.13, MARSH_CREAM, 1.32, 1.00),
        (0.20, MARSH_CREAM, 1.36, 1.04),
        (0.27, MARSH_YEL, 1.40, 1.08),
        (0.34, GUMMY_GRN, 1.46, 1.14),
        (0.41, GUMMY_RED, 1.40, 1.06),
        (0.49, MARSH_CREAM, 1.26, 0.94),
        (0.58, MARSH_PINK, 1.18, 0.88),
        (0.68, MARSH_CREAM, 1.14, 0.84),
        (0.78, MARSH_YEL, 1.06, 0.78),
    ]
    for frac, col, w_sc, h_sc in belly_specs:
        p, tang, left, up, r = sample(frac)
        rm = Matrix((left, tang, up)).transposed()
        off = -up * (r * 0.72)
        g.box(
            p + off,
            (r * w_sc * 1.16, r * 0.96, r * h_sc * 0.74),
            16,
            col,
            "Root",
            rot=rm,
        )

    # ── 4. Curated Chunky Patchwork Gummies, Bright Waffle Plaques & Candies ──
    gummy_flanks = [
        # (frac, side_sign, col, size_yz, thick, tilt_deg)
        (0.42, +1, GUMMY_BLU, (84, 76), 38, 18),
        (0.42, -1, GUMMY_YEL, (82, 74), 36, -16),
        (0.56, +1, MARSH_PINK, (84, 78), 42, 22),
        (0.56, -1, GUMMY_GRN, (82, 74), 36, -18),
        (0.69, +1, GUMMY_BLU, (76, 68), 36, 10),
        (0.69, -1, MARSH_CREAM, (74, 66), 36, -12),
        (0.78, +1, GUMMY_GRN, (66, 60), 32, 14),
        (0.78, -1, GUMMY_PNK, (66, 60), 32, -14),
        (0.86, +1, GUMMY_RED, (56, 52), 28, -8),
        (0.86, -1, GUMMY_YEL, (56, 52), 28, 10),
    ]
    for frac, side, col, (sy, sz), th, tilt in gummy_flanks:
        p, tang, left, up, r = sample(frac)
        rm = Matrix((left, tang, up)).transposed() @ rotation(x=tilt)
        center = p + left * (side * r * 0.72) + up * (r * 0.04)
        g.box(center, (th, sy, sz), 15, col, "Root", rot=rm)

    # Prominent Bright Golden Waffle-Grid Plaques (chest & mid-arch flanks!)
    for frac, side, sy, sz, tilt in [
        (0.32, +1, 96, 76, -24),  # chest left (+X) hero waffle plaque!
        (0.32, -1, 92, 72, 24),   # chest right (-X) waffle plaque!
        (0.62, +1, 94, 78, 14),   # mid-arch left (+X) hero waffle plaque!
        (0.62, -1, 92, 76, -14),  # mid-arch right (-X) waffle plaque!
    ]:
        p, tang, left, up, r = sample(frac)
        out_n = left * side
        rm = Matrix((tang, up, out_n)).transposed() @ rotation(z=tilt)
        add_waffle_tile(g, p + out_n * (r * 0.85), rm, sy, sz, 24, edge_col=WAFER_RIM, top_col=WAFER_GOLD)

    # Cute Wrapped Red/White Swirl Candy on belly flanks!
    for frac, side in [(0.49, +1), (0.49, -1)]:
        p, tang, left, up, r = sample(frac)
        out_n = left * side
        rm = Matrix((tang, up, out_n)).transposed() @ rotation(z=24 * side)
        add_wrapped_candy(g, p + out_n * (r * 0.80), rm, body_r=28, body_len=50, body_col=GUMMY_RED, stripe_col=WHITE)

    # Angled plump marshmallow cylinder across rising mid-back arch
    p54, t54, l54, u54, r54 = sample(0.54)
    g.tube(
        [p54 + u54 * (r54 * 0.64) - l54 * 36, p54 + u54 * (r54 * 0.64) + l54 * 36],
        [30, 30],
        lambda t, a: MARSH_PINK if t < 0.35 else MARSH_CREAM,
        "Root",
        n=9,
    )

    # ── 5. Rainbow Gumdrop Dorsal Spikes along neck, back & tail ──────────────
    spike_fracs = [0.07, 0.14, 0.21, 0.28, 0.35, 0.42, 0.49, 0.56, 0.62, 0.69, 0.76, 0.83, 0.89]
    for i, frac in enumerate(spike_fracs):
        p, tang, left, up, r = sample(frac)
        sc = 1.0 - 0.38 * max(0.0, frac - 0.55) / 0.45
        cb, ch = DORSAL_COLORS[i % len(DORSAL_COLORS)]
        add_dorsal_spike(
            g,
            p + up * (r * 0.76),
            up,
            tang,
            radius=23 * sc,
            height=48 * sc,
            col_base=cb,
            col_hi=ch,
        )

    # ── 6. Expressive Red Eastern Candy Dragon Head ───────────────────────────
    head_c = V((0, -230, 666))
    head_tilt = rotation(x=-8)

    def hp(local_pt):
        return head_c + head_tilt @ V(local_pt)

    g.egg(
        head_c,
        (94, 96, 84),
        lambda q: tint(HEAD_DARK, HEAD_HI, smooth(q.z * 0.55 + 0.52 - 0.18 * q.y)),
        "Root",
        n=18,
        m=11,
        rot=head_tilt,
    )
    g.egg(
        hp((0, -96, -12)),
        (66, 82, 46),
        lambda q: tint(HEAD_RED, HEAD_HI, smooth(q.z * 0.6 + 0.45)),
        "Root",
        n=16,
        m=9,
        rot=head_tilt,
        shape=0.90,
    )
    for s, _ in SIDES:
        g.egg(hp((s * 66, -34, -18)), (38, 46, 34), HEAD_RED, "Root", n=10, m=6, rot=head_tilt)

    # Glossy strawberry-red jellybean nose + nostrils
    g.egg(
        hp((0, -162, 6)),
        (35, 26, 26),
        lambda q: tint(NOSE_RED, NOSE_HI, smooth(q.z * 0.65 - q.y * 0.45 + 0.3)),
        "Root",
        n=12,
        m=7,
        rot=head_tilt,
    )
    g.egg(hp((-10, -184, 16)), 6.5, "ffdce2", "Root", n=6, m=4)
    for s, _ in SIDES:
        g.egg(hp((s * 18, -172, -4)), (8.5, 8, 6.5), MOUTH_DARK, "Root", n=6, m=4)

    # Wider open roaring jaw + dark cavity + pink tongue
    jaw_rot = head_tilt @ rotation(x=32)
    g.egg(
        hp((0, -76, -74)),
        (52, 72, 26),
        lambda q: tint(HEAD_DARK, HEAD_RED, smooth(-q.z * 0.35 + 0.4)),
        "Root",
        n=12,
        m=7,
        rot=jaw_rot,
    )
    g.egg(hp((0, -82, -52)), (44, 58, 22), MOUTH_DARK, "Root", n=9, m=5, rot=jaw_rot)
    g.egg(
        hp((0, -100, -48)),
        (31, 50, 13),
        lambda q: tint(TONGUE_PINK, TONGUE_LT, smooth(-q.y * 0.6 + 0.45)),
        "Root",
        n=9,
        m=5,
        rot=jaw_rot,
    )

    # Candy-cane striped upper & lower lips
    for s, _ in SIDES:
        g.tube(
            [hp((s * 54, -26, -24)), hp((s * 58, -88, -32)), hp((s * 34, -152, -26)), hp((0, -168, -22))],
            [12, 11.5, 10.5, 9],
            WHITE,
            "Root",
            n=7,
            steps=2,
            stripe=18,
        )
        g.tube(
            [hp((s * 48, -34, -54)), hp((s * 46, -90, -68)), hp((s * 26, -136, -76)), hp((0, -144, -78))],
            [11, 10.5, 9.5, 8],
            WHITE,
            "Root",
            n=7,
            steps=2,
            stripe=18,
        )

    # Sharp white teeth & front fangs
    for s, _ in SIDES:
        for ty, tz_u, r_t, h_t in [(-82, -32, 6.2, 18), (-110, -30, 6.6, 19), (-136, -26, 7.8, 24)]:
            base = hp((s * (44 if ty > -120 else 30), ty, tz_u))
            add_sharp_tooth(g, base, base + V((0, -4, -h_t)), r_t, n=6)
        for ty, r_t, h_t in [(-94, 5.8, 15), (-122, 6.4, 17)]:
            base = hp((s * (36 if ty > -110 else 24), ty, -68))
            add_sharp_tooth(g, base, base + V((0, -4, h_t)), r_t, n=6)

    # Fuller fluffy 3-lobed pink frosting chin beard!
    add_mane_tuft(g, hp((0, -104, -84)), hp((0, -98, -136)), 26, up_bias=0, n=7)
    for s, _ in SIDES:
        add_mane_tuft(g, hp((s * 22, -94, -82)), hp((s * 30, -86, -124)), 19, up_bias=0, n=6)

    # ── 7. Peppermint Swirl Eyes via add_goofy_eye + Clean Spiral Overlay ─────
    for s, sw_col, rim_col in [(-1, "44d482", "1e7a48"), (+1, "eb3e54", "8c1e30")]:
        ep = hp((s * 56, -78, 22))
        look_dir = (head_tilt @ V((s * 0.44, -0.88, 0.06))).normalized()
        r_eye = 32.0
        add_goofy_eye(
            g,
            ep,
            r_eye,
            sw_col,
            rim_col,
            look_dir,
            side_sign=s,
            iris_scale=0.70,
            dark_pupil=0.0,
            sclera_col="fffaff",
            sclera_n=18,
            sclera_m=10,
        )
        mat_e, right_e, up_e, fwd_e = basis_from_forward(look_dir)
        iris_r = r_eye * 0.70
        rim_r = r_eye * (0.70 + 0.052)
        seat = r_eye * sqrt(max(0.1, 1.0 - (rim_r / r_eye) ** 2))
        add_swirl_cap(
            g,
            ep + fwd_e * (seat + 5.2),
            mat_e,
            iris_r * 0.96,
            2.8,
            sw_col,
            WHITE,
            arms=3,
            twist=7.8 * s,
            n_ang=20,
            n_rad=3,
        )
        hi = ep + fwd_e * (seat + 8.0) + right_e * (-s * r_eye * 0.16) + up_e * (r_eye * 0.18)
        g.disc(hi, r_eye * 0.13, r_eye * 0.13, 2.2, "ffffff", "Root", rot=mat_e, n=8)

    # Puffy cloud-like pastel-pink eyebrows lifted nicely clear of eyes
    for s, _ in SIDES:
        for bx, by, bz, br in [
            (s * 24, -74, 60, 23),
            (s * 46, -68, 70, 26),
            (s * 68, -54, 65, 24),
            (s * 84, -32, 50, 20),
        ]:
            g.egg(hp((bx, by, bz)), (br, br * 0.85, br * 0.82), PINK_LIGHT, "Root", n=8, m=5, rot=head_tilt)

    # Central stepped 3-band Candy-Corn Forehead Horn
    add_candy_corn(g, hp((0, -28, 72)), hp((0, -34, 138)), 25, n=8)
    for cy, cz, cs in [(20, 74, 1.0), (54, 62, 0.9)]:
        g.egg(hp((0, cy, cz)), (16 * cs, 20 * cs, 26 * cs), GUMMY_RED, "Root", n=7, m=5, rot=head_tilt)

    # Crisp Orange-and-White Diagonal Striped Antlers + Candy-Corn Collars!
    for s, _ in SIDES:
        a0 = hp((s * 42, 8, 66))
        a1 = hp((s * 68, 28, 118))
        add_candy_corn(g, a0 - V((0, 0, 8)), a0 + (a1 - a0) * 0.82, 28, n=8)
        beam = [a0 + (a1 - a0) * 0.55, hp((s * 84, 48, 174)), hp((s * 96, 62, 228))]
        add_striped_antler_branch(g, beam, [20, 15, 9.5], col_a="ff7c22", col_b=WHITE, n=9, steps=3, bands=7)
        g.egg(beam[-1], 9.5, "ff7c22", "Root", n=7, m=4)
        tine1 = [beam[1], hp((s * 128, 52, 198)), hp((s * 144, 60, 222))]
        add_striped_antler_branch(g, tine1, [14, 10, 6.5], col_a="ff7c22", col_b=WHITE, n=7, steps=2, bands=5)
        g.egg(tine1[-1], 6.5, WHITE, "Root", n=6, m=4)
        tine2 = [hp((s * 72, 32, 138)), hp((s * 68, 4, 176)), hp((s * 74, -8, 206))]
        add_striped_antler_branch(g, tine2, [12, 9, 6], col_a="ff7c22", col_b=WHITE, n=7, steps=2, bands=5)
        g.egg(tine2[-1], 6.0, "ff7c22", "Root", n=6, m=4)

    # Golden Wafer-Grid Pointed Ears + Green Jellybean Jewel
    for s, _ in SIDES:
        ear_base = hp((s * 78, 18, 34))
        ear_tip = hp((s * 150, 48, 86))
        add_waffle_tube(g, [ear_base, ear_base.lerp(ear_tip, 0.5), ear_tip], [27, 20, 5], n=8, steps=1, step_mm=16.0)
        g.egg(hp((s * 74, 6, 56)), (11, 14, 11), GUMMY_GRN, "Root", n=7, m=4)

    # Lush Sweeping Pink Cheek Mane Tufts
    for s, _ in SIDES:
        add_mane_tuft(g, hp((s * 80, 14, 6)), hp((s * 152, 74, 28)), 38, up_bias=12, n=8)
        add_mane_tuft(g, hp((s * 82, 16, -16)), hp((s * 144, 78, -18)), 34, up_bias=6, n=8)
        add_mane_tuft(g, hp((s * 72, 22, -38)), hp((s * 118, 74, -56)), 26, up_bias=0, n=7)

    # Prominent Cheek Rosette Swirl Candies + Green Jellybean!
    for s, _ in SIDES:
        c_rm = rotation(x=86, z=s * -58)
        sc = 1.08 if s > 0 else 0.90
        add_rosette_candy(g, hp((s * 82, -26, -14)), c_rm, 26 * sc, GUMMY_RED, WHITE)
        add_rosette_candy(g, hp((s * 94, -4, -24)), c_rm, 21 * sc, "f57098", WHITE)
        add_rosette_candy(g, hp((s * 76, 2, -38)), c_rm, 18 * sc, GUMMY_RED, WHITE)
        g.egg(hp((s * 78, -30, 8)), (10.5, 14, 10.5), GUMMY_GRN, "Root", n=7, m=4)

    # Flowing Red-and-White Candy-Cane Whiskers
    for s, _ in SIDES:
        whisker_path = [
            hp((s * 42, -144, -12)),
            hp((s * 120, -160, -38)),
            hp((s * 204, -126, -16)),
            hp((s * 258, -86, 40)),
            hp((s * 246, -70, 104)),
        ]
        g.tube(whisker_path, [9.5, 8.5, 7.5, 6.2, 4.8], WHITE, "Root", n=7, steps=3, stripe=18)

    # Crisp Rainbow Sprinkles on red dragon snout/forehead
    for i, (sp, sd) in enumerate(
        [
            ((-14, -138, 22), (9, 3, 2)),
            ((16, -136, 20), (-8, 4, 2)),
            ((0, -118, 34), (10, 2, -2)),
            ((-26, -108, 30), (7, -5, 4)),
            ((28, -106, 28), (-7, -5, 4)),
            ((-16, -92, 42), (9, 2, 3)),
            ((18, -90, 44), (-8, 3, 2)),
            ((0, -82, 54), (10, 0, -2)),
            ((-34, -84, 16), (5, 6, 5)),
            ((34, -84, 16), (-5, 6, 5)),
            ((-20, -148, 8), (7, 2, 5)),
            ((22, -148, 8), (-7, 2, 5)),
        ]
    ):
        add_sprinkle_pill(g, hp(sp), head_tilt @ V(sd), SPRINKLES[i % len(SPRINKLES)], r=5.0, n=5)

    # ── 8. Four Dragon Limbs (Candy-Cane Fronts, Waffle-Cone Rears) ───────────
    # Front-Right Arm (-X): raised waving with upright splayed claws!
    fr_hip, _, fr_left, _, fr_r = sample(0.32)
    fr_shoulder = fr_hip - fr_left * (fr_r * 0.72)
    fr_elbow = fr_shoulder + V((-82, -56, -20))
    fr_wrist = fr_elbow + V((-34, -74, 118))
    g.tube([fr_shoulder, fr_elbow, fr_wrist], [26, 22, 19], WHITE, "Root", n=9, steps=2, stripe=20)
    add_mane_tuft(g, fr_elbow + V((10, 8, -4)), fr_elbow + V((26, 26, -34)), 16, up_bias=0, n=6)
    g.egg(fr_wrist.lerp(fr_elbow, 0.14), (25, 25, 13), GUMMY_BLU, "Root", n=9, m=5)
    add_raised_dragon_hand(
        g, fr_wrist, [CLAW_COLORS[0], CLAW_COLORS[2], CLAW_COLORS[1], CLAW_COLORS[0]]
    )

    # Front-Left Leg (+X): planted flush at Z=0!
    fl_hip, _, fl_left, _, fl_r = sample(0.40)
    fl_shoulder = fl_hip + fl_left * (fl_r * 0.76)
    fl_knee = V((fl_shoulder.x + 36, fl_shoulder.y - 36, 120))
    fl_ankle = V((fl_shoulder.x + 38, fl_shoulder.y - 50, 24))
    g.tube([fl_shoulder, fl_knee, fl_ankle], [27, 23, 20], WHITE, "Root", n=9, steps=2, stripe=20)
    add_mane_tuft(g, fl_knee + V((8, 18, 4)), fl_knee + V((20, 44, -12)), 16, up_bias=0, n=6)
    add_planted_dragon_foot(
        g, fl_ankle, (0.18, -0.98, 0.0), [CLAW_COLORS[3], CLAW_COLORS[0], CLAW_COLORS[1], CLAW_COLORS[4]], radius=25
    )

    # Rear-Right Leg (-X): golden waffle-cone, planted flush at Z=0!
    rr_hip_c, _, rr_left, _, rr_r = sample(0.68)
    rr_hip = rr_hip_c - rr_left * (rr_r * 0.72)
    rr_knee = V((rr_hip.x - 42, rr_hip.y - 44, 130))
    rr_ankle = V((rr_hip.x - 38, rr_hip.y - 10, 24))
    add_waffle_tube(g, [rr_hip, rr_knee, rr_ankle], [28, 23, 20], n=9, steps=2, step_mm=20.0)
    add_planted_dragon_foot(
        g, rr_ankle, (-0.22, -0.97, 0.0), [CLAW_COLORS[0], CLAW_COLORS[1], CLAW_COLORS[2], CLAW_COLORS[4]], radius=25
    )

    # Rear-Left Leg (+X): golden waffle-cone, planted flush at Z=0!
    rl_hip_c, _, rl_left, _, rl_r = sample(0.75)
    rl_hip = rl_hip_c + rl_left * (rl_r * 0.72)
    rl_knee = V((rl_hip.x + 42, rl_hip.y - 34, 128))
    rl_ankle = V((rl_hip.x + 40, rl_hip.y + 4, 24))
    add_waffle_tube(g, [rl_hip, rl_knee, rl_ankle], [28, 23, 20], n=9, steps=2, step_mm=20.0)
    add_planted_dragon_foot(
        g, rl_ankle, (0.22, -0.97, 0.0), [CLAW_COLORS[4], CLAW_COLORS[1], CLAW_COLORS[3], CLAW_COLORS[2]], radius=25
    )

    g.export_showcase(target_height=960, ground=True)


if __name__ == "__main__":
    build()
