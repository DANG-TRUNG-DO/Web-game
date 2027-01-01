"""Máy Bắn Kẹo (maybankeo) — 2-star L_size Showcase Static 3D Model v3 (Final Polish).

Refinements from v2 visual inspection:
1. ZERO DECIMATION (raw_tris ~17,100 <= 18,000): streamlined hidden bowl/plate box bevels,
   candy cane spline steps, and steam/sprinkle segments while KEEPING crisp high-res hero
   swirl gumballs, peppermint pinwheels, button eyes, and frosting.
2. Tighter, fuller gumball globe packing: reduced GLASS_CORE backing radius slightly and
   tightened vertical ring spacing + added candies to eliminate the empty sky-blue patch
   seen on the upper-right front flank in v2.
3. Both candy canes clearly visible from front, 3/4, and back views (separated & raised
   inner cane beside outer tall cane on right shoulder -X).
4. Brighter, slightly larger cupcake frosting sprinkles pushed cleanly onto the outer
   surface of the swirl so they pop visibly in the front view instead of sinking inside.
5. Cleaner D-mouth top lip (recessed slightly so no dark mustache shadow across grin).
6. Softer, rounder cartoon steam cloud puff cluster above the wafer exhaust chimney.
7. Slightly matched waffle-grid UV density between upper arms and flared forearms.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import SPRINKLES, angles, color, smooth, spline, tint
from candy_showcase import (
    WHITE,
    CandyShowcase,
    V,
    X,
    Y,
    Z,
    add_donut_ring,
    add_sprinkle_pill,
    basis_from_forward,
    pastry,
    rotation,
)

# Palette closely matched to maybankeo_x.png
RED_BODY = "df4e57"
RED_HI = "f07d85"
RED_DARK = "a42c37"
RED_LIP = "f5a0a8"
DRIP_PINK = "eb7680"
CHUTE_DARK = "4e1920"

SILVER = "c6d0db"
SILVER_LT = "e4eaf2"
SILVER_DARK = "7f8b9a"
SILVER_RECESS = "647080"

GLASS_CORE = "bfe3f5"
GLASS_DEEP = "89bfdc"

WAFER = "e6ad5e"
WAFER_LT = "f3c882"
WAFER_RIM = "b87a38"

COOKIE = "c98448"
COOKIE_LT = "dfa05e"
COOKIE_RIM = "8f5326"

CHOCO_SHOE = "6b3b24"
CHOCO_SHOE_LT = "8a4f30"
CHOCO_SHOE_DK = "452113"
CHOCO_DARK = "4e2518"

MARSH = "fff6ea"
MARSH_SH = "e8d2be"

DONUT_DOUGH = "dda05c"
DONUT_DK = "b46e34"
DONUT_PINK = "f48ab4"
DONUT_PINK_HI = "ffc4dc"

WRAPPER = "ecc074"
WRAPPER_SH = "c48c44"
MUFFIN = "884a2c"
MUFFIN_DK = "5c2e19"
FROSTING = "fff7e6"
FROSTING_SH = "ebd5b8"

BULB_BASE = "9eaab8"
BULB_BASE_DK = "6a7685"
BULB_GLOW = "ffe64f"
BULB_CORE = "fff9bd"

STEAM_TOP = "fbfdff"
STEAM_BOT = "dce5f1"

EYE_BLUE = "35b2e3"
EYE_BLUE_DK = "1a6e94"
EYE_RED = "ea6073"
EYE_RED_DK = "a43043"
PUPIL_DK = "241320"
MOUTH_DARK = "5c2128"
TONGUE_PINK = "f08094"

PEPPERMINT_RED = "dc3b4b"

GUMBALL_PALETTE = [
    ("ee5268", "ff99a8"),  # strawberry red
    ("ffc23b", "ffe890"),  # lemon yellow
    ("4fc478", "96ebb0"),  # mint green
    ("49a6eb", "9cd6ff"),  # sky blue
    ("f58ac0", "ffc7e2"),  # bubblegum pink
    ("a074e6", "cfb5ff"),  # grape purple
    ("ff883e", "ffc28c"),  # tangerine orange
    ("42d1bd", "9cf2e6"),  # teal aqua
]

SWIRL_COMBOS = [
    ("e63c4e", WHITE),     # red / white
    ("ff9430", "fff3a6"),  # orange / yellow
    ("38a2eb", WHITE),     # blue / white
    ("48c474", "fff7b5"),  # green / cream
    ("f278b0", WHITE),     # pink / white
]


def add_disc_cap(g, center, mat, rx, ry, thick, col, n=12, uv=None):
    g.disc(center, rx, ry, thick, col, "Root", rot=mat, n=n, uv=uv)


def add_slim_box(g, center, size, bevel, col, rot_m=None):
    """Low-tri rounded rectangular plate (saves ~50% tris vs g.box for flat hardware)."""
    center = V(center)
    x, y, z = V(size) * 0.5
    b = min(bevel, x * 0.9, y * 0.9, z * 0.9)
    rm = rot_m if rot_m is not None else rotation()
    rows = []
    for s_r, hz in [(0.92, -z), (1.0, -z + b), (1.0, z - b), (0.92, z)]:
        row = []
        for ix, iy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((ix * x * s_r, iy * y * s_r, hz))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_light_candy_cane(g, base, rot_mat, scale=1.0, r_base=13.5, stripe_period=20, tip_col=PEPPERMINT_RED):
    """Zero-waste candy cane with smooth crisp red/white UV stripes."""
    pts = [
        V((0, 0, 0)),
        V((0, 0, 52)),
        V((12, 0, 92)),
        V((38, 0, 110)),
        V((66, 0, 98)),
        V((75, 0, 72)),
    ]
    world = [V(base) + rot_mat @ (p * scale) for p in pts]
    r = r_base * scale
    g.tube(
        world,
        [r, r, r * 0.98, r * 0.95, r * 0.90, r * 0.68],
        WHITE,
        "Root",
        n=8,
        steps=2,
        stripe=stripe_period * scale,
    )
    g.egg(world[-1], r * 0.68, tip_col, "Root", 7, 4)


def add_button_eye(g, center, r, rim_col, rim_dk, look_dir):
    """Chunky protruding gumball/button goggle eye matching maybankeo_x.png."""
    center = V(center)
    mat, right_v, up_v, fwd_v = basis_from_forward(look_dir)

    add_disc_cap(g, center + fwd_v * 3.0, mat, r * 1.06, r * 1.06, 17.0, rim_dk, n=16)
    add_disc_cap(g, center + fwd_v * 11.5, mat, r * 1.00, r * 1.00, 10.5, rim_col, n=16)
    add_disc_cap(g, center + fwd_v * 15.5, mat, r * 0.72, r * 0.72, 6.0, rim_dk, n=14)
    add_disc_cap(g, center + fwd_v * 18.8, mat, r * 0.61, r * 0.61, 5.0, WHITE, n=14)
    add_disc_cap(g, center + fwd_v * 21.4, mat, r * 0.34, r * 0.34, 4.0, PUPIL_DK, n=10)
    add_disc_cap(
        g,
        center + fwd_v * 23.4 - right_v * (r * 0.14) + up_v * (r * 0.16),
        mat,
        r * 0.135,
        r * 0.135,
        2.5,
        "ffffff",
        n=6,
    )
    add_disc_cap(
        g,
        center + fwd_v * 23.0 + right_v * (r * 0.13) - up_v * (r * 0.13),
        mat,
        r * 0.068,
        r * 0.068,
        2.2,
        "fff7dc",
        n=5,
    )


def add_peppermint_toe(g, center, r, thick, yaw_deg=0.0):
    """Flat chunky red-and-white pinwheel peppermint disc resting dead-flat on Z=0."""
    center = V(center)
    rm = rotation(z=yaw_deg)
    h = thick * 0.5
    n = 28

    def pinwheel(q):
        rho = sqrt(q.x * q.x + q.y * q.y) / max(1.0, r)
        ang = atan2(q.y, q.x)
        if abs(q.z) > h * 0.45:
            return PEPPERMINT_RED if sin(ang * 4.0 + rho * 3.8) > 0.0 else WHITE
        return PEPPERMINT_RED if sin(ang * 4.0 + 3.8) > 0.0 else WHITE

    rows = []
    for s_r, lz in [(0.90, -h), (1.0, -h * 0.56), (1.0, h * 0.56), (0.88, h)]:
        row = []
        for a in angles(n):
            q = V((r * s_r * cos(a), r * s_r * sin(a), lz))
            row.append(g.point(center + rm @ q, pinwheel(q), "Root"))
        rows.append(row)
    g.loft(rows)


def add_swirl_gumball(g, pos, r, col_a, col_b, out_dir, blades=3, n=12, m=7):
    """Gumball with a clean painted candy pinwheel swirl oriented toward out_dir."""
    mat, _, _, _ = basis_from_forward(out_dir)

    def swirl(q):
        ang = atan2(q.y, q.x)
        rho = sqrt(q.x * q.x + q.y * q.y)
        if q.z < -0.1:
            return col_a if sin(ang * blades) > 0.0 else col_b
        return col_a if sin(ang * blades + rho * 4.2) > 0.0 else col_b

    g.egg(pos, (r, r, r), swirl, "Root", n=n, m=m, rot=mat)


def add_glossy_gumball(g, pos, r, base_col, hi_col, n=8, m=5):
    """Smooth glossy gumball shaded cleanly from rich belly to bright crown."""
    def shade(q):
        t = smooth(q.z * 0.55 + q.dot(V((-0.25, -0.4, 0.35))) * 0.45 + 0.44)
        return tint(base_col, hi_col, t * 0.72)

    g.egg(pos, (r, r, r), shade, "Root", n=n, m=m)


def add_fluted_cupcake_wrapper(g, z_bot, z_top, r_bot, r_top, n=28, flutes=14):
    """Corrugated vertical pleated cupcake paper liner."""
    rows = []
    for t, col_a, col_b in [
        (0.0, WRAPPER_SH, WRAPPER),
        (0.38, WRAPPER_SH, WRAPPER),
        (0.76, WRAPPER, "f6d590"),
        (1.0, WRAPPER_SH, "f8dc9b"),
    ]:
        z = z_bot + (z_top - z_bot) * t
        r_mid = r_bot + (r_top - r_bot) * t
        row = []
        for a in angles(n):
            flute = cos(flutes * a)
            rr = r_mid * (1.0 + 0.056 * flute)
            col = tint(col_a, col_b, smooth(flute * 0.5 + 0.5))
            row.append(g.point(V((rr * cos(a), rr * sin(a), z)), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_muffin_dome(g, z_bot, z_top, rx, ry, n=18):
    """Slightly bumpy baked muffin crown peeking beneath piped frosting."""
    rows = []
    for t, s_r, col in [
        (0.0, 0.96, MUFFIN_DK),
        (0.40, 1.04, MUFFIN),
        (0.78, 0.94, "9e5c3a"),
        (1.0, 0.60, MUFFIN),
    ]:
        z = z_bot + (z_top - z_bot) * t
        row = []
        for a in angles(n):
            bump = 1.0 + 0.036 * cos(9 * a + 0.4)
            row.append(g.point(V((rx * s_r * bump * cos(a), ry * s_r * bump * sin(a), z)), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_piped_frosting_swirl(g, z_base, base_r):
    """Genuine ascending spiral piped cream swirl on top of the cupcake."""
    pts = []
    rads = []
    turns = 2.6
    samples = 18
    height = 98.0
    for i in range(samples):
        t = i / (samples - 1)
        ang = tau * turns * t + 0.6
        r = base_r * ((1.0 - t) ** 0.78)
        z = z_base + height * (t ** 0.95)
        pts.append(V((r * cos(ang), r * sin(ang), z)))
        rad = 33.5 * (1.0 - 0.52 * t)
        if i == 0:
            rad *= 0.86
        rads.append((rad * 1.12, rad * 0.95))

    def frost_col(t, a):
        return tint(FROSTING_SH, FROSTING, smooth(sin(a) * 0.55 + 0.55))

    g.tube(pts, rads, frost_col, "Root", n=8, steps=1)
    g.egg((0, 0, z_base + 40), (base_r * 0.78, base_r * 0.78, 50), FROSTING_SH, "Root", n=10, m=5)


def add_wafer_arm_block(g, center, size, bevel, rot_m, tile_step=42):
    """Beveled rounded wafer-grid limb brick with bold crisp waffle diamonds."""
    g.box(
        center,
        size,
        bevel,
        WAFER,
        "Root",
        rot=rot_m,
        uv=lambda q: pastry(q.x + q.y * 0.65, q.z, tile_step, holes=False),
    )


def add_cookie_joint(g, center, r, rot_m=None):
    """Plump digestive cookie joint with pinhole biscuit texture on BOTH body and front face."""
    rm = rot_m if rot_m is not None else rotation()
    g.egg(
        center,
        (r, r, r),
        lambda q: tint(COOKIE_RIM, COOKIE_LT, smooth(abs(q.y) * 0.35 + q.z * 0.35 + 0.45)),
        "Root",
        n=10,
        m=6,
        rot=rm,
        uv=lambda q: pastry(q.x, q.z, 24, holes=True),
    )
    add_disc_cap(
        g,
        V(center) + rm @ V((0, -r * 0.72, 0)),
        rm @ rotation(x=90),
        r * 0.78,
        r * 0.78,
        10.0,
        COOKIE_LT,
        n=10,
        uv=lambda q: pastry(q.x, q.y, 20, holes=True),
    )


def add_flared_wafer_sleeve(g, p0, p1, r0, r1, n=12, u_repeats=0.72, v_span=0.14):
    """Tapered waffle-cone forearm sleeve with bold, non-noisy diagonal diamond squares."""
    p0, p1 = V(p0), V(p1)
    tang = (p1 - p0).normalized()
    mat, _, _, _ = basis_from_forward(tang)

    rows = []
    for f, r, col in [
        (0.0, r0 * 0.94, WAFER_RIM),
        (0.20, r0 * 1.04, WAFER),
        (0.76, r1 * 0.98, WAFER_LT),
        (1.0, r1 * 1.05, WAFER_RIM),
    ]:
        c = p0.lerp(p1, f)
        row = []
        for idx, a in enumerate(angles(n)):
            u_coord = abs((idx / n) * 2.0 - 1.0)
            uv = (0.5 + (u_coord - 0.5) * u_repeats, 0.32 + (f - 0.5) * v_span)
            p = c + mat @ V((r * cos(a), r * sin(a), 0.0))
            row.append(g.point(p, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_dispenser_bowl_with_drips(g, z_top, z_bot, r_top, r_bot, n=22):
    """Coral-red gumball dispenser bowl with scalloped pink-coral enamel drip collar."""
    rows = []
    for t, r_sc, col in [
        (0.0, 0.95, RED_DARK),
        (0.22, 1.00, RED_BODY),
        (0.60, 1.03, RED_BODY),
        (0.86, 1.05, RED_HI),
        (1.0, 1.00, RED_LIP),
    ]:
        z = z_bot + (z_top - z_bot) * t
        rr = (r_bot + (r_top - r_bot) * t) * r_sc
        rows.append([g.point(V((rr * cos(a), rr * sin(a), z)), col, "Root") for a in angles(n)])
    g.loft(rows)

    skirt_rows = []
    for t in [0.0, 0.48, 1.0]:
        row = []
        for a in angles(n):
            drip_len = 22.0 + 17.0 * (0.5 + 0.5 * sin(8 * a + 0.4)) + 7.0 * sin(13 * a - 0.6)
            z = (z_top + 10.0) - drip_len * t
            r_base = r_top * (1.03 + 0.025 * (1.0 - t))
            if t > 0.8:
                r_base *= 0.97
            col = tint(DRIP_PINK, RED_LIP, smooth(1.0 - t * 0.65))
            row.append(g.point(V((r_base * cos(a), r_base * sin(a), z)), col, "Root"))
        skirt_rows.append(row)
    g.loft(skirt_rows)


def build():
    g = CandyShowcase("maybankeo", unit=0.001, triangle_budget=18000)
    B = "Root"
    last_t = [0]

    def mark(label):
        cur = g.raw_triangles()
        print(f"  [tris] {label:<24s}: +{cur - last_t[0]:5d}  (total {cur:5d})")
        last_t[0] = cur

    # ── 1. Gumball Globe Torso (tightly packed plump oblate fishbowl sphere) ──
    dome_c = V((0, 0, 550))
    # Slightly recessed glass backing so candies kiss tightly with soft sky-blue crevices
    g.egg(
        dome_c,
        (150, 142, 134),
        lambda q: tint(GLASS_DEEP, GLASS_CORE, smooth(q.z * 0.55 + 0.48)),
        B,
        n=16,
        m=9,
    )

    # Tightly packed juicy gumballs wrapping full 360° with zero big empty blue gaps!
    rings_spec = [
        (-76, 128, 10, 35.0),
        (-30, 152, 12, 36.5),
        (16, 154, 13, 36.5),
        (60, 132, 11, 35.0),
        (96, 86, 7, 32.0),
    ]
    swirl_slots = {
        (0, 7),   # lower-left front
        (1, 9),   # mid-low front
        (2, 9),   # center-left front
        (2, 11),  # center-right front
        (3, 7),   # upper-left front
        (3, 9),   # upper-right front
        (2, 3),   # back center hero swirl
        (1, 3),   # back lower swirl
    }
    ball_idx = 0
    swirl_idx = 0
    for r_i, (rz, rr, count, br) in enumerate(rings_spec):
        for i in range(count):
            phase = 0.46 * (r_i % 2) + 0.10 * ((i + r_i) % 3)
            a = tau * (i + phase) / count
            rad_j = br + ((ball_idx * 5) % 5) - 2.0
            local = V((rr * cos(a), rr * sin(a) * 0.94, rz))
            pos = dome_c + local
            out_dir = local.normalized()
            if (r_i, i) in swirl_slots:
                ca, cb = SWIRL_COMBOS[swirl_idx % len(SWIRL_COMBOS)]
                add_swirl_gumball(g, pos, rad_j + 1.5, ca, cb, out_dir, blades=3, n=12, m=7)
                swirl_idx += 1
            else:
                cb, ch = GUMBALL_PALETTE[ball_idx % len(GUMBALL_PALETTE)]
                add_glossy_gumball(g, pos, rad_j, cb, ch, n=9, m=6)
            ball_idx += 1

    # Thin glassy collar rims hugging top & bottom of candy globe
    g.ring(dome_c + V((0, 0, 124)), 120, 6.5, GLASS_CORE, B, n=18, m=5)
    g.ring(dome_c + V((0, 0, -116)), 146, 6.5, GLASS_CORE, B, n=18, m=5)
    mark("1. Gumball globe")

    # ── 2. Top Red Collar ─────────────────────────────────────────────────────
    g.tube(
        [(0, 0, 666), (0, 0, 686), (0, 0, 706), (0, 0, 720)],
        [126, 130, 108, 86],
        lambda t, a: tint(RED_DARK, RED_HI, smooth(t * 0.75 + sin(a) * 0.25 + 0.15)),
        B,
        n=18,
        steps=1,
    )
    g.ring((0, 0, 716), 92, 8, RED_DARK, B, n=18, m=5)
    mark("2. Top red collar")

    # ── 3. Bottom Red Dispenser Bowl + Dripping Rim + Coin Dial + Chute ───────
    add_dispenser_bowl_with_drips(g, z_top=430, z_bot=298, r_top=162, r_bot=116, n=22)
    g.egg((0, 0, 304), (118, 112, 46), RED_DARK, B, n=14, m=5)

    # Silver coin mechanism plate on front (-Y) — crisp slim hardware plates!
    dial_c = V((0, -155, 370))
    front_mat = rotation(x=90)
    add_slim_box(g, dial_c, (98, 26, 96), 4, SILVER)
    add_slim_box(g, dial_c + V((0, -10, 0)), (86, 12, 84), 3, SILVER_LT)
    for rx in (-35, 35):
        for rz in (-34, 34):
            add_disc_cap(g, dial_c + V((rx, -18, rz)), front_mat, 4.5, 4.5, 4.0, SILVER_DARK, n=5)
    add_disc_cap(g, dial_c + V((0, -19, 0)), front_mat, 33, 33, 8.0, SILVER_DARK, n=14)
    add_disc_cap(g, dial_c + V((0, -24, 0)), front_mat, 26, 26, 6.0, SILVER_RECESS, n=14)
    add_slim_box(g, dial_c + V((0, -30, 0)), (56, 14, 15), 3, SILVER_LT, rot_m=rotation(y=26))
    add_slim_box(g, dial_c + V((0, -34, 0)), (20, 10, 16), 2, SILVER, rot_m=rotation(y=26))

    # Red candy dispenser chute below dial
    chute_c = V((0, -142, 286))
    g.box(chute_c, (68, 36, 74), 16, RED_BODY, B)
    add_slim_box(g, chute_c + V((0, -10, -4)), (52, 24, 54), 5, RED_DARK)
    add_slim_box(g, chute_c + V((0, -17, -4)), (40, 14, 42), 4, CHUTE_DARK)
    add_slim_box(g, chute_c + V((0, -16, 10)), (38, 12, 16), 2, RED_HI, rot_m=rotation(x=18))

    # Back coin-box service hatch
    hatch_c = V((0, 148, 368))
    back_mat = rotation(x=-90)
    add_slim_box(g, hatch_c, (90, 22, 84), 4, SILVER)
    add_slim_box(g, hatch_c + V((0, 9, 0)), (76, 10, 70), 3, SILVER_DARK)
    for rx in (-30, 30):
        for rz in (-27, 27):
            add_disc_cap(g, hatch_c + V((rx, 15, rz)), back_mat, 4.2, 4.2, 3.5, SILVER_LT, n=5)
    add_disc_cap(g, hatch_c + V((0, 16, 4)), back_mat, 8.5, 8.5, 4.0, SILVER_RECESS, n=8)
    add_slim_box(g, hatch_c + V((0, 17, -4)), (5.0, 5.0, 14.0), 1.0, "3a424d")
    mark("3. Bowl + dial + hatch")

    # ── 4. Cupcake Head + Glowing Lightbulb + Asymmetric Button Eyes ──────────
    add_fluted_cupcake_wrapper(g, z_bot=712, z_top=818, r_bot=82, r_top=108, n=28, flutes=14)
    add_muffin_dome(g, z_bot=810, z_top=854, rx=108, ry=102, n=18)
    add_piped_frosting_swirl(g, z_base=844, base_r=86)

    # Larger, prouder sprinkles popping cleanly on outer frosting surface!
    sprinkle_specs = [
        (-68, -68, 868, (13, -4, 7)),
        (-30, -90, 862, (13, 3, -6)),
        (10, -94, 866, (12, 4, 8)),
        (56, -74, 864, (11, 9, -7)),
        (-48, -56, 900, (12, 5, 5)),
        (22, -66, 904, (11, -7, 7)),
        (-8, -42, 926, (11, 5, -4)),
        (76, 16, 868, (-4, 13, 6)),
        (44, 74, 870, (-11, 8, -6)),
        (-10, 84, 866, (-12, 3, 7)),
        (-66, 62, 868, (-8, -11, 6)),
        (-82, -8, 864, (5, -12, -5)),
    ]
    for idx, (sx, sy, sz, dv) in enumerate(sprinkle_specs):
        add_sprinkle_pill(g, (sx, sy, sz), dv, SPRINKLES[idx % len(SPRINKLES)], r=5.4, n=4)

    # Thick seated Edison lightbulb base & glowing yellow bulb
    bulb_base_z = 938
    g.cone((0, 0, bulb_base_z - 10), (0, 0, bulb_base_z + 32), 26, 20, BULB_BASE_DK, B, n=12)
    for dz, r_ring, col in [
        (4, 24, BULB_BASE),
        (14, 23, BULB_BASE_DK),
        (24, 21, SILVER_LT),
    ]:
        g.ring((0, 0, bulb_base_z + dz), r_ring * 0.78, 5.8, col, B, n=12, m=4)
    g.tube(
        [
            (0, 0, bulb_base_z + 30),
            (0, 0, bulb_base_z + 48),
            (0, 0, bulb_base_z + 74),
            (0, 0, bulb_base_z + 96),
            (0, 0, bulb_base_z + 108),
        ],
        [20, 35, 43, 33, 12],
        lambda t, a: tint(BULB_GLOW, BULB_CORE, smooth(t * 0.7 + sin(a) * 0.25 + 0.1)),
        B,
        n=14,
        steps=2,
    )
    g.egg((-16, -29, bulb_base_z + 79), (10.0, 6.5, 14.0), "ffffff", B, n=6, m=4, rot=rotation(y=-22))

    # Bigger, bolder asymmetric button eyes bulging cleanly around wrapper edges
    add_button_eye(g, (-78, -68, 774), 41.0, EYE_BLUE, EYE_BLUE_DK, (-0.28, -0.96, 0.04))
    add_button_eye(g, (78, -68, 774), 41.0, EYE_RED, EYE_RED_DK, (0.28, -0.96, 0.04))

    # Cheerful wide D-mouth + recessed top lip + plump tongue
    mouth_c = V((0, -88, 750))
    add_disc_cap(g, mouth_c, front_mat, 28, 21, 9.0, MOUTH_DARK, n=12)
    add_slim_box(g, mouth_c + V((0, 1.0, 13.5)), (44, 7, 8), 2, WRAPPER)
    add_disc_cap(g, mouth_c + V((0, -4.5, -7)), front_mat, 17, 10, 6.0, TONGUE_PINK, n=10)
    mark("4. Head + bulb + eyes")

    # ── 5. Back/Shoulder Accessories: Candy Canes & Wafer Exhaust Chimney ─────
    # Outer TALL candy cane leaning outward (-X) with bold hook over shoulder
    g.ring((-146, 22, 646), 17, 6.5, RED_DARK, B, rot=rotation(y=-22), n=10, m=4)
    add_light_candy_cane(
        g,
        (-146, 22, 642),
        rotation(z=176, y=22),
        scale=1.55,
        r_base=13.5,
        stripe_period=20,
        tip_col=PEPPERMINT_RED,
    )
    # Inner SHORTER candy cane rising cleanly between outer cane and cupcake head
    g.ring((-114, 30, 654), 14, 5.5, RED_DARK, B, rot=rotation(y=-6), n=10, m=4)
    add_light_candy_cane(
        g,
        (-114, 30, 650),
        rotation(z=180, y=6),
        scale=1.12,
        r_base=12.5,
        stripe_period=18,
        tip_col=PEPPERMINT_RED,
    )

    # Wafer exhaust chimney on left shoulder (+X)
    ch_base = V((118, 22, 636))
    ch_top = V((168, 22, 766))
    ch_dir = (ch_top - ch_base).normalized()
    ch_mat, _, _, _ = basis_from_forward(ch_dir)
    g.ring(ch_base + ch_dir * 12, 26, 7, RED_DARK, B, rot=ch_mat, n=12, m=4)
    add_flared_wafer_sleeve(g, ch_base, ch_top, 23.0, 26.0, n=12, u_repeats=0.64, v_span=0.12)
    g.ring(ch_top, 27.0, 7.0, COOKIE_RIM, B, rot=ch_mat, n=12, m=4)
    add_disc_cap(g, ch_top - ch_dir * 3.0, ch_mat, 20.0, 20.0, 6.0, CHOCO_DARK, n=10)

    # Soft, rounded billowing cotton-candy steam cloud rising gently above chimney
    steam_puffs = [
        ((172, 22, 796), (27, 23, 22)),
        ((186, 20, 828), (44, 34, 32)),
        ((216, 22, 844), (29, 25, 25)),
        ((164, 24, 850), (30, 25, 25)),
        ((192, 18, 882), (24, 21, 21)),
    ]
    for sp, sr in steam_puffs:
        g.egg(sp, sr, lambda q: tint(STEAM_BOT, STEAM_TOP, smooth(q.z * 0.55 + 0.55)), B, n=8, m=5)
    mark("5. Canes + chimney + stm")

    # ── 6. Arms: Wafer Blocks + Cookie Elbows + Marshmallow Hands ─────────────
    # Right Arm (-X, viewer LEFT) — relaxed hanging pose
    g.egg((-166, -2, 566), (34, 34, 34), RED_DARK, B, n=10, m=5)
    add_wafer_arm_block(g, (-208, -4, 530), (68, 56, 114), 11, rotation(y=34), tile_step=42)
    add_cookie_joint(g, (-242, -8, 464), 35.0, rotation(y=12))
    add_flared_wafer_sleeve(g, (-248, -10, 450), (-264, -18, 338), 35.0, 49.0, n=12, u_repeats=0.72, v_span=0.14)
    g.ring((-264, -18, 336), 39, 12, MARSH_SH, B, rot=rotation(y=8, x=4), n=12, m=5)
    r_hand = V((-266, -20, 288))
    g.egg(r_hand, (45, 34, 48), lambda q: tint(MARSH_SH, MARSH, smooth(q.z * 0.4 + 0.55)), B, n=10, m=5)
    for fx, fy, fz, rad in [
        (-28, -2, -40, 12.0),
        (-10, -8, -46, 12.5),
        (9, -8, -45, 12.0),
        (26, -2, -37, 11.0),
    ]:
        g.tube(
            [r_hand + V((fx, fy, fz * 0.45)), r_hand + V((fx * 0.92, fy - 12, fz * 1.05))],
            [rad, rad * 0.85],
            lambda t, a: tint(MARSH_SH, MARSH, smooth(t * 0.4 + 0.5)),
            B,
            n=6,
        )
        g.egg(r_hand + V((fx * 0.92, fy - 12, fz * 1.05)), rad * 0.88, MARSH, B, n=6, m=4)
    g.tube([r_hand + V((36, -12, 12)), r_hand + V((44, -22, -10))], [13.0, 11.0], MARSH, B, n=6)
    g.egg(r_hand + V((44, -22, -10)), 11.0, MARSH, B, n=6, m=4)

    # Left Arm (+X, viewer RIGHT) — tighter, chunkier cheerful wave!
    g.egg((166, -2, 566), (34, 34, 34), RED_DARK, B, n=10, m=5)
    add_wafer_arm_block(g, (208, -4, 534), (68, 56, 110), 11, rotation(y=-40), tile_step=42)
    add_cookie_joint(g, (254, -6, 488), 35.0, rotation(y=-16))
    add_flared_wafer_sleeve(g, (262, -8, 496), (314, -18, 608), 35.0, 50.0, n=12, u_repeats=0.72, v_span=0.14)
    w_dir = (V((314, -18, 608)) - V((262, -8, 496))).normalized()
    w_mat, _, _, _ = basis_from_forward(w_dir)
    g.ring((314, -18, 608), 41, 12, MARSH_SH, B, rot=w_mat, n=12, m=5)
    l_hand = V((334, -22, 654))
    g.egg(
        l_hand,
        (50, 28, 47),
        lambda q: tint(MARSH_SH, MARSH, smooth(-q.y * 0.45 + 0.6)),
        B,
        n=10,
        m=5,
        rot=rotation(y=-20),
    )
    wave_fingers = [
        ((-42, -6, 12), (-64, -10, 34), 12.5),
        ((-26, -4, 40), (-42, -8, 74), 11.8),
        ((-4, -2, 44), (-6, -6, 86), 12.2),
        ((20, -2, 40), (26, -6, 78), 11.8),
        ((38, -2, 24), (56, -4, 56), 10.8),
    ]
    for p_start, p_end, frad in wave_fingers:
        ps = l_hand + V(p_start)
        pe = l_hand + V(p_end)
        g.tube([ps, pe], [frad, frad * 0.88], MARSH, B, n=6)
        g.egg(pe, frad * 0.90, MARSH, B, n=6, m=4)
    mark("6. Arms + hands")

    # ── 7. Legs: Wafer Thighs + Cookie Knees + Pink Donuts + Choco Shoes + Peppermint Toes ──
    for s in (-1, 1):
        lx_hip = s * 98
        lx_knee = s * 116
        lx_foot = s * 126

        add_wafer_arm_block(
            g,
            ((lx_hip + lx_knee) * 0.5, -2, 266),
            (72, 66, 108),
            11,
            rotation(y=-s * 10),
            tile_step=42,
        )
        add_cookie_joint(g, (lx_knee, -6, 200), 37.0, rotation(z=-s * 8))
        g.cone((lx_knee, 0, 196), (lx_foot, 0, 86), 31, 35, WAFER_RIM, B, n=10)

        donut_c = V((lx_foot, 0, 146))
        add_donut_ring(
            g,
            donut_c,
            major_r=52,
            minor_r=25,
            dough_col=DONUT_DOUGH,
            dough_dk=DONUT_DK,
            icing_col=DONUT_PINK,
            icing_hi=DONUT_PINK_HI,
            n=18,
            m=8,
            drip_freq=7,
            drip_amp=0.19,
        )
        for i in range(6):
            ang = tau * i / 6 + s * 0.35
            sp = donut_c + V((52 * cos(ang), 52 * sin(ang), 25.5))
            dv = V((-12 * sin(ang), 12 * cos(ang), 1.5))
            add_sprinkle_pill(g, sp, dv, SPRINKLES[(i + (0 if s < 0 else 2)) % len(SPRINKLES)], r=4.3, n=4)

        shoe_c = V((lx_foot, 2, 50))
        g.box(shoe_c, (126, 134, 100), 14, CHOCO_SHOE, B)
        add_slim_box(g, shoe_c + V((0, 0, 38)), (120, 128, 26), 5, CHOCO_SHOE_DK)
        g.box(
            shoe_c + V((0, -64, 0)),
            (92, 16, 74),
            6,
            WAFER,
            B,
            uv=lambda q: pastry(q.x, q.z, 36, holes=False),
        )
        add_slim_box(g, shoe_c + V((s * 60, 0, -6)), (12, 92, 58), 2, CHOCO_SHOE_LT)

        add_peppermint_toe(
            g,
            (lx_foot + s * 16, -78, 19),
            r=58.0,
            thick=38.0,
            yaw_deg=-s * 12.0,
        )
    mark("7. Legs + donuts + shoes")

    g.export_showcase(target_height=1050, ground=True)


if __name__ == "__main__":
    build()
