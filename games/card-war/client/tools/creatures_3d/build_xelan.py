"""Xe Lăn Kẹo (xelan) — Showcase Static 3D Model v3 (1-star Common, M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/1star/M_size/xelan_x.webp

v3 final polish over v2:
- Removed separate forehead drip blobs that caused inner ink seams; boosted built-in
  continuous wavy scalloped glaze hemline on add_sculpted_frosting_cap (n_u=34) with
  sprinkles seated cleanly on the glaze surface
- Increased Oreo wheel rim smoothness to n_rim=36 (eliminating 12-gon faceting) for
  razor-round fluted Oreo rear wheels
- Lifted right wafer forearm & gingerbread hand +7mm to rest cleanly ON TOP of the
  candy-cane armrest rail with zero clipping
- Curved the goofy open grin corners upward for a happier, warmer expression with
  white icing drool flowing seamlessly over the lower lip

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) pitches front (-Y) DOWN.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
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
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    OREO_DARK,
    OREO_MID,
    CandyShowcase,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)

# ── Palette matched to xelan_x.webp ──────────────────────────────────────────
OREO_HI = "7b4c39"
OREO_DEEP = "2d150e"
OREO_CREAM = "fffaf2"
OREO_CREAM_SH = "eadcce"

PEPPER_RED = "e23644"

LICORICE_DK = "291916"
LICORICE_MID = "452e28"
LICORICE_HI = "60433a"

WAFFLE_HI = "f4c676"
WAFFLE_MID = "dfa450"
WAFFLE_CRUST = "a8682e"
WAFFLE_DARK = "854c22"

GINGER_HI = "eab064"
GINGER_MID = "d28840"
GINGER_EDGE = "a85f27"
GINGER_BLUSH = "e07a7c"
BROW_CREAM = "f6d9a8"

ICING_HI = "fffdf9"
ICING_MID = "f3e9dd"
ICING_SHADE = "ddd0c0"

PINK_FROST_HI = "ffc4d8"
PINK_FROST_MID = "f795b6"
PINK_FROST_DK = "d86e94"

EYE_BLUE = "2ea8f4"
EYE_BLUE_RIM = "145a9e"
EYE_YELLOW = "ffd426"
EYE_YELLOW_RIM = "b67208"
EYE_SCLERA = "fffaf4"

NOSE_PINK = "f2829a"
NOSE_HI = "ffc2d2"

MOUTH_DARK = "4a1a1d"
TONGUE_PINK = "eb6c7c"
TOOTH_RED = "e84658"
TOOTH_YELLOW = "ffd232"

GUMMY_YELLOW = "ffd63a"
GUMMY_YELLOW_HI = "ffef94"
GUMMY_YELLOW_DK = "d99e16"

GUMMY_BLUE = "4cb4f2"
GUMMY_BLUE_HI = "96dafc"
GUMMY_BLUE_DK = "227bb8"

GUMMY_PINK = "f67088"
GUMMY_PINK_HI = "ffb0c4"
GUMMY_PINK_DK = "c7425c"

GUMMY_GREEN = "62ce58"
GUMMY_GREEN_HI = "a6ee9a"
GUMMY_GREEN_DK = "349430"

BOOT_PEACH = "f8b48c"
BOOT_YELLOW_SOLE = "c88612"
BOOT_PINK_SOLE = "b63652"


# ── Custom Showcase Builders ─────────────────────────────────────────────────
def add_detailed_oreo_wheel(g, center, radius, thickness, side_sign):
    """High-craft fluted Oreo cookie rear wheel with bold cream layer and crisp embossed face."""
    center = V(center)
    s = side_sign
    wheel_rot = rotation(y=90)  # local +Z -> +X, local XY lies in YZ plane

    # 1. Main fluted Oreo cookie sandwich (outer wafer + thick white cream + inner wafer)
    n_rim = 36
    half_t = thickness * 0.5
    profile = [
        (0.935, -half_t, OREO_DARK, True, 0.0),
        (1.00, -half_t * 0.72, OREO_MID, True, 0.016),
        (1.00, -half_t * 0.38, OREO_DARK, True, 0.016),
        (0.938, -half_t * 0.30, OREO_CREAM_SH, False, 0.0),
        (0.968, 0.0, OREO_CREAM, False, 0.0),
        (0.938, half_t * 0.30, OREO_CREAM_SH, False, 0.0),
        (1.00, half_t * 0.38, OREO_DARK, True, 0.016),
        (1.00, half_t * 0.72, OREO_MID, True, 0.016),
        (0.935, half_t, OREO_DARK, True, 0.0),
    ]
    r_base = radius / 1.016
    rows = []
    for s_r, lz, col, fluted, amp in profile:
        row = []
        for a in angles(n_rim):
            sc = (1.0 + amp * cos(18 * a)) if fluted else 1.0
            q = V((r_base * s_r * sc * cos(a), r_base * s_r * sc * sin(a), lz))
            row.append(g.point(center + wheel_rot @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # 2. High-contrast embossed Oreo outer face details
    out_x = center.x + s * (half_t + 1.2)
    # Recessed dark face ring to make raised cookie motifs pop
    g.disc((out_x - s * 0.5, center.y, center.z), radius * 0.80, radius * 0.80, 3.0, OREO_DEEP, "Root", rot=wheel_rot, n=24)
    # Outer raised fluted rim ring
    g.ring((out_x + s * 1.2, center.y, center.z), radius * 0.80, 5.2, OREO_HI, "Root", rot=wheel_rot, n=24, m=4)
    # Inner raised circle
    g.ring((out_x + s * 1.2, center.y, center.z), radius * 0.48, 4.4, OREO_HI, "Root", rot=wheel_rot, n=16, m=4)
    # Central Oreo emblem oval + horizontal bar + dark border ring
    g.disc((out_x + s * 2.2, center.y, center.z), radius * 0.21, radius * 0.34, 6.5, OREO_HI, "Root", rot=wheel_rot, n=12)
    g.ring((out_x + s * 4.5, center.y, center.z), radius * 0.14, 3.4, OREO_DEEP, "Root", rot=wheel_rot, n=10, m=4)
    g.box((out_x + s * 4.5, center.y, center.z), (4.5, radius * 0.40, 11.0), 2.0, OREO_MID, "Root")
    # 8 radial Oreo clover/petal reliefs between inner & outer rings
    for a in angles(8):
        dy = radius * 0.64 * cos(a)
        dz = radius * 0.64 * sin(a)
        g.egg((out_x + s * 2.4, center.y + dy, center.z + dz), (4.2, 10.5, 10.5), OREO_HI, "Root", 6, 4)

    # Inner hub boss where axle enters
    in_x = center.x - s * (half_t + 2.0)
    g.disc((in_x, center.y, center.z), 28.0, 28.0, 8.0, OREO_MID, "Root", rot=wheel_rot, n=10)


def add_peppermint_caster(g, center, radius, thickness):
    """Razor-sharp UV-mapped red-and-white peppermint pinwheel swirl front caster grounded at center.z - radius."""
    center = V(center)
    wheel_rot = rotation(y=90)
    n = 20
    half_t = thickness * 0.5

    # UV band v=0.91 has 8 razor-sharp red/white stripes across u in [0, 1].
    # Mapping u = angle/tau + swirl*r produces a clean 8-arm curved peppermint pinwheel!
    rings = [
        (0.14, -half_t, 0.00),
        (0.55, -half_t, 0.12),
        (0.88, -half_t * 0.94, 0.24),
        (1.00, -half_t * 0.55, 0.30),
        (1.00, half_t * 0.55, 0.30),
        (0.88, half_t * 0.94, 0.24),
        (0.55, half_t, 0.12),
        (0.14, half_t, 0.00),
    ]
    rows = []
    for s_r, lz, twist in rings:
        row = []
        for k in range(n + 1):
            u_frac = k / n
            a = u_frac * tau
            q = V((radius * s_r * cos(a), radius * s_r * sin(a), lz))
            col = "f4eae2" if abs(lz) < half_t * 0.65 else WHITE
            # Mirror twist on opposite face so pinwheel curls consistently on both sides
            u_uv = u_frac + (twist if lz >= 0 else -twist)
            row.append(g.point(center + wheel_rot @ q, col, "Root", (u_uv, 0.91)))
        rows.append(row)

    for j in range(len(rows) - 1):
        ra, rb = rows[j], rows[j + 1]
        for k in range(n):
            g.faces.append((ra[k], ra[k + 1], rb[k + 1], rb[k]))

    # Center hub caps covering polar singularity cleanly
    for sx in (-1, 1):
        g.egg(center + V((sx * (half_t + 1.0), 0, 0)), (4.5, 10.0, 10.0), WAFFLE_CRUST, "Root", 8, 5)


def add_hollow_wafer_armrest(g, p_back, p_front, radius=21.5, n=10):
    """Striped hollow rolled pirouette wafer armrest with open dark-cocoa bore at front end."""
    p_back, p_front = V(p_back), V(p_front)
    g.wafer_stick([p_back, p_front], [radius, radius], stripe_period=28, n=n, steps=1)
    fwd = (p_front - p_back).normalized()
    mat, _, _, _ = basis_from_forward(fwd)
    g.ring(p_front + fwd * 1.2, radius * 0.78, radius * 0.22, WAFFLE_MID, "Root", rot=mat, n=n, m=4)
    g.disc(p_front + fwd * 0.8, radius * 0.66, radius * 0.66, 4.5, CHOCO_DARK, "Root", rot=mat, n=n)


def add_waffle_slab(g, center, size, rot=None, step=22.0):
    """Single-mesh golden diamond-waffle cookie slab (clean bevels + waffle pattern, low-poly)."""
    center = V(center)
    sx, sy, sz = size
    if sz <= sy and sz <= sx:
        # Horizontal slab (seat / footrest)
        g.box(
            center,
            (sx, sy, sz),
            5.0,
            WAFFLE_HI,
            "Root",
            rot=rot,
            uv=lambda q: pastry(q.x, q.y, step, holes=False) if abs(q.z) > sz * 0.28 else (0.5, 0.07),
        )
    else:
        # Vertical slab (backrest / lap blanket)
        g.box(
            center,
            (sx, sy, sz),
            5.0,
            WAFFLE_HI,
            "Root",
            rot=rot,
            uv=lambda q: pastry(q.x, q.z, step, holes=False) if abs(q.y) > sy * 0.28 else (0.5, 0.07),
        )


def add_ribbed_gummy_leg(g, path, r_base, col_top, col_top_hi, col_top_dk, col_bot, col_bot_hi, col_bot_dk):
    """Chewy ribbed two-tone gummy-worm leg with distinct rings and clean color split at knee."""
    pts = spline([V(p) for p in path], 3)
    n_pts = len(pts)
    n_ring = 9
    rows = []
    axis = None
    for i, p in enumerate(pts):
        t = i / max(1, n_pts - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(n_pts - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)

        rib = 1.0 + 0.105 * sin(t * pi * 20.0)
        taper = 1.0 - 0.12 * t
        r = r_base * taper * rib

        is_top = t < 0.46
        c_mid = col_top if is_top else col_bot
        c_hi = col_top_hi if is_top else col_bot_hi
        c_dk = col_top_dk if is_top else col_bot_dk

        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            off = (ca * axis + sa * other) * r
            nrm = off.normalized()
            lit = smooth(0.42 + 0.42 * max(0.0, nrm.z) + 0.26 * max(0.0, -nrm.y))
            col = tint(c_dk, c_hi, lit)
            col = tint(col, c_mid, 0.34)
            row.append(g.point(p + off, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_iced_candy_boot(g, ankle_c, boot_col, boot_hi, boot_sole, band1_col, band2_col, side_sign):
    """Plump glossy frosted candy boot resting flush on the tilted footrest plate."""
    ac = V(ankle_c)
    s = side_sign
    foot_rot = rotation(x=10, z=s * -6)
    boot_center = ac + V((s * 2.0, -25.0, -39.0))

    # Grounded sole pad sitting flush on footrest top
    g.egg(
        boot_center + foot_rot @ V((0.0, 2.0, -14.5)),
        (31.5, 48.0, 11.5),
        boot_sole,
        "Root",
        11,
        6,
        rot=foot_rot,
        shape=0.80,
    )
    # Main chubby glossy candy boot upper
    g.egg(
        boot_center,
        (31.0, 47.0, 26.5),
        lambda q: tint(boot_sole, boot_hi, smooth(0.42 + 0.48 * q.z + 0.22 * (-q.y))),
        "Root",
        13,
        8,
        rot=foot_rot,
        shape=0.82,
    )
    # Glossy sugar highlight bead on toe dome
    g.egg(
        boot_center + foot_rot @ V((-s * 7.0, -27.0, 17.0)),
        (8.0, 9.5, 5.2),
        boot_hi,
        "Root",
        6,
        4,
        rot=foot_rot,
    )

    # Layered ankle shaft & candy collar ring
    g.tube([ac + V((0, 0, -28)), ac + V((0, 0, 24))], [26.5, 27.5], band2_col, "Root", n=10)
    g.ring(ac + V((0, 0, -10)), 26.8, 7.0, band1_col, "Root", n=12, m=4)

    # Dripping white icing around lower ankle onto boot instep
    g.ring(ac + V((0, -2, -22)), 27.5, 7.2, ICING_HI, "Root", n=12, m=4)
    for k, ang in enumerate([-2.5, -1.9, -1.2, -0.5]):
        dx = 27.0 * cos(ang)
        dy = 27.0 * sin(ang) - 2.0
        drop_len = 15.0 + (k % 2) * 8.0
        g.egg(ac + V((dx * 0.92, dy, -24.0 - drop_len * 0.45)), (7.2, 7.2, drop_len * 0.65), ICING_HI, "Root", 6, 4)

    # Thick scalloped white frosting top cuff + sprinkles
    g.ring(ac + V((0, 0, 22)), 27.5, 10.5, ICING_HI, "Root", n=12, m=5)
    for a in angles(6):
        g.egg(ac + V((28.5 * cos(a), 28.5 * sin(a), 12.0)), (7.5, 7.5, 11.0), ICING_HI, "Root", 6, 4)
    for k, (sx, sy, sz) in enumerate([(-16, -24, 24), (10, -28, 21), (22, -16, 25)]):
        add_sprinkle_pill(
            g,
            ac + V((s * sx, sy, sz)),
            (8.0, 2.0, 5.0),
            SPRINKLES[(k + (0 if s < 0 else 2)) % len(SPRINKLES)],
            r=3.0,
            n=4,
        )


def add_sculpted_frosting_cap(g, head_c, hx, hy, hz):
    """Single smooth, glossy melting two-tone frosting glaze cap hugging the gingerbread head tightly!
    White on -X/center, pastel strawberry pink on +X, with seamless wavy scalloped drip hemline.
    """
    n_u = 34
    n_v = 8
    p_exp = 2.0 / 0.72
    rows = []

    def drip_edge_z(ang):
        """Normalized z latitude where the glossy frosting glaze stops around the head.
        ang = -pi/2 is front (-Y), +pi/2 is back (+Y), 0 is +X, pi is -X.
        """
        wave = (
            0.135 * sin(5.0 * ang + 0.55)
            + 0.080 * cos(7.0 * ang - 0.35)
            + 0.045 * sin(3.0 * ang + 1.1)
        )
        # Arch neatly above the eyes in front, dip smoothly down over temples & back
        front_lift = 0.14 * (max(0.0, -sin(ang)) ** 1.4)
        # Extra iconic center-forehead white icing drip lobe right between the eyebrows!
        da = atan2_wrap(ang + pi * 0.5)
        center_drip = -0.15 * (2.718281828 ** (-((da / 0.19) ** 2)))
        return 0.24 + front_lift + wave + center_drip

    def atan2_wrap(a):
        while a > pi:
            a -= tau
        while a < -pi:
            a += tau
        return a

    for iv in range(n_v + 1):
        row = []
        for iu in range(n_u):
            ang = tau * iu / n_u
            ca, sa = cos(ang), sin(ang)
            z_bot = drip_edge_z(ang)

            if iv == n_v:
                # Tuck bottom lip cleanly inward into the cookie surface for a crisp glossy rolled edge
                nz = z_bot + 0.03
                thick_out = 0.0
                crown_lift = 0.0
            else:
                t_lat = iv / (n_v - 1)
                nz = 0.985 * (1.0 - t_lat) + z_bot * t_lat
                edge_bead = 5.5 * sin(pi * max(0.0, (t_lat - 0.62) / 0.38)) if t_lat > 0.62 else 0.0
                thick_out = 10.5 + 4.5 * (1.0 - t_lat) + edge_bead
                crown_lift = (20.0 + 7.5 * sin(2.0 * ang + 0.5)) * ((1.0 - t_lat) ** 1.25)

            rem = max(0.0005, 1.0 - abs(nz) ** p_exp)
            r_xy = rem ** (1.0 / p_exp)
            nx = r_xy * ca
            ny = r_xy * sa

            px = head_c.x + nx * (hx + thick_out)
            py = head_c.y + ny * (hy + thick_out)
            pz = head_c.z + nz * (hz + thick_out * 0.85) + crown_lift

            # Crisp organic split between creamy white (-X/center) and pastel strawberry pink (+X)!
            split_x = 24.0 + 16.0 * sin(py * 0.035 + 0.5)
            pink_blend = smooth((px - (split_x - 8.0)) / 16.0)
            lit = smooth(0.45 + 0.40 * nz + 0.20 * (-ny))
            c_white = tint(ICING_SHADE, ICING_HI, lit)
            c_pink = tint(PINK_FROST_DK, PINK_FROST_HI, lit)
            col = tint(c_white, c_pink, pink_blend)
            row.append(g.point((px, py, pz), col, "Root"))
        rows.append(row)

    # Loft rings and cap the top pole cleanly
    for j in range(len(rows) - 1):
        ra, rb = rows[j], rows[j + 1]
        for i in range(n_u):
            g.faces.append((ra[i - 1], ra[i], rb[i], rb[i - 1]))
    top_pole = g.point((head_c.x, head_c.y, head_c.z + hz + 30.0), ICING_HI, "Root")
    for i in range(n_u):
        g.faces.append((top_pole, rows[0][i], rows[0][i - 1]))


def add_gingerbread_head(g):
    """Sculpted rounded-rectangle gingerbread cookie head with smooth two-tone glaze, goofy eyes & drool."""
    head_c = V((0.0, 6.0, 616.0))
    hx, hy, hz = 108.0, 72.0, 96.0

    # Short snug gingerbread neck bridging torso icing collar
    g.tube(
        [(0.0, 10.0, 494.0), (0.0, 8.0, 542.0)],
        [(46.0, 38.0), (42.0, 36.0)],
        GINGER_MID,
        "Root",
        n=10,
    )

    # Clean smooth baked gingerbread cookie head (NO dark pinhole spots on face!)
    def head_col(q):
        rim = 1.0 - smooth(max(0.0, -q.y) * 1.15)
        col = tint(GINGER_HI, GINGER_EDGE, 0.18 + 0.54 * rim)
        col = tint(col, GINGER_HI, 0.15 * smooth(q.z * 0.7 + 0.3))
        # Soft rosy blush on cheeks
        cheek = smooth(1.0 - ((abs(q.x) - 0.58) / 0.26) ** 2 - ((q.z + 0.20) / 0.24) ** 2) * max(0.0, -q.y)
        col = tint(col, GINGER_BLUSH, 0.36 * cheek)
        return col

    g.egg(
        head_c,
        (hx, hy, hz),
        head_col,
        "Root",
        n=22,
        m=14,
        shape=0.72,
    )

    def head_front(x, z, push=0.0):
        nx = max(-0.90, min(0.90, (x - head_c.x) / hx))
        nz = max(-0.90, min(0.90, (z - head_c.z) / hz))
        p_exp = 2.0 / 0.72
        rem = max(0.04, 1.0 - abs(nx) ** p_exp - abs(nz) ** p_exp)
        ny = -(rem ** (1.0 / p_exp))
        p = V((head_c.x + nx * hx, head_c.y + ny * hy, head_c.z + nz * hz))
        n = V((nx / hx, ny / hy, nz / hz)).normalized()
        return p + n * push, n

    # ── Smooth Melting Two-Tone Frosting Cap (zero intersecting seam blobs!) ──
    add_sculpted_frosting_cap(g, head_c, hx, hy, hz)

    # Colorful 3D sprinkles seated cleanly on top of the smooth frosting glaze + 2 cheek sprinkles!
    hair_sprinkles = [
        ((-78, -50, 706), (10, 4, 12), SPRINKLES[0]),
        ((-50, -54, 724), (14, 4, 6), SPRINKLES[1]),
        ((-20, -48, 738), (14, 6, 8), SPRINKLES[3]),
        ((4, -54, 728), (10, 4, 14), SPRINKLES[2]),
        ((38, -54, 724), (14, 4, 8), SPRINKLES[2]),
        ((72, -46, 714), (10, 6, 12), SPRINKLES[3]),
        ((94, -18, 700), (5, 12, 8), SPRINKLES[1]),
        ((-44, 66, 720), (14, 6, 8), SPRINKLES[0]),
        ((26, 68, 722), (14, 6, 8), SPRINKLES[3]),
        # Cute little cheek sprinkles matching xelan_x.webp
        ((-76, -63, 568), (8, 2, 12), SPRINKLES[2]),
        ((80, -61, 572), (6, 2, 10), SPRINKLES[1]),
    ]
    for pos, dvec, scol in hair_sprinkles:
        add_sprinkle_pill(g, pos, dvec, scol, r=4.4, n=5)

    # ── Mini Candy-Cane Ears poking out both sides of head ──
    for s in (-1, 1):
        ear_pts = [
            (s * 98.0, 4.0, 616.0),
            (s * 126.0, -2.0, 634.0),
            (s * 146.0, -4.0, 620.0),
            (s * 146.0, -4.0, 596.0),
            (s * 136.0, -4.0, 584.0),
        ]
        g.tube(ear_pts, [10.5, 11.0, 10.5, 10.0, 8.0], WHITE, "Root", n=8, steps=2, stripe=20)
        g.egg(ear_pts[-1], 8.0, PEPPER_RED, "Root", 6, 4)

    # ── Goofy Asymmetric Bulging Eyes (MANDATORY add_goofy_eye, seated cleanly!) ──
    # Right eye (-X, viewer's left): sky-blue iris looking slightly outward-left
    r_eye_p, _ = head_front(-46.0, 626.0, push=-12.5)
    add_goofy_eye(
        g,
        r_eye_p,
        r=26.5,
        iris_col=EYE_BLUE,
        iris_rim=EYE_BLUE_RIM,
        look_dir=V((-0.24, -0.96, 0.04)).normalized(),
        side_sign=-1,
        iris_scale=0.39,
        dark_pupil=0.14,
        sclera_col=EYE_SCLERA,
        sclera_n=18,
        sclera_m=10,
    )
    # Left eye (+X, viewer's right): slightly bigger sunny-yellow iris looking slightly outward-right
    l_eye_p, _ = head_front(48.0, 630.0, push=-12.5)
    add_goofy_eye(
        g,
        l_eye_p,
        r=29.5,
        iris_col=EYE_YELLOW,
        iris_rim=EYE_YELLOW_RIM,
        look_dir=V((0.26, -0.96, 0.04)).normalized(),
        side_sign=1,
        iris_scale=0.38,
        dark_pupil=0.14,
        sclera_col=EYE_SCLERA,
        sclera_n=18,
        sclera_m=10,
    )

    # Playful arched cream-biscuit eyebrows seated cleanly above each eye
    for s, ex, ez in [(-1, -48.0, 666.0), (1, 48.0, 672.0)]:
        bpts = [
            head_front(ex - s * 17.0, ez - 4.0, push=4.5)[0],
            head_front(ex, ez + 5.5, push=5.5)[0],
            head_front(ex + s * 18.0, ez - 5.0, push=4.0)[0],
        ]
        g.tube(bpts, [5.0, 6.4, 4.6], BROW_CREAM, "Root", n=6, steps=2)

    # ── Pink Gumdrop Nose ──
    nose_p, _ = head_front(0.0, 598.0, push=5.5)
    g.egg(
        nose_p,
        (13.5, 13.5, 16.5),
        lambda q: tint(NOSE_PINK, NOSE_HI, smooth(0.45 + 0.45 * q.z - 0.25 * q.y)),
        "Root",
        9,
        6,
    )
    g.drop(nose_p + V((-3.5, -10.5, 5.5)), 3.2, "ffffff", "Root")

    # ── Big Goofy Open Grin, 4 Mismatched Candy Teeth & Glossy White Drool ──
    mouth_p, _ = head_front(0.0, 558.0, push=-2.5)
    # Recessed dark mouth interior seated flush into lower face
    g.egg(mouth_p, (56.0, 12.0, 26.0), MOUTH_DARK, "Root", 14, 7, shape=0.80)
    # Cheerful upturned-corner warm toasted lip rim framing the goofy grin
    lip_pts = []
    for k in range(15):
        a = -pi * 0.94 + (k / 14.0) * (pi * 1.88)
        ca, sa = cos(a), sin(a)
        lx = 56.0 * ca
        # Upturn the mouth corners slightly (+7mm) and curve the upper lip slightly flatter
        corner_lift = 7.5 * (ca * ca)
        lz = 556.0 + (22.0 if sa > 0 else 27.0) * sa + corner_lift
        lp, _ = head_front(lx, lz, push=2.8)
        lip_pts.append(lp)
    g.tube(lip_pts, 4.0, GINGER_EDGE, "Root", n=5)

    # Happy pink tongue nestled inside lower mouth
    g.egg(mouth_p + V((0.0, -7.5, -13.0)), (30.0, 9.0, 11.0), TONGUE_PINK, "Root", 9, 5)

    # 4 Mismatched Candy Teeth along upper mouth (-X to +X: red, white, yellow, white!)
    for tx, tz_off, tcol in [
        (-28.0, 14.5, TOOTH_RED),
        (-9.0, 14.5, WHITE),
        (11.0, 14.5, TOOTH_YELLOW),
        (30.0, 14.5, WHITE),
    ]:
        tp, _ = head_front(tx, 558.0 + tz_off, push=5.5)
        g.box(tp, (14.5, 7.5, 13.5), 2.2, tcol, "Root")

    # Glossy white icing drool spilling organically from over lower lip down the chin!
    d_start, _ = head_front(-16.0, 546.0, push=7.0)
    d_mid, _ = head_front(-14.0, 526.0, push=8.5)
    d_low = V((-14.0, d_mid.y - 1.5, 504.0))
    g.tube([d_start, d_mid, d_low], [11.0, 7.8, 6.2], ICING_HI, "Root", n=7, steps=2)
    g.egg(d_low + V((0.0, 0.0, -4.0)), (8.8, 7.5, 10.8), ICING_HI, "Root", 7, 5)
    g.egg(d_start + V((13.0, -1.5, -2.5)), (8.5, 6.5, 7.2), ICING_HI, "Root", 6, 4)


def build_wheelchair(g):
    """Build the Oreo rear wheels, peppermint front casters, candy-cane frame, licorice & waffle chair."""
    # ── 1. Two Huge Fluted Oreo Rear Wheels (Grounded cleanly at Z=0!) ───────
    rear_y = 54.0
    rear_r = 166.0
    for s in (-1, 1):
        add_detailed_oreo_wheel(g, (s * 186.0, rear_y, rear_r), radius=rear_r, thickness=54.0, side_sign=s)

    # Rear axle connecting the two Oreo wheels + mounting struts into side frame
    g.tube([(-176.0, rear_y, rear_r), (176.0, rear_y, rear_r)], 13.0, WAFFLE_DARK, "Root", n=9)
    for s in (-1, 1):
        g.tube([(s * 128.0, rear_y, rear_r), (s * 128.0, rear_y, 232.0)], 10.0, WAFFLE_CRUST, "Root", n=6)
        g.tube([(s * 128.0, rear_y, rear_r), (s * 128.0, 96.0, 134.0)], 9.5, WAFFLE_CRUST, "Root", n=6)

    # ── 2. Two Razor-Sharp Peppermint Front Casters + Biscuit Forks (Z=0!) ───
    front_y = -138.0
    caster_r = 48.0
    for s in (-1, 1):
        fx = s * 128.0
        add_peppermint_caster(g, (fx, front_y, caster_r), radius=caster_r, thickness=24.0)
        # Biscuit U-fork straddling wheel hub cleanly up to front post stem
        for ox in (-16.5, 16.5):
            g.tube(
                [(fx + ox, front_y, caster_r), (fx + ox, front_y, 94.0), (fx + ox * 0.45, front_y, 112.0)],
                [7.0, 7.2, 7.5],
                WAFFLE_MID,
                "Root",
                n=5,
            )
        g.box((fx, front_y, 108.0), (42.0, 26.0, 18.0), 4.0, WAFFLE_CRUST, "Root")
        g.tube([(fx, front_y, 112.0), (fx, front_y, 136.0)], [16.5, 15.5], WAFFLE_MID, "Root", n=8)

    # ── 3. Red-and-White Candy-Cane Tubular Frame + Licorice Push Handles ────
    for s in (-1, 1):
        fx = s * 128.0
        post_pts = [
            (fx, 96.0, 132.0),
            (fx, 108.0, 236.0),
            (fx, 126.0, 382.0),
            (fx, 144.0, 502.0),
            (fx, 164.0, 536.0),
            (fx, 188.0, 540.0),
        ]
        g.tube(post_pts, 13.5, WHITE, "Root", n=8, steps=2, stripe=28)

        # Dark twisted licorice push-handle grip (2 thick intertwined strands -> bold & low-poly!)
        add_twisted_rope(
            g,
            [(fx, 180.0, 540.0), (fx, 210.0, 538.0), (fx, 238.0, 528.0)],
            [18.5, 19.5, 18.0],
            [LICORICE_DK, LICORICE_HI],
            turns=2.2,
            steps=2,
            n=5,
            shade_col=LICORICE_DK,
        )
        g.egg((fx, 240.0, 527.0), (14.5, 11.0, 14.5), LICORICE_MID, "Root", 7, 4)

        # Lower side frame candy-cane bar
        g.tube([(fx, 96.0, 132.0), (fx, front_y, 126.0)], 12.0, WHITE, "Root", n=7, stripe=26)

        # Under-seat side biscuit rail
        g.tube([(fx, 108.0, 230.0), (fx, front_y, 230.0)], 11.5, WAFFLE_CRUST, "Root", n=7)

        if s < 0:
            # Right side (-X): continuous candy-cane armrest curving smoothly down into front vertical post
            arm_frame = [
                (fx, 124.0, 376.0),
                (fx, 10.0, 360.0),
                (fx, -118.0, 344.0),
                (fx, front_y, 326.0),
                (fx, front_y, 126.0),
            ]
            g.tube(arm_frame, 13.0, WHITE, "Root", n=8, steps=2, stripe=28)
        else:
            # Left side (+X): front vertical candy-cane post rising cleanly into hollow wafer-roll armrest!
            g.tube([(fx, front_y, 126.0), (fx, front_y, 348.0)], 13.0, WHITE, "Root", n=8, stripe=28)
            add_hollow_wafer_armrest(g, (fx, 126.0, 380.0), (fx, -158.0, 358.0), radius=22.0, n=10)

        # ── Twisted Licorice Footrest Hanger Straps + Golden Biscuit Footrests ─
        # Terminates cleanly along the outer edge of the biscuit footrest plate (never pokes below!)
        strap_pts = [
            (fx, front_y - 2.0, 228.0),
            (fx + s * 2.0, -172.0, 160.0),
            (fx - s * 4.0, -204.0, 96.0),
            (fx - s * 10.0, -226.0, 74.0),
            (fx - s * 16.0, -244.0, 71.0),
        ]
        add_twisted_rope(
            g,
            strap_pts,
            [15.0, 14.5, 14.0, 13.5, 12.5],
            [LICORICE_DK, LICORICE_HI],
            turns=3.0,
            steps=2,
            n=5,
            shade_col=LICORICE_DK,
        )
        # Golden biscuit footrest plate (tilted +10 deg, bottom ~58mm above Z=0)
        add_waffle_slab(g, (s * 62.0, -218.0, 74.0), (104.0, 94.0, 16.0), rot=rotation(x=10), step=20.0)

    # Under-seat cross-bars
    g.tube([(-128.0, 96.0, 132.0), (128.0, 96.0, 132.0)], 11.0, WHITE, "Root", n=7, stripe=28)
    g.tube([(-128.0, -24.0, 224.0), (128.0, -24.0, 224.0)], 10.0, WAFFLE_DARK, "Root", n=6)

    # ── 4. Golden Diamond-Waffle Seat & Tilted Backrest ──────────────────────
    add_waffle_slab(g, (0.0, -8.0, 240.0), (246.0, 246.0, 24.0), rot=None, step=22.0)
    add_waffle_slab(g, (0.0, 120.0, 392.0), (244.0, 26.0, 276.0), rot=rotation(x=-10), step=22.0)


def build_character(g):
    """Build the chocolate-bar torso, waffle lap blanket, frosted gingerbread head, wafer arms & gummy legs."""
    # ── 1. Chunky Chocolate-Bar Torso Seated Snugly on Waffle Seat ───────────
    torso_rot = rotation(x=-4)
    torso_c = V((0.0, 24.0, 376.0))
    g.box(torso_c, (186.0, 116.0, 250.0), 12.0, CHOCO_BASE, "Root", rot=torso_rot)

    # 2x2 Deeply Beveled Milk-Chocolate Tablets on front (-Y) face!
    for sx in (-44.0, 44.0):
        for sz_loc in (66.0, -16.0):
            tab_c = torso_c + torso_rot @ V((sx, -56.0, sz_loc))
            add_chocolate_tablet(
                g,
                tab_c,
                torso_rot,
                sy=76.0,
                sz=72.0,
                depth=17.0,
                normal_axis="y",
                normal_sign=-1,
                trench_col=CHOCO_TRENCH,
                base_col=CHOCO_BASE,
                mid_col=CHOCO_MID,
                top_col=CHOCO_TOP,
            )

    # Subtle beveled chocolate tablets on back (+Y)
    for sx in (-44.0, 44.0):
        for sz_loc in (62.0, -20.0):
            tab_b = torso_c + torso_rot @ V((sx, 56.0, sz_loc))
            add_chocolate_tablet(
                g,
                tab_b,
                torso_rot,
                sy=74.0,
                sz=68.0,
                depth=9.0,
                normal_axis="y",
                normal_sign=1,
            )

    # Cute chipped golden biscuit/wafer corner baked flush into upper-left (+X) chest corner!
    corner_p = torso_c + torso_rot @ V((72.0, -48.0, 108.0))
    g.box(
        corner_p,
        (36.0, 24.0, 34.0),
        5.0,
        WAFFLE_HI,
        "Root",
        rot=torso_rot @ rotation(y=12, z=-10),
        uv=lambda q: pastry(q.x, q.z, 18.0, holes=False),
    )

    # Tiny sprinkles on lower-right side (-X) of chocolate torso
    add_sprinkle_pill(g, (-94.0, -16.0, 294.0), (3.0, 4.0, 12.0), SPRINKLES[1], r=3.4, n=4)
    add_sprinkle_pill(g, (-94.0, 8.0, 276.0), (3.0, 8.0, 8.0), SPRINKLES[4], r=3.4, n=4)

    # Glossy white icing collar around top of chocolate torso + organic drips
    collar_c = torso_c + torso_rot @ V((0.0, -4.0, 124.0))
    g.ring(collar_c, 58.0, 13.0, ICING_HI, "Root", rot=torso_rot, n=14, m=5)
    for dx, dy, dz, r_d in [(-32, -58, 116, 10), (4, -60, 114, 11.5), (36, -56, 118, 9), (-88, -6, 106, 10)]:
        g.egg(torso_c + torso_rot @ V((dx, dy, dz)), (r_d, r_d * 0.78, r_d * 1.35), ICING_HI, "Root", 7, 4)

    # ── 2. Golden Waffle-Cookie Lap Blanket + Wavy White Icing Trim & Hem ────
    lap_c = V((0.0, -44.0, 314.0))
    lap_rot = rotation(x=-12)
    add_waffle_slab(g, lap_c, (192.0, 24.0, 116.0), rot=lap_rot, step=20.0)
    # Organic wavy white icing top border & scalloped bottom hem
    g.tube(
        [(-92.0, -47.0, 366.0), (-42.0, -52.0, 374.0), (8.0, -53.0, 365.0), (52.0, -51.0, 373.0), (92.0, -47.0, 365.0)],
        [7.0, 9.0, 8.0, 9.0, 7.0],
        ICING_HI,
        "Root",
        n=6,
        steps=2,
    )
    g.tube(
        [(-94.0, -62.0, 260.0), (-36.0, -70.0, 255.0), (0.0, -71.0, 258.0), (36.0, -70.0, 255.0), (94.0, -62.0, 260.0)],
        [10.0, 12.5, 11.5, 12.5, 10.0],
        ICING_HI,
        "Root",
        n=7,
        steps=2,
    )

    # ── 3. Frosted Gingerbread Head ──────────────────────────────────────────
    add_gingerbread_head(g)

    # ── 4. Striped Wafer-Roll Arms & Gingerbread Hands ───────────────────────
    # Right Arm (-X): white icing shoulder drip + bent wafer arm resting on right armrest + gripping hand!
    g.egg((-96.0, -4.0, 456.0), (14.0, 18.0, 22.0), ICING_HI, "Root", 7, 5)
    g.egg((-98.0, -14.0, 434.0), (9.5, 11.0, 16.0), ICING_HI, "Root", 6, 4)

    r_upper = [(-88.0, 14.0, 456.0), (-124.0, -4.0, 416.0), (-136.0, -24.0, 384.0)]
    g.wafer_stick(r_upper, [21.0, 20.5, 20.0], stripe_period=26, n=9, steps=2)
    g.egg((-136.0, -24.0, 384.0), 19.5, WAFFLE_MID, "Root", 8, 5)
    r_fore = [(-136.0, -24.0, 384.0), (-132.0, -66.0, 376.0), (-126.0, -104.0, 370.0)]
    g.wafer_stick(r_fore, [20.5, 20.0, 19.0], stripe_period=26, n=9, steps=2)

    # Plump gingerbread right hand resting cleanly ON TOP of & curving over the candy-cane armrest
    r_palm = V((-124.0, -124.0, 368.0))
    g.egg(r_palm, (25.0, 28.0, 16.0), GINGER_MID, "Root", 10, 6, rot=rotation(x=20))
    for fx_off, fy_off, fz_off in [(-14, -24, -15), (-4, -28, -17), (7, -27, -16), (17, -22, -13)]:
        g.tube(
            [r_palm + V((fx_off, -10.0, 0.0)), r_palm + V((fx_off, fy_off, fz_off))],
            [7.5, 6.2],
            GINGER_HI,
            "Root",
            n=5,
        )
    g.tube([r_palm + V((18.0, -2.0, -2.0)), r_palm + V((28.0, -12.0, -10.0))], [7.5, 6.0], GINGER_HI, "Root", n=5)

    # Left Arm (+X): raised waving wafer-roll arm with charming chipped elbow bend + 5-finger waving hand!
    l_upper = [(88.0, 14.0, 456.0), (136.0, 4.0, 438.0), (172.0, -6.0, 428.0)]
    g.wafer_stick(l_upper, [21.0, 20.5, 19.5], stripe_period=26, n=9, steps=2)
    # Dark-cocoa wafer core bridge at the chipped elbow so it reads as playfully cracked yet solid!
    g.egg((176.0, -6.0, 434.0), (14.5, 13.5, 14.5), CHOCO_MID, "Root", 7, 5)
    l_fore = [(178.0, -8.0, 436.0), (204.0, -14.0, 482.0), (228.0, -20.0, 528.0)]
    g.wafer_stick(l_fore, [19.5, 20.0, 19.0], stripe_period=26, n=9, steps=2)

    # Cheerful open waving gingerbread left hand with 5 plump fingers!
    l_palm = V((238.0, -22.0, 550.0))
    palm_rot = rotation(y=18, z=-10)
    g.egg(
        l_palm,
        (26.5, 15.5, 27.5),
        lambda q: tint(GINGER_EDGE, GINGER_HI, smooth(0.45 + 0.45 * (-q.y) + 0.15 * q.z)),
        "Root",
        10,
        7,
        rot=palm_rot,
    )
    fingers = [
        ((-18.0, -2.0, 8.0), (-35.0, -4.0, 25.0), 7.8),    # Thumb
        ((-10.0, -1.0, 22.0), (-16.0, -3.0, 53.0), 7.5),   # Index
        ((3.0, -1.0, 24.0), (6.0, -3.0, 59.0), 7.7),       # Middle
        ((15.0, -1.0, 20.0), (27.0, -2.0, 51.0), 7.2),     # Ring
        ((22.0, 0.0, 10.0), (41.0, -1.0, 33.0), 6.6),      # Pinky
    ]
    for f_base, f_tip, f_rad in fingers:
        p0 = l_palm + palm_rot @ V(f_base)
        p1 = l_palm + palm_rot @ V(f_tip)
        g.tube([p0, p1], [f_rad, f_rad * 0.80], GINGER_HI, "Root", n=6)
        g.egg(p1, f_rad * 0.80, GINGER_HI, "Root", 5, 4)

    # ── 5. Ribbed Multi-Color Gummy-Worm Legs & Frosted Candy Boots ──────────
    r_leg_path = [
        (-46.0, -46.0, 262.0),
        (-58.0, -118.0, 256.0),
        (-66.0, -166.0, 224.0),
        (-68.0, -182.0, 178.0),
        (-66.0, -188.0, 134.0),
    ]
    add_ribbed_gummy_leg(
        g,
        r_leg_path,
        r_base=25.0,
        col_top=GUMMY_YELLOW,
        col_top_hi=GUMMY_YELLOW_HI,
        col_top_dk=GUMMY_YELLOW_DK,
        col_bot=GUMMY_BLUE,
        col_bot_hi=GUMMY_BLUE_HI,
        col_bot_dk=GUMMY_BLUE_DK,
    )
    add_iced_candy_boot(
        g,
        ankle_c=(-66.0, -188.0, 136.0),
        boot_col=GUMMY_YELLOW,
        boot_hi=GUMMY_YELLOW_HI,
        boot_sole=BOOT_YELLOW_SOLE,
        band1_col=GUMMY_BLUE,
        band2_col=BOOT_PEACH,
        side_sign=-1,
    )

    l_leg_path = [
        (46.0, -46.0, 262.0),
        (58.0, -118.0, 256.0),
        (66.0, -166.0, 224.0),
        (68.0, -182.0, 178.0),
        (66.0, -188.0, 134.0),
    ]
    add_ribbed_gummy_leg(
        g,
        l_leg_path,
        r_base=25.0,
        col_top=GUMMY_PINK,
        col_top_hi=GUMMY_PINK_HI,
        col_top_dk=GUMMY_PINK_DK,
        col_bot=GUMMY_GREEN,
        col_bot_hi=GUMMY_GREEN_HI,
        col_bot_dk=GUMMY_GREEN_DK,
    )
    add_iced_candy_boot(
        g,
        ankle_c=(66.0, -188.0, 136.0),
        boot_col=GUMMY_PINK,
        boot_hi=GUMMY_PINK_HI,
        boot_sole=BOOT_PINK_SOLE,
        band1_col=GUMMY_YELLOW,
        band2_col=GUMMY_PINK_HI,
        side_sign=1,
    )


def main():
    g = CandyShowcase("xelan", unit=0.001, triangle_budget=18000)
    build_wheelchair(g)
    build_character(g)
    g.export_showcase(target_height=900, ground=True)


if __name__ == "__main__":
    main()
