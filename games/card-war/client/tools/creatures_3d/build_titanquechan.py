"""Titan Que Chắn (titanquechan) — Showcase Static 3D Model v2 (4-star Legendary).

Refinements from v1 5-view OpenGL3 inspection:
- Donut head: wrapped scalloped pink icing slightly further over outer equator for lush Side/3/4
  drips; pulled eyes & mouth flush into frosting curve (less side protrusion); brighter clean white
  gap-toothed grin with crisp dark-maroon lip cavity & tucked curling pink tongue (ZERO teeth
  piercing tongue); wider, puffier, swept whipped-cream hair tuft (removed awkward forehead lobe);
  slightly thicker, punchier outward-curving candy-cane antennae.
- Torso: chunkier front-to-back depth (126mm); replaced thick pasted-on crack sausage with sharp
  thin jagged recessed crack seam + subtle offset split between upper & lower chocolate halves;
  tightened 4 triangular digestive biscuit corners flush inside bar silhouette (front & back);
  deeper carved +X bite notch with exposed sponge chunks.
- Right arm & crutch: tucked Oreo elbow neatly forward on joint (no rear hang); nudged crutch
  outward slightly for crisp silhouette separation; rounded waffle hand cleanly gripping bar.
- Left broken arm: angled upper arm further out; opened snap slightly to reveal vivid rosy
  strawberry-cream core; crisper jagged diagonal broken waffle bottom rim with recessed interior.
- Right leg: brighter cream-ring Oreo kneecap tilted slightly for instant sandwich readability;
  plumper glossy red gummy sneaker with crisp protruding laces & specular toe spot.
- Left peg-leg: wider crisp jagged waffle stump; fanned pretzel Y-fork slightly wider for clearer
  silhouette; plumper figure-8 red licorice bow ears & smooth rounded knob grounded at Z=0.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import SPRINKLES, WHITE, V, X, Y, Z, angles, pastry, rotation, smooth, spline, tint
from candy_showcase import (
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    CandyShowcase,
    add_candy_cane,
    add_chocolate_tablet,
    add_goofy_eye,
    add_oreo,
    add_sprinkle_pill,
    add_twisted_rope,
)

# Palette closely matched to titanquechan_x.webp
DOUGH_TOP = "eba961"
DOUGH = "d69047"
DOUGH_DK = "a25c28"

ICING_HI = "ffc0d8"
ICING_PINK = "f47ba8"
ICING_EDGE = "d44c80"

WHIP_HI = "ffe8f2"
WHIP_PINK = "f7a3c4"
WHIP_SHADE = "d96f99"

MOUTH_DARK = "39111d"
MOUTH_MID = "5c1c2e"
TONGUE_LT = "ffa8c6"
TONGUE = "f56c96"
TONGUE_GROOVE = "b82e5a"

CREAM_FILL = "ff7d9e"
CREAM_FILL_HI = "ffb4c8"
WAFFLE_CONE = "e6ab58"
WAFFLE_DK = "a4642c"
WAFFLE_IN = "522814"

CRUTCH_PAD = "9c613a"
CRUTCH_PAD_DK = "61341c"
CRUTCH_TIP = "5a3120"

SNEAKER_HI = "ff8f97"
SNEAKER_RED = "e8414e"
SNEAKER_SOLE = "b42431"
LACE_COL = "fff0f2"

PRETZEL_LT = "d68a44"
PRETZEL = "b86827"
PRETZEL_DK = "7a3b13"

LICORICE_HI = "ff707d"
LICORICE_RED = "de2d3f"
LICORICE_DK = "961624"

MARSH_COLORS = ("f7a0be", "fff6e2", "8cdbef")
CRACK_DARK = "261109"


def add_donut_head(g, center, head_rot, major_r=120, minor_r=70, n=34, m=16):
    """Open-hole torus donut facing local +Z (world -Y when head_rot includes rotation(x=90)).
    Front (+Z) has lush glossy pink icing with scalloped drips wrapping past the equator.
    Back (-Z) shows toasted golden fried dough with subtle warm shading.
    """
    center = V(center)
    rows = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        outer_drip = -0.22 + 0.16 * sin(7.0 * a + 0.4) + 0.08 * cos(5.0 * a - 0.6)
        inner_drip = -0.06 + 0.11 * sin(6.0 * a + 1.1)
        row = []
        for b in angles(m):
            cb, sb = cos(b), sin(b)
            edge = outer_drip if cb >= 0 else inner_drip
            r = major_r + minor_r * cb
            q = V((r * ca, r * sa, minor_r * sb))
            if sb > edge:
                q += V((cb * 2.6 * ca, cb * 2.6 * sa, sb * 3.6))
                t_hi = smooth((sb - edge) * 1.1)
                col = tint(ICING_EDGE, ICING_PINK, smooth((sb - edge) * 4.8))
                col = tint(col, ICING_HI, t_hi * 0.46 * max(0.0, 0.25 + 0.75 * sa))
            else:
                col = tint(DOUGH_DK, DOUGH_TOP, smooth(0.40 + 0.36 * cb + 0.30 * sa))
            row.append(g.point(center + head_rot @ q, col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)


def add_triangle_biscuit_corner(
    g, corner_pos, rot_mat, sx_sign, sz_sign, sy_sign=-1, size_x=78, size_z=78, thick=17
):
    """Compact beveled triangular digestive biscuit patch sitting flush inside a torso corner."""
    corner_pos = V(corner_pos)
    pts_2d = [(0.0, 0.0)]
    for k in (1, 2, 3):
        f = k / 3.0
        pts_2d.append((sx_sign * (-size_x * f), 0.0))
    for k in (1, 2, 3):
        f = k / 4.0
        bump = 3.6 if k % 2 == 1 else -2.2
        hx = sx_sign * (-size_x * (1.0 - f) + bump)
        hz = sz_sign * (-size_z * f + bump)
        pts_2d.append((hx, hz))
    for k in (3, 2, 1):
        f = k / 3.0
        pts_2d.append((0.0, sz_sign * (-size_z * f)))

    if (sx_sign * sz_sign) < 0:
        pts_2d = pts_2d[:1] + list(reversed(pts_2d[1:]))

    cx = sum(p[0] for p in pts_2d) / len(pts_2d)
    cz = sum(p[1] for p in pts_2d) / len(pts_2d)

    rows = []
    for scale_xy, off_y, col in [
        (1.00, 0.0, BISCUIT_RIM),
        (1.01, thick * 0.42, BISCUIT_RIM),
        (0.95, thick * 0.80, BISCUIT),
        (0.82, thick * 0.96, BISCUIT_LT),
    ]:
        row = []
        for lx, lz in pts_2d:
            px = cx + (lx - cx) * scale_xy
            pz = cz + (lz - cz) * scale_xy
            py = sy_sign * off_y
            uv = pastry(px, pz, 22, holes=True) if off_y > thick * 0.5 else (0.5, 0.07)
            row.append(g.point(corner_pos + rot_mat @ V((px, py, pz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_jagged_waffle_segment(g, p0, p1, r0, r1, n=12, jag_amp=16.0, inner_col=CREAM_FILL, uv_step=24):
    """Crisp diamond waffle-cone segment ending at a dramatic jagged snapped rim at p1."""
    p0, p1 = V(p0), V(p1)
    tang = (p1 - p0).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)

    rings = []
    n_rings = 5
    seg_len = (p1 - p0).length
    for k in range(n_rings):
        f = k / (n_rings - 1)
        row = []
        for i, a in enumerate(angles(n)):
            ca, sa = cos(a), sin(a)
            jag = jag_amp * (1.0 if i % 2 == 0 else -0.72) if k == n_rings - 1 else 0.0
            # Small subtle wobble on penultimate ring so break looks organic
            if k == n_rings - 2:
                jag = jag_amp * 0.14 * (1.0 if i % 2 == 0 else -0.6)
            base_p = p0.lerp(p1, f) + tang * jag
            rad = r0 + (r1 - r0) * f
            uv = pastry(rad * a * 0.95, seg_len * f, uv_step, holes=False)
            col = tint(WAFFLE_DK, WAFFLE_CONE, smooth(0.45 + 0.35 * f + 0.25 * (sa * -0.5 + 0.5)))
            row.append(g.point(base_p + (ca * axis + sa * other) * rad, col, "Root", uv))
        rings.append(row)

    # Fold jagged rim inward into dark waffle wall + recessed interior cream/shadow core
    inner_rim = []
    for i, a in enumerate(angles(n)):
        ca, sa = cos(a), sin(a)
        jag = jag_amp * 0.36 * (1.0 if i % 2 == 0 else -0.72)
        base_p = p1 + tang * (jag - 12.0)
        inner_rim.append(g.point(base_p + (ca * axis + sa * other) * (r1 * 0.72), WAFFLE_IN, "Root"))
    rings.append(inner_rim)

    cream_ring = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        base_p = p1 - tang * 18.0
        cream_ring.append(g.point(base_p + (ca * axis + sa * other) * (r1 * 0.48), inner_col, "Root"))
    rings.append(cream_ring)
    g.loft(rings)


def build_torso(g):
    # Chunkier upright chocolate bar split cleanly with a subtle diagonal offset
    upper_c = V((-8, 2, 725))
    upper_rot = rotation(y=-5.5)
    lower_c = V((4, 4, 550))
    lower_rot = rotation(y=-2)
    tw, td, th_half = 276, 126, 180

    # Core chocolate blocks (dark recessed trench core for crisp tablet bevels)
    g.box(upper_c, (tw, td, th_half), 12, CHOCO_TRENCH, "Root", rot=upper_rot)
    g.box(upper_c, (tw - 6, td + 4, th_half - 6), 10, CHOCO_BASE, "Root", rot=upper_rot)
    g.box(lower_c, (tw - 6, td, th_half), 12, CHOCO_TRENCH, "Root", rot=lower_rot)
    g.box(lower_c, (tw - 12, td + 4, th_half - 6), 10, CHOCO_BASE, "Root", rot=lower_rot)

    # Raised 3x4 milk-chocolate tablets on BOTH front (-Y) and back (+Y)
    for half_c, half_rot, is_upper in [(upper_c, upper_rot, True), (lower_c, lower_rot, False)]:
        for sy in (-1, 1):
            for col in (-1, 0, 1):
                for row in (-1, 1):
                    # Bite notch on +X edge mid-torso (front & back)
                    if is_upper and col == 1 and row == -1:
                        continue
                    lx = col * 85
                    lz = row * 41
                    sq_p = half_c + half_rot @ V((lx, sy * (td * 0.5 + 1), lz))
                    add_chocolate_tablet(
                        g,
                        sq_p,
                        half_rot,
                        78,
                        72,
                        depth=15,
                        normal_axis="y",
                        normal_sign=sy,
                    )

    # Recessed chipped dark chocolate interior inside the +X bite notch
    notch_c = upper_c + upper_rot @ V((106, 0, -45))
    g.box(notch_c, (58, td - 24, 62), 5, CHOCO_DARK, "Root", rot=upper_rot)
    for ox, oy, oz, r in [(112, -32, -26, 13), (108, 22, -56, 12), (96, -38, -58, 10), (110, 34, -30, 11)]:
        g.egg(upper_c + upper_rot @ V((ox, oy, oz)), r, CHOCO_BASE, "Root", 7, 5)

    # Thin, sharp jagged crack seam nestled IN the chocolate face (no bulging sausage!)
    crack_pts = [
        (-136, 560),
        (-96, 578),
        (-74, 598),
        (-28, 616),
        (-6, 634),
        (36, 650),
        (56, 682),
        (98, 706),
        (124, 742),
    ]
    for sy_sign in (-1, 1):
        seam_y = sy_sign * (td * 0.5 + 5.5)
        seam_path = [V((px, seam_y, pz)) for px, pz in crack_pts]
        g.tube(seam_path, [3.2, 4.4, 4.8, 4.5, 4.8, 4.2, 3.8, 3.5, 2.8], CRACK_DARK, "Root", n=5, steps=1)

    # Compact triangular golden digestive biscuit corner caps tucked flush inside corners
    corners = [
        (-1, 1, upper_c, upper_rot),   # top-right (-X)
        (1, 1, upper_c, upper_rot),    # top-left (+X)
        (-1, -1, lower_c, lower_rot),  # bottom-right (-X)
        (1, -1, lower_c, lower_rot),   # bottom-left (+X)
    ]
    for sx, sz, hc, hrot in corners:
        base_x = sx * (tw * 0.5 - 2)
        base_z = sz * (th_half * 0.5 - 2)
        for sy in (-1, 1):
            cp = hc + hrot @ V((base_x, sy * (td * 0.5 + 3), base_z))
            add_triangle_biscuit_corner(g, cp, hrot, sx, sz, sy_sign=sy, size_x=78, size_z=78, thick=17)


def build_neck_and_head(g):
    # Short chunky twisted pastel marshmallow neck seated deeply inside torso & donut head
    add_twisted_rope(
        g,
        [V((-10, 0, 804)), V((-10, -2, 854)), V((-10, -4, 906))],
        [46, 44, 46],
        MARSH_COLORS,
        turns=1.7,
        steps=3,
        n=6,
    )

    # Huge upright open-hole pink-frosted donut head!
    head_c = V((-10, -6, 1068))
    head_tilt = rotation(y=-6)
    head_rot = head_tilt @ rotation(x=90)

    def hp(lx, ly, lz):
        """Local donut space: +X = left, +Y = up, +Z = front (-Y world)."""
        return head_c + head_rot @ V((lx, ly, lz))

    add_donut_head(g, head_c, head_rot, major_r=120, minor_r=70, n=34, m=16)

    # 18 crisp colorful sprinkles scattered cleanly across the pink front frosting
    sprinkle_specs = [
        (-138, 92, (22, 10, 0)),
        (-86, 146, (18, -12, 0)),
        (-36, 160, (14, 18, 0)),
        (54, 152, (22, 6, 0)),
        (118, 118, (-12, 20, 0)),
        (158, 72, (16, -16, 0)),
        (-164, 24, (8, 22, 0)),
        (-160, -34, (18, 14, 0)),
        (-126, -84, (20, -10, 0)),
        (-102, -126, (12, 18, 0)),
        (146, -42, (18, -14, 0)),
        (154, 8, (12, 20, 0)),
        (118, -116, (20, 10, 0)),
        (-4, 112, (20, 8, 0)),
        (-58, 120, (-14, 18, 0)),
        (142, -92, (-12, 18, 0)),
        (-148, -62, (-16, 14, 0)),
        (16, -158, (20, 6, 0)),
    ]
    for i, (lx, ly, d) in enumerate(sprinkle_specs):
        rr = sqrt(lx * lx + ly * ly)
        dr = min(65.0, max(-65.0, rr - 120.0))
        lz = sqrt(max(4.0, 73.0 * 73.0 - dr * dr))
        p = hp(lx, ly, lz + 1.5)
        dv = head_rot @ V(d)
        add_sprinkle_pill(g, p, dv, SPRINKLES[i % len(SPRINKLES)], r=5.6, n=6)

    # Lush, fluffy, low-profile swept whipped-cream hair tuft seated flush on top rim
    hair_base = hp(-18, 182, 4)

    def whip_col(q):
        return tint(WHIP_SHADE, WHIP_HI, smooth(0.28 + 0.65 * q.z))

    # Wide pillowy base puffs hugging the donut frosting curve
    g.egg(hair_base + head_tilt @ V((-38, 0, -4)), (40, 38, 36), whip_col, "Root", 12, 7, rot=head_tilt)
    g.egg(hair_base + head_tilt @ V((38, 0, -8)), (38, 36, 34), whip_col, "Root", 12, 7, rot=head_tilt)
    g.egg(hair_base + head_tilt @ V((0, -8, 12)), (58, 44, 42), whip_col, "Root", 14, 8, rot=head_tilt)
    # Two layered sweeping meringue ridges curling gently to the right (+X)
    g.tube(
        [
            hair_base + head_tilt @ V((-46, -10, 12)),
            hair_base + head_tilt @ V((-20, -14, 38)),
            hair_base + head_tilt @ V((18, -10, 56)),
            hair_base + head_tilt @ V((50, -4, 46)),
        ],
        [24, 30, 22, 7],
        lambda t, a: tint(WHIP_PINK, WHIP_HI, smooth(0.35 + 0.65 * sin(a))),
        "Root",
        n=9,
        steps=2,
    )
    g.tube(
        [
            hair_base + head_tilt @ V((-22, -2, 34)),
            hair_base + head_tilt @ V((-18, -4, 62)),
            hair_base + head_tilt @ V((6, -2, 82)),
            hair_base + head_tilt @ V((36, 0, 82)),
            hair_base + head_tilt @ V((52, 2, 68)),
        ],
        [30, 26, 18, 10, 4],
        lambda t, a: tint(WHIP_PINK, WHIP_HI, smooth(0.4 + 0.6 * sin(a))),
        "Root",
        n=9,
        steps=2,
    )

    # 2 bolder red-and-white striped candy-cane antennae hooking outward
    add_candy_cane(g, hp(-92, 146, -6), head_tilt @ rotation(y=-28, z=172), scale=0.95, r_base=16.0, stripe_period=24)
    add_candy_cane(g, hp(86, 150, -6), head_tilt @ rotation(y=28, z=8), scale=0.95, r_base=16.0, stripe_period=24)

    # Asymmetric goofy eyes tucked naturally into pink frosting (ZERO concentric bleed!)
    add_goofy_eye(
        g,
        hp(-104, 34, 44),
        44,
        "44b2f5",
        "1b5c99",
        head_tilt @ V((-0.14, -0.98, 0.06)),
        -1,
        iris_scale=0.40,
        dark_pupil=0.14,
        sclera_n=20,
        sclera_m=12,
    )
    add_goofy_eye(
        g,
        hp(104, 38, 44),
        46,
        "ffc624",
        "c26814",
        head_tilt @ V((0.14, -0.98, 0.06)),
        1,
        iris_scale=0.35,
        dark_pupil=0.0,
        sclera_n=20,
        sclera_m=12,
    )

    # Wide goofy gap-toothed grin tucked cleanly onto frosting below donut hole
    mouth_c = hp(4, -92, 54)
    g.egg(mouth_c, (98, 28, 48), MOUTH_DARK, "Root", 16, 8, rot=head_tilt)
    g.egg(mouth_c + head_tilt @ V((0, 6, -6)), (84, 20, 36), MOUTH_MID, "Root", 12, 6, rot=head_tilt)

    # 4 crisp bright-white uneven upper teeth (all 4 clearly readable, distinct center gap!)
    teeth_specs = [
        (-52, 24, 15, 20, -7, -25),
        (-19, 24, 22, 25, 3, -27),
        (23, 24, 19, 22, -4, -27),
        (53, 27, 15, 19, 7, -25),
    ]
    for tx, tz, tw_t, th_t, rot_z, ty_f in teeth_specs:
        tp = mouth_c + head_tilt @ V((tx, ty_f, tz))
        g.box(tp, (tw_t, 12, th_t), 3, WHITE, "Root", rot=head_tilt @ rotation(y=rot_z))

    # Glossy pink tongue curling cleanly out & down close to bottom donut rim (NO tooth pierce!)
    tongue_path = [
        mouth_c + head_tilt @ V((14, -10, -14)),
        mouth_c + head_tilt @ V((44, -26, -18)),
        mouth_c + head_tilt @ V((68, -36, -38)),
        mouth_c + head_tilt @ V((72, -30, -72)),
        mouth_c + head_tilt @ V((62, -20, -92)),
    ]

    def tongue_col(_t, a):
        base = tint(TONGUE, TONGUE_LT, smooth(sin(a) * 0.5 + 0.45))
        groove = smooth(1.0 - abs(sin(a) - 0.90) / 0.20) if sin(a) > 0.68 else 0.0
        return tint(base, TONGUE_GROOVE, groove * 0.72)

    g.tube(
        tongue_path,
        [(25, 13), (30, 14), (29, 13), (23, 11), (11, 6)],
        tongue_col,
        "Root",
        n=10,
        steps=3,
        normal=head_tilt @ V((0.74, -0.56, 0.36)),
    )


def build_right_arm_and_crutch(g):
    # Right wafer arm (-X) tucked cleanly into crutch frame
    r_sh = V((-142, -2, 742))
    r_el = V((-224, -4, 622))
    r_hd = V((-196, -14, 488))
    g.tube(
        [r_sh, r_el, r_hd],
        [26, 22, 21],
        lambda t, a: tint(WAFFLE_DK, WAFFLE_CONE, smooth(0.45 + 0.45 * sin(a))),
        "Root",
        n=10,
        steps=3,
    )
    # Compact Oreo elbow neatly seated on outer right arm joint (no awkward rear hang!)
    add_oreo(g, r_el + V((-10, -2, 2)), 30, thickness=18, rot=rotation(y=84, z=8), n=14, cream_col="fffcf2")

    # Rounded waffle hand gripping horizontal crutch bar cleanly
    g.egg(r_hd + V((0, -2, 0)), (25, 24, 26), WAFFLE_CONE, "Root", 10, 7)
    for ox in (-9, 0, 9):
        g.egg(r_hd + V((ox, -19, -2)), (7.5, 10, 11), WAFFLE_DK, "Root", 7, 5)

    # Iconic Twin-Strut Candy-Cane Crutch shifted slightly outward for crisp silhouette!
    g.tube(
        [V((-256, -14, 712)), V((-208, -14, 704)), V((-154, -14, 686))],
        [20, 24, 20],
        lambda t, a: tint(CRUTCH_PAD_DK, CRUTCH_PAD, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=10,
        steps=2,
    )
    # Outer candy-cane strut curving smoothly down to ground stopper at Z=0
    g.tube(
        [
            V((-242, -14, 704)),
            V((-230, -14, 525)),
            V((-204, -14, 365)),
            V((-224, -14, 185)),
            V((-244, -14, 28)),
        ],
        [13.5, 13, 13.5, 13.5, 13.5],
        WHITE,
        "Root",
        n=10,
        steps=4,
        stripe=30,
    )
    # Inner candy-cane strut converging smoothly into main shaft at knee height
    g.tube(
        [
            V((-166, -14, 682)),
            V((-160, -14, 515)),
            V((-200, -14, 365)),
        ],
        [13.5, 13, 12.5],
        WHITE,
        "Root",
        n=10,
        steps=3,
        stripe=30,
    )
    # Horizontal cocoa handgrip between the two struts
    g.tube(
        [V((-230, -14, 488)), V((-160, -14, 488))],
        [12.0, 12.0],
        lambda t, a: tint(CRUTCH_PAD_DK, CRUTCH_PAD, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=8,
    )
    # Chunky dark chocolate/rubber stopper tip planted EXACTLY FLAT at Z=0!
    g.cone(V((-246, -14, 0)), V((-246, -14, 44)), 23, 15.5, CRUTCH_TIP, "Root", n=14, steps=2)
    g.disc(V((-246, -14, 5)), 23, 23, 10, CRUTCH_TIP, "Root", n=14)


def build_left_broken_arm(g):
    # Upper waffle-cone arm angled clearly outward to elbow snap
    l_sh = V((132, 2, 760))
    l_el = V((234, 0, 680))
    add_jagged_waffle_segment(g, l_sh, l_el, 30, 25, n=12, jag_amp=12.0, inner_col=CREAM_FILL, uv_step=24)

    # Clear exposed rosy strawberry-cream core connecting the snap (ZERO floating forearm!)
    g.tube(
        [V((216, 0, 692)), V((242, -2, 660)), V((252, -4, 622))],
        [20, 16.5, 18.5],
        lambda t, a: tint(CREAM_FILL, CREAM_FILL_HI, smooth(0.4 + 0.55 * sin(a))),
        "Root",
        n=10,
        steps=2,
    )
    # Jagged snapped lower waffle forearm hanging slightly outward with dramatic jagged break rim
    f_top = V((248, -4, 636))
    f_bot = V((266, -8, 512))
    add_jagged_waffle_segment(g, f_top, f_bot, 26, 20.5, n=12, jag_amp=24.0, inner_col=WAFFLE_IN, uv_step=24)


def build_right_leg_and_sneaker(g):
    # Right leg (-X): crisp diagonal striped wafer-roll thigh & shin
    r_hip = V((-62, 4, 466))
    r_knee = V((-104, -14, 308))
    r_ank = V((-64, 4, 96))

    g.wafer_stick([r_hip, r_knee], [33, 29], stripe_period=26, n=10, steps=2)
    g.wafer_stick([r_knee, r_ank], [28, 25], stripe_period=24, n=10, steps=2)

    # Iconic fluted Oreo cookie kneecap with bright visible cream filling ring
    add_oreo(g, r_knee + V((-6, -24, 0)), 46, thickness=26, rot=rotation(x=84, z=-22), n=16, cream_col="fffcf2")

    # Shiny Red Gummy Sneaker grounded FLAT at Z=0!
    shoe_c = V((-72, -26, 52))
    sole_rows = []
    for s_r, lz, col in [
        (0.96, 0.0, SNEAKER_SOLE),
        (1.02, 12.0, SNEAKER_SOLE),
        (0.98, 24.0, "d63240"),
    ]:
        row = []
        for a in angles(16):
            front_bias = 1.24 if sin(a) < 0 else 0.86
            lx = 56 * s_r * cos(a)
            ly = 88 * s_r * front_bias * sin(a)
            row.append(g.point(shoe_c + V((lx, ly, lz - 52.0)), col, "Root"))
        sole_rows.append(row)
    g.loft(sole_rows)

    # Plump glossy cherry-red sneaker upper body
    g.egg(
        shoe_c + V((0, -10, -4)),
        (52, 84, 43),
        lambda q: tint(SNEAKER_RED, SNEAKER_HI, smooth((q.z + 0.25) * 0.85 * (0.4 + 0.6 * max(0.0, -q.y)))),
        "Root",
        16,
        10,
        shape=0.86,
    )
    # Puffed glossy rounded toe dome
    g.egg(
        shoe_c + V((0, -64, -11)),
        (48, 46, 36),
        lambda q: tint(SNEAKER_RED, SNEAKER_HI, smooth((q.z + 0.35) * 0.92)),
        "Root",
        14,
        8,
    )
    # Ankle collar & raised tongue hugging wafer shin cleanly
    g.ring(shoe_c + V((8, 24, 36)), 32, 12, SNEAKER_RED, "Root", n=14, m=6)
    g.egg(shoe_c + V((4, -12, 42)), (32, 22, 26), SNEAKER_RED, "Root", 10, 6)
    # Crisp jelly-candy specular highlight curve on toe dome
    g.egg(shoe_c + V((-16, -90, 12)), (14, 7, 8), "ffecee", "Root", 8, 5)
    # Crisp proud white-pink laces across instep
    for ly, lz in [(-30, 36), (-46, 31), (-60, 24)]:
        g.tube([shoe_c + V((-22, ly, lz)), shoe_c + V((22, ly, lz))], [6.0, 6.0], LACE_COL, "Root", n=6)


def build_left_pretzel_pegleg(g):
    # Wider crisp jagged golden waffle-cone thigh stump
    l_hip = V((84, 4, 466))
    l_stump = V((86, 4, 374))
    add_jagged_waffle_segment(g, l_hip, l_stump, 36, 30, n=12, jag_amp=14.0, inner_col=WAFFLE_IN, uv_step=24)

    # Main glossy baked pretzel peg-leg anchored deep inside waffle stump down to Z=0!
    pretzel_main = [
        V((86, 4, 404)),
        V((98, 2, 315)),
        V((124, 0, 198)),
        V((148, -4, 86)),
        V((160, -6, 18)),
    ]
    g.tube(
        pretzel_main,
        [17.5, 16.5, 16, 15.5, 17.5],
        lambda t, a: tint(PRETZEL_DK, PRETZEL_LT, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=10,
        steps=3,
    )
    # Smooth rounded bottom pretzel knob seated FLAT at Z=0
    g.egg(V((160, -6, 16)), (20, 20, 16), PRETZEL, "Root", 10, 6)

    # Forked upper pretzel splint branches fanned slightly wider for crisp Y silhouette!
    g.tube(
        [V((102, 2, 290)), V((74, -4, 332)), V((48, -8, 364))],
        [15.5, 14.5, 13],
        lambda t, a: tint(PRETZEL_DK, PRETZEL_LT, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=8,
        steps=2,
    )
    g.tube(
        [V((108, 2, 288)), V((134, -2, 336)), V((152, -6, 378))],
        [15.5, 14.5, 13],
        lambda t, a: tint(PRETZEL_DK, PRETZEL_LT, smooth(0.45 + 0.5 * sin(a))),
        "Root",
        n=8,
        steps=2,
    )

    # Crisp embedded white coarse salt crystals on pretzel shaft & forks
    salt_pts = [
        (114, -14, 224),
        (134, -14, 164),
        (146, -16, 108),
        (158, -18, 56),
        (68, -16, 336),
        (136, -14, 344),
        (124, 14, 192),
    ]
    for sx_p, sy_p, sz_p in salt_pts:
        g.box(V((sx_p, sy_p, sz_p)), (7.5, 7.5, 7.5), 1.5, WHITE, "Root", rot=rotation(x=24, y=18, z=32))

    # Glossy red licorice ribbon wraps around splice junction
    tie_c = V((105, -2, 282))
    for tz, r_off in [(-11, 25), (0, 26), (11, 25)]:
        g.ring(
            tie_c + V((0, 0, tz)),
            r_off,
            6.5,
            lambda q: tint(LICORICE_DK, LICORICE_HI, smooth(0.35 + 0.5 * q.z)),
            "Root",
            rot=rotation(y=-10),
            n=16,
            m=6,
        )
    # Plump figure-8 licorice bow knot + larger twin bow ears facing front-right!
    knot = tie_c + V((24, -16, 2))
    g.egg(knot, (11, 10, 11), LICORICE_RED, "Root", 8, 5)
    g.ring(
        knot + V((25, -4, 17)),
        24,
        6.2,
        LICORICE_RED,
        "Root",
        rot=rotation(x=74, y=30, z=-18),
        n=14,
        m=6,
    )
    g.ring(
        knot + V((29, -4, -13)),
        22,
        6.2,
        LICORICE_RED,
        "Root",
        rot=rotation(x=74, y=-26, z=-18),
        n=14,
        m=6,
    )
    # Twin curved dangling licorice tails (clear of pretzel leg!)
    g.tube(
        [knot + V((-8, -4, -8)), knot + V((-30, -12, -52)), knot + V((-28, -12, -100))],
        [6.5, 6.0, 4.8],
        LICORICE_RED,
        "Root",
        n=6,
        steps=2,
    )
    g.tube(
        [knot + V((10, -4, -8)), knot + V((38, -12, -50)), knot + V((48, -12, -94))],
        [6.5, 6.0, 4.8],
        LICORICE_RED,
        "Root",
        n=6,
        steps=2,
    )


def build():
    g = CandyShowcase("titanquechan", triangle_budget=18000)

    build_torso(g)
    build_neck_and_head(g)
    build_right_arm_and_crutch(g)
    build_left_broken_arm(g)
    build_right_leg_and_sneaker(g)
    build_left_pretzel_pegleg(g)

    # Report lowest Z of each major contact zone before export
    min_crutch = min(p.z for p in g.pts if p.x < -0.18)
    min_shoe = min(p.z for p in g.pts if -0.14 <= p.x <= 0.02)
    min_peg = min(p.z for p in g.pts if p.x > 0.10)
    print(
        f"[titanquechan] Grounding check (m): crutch_min_z={min_crutch:.4f}, "
        f"shoe_min_z={min_shoe:.4f}, pegleg_min_z={min_peg:.4f}"
    )

    g.export_showcase(target_height=1240, ground=True)


if __name__ == "__main__":
    build()
