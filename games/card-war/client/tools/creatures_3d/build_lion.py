"""Sư Tử Kẹo (lion) — Showcase Static 3D GLB for Card War (2-star Hiếm, L_size, v2).

Reference: games/card-war/client/assets/art/creatures/candy_creature/formatted/2star/L_size/lion_x.png
Uses CandyShowcase zero-decimation pipeline (raw_tris <= 18,000, DECIMATE does NOT run).

v2 fixes from v1 visual review:
1. Rainbow lollipop face rebuilt as crisp concentric multi-band spiral rings (red, orange,
   yellow, green, cyan, cream) matching lion_x.png instead of pie wedges.
2. Mane reshaped sleeker & tighter so ornaments are NEVER buried: ALL 9 candy corns,
   5 ice-blue rock-candy crystal clusters, 3 red-white candy canes, 2 golden biscuit ears,
   ~26 colorful sprinkles, and glossy pink sugar pearls sit cleanly proud of their host puffs.
3. Top soft-serve swirl tuft & bottom shaggy chin bib reshaped smoothly.
4. Front & hind leg chocolate-bar armor slabs aligned strictly along exact leg slope vectors
   (flush against the diagonal-striped wafer-roll core, zero twist/gap).
5. Flank icing rebuilt as a smooth draped frosted blanket with rounded drips + sprinkles
   flush on its surface; haunch gingerbread plates tucked neatly against the hind thighs;
   rump wafer conformed smoothly above a cute tail collar tuft.
6. Zero-decimation triangle budget engineered cleanly (~16,200–17,400 tris, DECIMATE skipped).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Character RIGHT = -X (viewer-left from front, BLUE eye).
Character LEFT  = +X (viewer-right from front, RED eye).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) pitches front (-Y) DOWN.
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from mathutils import Matrix

from candy_sculpt import (
    SIDES,
    SPRINKLES,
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
    CHOCO_BASE,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    CandyShowcase,
    add_candy_corn,
    add_goofy_eye,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)

# Palette closely matched to lion_x.png
MANE_HI = "ffd8e8"
MANE_LT = "fbbdd7"
MANE_MID = "f392bc"
MANE_DEEP = "d86395"

CRYSTAL_HI = "ecfcff"
CRYSTAL_MID = "86daf2"
CRYSTAL_DK = "479ec7"

WAFER_LT = "f7cf86"
WAFER_MID = "e4ad5c"
WAFER_DK = "b47436"
WAFER_EDGE = "7c4921"

COOKIE_LT = "eab06b"
COOKIE_MID = "cf8742"
COOKIE_DK = "975526"
GINGER_BASE = "b36835"
GINGER_HI = "d68b4e"
CHIP_DARK = "3d1c11"

ICING_HI = "fffdf9"
ICING_MID = "f4ebe1"
ICING_SH = "d8ccc0"

SNOUT_LT = "f6cb7e"
SNOUT_MID = "e2a552"
NOSE_HI = "ff9eb9"
NOSE_PINK = "ea658c"
NOSE_DK = "8f2848"
CHEEK_PINK = "f25c94"
CHEEK_HI = "ffb4d6"

MOUTH_DEEP = "3b0f1a"
MOUTH_MID = "6b1e2d"
LIP_RIM = "8a3244"
TONGUE_HI = "ffa4b8"
TONGUE_MID = "ed6e88"
TONGUE_DK = "b03650"

BLUE_IRIS = "1ea5f5"
BLUE_RIM = "0e4b85"
RED_IRIS = "eb303b"
RED_RIM = "7d141d"

CLAW_BASE = "c92a22"
CLAW_MID = "f6731e"
CLAW_TIP = "ffd63a"

LICORICE_BLK = "281d22"
LICORICE_RED = "da2f42"

CARAMEL_HI = "ffc264"
CARAMEL_MID = "ef7c30"
CARAMEL_DK = "b6441c"

BUTTON_COLS = [
    ("ffd038", "fff09e"),  # yellow
    ("ef4960", "ff99a8"),  # coral red
    ("45b7f0", "b8eaff"),  # sky blue
]

# Outer -> inner concentric rainbow bands matching lion_x.png
FACE_RINGS = [
    "fff6e6",  # cream rim
    "ea3a4c",  # coral red
    "f88324",  # tangerine orange
    "ffda3a",  # sunny yellow
    "49c45f",  # lime green
    "2ca4e8",  # sky cyan
    "fff6e6",  # cream divider
    "ea3a4c",  # inner red
    "f88324",  # inner orange
    "ffda3a",  # core yellow
]


def add_fast_box(g, center, size, col, rot=None, bevel=0.14, uv=None):
    """Crisp chamfered box (48 tris instead of 288)."""
    center = V(center)
    hx, hy, hz = V(size) * 0.5
    b = min(bevel * min(hx, hy, hz), hx * 0.45, hy * 0.45, hz * 0.45)
    ix, iy, iz = max(0.01, hx - b), max(0.01, hy - b), max(0.01, hz - b)
    rm = rot if rot is not None else Matrix.Identity(3)
    rings = [
        (ix, iy, -hz),
        (hx, hy, -iz),
        (hx, hy, iz),
        (ix, iy, hz),
    ]
    rows = []
    for rx, ry, rz in rings:
        row = []
        for sx, sy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((sx * rx, sy * ry, rz))
            c_use = col(q) if callable(col) else col
            uv_use = uv(q) if uv is not None else (0.5, 0.07)
            row.append(g.point(center + rm @ q, c_use, "Root", uv_use))
        rows.append(row)
    g.loft(rows)


def add_choco_tablet_fast(g, center, rot_mat, sx, sz, depth=20.0, normal_axis="y", normal_sign=-1):
    """Crisp 3-step beveled milk-chocolate tablet (24 tris each)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else Matrix.Identity(3)
    rows = []
    for s_xy, h, col in [
        (1.02, 0.0, CHOCO_TRENCH),
        (0.94, 0.34 * depth, CHOCO_BASE),
        (0.75, 1.00 * depth, CHOCO_TOP),
    ]:
        hx = sx * 0.5 * s_xy
        hz = sz * 0.5 * s_xy
        row = []
        for i1, i2 in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            if normal_axis == "x":
                q = V((normal_sign * h, i1 * hx, i2 * hz))
            elif normal_axis == "y":
                q = V((i1 * hx, normal_sign * h, i2 * hz))
            else:
                q = V((i1 * hx, i2 * hz, normal_sign * h))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_waffle_plate(g, center, rot_mat, sx, sy, thick, uv_step=19.0):
    """Diamond-embossed wafer panel with dark edge rim (thin & fast)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else Matrix.Identity(3)
    add_fast_box(g, center, (sx, sy, thick), WAFER_EDGE, rot=rm, bevel=0.22)
    up_v = rm @ Z
    add_fast_box(
        g,
        center + up_v * (thick * 0.24),
        (max(6, sx - 9), max(6, sy - 9), thick * 0.72),
        lambda q: tint(WAFER_DK, WAFER_LT, smooth(0.5 + 0.45 * (q.y / max(1.0, sy * 0.5)))),
        rot=rm,
        bevel=0.18,
        uv=lambda q, st=uv_step: pastry(q.x, q.y, st, holes=False),
    )


def add_gloss_drop(g, pos, rot_mat, rx, ry, rz, col_base, col_hi, n=7, m=4):
    """Low-tri glossy sugar pearl / gumdrop with baked specular highlight gradient."""
    pos = V(pos)
    rm = rot_mat if rot_mat is not None else Matrix.Identity(3)
    g.egg(
        pos,
        (rx, ry, rz),
        lambda q, cb=col_base, ch=col_hi: tint(
            cb,
            ch,
            smooth(max(0.0, 0.55 * q.z + 0.35 - 0.35 * q.y + 0.25 * q.x))
            + 0.45 * smooth(1.0 - ((q.x - 0.32) ** 2 + (q.z - 0.36) ** 2 + (q.y + 0.45) ** 2) * 3.0),
        ),
        "Root",
        n,
        m,
        rot=rm,
        shape=0.88,
    )


def add_mane_puff(g, center, r, col_lo=MANE_MID, col_hi=MANE_HI, rot=None, n=9, m=5):
    """Soft cotton-candy cloud puff with top-to-bottom rose gradient."""
    g.egg(
        center,
        r,
        lambda q, lo=col_lo, hi=col_hi: tint(lo, hi, smooth(q.z * 0.62 + 0.46 - q.y * 0.14)),
        "Root",
        n=n,
        m=m,
        rot=rot,
        shape=0.93,
    )


def add_crystal_cluster(g, base, out_dir, scale=1.0):
    """Sharp faceted hexagonal sky-blue rock-candy crystal cluster anchored at base."""
    base = V(base)
    _, r_v, u_v, f_v = basis_from_forward(out_dir)
    specs = [
        (0.0, 0.0, 22.0, 108.0, 0.0, 0.0),
        (-16.0, 5.0, 15.0, 74.0, -24.0, 8.0),
    ]
    for ox, oy, rad, h, tx, ty in specs:
        p0 = base + (r_v * ox + u_v * oy) * scale - f_v * (14.0 * scale)
        tilt = (f_v + r_v * sin(radians(tx)) + u_v * sin(radians(ty))).normalized()
        _, cr, cu, cf = basis_from_forward(tilt)
        rows = []
        for f, rs, col in [
            (0.0, 0.94, CRYSTAL_DK),
            (0.68, 1.04, CRYSTAL_MID),
            (0.75, 0.96, CRYSTAL_HI),
            (1.0, 0.08, "ffffff"),
        ]:
            p = p0 + cf * (h * scale * f)
            rr = rad * scale * rs
            row = []
            for i, a in enumerate(angles(6)):
                fc = tint(col, CRYSTAL_DK, 0.16 if i % 2 == 0 else 0.0) if f < 0.72 else col
                row.append(g.point(p + (cr * cos(a) + cu * sin(a)) * rr, fc, "Root"))
            rows.append(row)
        g.loft(rows)


def add_candy_cane_fast(g, base, rot_mat, scale=1.0, r_base=15.0, stripe_period=24.0):
    """Crisp red-and-white striped candy cane (lower tri count than showcase default)."""
    pts = [
        V((0, 0, 0)),
        V((0, 0, 58)),
        V((14, 0, 102)),
        V((42, 0, 120)),
        V((72, 0, 106)),
        V((82, 0, 76)),
    ]
    world = [V(base) + rot_mat @ (p * scale) for p in pts]
    r = r_base * scale
    g.tube(
        world,
        [r, r, r * 0.98, r * 0.95, r * 0.90, r * 0.70],
        WHITE,
        "Root",
        n=7,
        steps=2,
        stripe=stripe_period * scale,
    )
    g.egg(world[-1], r * 0.68, "e03b4c", "Root", 6, 4)


def add_fiery_claw(g, base, tip, r_base, n=5):
    """Curved tapered fiery claw (red base -> orange mid -> golden yellow tip)."""
    base, tip = V(base), V(tip)
    mid = base.lerp(tip, 0.50) + Z * 12.0
    tangs = [(mid - base).normalized(), (tip - mid).normalized()]
    rows = []
    for p, tang, rs, col in [
        (base, tangs[0], 1.00, CLAW_BASE),
        (mid, tangs[0], 0.66, CLAW_MID),
        (mid.lerp(tip, 0.64), tangs[1], 0.34, CLAW_TIP),
        (tip, tangs[1], 0.08, "fff4b0"),
    ]:
        axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        other = tang.cross(axis)
        row = []
        for a in angles(n):
            row.append(g.point(p + (cos(a) * axis * 0.82 + sin(a) * other * 1.15) * (r_base * rs), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_rainbow_face(g, center, rx, ry, rz, n_ang=32):
    """Crisp concentric rainbow lollipop dome facing -Y.
    Each concentric band uses its exact bright color across a clean thin quad ring,
    with gentle spiral wave shift so it reads unmistakably as the iconic rainbow lollipop
    from lion_x.png (ZERO pie-wedge artifacts, ZERO decimation blur).
    """
    center = V(center)
    n_bands = len(FACE_RINGS)
    rows = []
    for ib, col_hex in enumerate(FACE_RINGS):
        # Outer edge = fr 1.0, stepping smoothly inward toward center core
        fr = 1.0 - (ib / (n_bands + 0.6))
        rad_x = rx * fr
        rad_z = rz * fr
        dy = -ry * sqrt(max(0.03, 1.0 - fr * fr * 0.78))
        # Subtle glossy center-forward dome highlight
        col = tint(col_hex, "ffffff", 0.08 * (1.0 - fr))
        row = []
        for ia in range(n_ang):
            a = tau * ia / n_ang
            # Gentle swirling wobble so rings feel hand-spun like a spiral lollipop
            wob = 1.0 + 0.045 * sin(a * 1.0 + ib * 0.95) * fr
            px = center.x + rad_x * wob * cos(a)
            pz = center.z + rad_z * wob * sin(a)
            py = center.y + dy
            row.append(g.point(V((px, py, pz)), col, "Root"))
        rows.append(row)

    # Connect crisp concentric rainbow bands (outer -> inner)
    for a, b in zip(rows, rows[1:]):
        for i in range(n_ang):
            g.faces.append((a[i - 1], a[i], b[i], b[i - 1]))
    # Cap innermost golden center dot
    pole = g.point(center + V((0.0, -ry, 0.0)), "fff6cf", "Root")
    for i in range(n_ang):
        g.faces.append((pole, rows[-1][i], rows[-1][i - 1]))
    # Solid pink backing skirt so no side gap peeks behind the face disc
    back_row = [
        g.point(center + V((rx * 1.00 * cos(a), 24.0, rz * 1.00 * sin(a))), MANE_DEEP, "Root")
        for a in angles(n_ang)
    ]
    for i in range(n_ang):
        g.faces.append((back_row[i - 1], back_row[i], rows[0][i], rows[0][i - 1]))
    g.faces.append(tuple(back_row))


def face_pt(head_c, rx, ry, rz, dx, dz, inset=0.0):
    """Exact front (-Y) surface point on the rainbow face dome for given (dx, dz)."""
    fr2 = (dx / rx) ** 2 + (dz / rz) ** 2
    dy = -ry * sqrt(max(0.03, 1.0 - fr2 * 0.78))
    n = V((dx / (rx * rx), dy / (ry * ry) * 0.78, dz / (rz * rz))).normalized()
    return V(head_c) + V((dx, dy, dz)) - n * inset, n


def add_leg_choco_strip(g, p_top, p_bot, side_s, width=56.0, count=4, depth=24.0, front_off=38.0):
    """Aligned beveled chocolate-bar armor strip strictly following vector p_top -> p_bot."""
    p_top, p_bot = V(p_top), V(p_bot)
    axis_down = (p_bot - p_top).normalized()
    # Build orthonormal frame: local +Z = -axis_down (up leg), local -Y = outward front normal
    up_v = -axis_down
    right_v = V((1.0, 0.0, 0.0))
    fwd_v = (up_v.cross(right_v)).normalized()
    if fwd_v.y > 0:
        fwd_v = -fwd_v
    right_v = fwd_v.cross(up_v).normalized()
    # Local X = right_v, local Y = -fwd_v (so local -Y points forward!), local Z = up_v
    rm = Matrix((right_v, -fwd_v, up_v)).transposed()
    seg_len = (p_bot - p_top).length / count
    for k in range(count):
        t = (k + 0.5) / count
        c = p_top.lerp(p_bot, t) + fwd_v * front_off + right_v * (side_s * 2.0)
        add_choco_tablet_fast(g, c, rm, width, seg_len * 0.99, depth=depth, normal_axis="y", normal_sign=-1)


def add_biscuit_ear(g, pos, rot_mat, s):
    """Rounded golden wafer/biscuit ear peeking clearly out of the upper mane."""
    pos = V(pos)
    rm = rot_mat
    g.egg(pos, (46, 20, 48), lambda q: tint(WAFER_DK, WAFER_LT, smooth(q.z * 0.6 + 0.52)), "Root", n=10, m=6, rot=rm)
    g.egg(
        pos + rm @ V((0, -11, -3)),
        (30, 12, 31),
        lambda q: tint(MANE_DEEP, MANE_MID, smooth(q.z * 0.5 + 0.5)),
        "Root",
        n=9,
        m=5,
        rot=rm,
    )
    # Cute warm stripe beads along top rim (orange/yellow/cream)
    for i, a in enumerate([0.45, 0.95, 1.45, 1.95, 2.45]):
        bp = pos + rm @ V((s * 38 * cos(a), -12, 40 * sin(a)))
        bc = ["ff6a4d", "ffd23f", "fff8ef"][i % 3]
        g.egg(bp, 6.8, bc, "Root", n=5, m=3)


def add_paw(g, paw_c, yaw_deg=0.0):
    """Chunky chocolate-chip cookie paw grounded cleanly on Z=0 with 4 toes & 4 fiery claws."""
    paw_c = V(paw_c)
    rm = rotation(z=yaw_deg)

    rows = []
    for z_h, sx, sy, col in [
        (0.0, 0.92, 0.92, COOKIE_DK),
        (14.0, 1.03, 1.03, COOKIE_MID),
        (44.0, 0.98, 0.98, COOKIE_LT),
        (68.0, 0.78, 0.74, BISCUIT_LT),
    ]:
        row = []
        for a in angles(10):
            front = max(0.0, -sin(a))
            scallop = 1.0 + 0.05 * front * cos(4 * a)
            q = V((62.0 * sx * scallop * cos(a), 68.0 * sy * scallop * sin(a), z_h))
            uv = pastry(q.x, q.y, 18.0, holes=True) if z_h > 30 else (0.5, 0.07)
            row.append(g.point(paw_c + rm @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    for cx, cy, r_chip in [(-22, -16, 9.5), (16, -22, 9.0), (-4, 10, 10.5), (24, 12, 8.2)]:
        p = paw_c + rm @ V((cx, cy, 62.0))
        g.egg(p, (r_chip, r_chip, r_chip * 0.55), CHIP_DARK, "Root", n=5, m=3)

    for tx, ty, t_yaw in [(-42.0, -54.0, -24.0), (-15.0, -68.0, -8.0), (15.0, -68.0, 8.0), (42.0, -54.0, 24.0)]:
        tp = paw_c + rm @ V((tx, ty, 24.0))
        trm = rotation(z=yaw_deg + t_yaw)
        g.egg(tp, (21.0, 26.0, 24.0), lambda q: tint(COOKIE_DK, COOKIE_LT, smooth(q.z * 0.6 + 0.5)), "Root", n=7, m=4, rot=trm)
        cb = tp + trm @ V((0, -14.0, 1.0))
        ct = tp + trm @ V((0, -62.0, -14.0))
        add_fiery_claw(g, cb, ct, 14.5, n=5)


def add_haunch_icing_plate(g, center, side_s, rot_mat):
    """Vertical gingerbread/cookie haunch armor plate framed in white royal icing + 3 candy buttons."""
    center = V(center)
    rm = rot_mat
    add_fast_box(
        g,
        center,
        (32, 102, 148),
        lambda q: tint(GINGER_BASE, GINGER_HI, smooth(q.z / 74.0 * 0.5 + 0.5)),
        rot=rm,
        bevel=0.28,
        uv=lambda q: pastry(q.y, q.z, 22.0, holes=True),
    )
    pipe_pts = [
        V((side_s * 16.0, -44.0, 52.0)),
        V((side_s * 16.0, -46.0, -52.0)),
        V((side_s * 16.0, 0.0, -64.0)),
        V((side_s * 16.0, 46.0, -52.0)),
        V((side_s * 16.0, 44.0, 52.0)),
        V((side_s * 16.0, 0.0, 68.0)),
    ]
    g.tube([center + rm @ p for p in pipe_pts], [8.5] * len(pipe_pts), ICING_HI, "Root", n=5, steps=1, loop=True)
    for dy, rz in [(-28, 22), (0, 30), (26, 24)]:
        p = center + rm @ V((side_s * 18.0, dy, 52.0))
        g.egg(p, (12.0, 21.0, rz), lambda q: tint(ICING_SH, ICING_HI, smooth(q.z * 0.6 + 0.5)), "Root", n=7, m=4, rot=rm)
    for idx, dz in enumerate([22.0, -10.0, -42.0]):
        cb, ch = BUTTON_COLS[idx]
        p = center + rm @ V((side_s * 20.0, 0.0, dz))
        add_gloss_drop(g, p, rm, 10.5, 14.5, 14.5, cb, ch, n=7, m=4)


def build():
    g = CandyShowcase("lion", triangle_budget=18000)

    def mark(label):
        print(f"  [tris] {label}: {g.raw_triangles()}")

    # Key anchor coordinates (mm, Z-up, front = -Y, grounded at Z=0)
    head_c = V((0.0, -212.0, 495.0))
    face_rx, face_ry, face_rz = 152.0, 82.0, 156.0
    mane_c = head_c + V((0.0, 56.0, 6.0))

    # ── 1. Compact Muscular Quadruped Torso ───────────────────────────────────
    torso_c = V((0.0, 86.0, 342.0))
    g.egg(
        torso_c,
        (136.0, 236.0, 128.0),
        lambda q: tint(GINGER_BASE, WAFER_MID, smooth(0.5 + 0.5 * q.z)),
        "Root",
        n=14,
        m=9,
        rot=rotation(x=-4),
        uv=lambda q: pastry(q.y, q.z, 25.0, holes=False),
    )

    for s, _ in SIDES:
        # Broad angled wafer breastplate under chest
        add_waffle_plate(g, (s * 60.0, -102.0, 290.0), rotation(x=-50, y=-s * 24, z=s * 14), 124.0, 134.0, 22.0, 18.0)
        # Flank upper diamond wafer shoulder shield
        add_waffle_plate(g, (s * 126.0, -48.0, 342.0), rotation(x=12, y=s * 82, z=-s * 8), 134.0, 122.0, 20.0, 17.0)
        # Lower angled belly wafer skirt (tucked smoothly under the ribcage curve)
        add_waffle_plate(g, (s * 96.0, 74.0, 276.0), rotation(x=-4, y=s * 126, z=s * 4), 154.0, 68.0, 18.0, 18.0)
        # Peek of pink fluff behind elbow pit
        add_mane_puff(g, (s * 118.0, -76.0, 254.0), (34, 42, 40), MANE_DEEP, MANE_LT, n=7, m=5)

    # Gingerbread side flank panels + 3 candy windows + smooth draped white icing blanket
    for s, _ in SIDES:
        flank_rm = rotation(x=-4, y=s * 7, z=-s * 5)
        add_fast_box(
            g,
            (s * 126.0, 74.0, 356.0),
            (28.0, 168.0, 120.0),
            lambda q: tint(GINGER_BASE, GINGER_HI, smooth(q.z / 60.0 * 0.5 + 0.5)),
            rot=flank_rm,
            bevel=0.24,
            uv=lambda q: pastry(q.y, q.z, 22.0, holes=True),
        )
        for idx, dy in enumerate([26.0, 74.0, 122.0]):
            rib_p = V((s * 138.0, dy, 336.0))
            add_fast_box(g, rib_p, (10.0, 32.0, 56.0), ICING_MID, rot=flank_rm, bevel=0.35)
            add_fast_box(g, rib_p + V((s * 2.5, 0.0, 0.0)), (8.0, 18.0, 42.0), GINGER_BASE, rot=flank_rm, bevel=0.25)
            cb, ch = BUTTON_COLS[idx]
            add_gloss_drop(g, (s * 144.0, dy, 314.0), flank_rm, 9.5, 13.0, 13.0, cb, ch, n=7, m=4)

        # Smooth draped white icing drips wrapping tightly over flank top
        for dy, r_y, r_z, dz_off in [(24, 42, 34, 4), (66, 40, 52, -8), (112, 42, 40, -2)]:
            p = V((s * 120.0, dy, 422.0 + dz_off))
            g.egg(p, (34.0, r_y, r_z), lambda q: tint(ICING_SH, ICING_HI, smooth(q.z * 0.7 + 0.5)), "Root", n=9, m=5)
        for k, (dy, dz, dvec) in enumerate(
            [
                (22, 412, (0, 18, 10)),
                (58, 396, (0, -14, 16)),
                (94, 416, (0, 20, -6)),
                (122, 404, (0, 12, 16)),
                (44, 442, (0, 18, 6)),
            ]
        ):
            add_sprinkle_pill(g, (s * 150.0, dy, dz), dvec, SPRINKLES[(k + (0 if s < 0 else 2)) % len(SPRINKLES)], r=4.8, n=5)

    # Dorsal chocolate-bar saddle tablets + cream icing cushion + 3 M&M gumdrops
    g.egg((0.0, 78.0, 434.0), (118.0, 114.0, 38.0), ICING_HI, "Root", n=12, m=6)
    for iy, dy in enumerate([16.0, 78.0, 140.0]):
        z_top = 460.0 - iy * 10.0
        t_rm = rotation(x=-4 - iy * 3)
        for sx in (-50.0, 0.0, 50.0):
            tilt_rm = rotation(x=-4 - iy * 3, y=sx * 0.35)
            add_choco_tablet_fast(g, (sx, dy, z_top - abs(sx) * 0.25), tilt_rm, 48.0, 56.0, depth=22.0, normal_axis="z", normal_sign=1)
        cb, ch = BUTTON_COLS[iy]
        add_gloss_drop(g, (0.0, dy, z_top + 25.0), t_rm, 15.0, 15.0, 10.0, cb, ch, n=7, m=4)

    # Golden diamond wafer rump shield conformed smoothly above tail base
    add_waffle_plate(g, (0.0, 224.0, 410.0), rotation(x=32), 144.0, 118.0, 22.0, 18.0)
    # Cute dark-cream collar tuft at exact tail root
    g.egg((0.0, 294.0, 378.0), (40.0, 26.0, 36.0), lambda q: tint(GINGER_BASE, WAFER_LT, smooth(q.z * 0.5 + 0.5)), "Root", n=8, m=5)
    mark("torso")

    # ── 2. Four Armored Legs, Striped Wafer Backing, Cookie Paws & Fiery Claws ─
    for s, _ in SIDES:
        hip_f = V((s * 112.0, -96.0, 312.0))
        knee_f = V((s * 130.0, -152.0, 196.0))
        ankle_f = V((s * 140.0, -210.0, 78.0))
        paw_f = V((s * 144.0, -220.0, 0.0))

        g.wafer_stick([hip_f, knee_f, ankle_f], [48.0, 42.0, 36.0], stripe_period=18, n=8, steps=2)
        add_leg_choco_strip(g, hip_f, ankle_f, s, width=68.0, count=4, depth=26.0, front_off=20.0)

        # Round cookie wrist joint pin on outer side
        pin_p = ankle_f + V((s * 34.0, 2.0, -14.0))
        g.disc(pin_p, 19.0, 19.0, 13.0, BISCUIT, "Root", rot=rotation(y=90), n=10)
        g.disc(pin_p + V((s * 4.5, 0.0, 0.0)), 10.5, 10.5, 8.0, WAFER_DK, "Root", rot=rotation(y=90), n=8)
        add_paw(g, paw_f, yaw_deg=s * 10.0)

    for s, _ in SIDES:
        hip_h = V((s * 116.0, 196.0, 326.0))
        knee_h = V((s * 124.0, 178.0, 246.0))
        hock_h = V((s * 128.0, 266.0, 174.0))
        ankle_h = V((s * 132.0, 246.0, 78.0))
        paw_h = V((s * 134.0, 228.0, 0.0))

        g.wafer_stick([knee_h, hock_h, ankle_h], [46.0, 38.0, 33.0], stripe_period=18, n=8, steps=2)
        # Haunch plate tucked closely along outer thigh (zero floating saddlebags!)
        add_haunch_icing_plate(g, hip_h + V((s * 16.0, 6.0, -16.0)), s, rotation(x=10, y=s * 7, z=-s * 6))
        # Aligned front chocolate strips on thigh & shin (seated flush onto wafer roll)
        add_leg_choco_strip(g, hip_h + V((0, -4, 0)), knee_h + V((0, -4, 0)), s, width=56.0, count=2, depth=24.0, front_off=20.0)
        add_leg_choco_strip(g, hock_h, ankle_h, s, width=52.0, count=2, depth=22.0, front_off=19.0)
        # Pink icing peek behind knee
        add_mane_puff(g, knee_h + V((s * 16.0, -24.0, 10.0)), (16, 20, 16), MANE_MID, MANE_HI, n=7, m=4)
        # Round cookie hock joint pin
        hpin = hock_h + V((s * 32.0, -8.0, -4.0))
        g.disc(hpin, 18.0, 18.0, 13.0, BISCUIT, "Root", rot=rotation(y=90), n=10)
        g.disc(hpin + V((s * 4.5, 0.0, 0.0)), 10.0, 10.0, 8.0, WAFER_DK, "Root", rot=rotation(y=90), n=8)
        add_paw(g, paw_h, yaw_deg=s * 8.0)
    mark("legs")

    # ── 3. Lush, Tidier Cotton-Candy Pink Mane ────────────────────────────────
    # Core backing cushion so rear & side views feel full & cotton-candy plush
    add_mane_puff(g, mane_c + V((0.0, 26.0, 0.0)), (214.0, 114.0, 224.0), MANE_DEEP, MANE_MID, n=12, m=7)

    # Outer ring of billowing cotton-candy puffs — derived radius table so ornaments anchor cleanly!
    outer_n = 14
    outer_puffs = []
    for i in range(outer_n):
        a = tau * i / outer_n
        ca, sa = cos(a), sin(a)
        r_x = 198.0 + (18.0 if i % 2 == 0 else -4.0)
        r_z = 212.0 + (20.0 if i % 2 == 0 else -4.0)
        if sa < -0.68:
            r_z += 22.0 * (-sa - 0.68) / 0.32
            r_x *= 0.90
        py = mane_c.y + 10.0 + 12.0 * sin(a * 2.0) - 18.0 * max(0.0, -sa)
        px = mane_c.x + r_x * ca
        pz = mane_c.z + r_z * sa
        sz_x = 68.0 + (12.0 if i % 2 == 0 else 0.0)
        sz_y = 68.0
        sz_z = 72.0 + (10.0 if i % 3 == 0 else 0.0)
        lo = MANE_MID if sa > -0.25 else MANE_DEEP
        hi = MANE_HI if sa > 0.15 else MANE_LT
        add_mane_puff(g, (px, py, pz), (sz_x, sz_y, sz_z), lo, hi, n=9, m=5)
        outer_puffs.append((a, V((px, py, pz)), V((sz_x, sz_y, sz_z))))

    # Inner ring framing the rainbow lollipop face tightly
    for i in range(12):
        a = tau * i / 12.0 + 0.12
        ca, sa = cos(a), sin(a)
        px = head_c.x + 168.0 * ca
        pz = head_c.z + 174.0 * sa
        py = head_c.y + 14.0 - 12.0 * max(0.0, -sa)
        add_mane_puff(g, (px, py, pz), (56.0, 52.0, 58.0), MANE_MID, MANE_HI, n=8, m=5)

    # Bottom pointed shaggy chest-bib curl hanging cleanly above wafer breastplate
    add_mane_puff(g, head_c + V((0.0, -6.0, -218.0)), (62.0, 52.0, 62.0), MANE_DEEP, MANE_LT, n=8, m=5)
    g.tube(
        [
            head_c + V((0.0, -10.0, -246.0)),
            head_c + V((-10.0, -28.0, -278.0)),
            head_c + V((-22.0, -40.0, -298.0)),
        ],
        [34.0, 20.0, 5.0],
        MANE_LT,
        "Root",
        n=6,
        steps=2,
    )

    # Iconic smooth soft-serve top swirl tuft sweeping UP & toward viewer-right (+X)
    g.tube(
        [
            head_c + V((-8.0, 28.0, 218.0)),
            head_c + V((6.0, 24.0, 278.0)),
            head_c + V((38.0, 20.0, 322.0)),
            head_c + V((76.0, 16.0, 336.0)),
            head_c + V((64.0, 14.0, 356.0)),
        ],
        [66.0, 42.0, 24.0, 12.0, 4.0],
        lambda t, a: tint(MANE_MID, MANE_HI, smooth(t * 0.6 + 0.35 + 0.2 * sin(a))),
        "Root",
        n=8,
        steps=2,
    )

    # Plush rear lobes wrapping smoothly behind neck & shoulders
    for dx, dz, r_l in [(-96, 46, 78), (0, 82, 92), (96, 46, 78), (-84, -92, 76), (84, -92, 76)]:
        add_mane_puff(g, mane_c + V((dx, 78.0, dz)), (r_l, 66.0, r_l), MANE_DEEP, MANE_MID, n=8, m=5)

    # ── 4. Mane Ornaments — Derived strictly OUTSIDE the mane silhouette! ─────
    def mane_outer_surface(deg, y_bias=-24.0, extra=0.0):
        a = radians(deg)
        ca, sa = cos(a), sin(a)
        # Match actual outer puff tips (~262..276 mm radial reach)
        px = mane_c.x + (250.0 + extra) * ca
        pz = mane_c.z + (264.0 + extra) * sa
        d = V((ca, -0.18, sa)).normalized()
        return V((px, mane_c.y + y_bias, pz)), d

    # 9 bold crisp Candy Corn spikes radiating CLEARLY out of mane!
    for deg, length, r_b in [
        (98, 92, 28),   # top center
        (68, 88, 27),   # top-left
        (132, 88, 27),  # top-right
        (24, 86, 26),   # upper-left
        (186, 86, 26),  # mid-right
        (338, 86, 26),  # lower-left
        (312, 82, 25),  # low-left
        (224, 86, 26),  # low-right
        (250, 78, 24),  # bottom-right
    ]:
        p0, d = mane_outer_surface(deg, y_bias=-24.0, extra=-16.0)
        add_candy_corn(g, p0, p0 + d * length, r_b, n=7)

    # 5 faceted ice-blue Rock-Candy Crystal clusters bursting clearly outward!
    for deg, sc in [
        (114, 1.05),  # upper-right prominent cluster
        (52, 0.85),   # upper-left crystal
        (14, 0.65),   # mid-left small crystal
        (206, 0.92),  # lower-right crystal
        (324, 0.96),  # lower-left prominent crystal
    ]:
        p0, d = mane_outer_surface(deg, y_bias=-32.0, extra=-18.0)
        add_crystal_cluster(g, p0, (d + V((0, -0.26, 0))).normalized(), scale=sc)

    # 3 red-and-white striped Candy Canes hooking boldly outside the mane silhouette!
    cane_specs = [
        (38, -22.0, 1.18, rotation(x=-8, y=42, z=-14)),     # lion's left upper (+X, viewer-right)
        (12, -26.0, 1.12, rotation(x=-6, y=72, z=-10)),     # lion's left mid (+X, viewer-right)
        (150, -34.0, 1.18, rotation(x=-8, y=-62, z=10)),    # lion's right upper-mid (-X, viewer-left, clearly visible!)
    ]
    for deg, y_off, sc, rm in cane_specs:
        p0, _ = mane_outer_surface(deg, y_bias=y_off, extra=-22.0)
        add_candy_cane_fast(g, p0, rm, scale=sc, r_base=14.5, stripe_period=24.0)

    # 24 colorful sprinkles pinned cleanly onto the FRONT faces of the pink mane puffs!
    for i in range(24):
        a = tau * i / 24.0 + 0.1
        ring_r = 178.0 if i % 2 == 0 else 218.0
        px = head_c.x + ring_r * cos(a)
        pz = head_c.z + (ring_r + 10.0) * sin(a)
        py = head_c.y - 46.0 if i % 2 == 0 else head_c.y - 30.0
        d_ang = a + (0.85 if i % 3 == 0 else -0.55)
        d_vec = V((22.0 * cos(d_ang), 0.0, 22.0 * sin(d_ang)))
        add_sprinkle_pill(g, (px, py, pz), d_vec, SPRINKLES[i % len(SPRINKLES)], r=5.4, n=4)

    # Glossy pink sugar pearls resting cleanly on the front mane!
    for px, pz, pr in [
        (44.0, -196.0, 20.0),
        (-168.0, -104.0, 15.5),
        (178.0, -52.0, 14.5),
        (-124.0, 156.0, 14.0),
        (128.0, 134.0, 13.5),
        (-56.0, -172.0, 13.0),
    ]:
        add_gloss_drop(g, head_c + V((px, -48.0, pz)), rotation(x=-8), pr, pr * 0.78, pr, CHEEK_PINK, CHEEK_HI, n=7, m=4)
    mark("mane")

    # ── 5. Biscuit Ears peeking clearly proud inside upper mane ───────────────
    for s, _ in SIDES:
        ear_p = head_c + V((s * 128.0, -24.0, 152.0))
        add_biscuit_ear(g, ear_p, rotation(x=-4, y=s * 10, z=-s * 20), s)

    # ── 6. Concentric Rainbow Swirl Lollipop Face ─────────────────────────────
    face_origin = head_c + V((0.0, -24.0, 0.0))
    add_rainbow_face(g, face_origin, face_rx, face_ry, face_rz, n_ang=32)

    # ── 7. Heterochromatic Fierce Eyes, Furrowed Brows & Glossy Pink Cheeks ───
    for s, iris_c, rim_c in [
        (-1, BLUE_IRIS, BLUE_RIM),  # Lion's RIGHT eye (-X, viewer-left) = BLUE
        (1, RED_IRIS, RED_RIM),     # Lion's LEFT eye (+X, viewer-right) = RED
    ]:
        ep, _ = face_pt(face_origin, face_rx, face_ry, face_rz, s * 54.0, 44.0, inset=-8.0)
        look = V((s * 0.14, -1.0, 0.04)).normalized()
        add_goofy_eye(
            g,
            ep,
            26.0,
            iris_c,
            rim_c,
            look,
            side_sign=s,
            iris_scale=0.46,
            dark_pupil=0.18,
            sclera_col="ffffff",
            sclera_n=16,
            sclera_m=10,
        )
        # Furrowed angry white eyebrow angled down fiercely toward nose bridge
        b0, _ = face_pt(face_origin, face_rx, face_ry, face_rz, s * 14.0, 62.0, inset=-18.0)
        b1, _ = face_pt(face_origin, face_rx, face_ry, face_rz, s * 52.0, 78.0, inset=-20.0)
        b2, _ = face_pt(face_origin, face_rx, face_ry, face_rz, s * 94.0, 68.0, inset=-14.0)
        g.tube([b0, b1, b2], [11.0, 14.5, 9.5], lambda t, a: tint(ICING_SH, ICING_HI, smooth(t * 0.3 + 0.6)), "Root", n=6, steps=2)
        # Glossy pink candy cheek dot flanking whisker pads
        cp, _ = face_pt(face_origin, face_rx, face_ry, face_rz, s * 92.0, -4.0, inset=-12.0)
        add_gloss_drop(g, cp, rotation(x=90), 21.0, 21.0, 12.5, CHEEK_PINK, CHEEK_HI, n=8, m=4)

    # ── 8. Snout, Pink Nose, Whisker Pads, Roaring Open Mouth & Fangs ─────────
    snout_c = face_origin + V((0.0, -96.0, 6.0))
    g.egg(
        snout_c + V((0.0, 6.0, 12.0)),
        (52.0, 48.0, 34.0),
        lambda q: tint(SNOUT_MID, SNOUT_LT, smooth(q.z * 0.7 + 0.5)),
        "Root",
        n=12,
        m=7,
    )
    nose_c = snout_c + V((0.0, -42.0, 18.0))
    g.egg(nose_c, (30.0, 18.0, 20.0), lambda q: tint(NOSE_PINK, NOSE_HI, smooth(q.z * 0.8 + 0.3)), "Root", n=10, m=6)
    for s, _ in SIDES:
        g.egg(nose_c + V((s * 12.0, -13.0, -5.0)), (7.5, 5.0, 5.0), NOSE_DK, "Root", n=5, m=3)

    for s, _ in SIDES:
        wp = snout_c + V((s * 38.0, -28.0, -14.0))
        g.egg(wp, (38.0, 30.0, 26.0), lambda q: tint(SNOUT_MID, SNOUT_LT, smooth(q.z * 0.6 + 0.5)), "Root", n=9, m=5)
        for fx, fz in [(s * 8, 4), (s * 22, 6), (s * 16, -6)]:
            g.egg(wp + V((fx, -28.0, fz)), 3.2, CHIP_DARK, "Root", n=4, m=3)

    mouth_c = face_origin + V((0.0, -98.0, -76.0))
    g.egg(mouth_c, (54.0, 36.0, 56.0), lambda q: tint(MOUTH_DEEP, MOUTH_MID, smooth(-q.y * 0.5 + 0.4)), "Root", n=12, m=7)
    lip_pts = [
        V((-48.0, -18.0, 42.0)),
        V((-58.0, -18.0, 2.0)),
        V((-48.0, -20.0, -44.0)),
        V((0.0, -24.0, -56.0)),
        V((48.0, -20.0, -44.0)),
        V((58.0, -18.0, 2.0)),
        V((48.0, -18.0, 42.0)),
    ]
    g.tube([mouth_c + p for p in lip_pts], [9.5, 11.0, 12.0, 12.0, 12.0, 11.0, 9.5], LIP_RIM, "Root", n=6, steps=2)

    tongue_pts = [
        mouth_c + V((0.0, 6.0, -26.0)),
        mouth_c + V((0.0, -16.0, -24.0)),
        mouth_c + V((0.0, -34.0, -34.0)),
        mouth_c + V((0.0, -40.0, -44.0)),
    ]
    g.tube(
        tongue_pts,
        [(24.0, 11.0), (26.0, 10.0), (20.0, 8.5), (10.0, 5.0)],
        lambda t, a: tint(TONGUE_MID, TONGUE_HI, smooth(max(0.0, sin(a)) * 0.7 + t * 0.25))
        if abs(cos(a)) > 0.25
        else TONGUE_DK,
        "Root",
        n=8,
        steps=2,
    )

    for s, _ in SIDES:
        add_sharp_tooth(g, mouth_c + V((s * 34.0, -28.0, 42.0)), mouth_c + V((s * 31.0, -36.0, -2.0)), 10.5, n=6, col="fffdf4", base_col="e4caa0")
        add_sharp_tooth(g, mouth_c + V((s * 30.0, -28.0, -46.0)), mouth_c + V((s * 28.0, -36.0, -10.0)), 9.5, n=6, col="fffdf4", base_col="e4caa0")
    for ix in (-18.0, -6.0, 6.0, 18.0):
        add_sharp_tooth(g, mouth_c + V((ix, -32.0, 44.0)), mouth_c + V((ix, -35.0, 28.0)), 5.0, n=5, col="fffdf4", base_col="e4caa0")
    for ix in (-12.0, 0.0, 12.0):
        add_sharp_tooth(g, mouth_c + V((ix, -32.0, -48.0)), mouth_c + V((ix, -35.0, -35.0)), 4.6, n=5, col="fffdf4", base_col="e4caa0")

    g.egg(face_origin + V((0.0, -98.0, -138.0)), (54.0, 42.0, 30.0), lambda q: tint(SNOUT_MID, SNOUT_LT, smooth(q.z * 0.6 + 0.5)), "Root", n=10, m=6)
    g.egg(face_origin + V((0.0, -94.0, -162.0)), (42.0, 34.0, 26.0), lambda q: tint(SNOUT_MID, ICING_HI, smooth(q.z * 0.5 + 0.4)), "Root", n=8, m=5)
    mark("face")

    # ── 9. S-Curved Twisted Licorice Tail & Spiked Caramel Mace Ball ──────────
    tail_pts = [
        V((0.0, 282.0, 378.0)),
        V((14.0, 366.0, 342.0)),
        V((34.0, 444.0, 398.0)),
        V((16.0, 458.0, 492.0)),
        V((-16.0, 404.0, 580.0)),
        V((10.0, 422.0, 648.0)),
        V((26.0, 468.0, 692.0)),
    ]
    add_twisted_rope(
        g,
        tail_pts,
        [24.0, 22.0, 21.0, 20.0, 19.0, 18.0, 17.0],
        [LICORICE_BLK, LICORICE_RED, LICORICE_BLK],
        turns=4.5,
        steps=2,
        n=5,
        shade_col="180d11",
    )

    mace_c = tail_pts[-1] + V((6.0, 18.0, 26.0))
    g.egg(
        mace_c,
        (54.0, 54.0, 54.0),
        lambda q: tint(CARAMEL_DK, CARAMEL_HI, smooth(q.z * 0.65 + 0.45 - q.y * 0.25)),
        "Root",
        n=12,
        m=8,
    )
    spike_dirs = []
    for elev, count, az_off in [(-46, 5, 18), (0, 6, 0), (46, 5, 36)]:
        for i in range(count):
            re = radians(elev)
            ra = radians(az_off + 360.0 * i / count)
            spike_dirs.append(V((cos(re) * cos(ra), cos(re) * sin(ra), sin(re))))
    spike_dirs.extend([V((0.0, 0.0, 1.0)), V((0.0, 0.0, -1.0))])
    for d in spike_dirs:
        add_sharp_tooth(g, mace_c + d * 42.0, mace_c + d * 82.0, 14.0, n=5, col=CARAMEL_HI, base_col=CARAMEL_DK)
    mark("tail")

    g.export_showcase(target_height=880, ground=True)


if __name__ == "__main__":
    build()
