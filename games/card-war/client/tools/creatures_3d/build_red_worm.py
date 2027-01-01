"""Sâu Đỏ Kẹo (red_worm) — Showcase Static 3D Model v3 (1-star Thường, S_size).

Zero-decimation CandyShowcase rebuild (raw_tris <= 18,000) closely matched to red_worm_x.png:
- Glossy cherry-red hard-candy head with seamless vertex-shaded specular forehead glow
  (zero cel-ink outline artifact), rainbow crown sprinkles, sky-blue curved eyebrows,
  nestled glossy lens-cap eyes (`add_goofy_eye`), flush golden-tan biscuit D-shaped smile
  with recessed dark cocoa mouth cavity, and paired diagonal peppermint candy-cane
  antennae topped with orange (-X) & strawberry-pink (+X) seamed round lollipops.
- Compact, plump, undulating rainbow dessert caterpillar body (front -> tail):
  1. Orange sugar-dusted chest with cream vanilla belly & raised yellow/purple little hands
  2. Sculpted rose-pink French macaron with ruffled feet & cream filling
  3. Strawberry-glazed cake with 3D scalloped drip skirt, yellow pearl & sprinkles
  4. Tightly-wound plump 3-strand helical twisted pastel rainbow marshmallow (pink, cream, aqua)
  5. Plump white/vanilla-frosted donut with crisp 3D scalloped drip icing, red cherry & sprinkles
  6. Arch-peak OPEN-HOLE pink-frosted sprinkle donut (hole cleanly see-through side-to-side,
     golden baked dough borders on both outer & inner rims) topped with fluted whipped cream
  7. Orange sugar-coated cake with glossy red cherry, sugar crystals & sprinkles
  8. Sculpted mint-teal French macaron with ruffled feet & cream filling
  9. Lavender-frosted drip cake with whipped-cream tuft & golden candy pearls
  10. Yellow glazed cushion with blue pearl, pink gumdrop dome & curved peppermint tail nub
- Eight pairs of SHORT, CHUBBY horizontal-striped candy legs hugging closely under each
  arched dessert segment, wearing sculpted glossy jellybean boots (front & rear pairs cleanly
  grounded at Z=0, mid-arch pairs stepping smoothly up with the caterpillar hump).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    add_sprinkle_pill,
    basis_from_forward,
)

# ---------------------------------------------------------------------------
# Color Palette (closely calibrated to red_worm_x.png)
# ---------------------------------------------------------------------------
CHERRY_DEEP = "a61927"
CHERRY_RED = "dd2b3a"
CHERRY_BRIGHT = "f54c5b"
CHERRY_HI = "ff8f99"
CHERRY_GLOSS = "ffdee2"

BISCUIT_DK = "a8652c"
BISCUIT_MID = "d89248"
BISCUIT_LT = "efb86e"
BISCUIT_HI = "fae09f"
MOUTH_DARK = "562914"
MOUTH_MID = "7c3f20"

BROW_BLUE = "48c4f2"

LOLLI_ORANGE_DK = "d86614"
LOLLI_ORANGE = "f58b28"
LOLLI_ORANGE_HI = "ffc662"
LOLLI_PINK_DK = "c4305a"
LOLLI_PINK = "eb547e"
LOLLI_PINK_HI = "ffa0bc"

CREAM_SHADOW = "e5d0b5"
CREAM_BASE = "fff4e0"
CREAM_HI = "fffdf6"

ORANGE_DK = "d46818"
ORANGE_BASE = "f48d2c"
ORANGE_HI = "ffc86a"

PINK_MAC_DK = "d06684"
PINK_MAC_BASE = "f38eaa"
PINK_MAC_HI = "ffc4d6"

STRAW_DK = "c43c5e"
STRAW_BASE = "e8587c"
STRAW_HI = "ff98b2"

MARSH_PINK = "f79ec0"
MARSH_CREAM = "fff5d2"
MARSH_AQUA = "82dcf0"

DONUT_PINK_DK = "dc6494"
DONUT_PINK = "f68ab4"
DONUT_PINK_HI = "ffc8de"

MINT_MAC_DK = "4a968e"
MINT_MAC_BASE = "6ec4ba"
MINT_MAC_HI = "a8e8e0"

LAV_DK = "945eb4"
LAV_BASE = "bc86d8"
LAV_HI = "e2c0f6"

YELLOW_DK = "d6a41e"
YELLOW_BASE = "ffd244"
YELLOW_HI = "ffec8e"

TAIL_PINK_DK = "d46a88"
TAIL_PINK = "f494b0"
TAIL_PINK_HI = "ffcad9"

BOOT_BLUE = "4cb2e8"
BOOT_ORANGE = "f08224"
BOOT_YELLOW = "ffd038"
BOOT_PURPLE = "9e62d2"
BOOT_RED = "e23848"
BOOT_CORAL = "ec5c72"
BOOT_GREEN = "64c648"
BOOT_MINT = "56c2b4"

STRIPE_RED = "e43648"
STRIPE_GREEN = "48b464"
STRIPE_PINK = "ef7ea8"
STRIPE_YELLOW = "f2c23c"
STRIPE_TEAL = "42a89c"

WORM_SPRINKLES = [
    "56c4f2",  # sky blue
    "f67ea8",  # pastel pink
    "ffd448",  # butter yellow
    "64cf92",  # mint green
    "f25464",  # coral red
    "fff5df",  # cream white
    "b884e6",  # lavender
]


# ---------------------------------------------------------------------------
# Reusable Geometry Helpers
# ---------------------------------------------------------------------------
def loft_open_uv(g, rows, cap_start=True, cap_end=True):
    """Loft rows of vertex indices where row[0] and row[-1] share position (seam-safe UV)."""
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a) - 1):
            g.faces.append((a[i], a[i + 1], b[i + 1], b[i]))
    if cap_start:
        g.faces.append(tuple(rows[0][:-1][::-1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:-1]))


def add_peppermint_tube(g, path, radii, stripe_period=24.0, twist=1.1, n=8, steps=2):
    """Smooth diagonal red-and-white peppermint candy-cane tube using texture v=0.91 band."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = (
        spline([V((r, 0, 0)) for r in radii], steps)
        if steps > 1
        else [V((r, 0, 0)) for r in radii]
    )
    rows = []
    length = 0.0
    axis = None
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[i - 1] if i else pts[0]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        r = rads[i].x
        row = []
        for k in range(n + 1):
            frac = k / n
            a = tau * frac
            off = (cos(a) * axis + sin(a) * other) * r
            u = (length / stripe_period + frac * twist) / 8.0
            row.append(g.point(p + off, WHITE, "Root", (u, 0.91)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


def add_banded_leg_tube(g, p0, p1, r0, r1, stripe_col, white_col=CREAM_HI, n=7):
    """Short, chubby horizontal-ringed candy-sock leg tube from p0 (body) to p1 (boot)."""
    p0, p1 = V(p0), V(p1)
    tang = (p1 - p0).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)

    # Crisp 2-stripe candy sock rings tuned for short stubby legs
    spec = [
        (0.00, stripe_col),
        (0.26, stripe_col),
        (0.30, white_col),
        (0.54, white_col),
        (0.58, stripe_col),
        (0.82, stripe_col),
        (0.86, white_col),
        (1.00, white_col),
    ]
    rows = []
    for f, col in spec:
        p = p0.lerp(p1, f)
        r = r0 + (r1 - r0) * f
        row = []
        for a in angles(n):
            shaded = tint(col, "8a6476", 0.14 * max(0.0, -sin(a)))
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r, shaded, "Root"))
        rows.append(row)
    g.loft(rows)


def add_jellybean_boot(g, ankle_pos, boot_col, side_sign, yaw_deg=0.0, pitch_deg=0.0, scale=1.0):
    """Plump glossy curved jellybean boot pointing forward (-Y) and gently outward."""
    ankle_pos = V(ankle_pos)
    col_dk = tint(boot_col, "2d1222", 0.34)
    col_hi = tint(boot_col, "ffffff", 0.44)
    rm = rotation(x=pitch_deg, z=side_sign * yaw_deg)

    # Plump curved bean-shoe loft from rounded heel (+Y) to cute upturned chubby toe (-Y)
    stations = [
        # (y, z_center, rx, rz)
        (18.0, 18.0, 7.0, 8.0),
        (13.0, 19.5, 16.0, 18.0),
        (2.0, 21.0, 19.5, 20.5),
        (-10.5, 19.0, 19.8, 18.8),
        (-23.0, 20.0, 19.0, 18.5),
        (-33.0, 22.8, 14.0, 14.2),
        (-38.0, 24.5, 6.0, 6.5),
    ]
    rows = []
    n = 9
    for sy, sz, rx, rz in stations:
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            lx = rx * ca * scale
            ly = sy * scale
            lz = (sz + rz * sa) * scale
            if pitch_deg == 0.0 and lz < 2.2 * scale:
                lz = max(0.0, lz * 0.42)
            c = tint(col_dk, boot_col, smooth(sa * 0.65 + 0.55))
            if sa > 0.32:
                c = tint(c, col_hi, smooth((sa - 0.32) * 1.35) * 0.58)
            p = ankle_pos + rm @ V((lx, ly, lz))
            row.append(g.point(p, c, "Root"))
        rows.append(row)
    g.loft(rows)

    # Crisp white glossy jellybean shine dot on upper outer toe
    hi_local = V((side_sign * 8.0 * scale, -23.0 * scale, 33.0 * scale))
    g.egg(ankle_pos + rm @ hi_local, (4.8 * scale, 7.2 * scale, 3.0 * scale), "ffffff", "Root", 6, 4, rot=rm)


def add_macaron(g, center, axis_dir, radius, thickness, shell_dk, shell_base, shell_hi, cream_col=CREAM_BASE, n=20):
    """French macaron with two plump domed shells, scalloped ruffled feet, and cream filling."""
    center = V(center)
    rm, _, _, _ = basis_from_forward(axis_dir)
    half_t = thickness * 0.5

    profile = [
        (0.32, -1.00, shell_hi, 0.0),
        (0.78, -0.88, shell_base, 0.0),
        (0.99, -0.60, shell_base, 0.0),
        (1.02, -0.35, shell_dk, 0.015),
        (0.96, -0.25, shell_hi, 0.052),   # scalloped macaron foot A
        (0.92, -0.18, cream_col, 0.0),
        (0.97, 0.00, CREAM_HI, 0.0),      # plump cream filling
        (0.92, 0.18, cream_col, 0.0),
        (0.96, 0.25, shell_hi, 0.052),    # scalloped macaron foot B
        (1.02, 0.35, shell_dk, 0.015),
        (0.99, 0.60, shell_base, 0.0),
        (0.78, 0.88, shell_base, 0.0),
        (0.32, 1.00, shell_hi, 0.0),
    ]
    rows = []
    for s_r, lzf, col, ruff in profile:
        row = []
        lz = half_t * lzf
        for a in angles(n):
            sc = 1.0 + ruff * cos(10.0 * a) if ruff > 0.0 else 1.0
            q = V((radius * s_r * sc * cos(a), radius * s_r * sc * sin(a), lz))
            p = center + rm @ q
            c = tint(
                col,
                shell_dk if ruff == 0 and col != cream_col and col != CREAM_HI else CREAM_SHADOW,
                0.18 * max(0.0, -(p.z - center.z) / max(1.0, radius)),
            )
            row.append(g.point(p, c, "Root"))
        rows.append(row)
    g.loft(rows)


def add_frosted_cake_segment(
    g,
    center,
    radii,
    icing_dk,
    icing_base,
    icing_hi,
    drip_z=-0.18,
    drip_amp=0.14,
    drip_freq=7,
    n=18,
    m=11,
):
    """Plump golden-biscuit cake body draped in thick raised glossy frosting with scalloped drips."""
    center = V(center)
    rx, ry, rz = radii

    g.egg(
        center,
        (rx, ry, rz),
        lambda q: tint(BISCUIT_DK, BISCUIT_LT, smooth(q.z * 0.6 + 0.55)),
        "Root",
        n,
        m - 2,
    )

    rows = []
    n_lat = 7
    for j in range(n_lat):
        frac = j / (n_lat - 1)
        row = []
        for a in angles(n):
            edge_lat = (drip_z + drip_amp * sin(drip_freq * a + 0.6)) * (pi * 0.5)
            lat = edge_lat + (pi * 0.48 - edge_lat) * (frac ** 0.85)
            puff = 1.015 if j == 0 else (1.064 if j == 1 else 1.054)
            qx = cos(a) * cos(lat)
            qy = sin(a) * cos(lat)
            qz = sin(lat)
            p = center + V((qx * rx * puff, qy * ry * puff, qz * rz * puff))
            col = tint(icing_dk, icing_base, smooth(frac * 1.15))
            if frac > 0.42:
                col = tint(col, icing_hi, smooth((frac - 0.42) * 1.65) * 0.65)
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_whipped_cream_swirl(g, base_center, base_r=31.0, height=62.0, turns=2.1, n_steps=13, n=6, tilt_y=0.0):
    """Fluted soft-serve whipped-cream dollop spiraling smoothly to a curled tip."""
    base_center = V(base_center)
    rows = []
    for i in range(n_steps):
        t = i / (n_steps - 1)
        ang_center = tau * turns * t
        swirl_r = base_r * 0.22 * (1.0 - t) ** 1.15
        cx = base_center.x + swirl_r * cos(ang_center)
        cy = base_center.y + swirl_r * sin(ang_center) + tilt_y * (t ** 2) * 14.0
        cz = base_center.z + height * (t ** 0.92)
        rad = max(2.2, base_r * (1.0 - 0.85 * (t ** 1.08)) * (1.0 + 0.09 * sin(t * pi * 3.0)))
        row = []
        for a in angles(n):
            flute = 1.0 + 0.13 * cos(5.0 * a + t * 8.0)
            p = V((cx + rad * flute * cos(a), cy + rad * flute * sin(a), cz))
            col = tint(CREAM_SHADOW, CREAM_HI, smooth(0.55 + 0.40 * t + 0.20 * cos(5.0 * a + t * 8.0)))
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_cherry(g, center, radius=20.0):
    """Glossy ruby-red candy cherry with bright specular highlight dot."""
    center = V(center)
    g.egg(
        center,
        (radius, radius, radius * 0.92),
        lambda q: tint(CHERRY_DEEP, CHERRY_BRIGHT, smooth(q.z * 0.55 - q.y * 0.35 + 0.55)),
        "Root",
        12,
        8,
    )
    g.egg(
        center + V((-radius * 0.30, -radius * 0.44, radius * 0.44)),
        (radius * 0.24, radius * 0.18, radius * 0.16),
        "ffd6da",
        "Root",
        6,
        4,
    )


def add_bristle_hair(g, base, tip, r_base=2.8, r_tip=1.5):
    """Tiny golden-biscuit bristle stick radiating gently from frosted caterpillar segments."""
    base, tip = V(base), V(tip)
    g.tube([base, tip], [r_base, r_tip], BISCUIT_HI, "Root", n=5, steps=1)


# ---------------------------------------------------------------------------
# 1. Head, Face, Eyes, Flush Cookie Smile & Lollipop Antennae
# ---------------------------------------------------------------------------
HEAD_C = V((0.0, -310.0, 314.0))
HEAD_R = (122.0, 110.0, 114.0)


def head_surface(dir_vec, embed=0.0):
    """Point and outward normal on the cherry-red head ellipsoid."""
    u = V(dir_vec).normalized()
    rx, ry, rz = HEAD_R
    p = HEAD_C + V((u.x * rx, u.y * ry, u.z * rz))
    n = V((u.x / rx, u.y / ry, u.z / rz)).normalized()
    return p - n * embed, n


def build_head_and_antennae(g):
    # Big glossy cherry-red hard-candy head with seamless vertex-shaded specular forehead highlight!
    # (No separate protruding forehead highlight mesh -> zero cel-ink outline ring artifact!)
    def cherry_shade(q):
        c = tint(CHERRY_DEEP, CHERRY_RED, smooth(q.z * 0.55 + 0.62))
        c = tint(c, CHERRY_BRIGHT, smooth(-q.y * 0.55 + q.z * 0.35 + 0.22) * 0.72)
        # Soft glossy cheek/forehead candy reflection baked smoothly into vertex colors
        spec_dir1 = V((-0.42, -0.80, 0.42)).normalized()
        spec_dir2 = V((0.46, -0.78, 0.42)).normalized()
        d1 = max(0.0, q.normalized().dot(spec_dir1))
        d2 = max(0.0, q.normalized().dot(spec_dir2))
        glow = smooth((d1 - 0.84) / 0.16) * 0.72 + smooth((d2 - 0.88) / 0.12) * 0.42
        if glow > 0.0:
            c = tint(c, CHERRY_GLOSS, min(0.85, glow))
        return c

    g.egg(HEAD_C, HEAD_R, cherry_shade, "Root", 26, 16)

    # Subtle tiny sugar crystal dots on lower cherry cheeks
    for sx in (-1, 1):
        for dx, dy, dz in [
            (0.68, -0.62, -0.34),
            (0.54, -0.72, -0.46),
            (0.76, -0.50, -0.16),
        ]:
            sp, _ = head_surface((sx * dx, dy, dz), embed=1.2)
            g.egg(sp, 3.0, CHERRY_GLOSS, "Root", 5, 3)

    # Rainbow candy sprinkles clustered on top crown/forehead between antennae
    forehead_sprinkles = [
        ((-0.34, -0.60, 0.74), (0.8, 0.2, 0.4), WORM_SPRINKLES[0]),
        ((-0.14, -0.66, 0.75), (0.3, -0.5, 0.6), WORM_SPRINKLES[2]),
        ((0.06, -0.68, 0.74), (-0.7, 0.2, 0.5), WORM_SPRINKLES[3]),
        ((0.26, -0.62, 0.75), (0.6, 0.4, -0.2), WORM_SPRINKLES[1]),
        ((-0.22, -0.76, 0.60), (0.9, -0.2, 0.3), WORM_SPRINKLES[4]),
        ((0.18, -0.78, 0.58), (-0.8, -0.2, 0.4), WORM_SPRINKLES[5]),
        ((0.00, -0.82, 0.56), (0.4, 0.3, 0.8), WORM_SPRINKLES[0]),
        ((0.40, -0.54, 0.74), (-0.4, 0.7, 0.4), WORM_SPRINKLES[2]),
    ]
    for dvec, tang_hint, scol in forehead_sprinkles:
        sp, sn = head_surface(dvec, embed=-1.0)
        tvec = (V(tang_hint) - sn * V(tang_hint).dot(sn)).normalized()
        add_sprinkle_pill(g, sp, tvec * 15.0, scol, r=4.2, n=5)

    # Cute curved sky-blue sprinkle eyebrows right above each eye!
    for s in (-1, 1):
        brow_pts = []
        for frac in (-1.0, 0.0, 1.0):
            dv = V((s * (0.45 + 0.11 * frac), -0.85, 0.39 - 0.045 * frac * frac))
            bp, _ = head_surface(dv, embed=-2.2)
            brow_pts.append(bp)
        g.tube(brow_pts, [4.4, 5.4, 4.4], BROW_BLUE, "Root", n=6, steps=2)

    # Glossy candy eyes using mandatory `add_goofy_eye`, nestled warmly into the cherry cheeks!
    for s in (-1, 1):
        eye_p, eye_n = head_surface((s * 0.48, -0.86, 0.11), embed=14.0)
        look = (eye_n * 0.66 + (-Y) * 0.34).normalized()
        add_goofy_eye(
            g,
            center=eye_p,
            r=24.5,
            iris_col="f06a9e",
            iris_rim="481022",
            look_dir=look,
            side_sign=s,
            iris_scale=0.72,
            dark_pupil=0.34,
            sclera_col="fff2f7",
            sclera_n=18,
            sclera_m=11,
        )

    # Golden baked cookie/biscuit D-shaped happy smile — snug & warm golden-tan (zero snout protrusion!)
    smile_pts = []
    smile_radii = []
    rx, _, rz = HEAD_R
    loop_2d = [
        # (x, z_rel, r_lip)
        (0.0, 8.0, 8.4),
        (22.0, 10.5, 8.4),
        (40.0, 13.5, 9.0),
        (45.5, 3.0, 9.2),
        (36.0, -13.0, 9.2),
        (18.5, -23.0, 9.4),
        (0.0, -25.5, 9.4),
        (-18.5, -23.0, 9.4),
        (-36.0, -13.0, 9.2),
        (-45.5, 3.0, 9.2),
        (-40.0, 13.5, 9.0),
        (-22.0, 10.5, 8.4),
    ]
    for lx, lz, lr in loop_2d:
        dv = V((lx / rx, -1.0, (lz - 30.0) / rz))
        # Embed slightly into cherry face so the golden biscuit lip sits flush and cute!
        sp, _ = head_surface(dv, embed=3.0)
        smile_pts.append(sp)
        smile_radii.append(lr)

    g.tube(
        smile_pts,
        smile_radii,
        lambda t, a: tint(BISCUIT_MID, BISCUIT_HI, smooth(sin(a) * 0.45 + 0.65)),
        "Root",
        n=8,
        steps=2,
        loop=True,
    )

    # Recessed dark warm-cocoa mouth cavity cleanly filling the D-shaped cookie opening
    cav_p, cav_n = head_surface((0.0, -0.95, -0.32), embed=4.5)
    cav_rm, _, _, _ = basis_from_forward(cav_n)
    g.egg(
        cav_p + cav_n * 2.5,
        (36.5, 18.0, 6.5),
        lambda q: tint(MOUTH_DARK, MOUTH_MID, smooth(-q.y * 0.5 + 0.4)),
        "Root",
        12,
        6,
        rot=cav_rm,
    )

    # Two diagonal peppermint candy-cane antennae topped with seamed round lollipops!
    # Right (-X) = Orange lollipop, Left (+X) = Strawberry-Pink lollipop (matches red_worm_x.png!)
    ant_specs = [
        (-1, 514.0, 33.0, LOLLI_ORANGE_DK, LOLLI_ORANGE, LOLLI_ORANGE_HI),
        (1, 526.0, 34.5, LOLLI_PINK_DK, LOLLI_PINK, LOLLI_PINK_HI),
    ]
    for s, top_z, lr, l_dk, l_base, l_hi in ant_specs:
        base_p, _ = head_surface((s * 0.36, -0.18, 0.90), embed=14.0)
        mid_p = V((s * 76.0, -318.0, 448.0))
        tip_p = V((s * 104.0, -316.0, top_z - lr * 0.72))
        add_peppermint_tube(g, [base_p, mid_p, tip_p], [11.0, 9.4, 8.4], stripe_period=25.0, twist=1.15, n=8, steps=2)

        lc = V((s * 108.0, -316.0, top_z))
        g.egg(
            lc,
            (lr, lr, lr * 0.96),
            lambda q, dk=l_dk, bs=l_base, hi=l_hi: tint(
                tint(dk, bs, smooth(q.z * 0.55 + 0.55)),
                hi,
                smooth(-q.y * 0.5 + q.z * 0.5) * 0.65,
            ),
            "Root",
            14,
            9,
        )
        seam_rot = rotation(x=22.0, y=s * 28.0)
        g.ring(lc, lr * 0.95, 5.2, tint(l_base, WHITE, 0.25), "Root", rot=seam_rot, n=14, m=5)
        g.egg(lc + V((-s * 8.0, -lr * 0.76, lr * 0.38)), (8.0, 4.8, 6.2), "ffffff", "Root", 6, 4)


# ---------------------------------------------------------------------------
# 2. Undulating Rainbow Dessert Segments (Compact, Plump, Zero Gaps!)
# ---------------------------------------------------------------------------
def build_dessert_segments(g):
    # --- SEGMENT 1: Orange Sugar-Dusted Chest + Creamy Vanilla Belly ---
    chest_c = V((0.0, -276.0, 174.0))
    g.egg(
        chest_c,
        (96.0, 84.0, 86.0),
        lambda q: tint(ORANGE_DK, ORANGE_HI, smooth(-q.y * 0.45 + q.z * 0.45 + 0.45)),
        "Root",
        18,
        11,
    )
    # Sugar dust sparkles across orange chest
    for sx in (-1, 1):
        for dy, dz in [(-66, 20), (-74, -8), (-56, -30)]:
            p = chest_c + V((sx * (56.0 + abs(dz) * 0.35), dy, dz))
            d = p - chest_c
            d = V((d.x / 96.0, d.y / 84.0, d.z / 86.0)).normalized()
            sp = chest_c + V((d.x * 96.0, d.y * 84.0, d.z * 86.0))
            g.egg(sp, 3.4, CREAM_HI, "Root", 5, 3)

    # Creamy vanilla belly cushion tucked snugly beneath chest & pink macaron
    g.egg(
        (0.0, -228.0, 108.0),
        (86.0, 76.0, 52.0),
        lambda q: tint(CREAM_SHADOW, CREAM_HI, smooth(q.z * 0.55 - q.y * 0.35 + 0.55)),
        "Root",
        16,
        9,
    )

    # --- SEGMENT 2: Rose-Pink French Macaron (hugging snugly behind head & chest) ---
    add_macaron(
        g,
        center=(0.0, -218.0, 202.0),
        axis_dir=(0.0, -0.78, 0.62),
        radius=98.0,
        thickness=90.0,
        shell_dk=PINK_MAC_DK,
        shell_base=PINK_MAC_BASE,
        shell_hi=PINK_MAC_HI,
        cream_col=CREAM_BASE,
        n=20,
    )

    # --- SEGMENT 3: Strawberry-Glazed Drip Cake (front U-valley, bottom at Z~62) ---
    seg3_c = V((0.0, -148.0, 158.0))
    add_frosted_cake_segment(
        g,
        center=seg3_c,
        radii=(100.0, 78.0, 96.0),
        icing_dk=STRAW_DK,
        icing_base=STRAW_BASE,
        icing_hi=STRAW_HI,
        drip_z=-0.20,
        drip_amp=0.14,
        drip_freq=7,
        n=18,
        m=11,
    )
    # Yellow candy pearl nestled at top crease between pink macaron & strawberry cake
    g.egg((0.0, -176.0, 254.0), (17.5, 17.5, 15.0), lambda q: tint(YELLOW_DK, YELLOW_HI, smooth(q.z * 0.6 + 0.5)), "Root", 10, 6)
    g.egg((-5.0, -186.0, 262.0), 4.2, "ffffff", "Root", 5, 3)

    # Colorful sprinkles & mint sugar pearl on strawberry cake flanks
    for s in (-1, 1):
        g.egg((s * 98.0, -144.0, 192.0), 8.2, "62d49a", "Root", 8, 5)
        for ang_z, ang_y, col_i in [
            (0.45, -0.25, 0),
            (0.75, 0.25, 2),
            (0.22, 0.42, 5),
            (0.95, -0.10, 1),
        ]:
            u = V((s * cos(ang_z), sin(ang_y) * 0.65, sin(ang_z))).normalized()
            sp = seg3_c + V((u.x * 104.0, u.y * 82.0, u.z * 100.0))
            tvec = V((-u.z * 0.4, 0.85, u.x * 0.4)).normalized()
            add_sprinkle_pill(g, sp, tvec * 15.0, WORM_SPRINKLES[col_i], r=4.2, n=5)

    # --- SEGMENT 4: Tightly-Wound Plump 3-Strand Helical Pastel Rainbow Marshmallow ---
    # Rises seamlessly from strawberry cake up into the white donut (zero waist pinch!)
    m_start = V((0.0, -104.0, 176.0))
    m_end = V((0.0, -24.0, 224.0))
    m_mid = m_start.lerp(m_end, 0.5)
    m_rm, _, _, _ = basis_from_forward(m_end - m_start)
    # Plump inner core filling all crevices between the 3 twisted pastel strands
    g.egg(m_mid, (78.0, 78.0, 62.0), MARSH_CREAM, "Root", 12, 8, rot=m_rm)

    m_tang = (m_end - m_start).normalized()
    m_ax1 = X
    m_ax2 = m_tang.cross(m_ax1).normalized()
    marsh_cols = [
        (MARSH_PINK, "d67498"),
        (MARSH_CREAM, "e4cda0"),
        (MARSH_AQUA, "54a8c2"),
    ]
    n_mpts = 12
    for strand_i, (col_hi, col_dk) in enumerate(marsh_cols):
        pts = []
        rads = []
        for k in range(n_mpts):
            t = k / (n_mpts - 1)
            base_p = m_start.lerp(m_end, t)
            # 1.05 full smooth twist so all 3 colors show generously from every side!
            ang = tau * (1.02 * t + strand_i / 3.0) + 0.55
            bulge = 1.0 + 0.08 * sin(t * pi)
            orbit_r = 46.0 * bulge
            pts.append(base_p + (cos(ang) * m_ax1 + sin(ang) * m_ax2) * orbit_r)
            rads.append(44.5 * (0.92 + 0.12 * sin(t * pi)))
        g.tube(
            pts,
            rads,
            lambda t, a, ch=col_hi, cd=col_dk: tint(cd, ch, smooth(sin(a) * 0.5 + 0.58)),
            "Root",
            n=8,
            steps=1,
        )

    # --- SEGMENT 5: Plump Cream/White-Frosted Donut + Red Cherry (climbing into arch) ---
    # Built with a separate smooth 3D scalloped frosting cap over golden dough (crisp drip edge!)
    seg5_c = V((0.0, 32.0, 256.0))
    add_frosted_cake_segment(
        g,
        center=seg5_c,
        radii=(98.0, 76.0, 99.0),
        icing_dk=CREAM_SHADOW,
        icing_base=CREAM_BASE,
        icing_hi=CREAM_HI,
        drip_z=-0.28,
        drip_amp=0.14,
        drip_freq=7,
        n=18,
        m=11,
    )
    add_cherry(g, seg5_c + V((0.0, -2.0, 108.0)), radius=19.5)

    # Colorful sprinkles on cream donut sides & upper arch
    for s in (-1, 1):
        for ang_z, dy_off, col_i in [
            (0.25, -22.0, 1),
            (0.62, 16.0, 0),
            (0.95, -12.0, 2),
            (1.18, 20.0, 6),
        ]:
            u = V((s * cos(ang_z), dy_off / 76.0, sin(ang_z))).normalized()
            sp = seg5_c + V((u.x * 101.0, u.y * 78.0, u.z * 103.0))
            tvec = V((-u.z * 0.35, 0.85, u.x * 0.35)).normalized()
            add_sprinkle_pill(g, sp, tvec * 15.0, WORM_SPRINKLES[col_i], r=4.2, n=5)


def build_pink_open_donut(g):
    """Build the iconic arch-peak open-hole pink-frosted donut with crisp golden dough rims."""
    seg6_c = V((0.0, 142.0, 288.0))
    maj6 = 72.0
    min6_rad = 42.0   # YZ cross-section radius -> outer R=114, open hole R=30!
    min6_x = 64.0     # X half-thickness -> 128mm plump width!

    # 1. Golden baked dough torus (ellipsoidal cross-section, hole strictly along X)
    n_a, n_b = 24, 12
    dough_rows = []
    for a in angles(n_a):
        ca, sa = cos(a), sin(a)  # ca=+Y, sa=+Z
        row = []
        for b in angles(n_b):
            cb, sb = cos(b), sin(b)  # cb=+rad (outer), sb=+X face
            r_rad = maj6 + min6_rad * cb
            p = seg6_c + V((min6_x * sb, r_rad * ca, r_rad * sa))
            col = tint(BISCUIT_DK, BISCUIT_LT, smooth(cb * 0.35 + sa * 0.45 + 0.52))
            row.append(g.point(p, col, "Root"))
        dough_rows.append(row)
    g.loft(dough_rows, loop=True)

    # 2. Separate crisp 3D raised scalloped pink frosting rings on BOTH -X and +X faces!
    # Leaves a clean visible golden-baked dough border around BOTH the outer rim AND the inner hole!
    for s in (-1, 1):
        frost_rows = []
        # 5 cross-section bands across the face from inner scalloped lip -> thick dome -> outer scalloped lip
        # Parameterized by u in [-1..+1] (u=-1 inner hole lip, u=0 face crown, u=+1 outer rim lip)
        u_specs = [
            (-0.74, 0.99, DONUT_PINK_DK),
            (-0.62, 1.07, DONUT_PINK),
            (0.00, 1.08, DONUT_PINK_HI),
            (0.62, 1.07, DONUT_PINK),
            (0.76, 0.99, DONUT_PINK_DK),
        ]
        for a in angles(n_a):
            ca, sa = cos(a), sin(a)
            # Scalloped wavy edges matching red_worm_x.png!
            out_wave = 0.08 * sin(9.0 * a + 0.4)
            in_wave = 0.06 * cos(7.0 * a - 0.3)
            row = []
            for u_base, puff, col_base in u_specs:
                u = u_base + (out_wave if u_base > 0 else (in_wave if u_base < 0 else 0.0))
                # Map u to cross-section angle b on the s*X face (b_center = s * pi/2)
                # u = +1 -> cb = +1 (outer), u = -1 -> cb = -1 (inner)
                ang_off = u * (pi * 0.44)
                cb = sin(ang_off)
                sb = s * cos(ang_off)
                r_rad = maj6 + min6_rad * puff * cb
                lx = min6_x * puff * sb
                p = seg6_c + V((lx, r_rad * ca, r_rad * sa))
                col = tint(DONUT_PINK_DK, col_base, smooth(sa * 0.45 + 0.60))
                row.append(g.point(p, col, "Root"))
            frost_rows.append(row)
        # Loft closed along a, open across u_specs (capped cleanly by overlapping dough!)
        for r_prev, r_next in zip(frost_rows, frost_rows[1:] + [frost_rows[0]]):
            for i in range(len(r_prev) - 1):
                if s > 0:
                    g.faces.append((r_prev[i], r_prev[i + 1], r_next[i + 1], r_next[i]))
                else:
                    g.faces.append((r_prev[i], r_next[i], r_next[i + 1], r_prev[i + 1]))

    # 3. Pink frosting bridge cap across the TOP outer crest so Front & Back views also show lush pink icing!
    top_rows = []
    n_top_a = 11
    for i in range(n_top_a):
        frac = i / (n_top_a - 1)
        a = pi * (0.12 + 0.76 * frac)  # arcs cleanly over top crest of donut
        ca, sa = cos(a), sin(a)
        row = []
        for j in range(7):
            # sweeps across X from -X frosting edge over outer crest to +X frosting edge
            ang_x = -0.78 + 1.56 * (j / 6.0)
            cb = cos(ang_x)
            sb = sin(ang_x)
            puff = 1.07 if 0 < j < 6 and 0 < i < n_top_a - 1 else 1.005
            r_rad = maj6 + min6_rad * puff * cb
            lx = min6_x * puff * sb
            p = seg6_c + V((lx, r_rad * ca, r_rad * sa))
            col = tint(DONUT_PINK, DONUT_PINK_HI, smooth(sa * 0.65 + 0.30))
            row.append(g.point(p, col, "Root"))
        top_rows.append(row)
    for r_prev, r_next in zip(top_rows, top_rows[1:]):
        for i in range(len(r_prev) - 1):
            g.faces.append((r_prev[i], r_next[i], r_next[i + 1], r_prev[i + 1]))

    # 4. Fluted whipped-cream swirl dollop perched right at 12-o'clock peak!
    add_whipped_cream_swirl(
        g,
        base_center=seg6_c + V((0.0, 0.0, maj6 + min6_rad - 6.0)),
        base_r=32.0,
        height=64.0,
        turns=2.1,
        n_steps=13,
        n=6,
        tilt_y=0.35,
    )

    # 5. Crisp colorful 3D sprinkles all around BOTH pink-frosted faces (-X and +X)!
    for s in (-1, 1):
        for k in range(10):
            a = tau * (k / 10.0) + 0.14
            ca, sa = cos(a), sin(a)
            r_sp = maj6 + (8.5 if k % 2 == 0 else -7.5)
            sp = seg6_c + V((s * (min6_x * 1.08), r_sp * ca, r_sp * sa))
            tang = V((0.0, -sa * cos(k * 1.3) + ca * sin(k * 1.3), ca * cos(k * 1.3) + sa * sin(k * 1.3))).normalized()
            add_sprinkle_pill(g, sp, tang * 16.5, WORM_SPRINKLES[k % len(WORM_SPRINKLES)], r=4.1, n=5)


def build_rear_dessert_segments(g):
    # --- SEGMENT 7: Orange Sugar-Coated Cake + Glossy Red Cherry (descending) ---
    seg7_c = V((0.0, 242.0, 248.0))
    add_frosted_cake_segment(
        g,
        center=seg7_c,
        radii=(90.0, 72.0, 88.0),
        icing_dk=ORANGE_DK,
        icing_base=ORANGE_BASE,
        icing_hi=ORANGE_HI,
        drip_z=-0.22,
        drip_amp=0.14,
        drip_freq=7,
        n=16,
        m=10,
    )
    add_cherry(g, seg7_c + V((0.0, 0.0, 96.0)), radius=20.0)
    for s in (-1, 1):
        for ang_z, dy_off, col_i in [(0.52, -18.0, 5), (0.85, 16.0, 2), (0.18, 8.0, 0)]:
            sp = seg7_c + V((s * 93.0 * cos(ang_z), dy_off, 90.0 * sin(ang_z)))
            add_sprinkle_pill(g, sp, V((0.0, 12.0, 8.0)), WORM_SPRINKLES[col_i], r=3.8, n=5)

    # --- SEGMENT 8: Mint-Teal French Macaron (sloping down toward tail) ---
    add_macaron(
        g,
        center=(0.0, 312.0, 192.0),
        axis_dir=(0.0, 0.78, -0.62),
        radius=90.0,
        thickness=82.0,
        shell_dk=MINT_MAC_DK,
        shell_base=MINT_MAC_BASE,
        shell_hi=MINT_MAC_HI,
        cream_col=CREAM_BASE,
        n=18,
    )

    # --- SEGMENT 9: Lavender-Frosted Drip Cake + Whipped Cream Tuft + Gold Pearl ---
    seg9_c = V((0.0, 376.0, 134.0))
    add_frosted_cake_segment(
        g,
        center=seg9_c,
        radii=(76.0, 64.0, 74.0),
        icing_dk=LAV_DK,
        icing_base=LAV_BASE,
        icing_hi=LAV_HI,
        drip_z=-0.22,
        drip_amp=0.14,
        drip_freq=6,
        n=16,
        m=10,
    )
    add_whipped_cream_swirl(
        g,
        base_center=seg9_c + V((0.0, -4.0, 68.0)),
        base_r=24.0,
        height=52.0,
        turns=1.8,
        n_steps=11,
        n=6,
        tilt_y=-0.35,
    )
    for s in (-1, 1):
        g.egg(seg9_c + V((s * 76.0, 2.0, 4.0)), 11.5, lambda q: tint(YELLOW_DK, YELLOW_HI, smooth(q.z * 0.6 + 0.5)), "Root", 9, 6)
        g.egg(seg9_c + V((s * 80.0, -3.0, 8.0)), 3.4, "ffffff", "Root", 5, 3)
        add_sprinkle_pill(g, seg9_c + V((s * 56.0, -24.0, 44.0)), V((0.0, 12.0, 6.0)), WORM_SPRINKLES[3], r=3.8, n=5)
        add_sprinkle_pill(g, seg9_c + V((s * 60.0, 18.0, 38.0)), V((0.0, -10.0, 8.0)), WORM_SPRINKLES[0], r=3.8, n=5)

    # --- SEGMENT 10: Yellow Glazed Tail Cushion + Pink Dome + Peppermint Tail Nub ---
    seg10_c = V((0.0, 426.0, 102.0))
    add_frosted_cake_segment(
        g,
        center=seg10_c,
        radii=(54.0, 46.0, 52.0),
        icing_dk=YELLOW_DK,
        icing_base=YELLOW_BASE,
        icing_hi=YELLOW_HI,
        drip_z=-0.25,
        drip_amp=0.10,
        drip_freq=5,
        n=14,
        m=9,
    )
    g.egg(seg10_c + V((0.0, 0.0, 52.0)), 10.0, lambda q: tint("2b84bc", "9be8ff", smooth(q.z * 0.6 + 0.5)), "Root", 8, 5)

    tail_dome_c = V((0.0, 464.0, 86.0))
    g.egg(
        tail_dome_c,
        (38.0, 36.0, 38.0),
        lambda q: tint(TAIL_PINK_DK, TAIL_PINK_HI, smooth(q.z * 0.55 + 0.55)),
        "Root",
        12,
        8,
    )
    add_peppermint_tube(
        g,
        [
            tail_dome_c + V((0.0, 24.0, 0.0)),
            tail_dome_c + V((0.0, 46.0, 6.0)),
            tail_dome_c + V((0.0, 62.0, 18.0)),
        ],
        [13.5, 9.0, 3.8],
        stripe_period=16.0,
        twist=0.8,
        n=7,
        steps=2,
    )

    # --- Cute Tiny Biscuit Bristle Hairs Radiating Along Upper Arch ---
    # Every base point is seated cleanly ~8mm inside its parent frosted surface (zero gaps!)
    bristles = [
        ((0.0, -174.0, 268.0), (0.0, -0.15, 0.98), 26.0),
        ((0.0, 6.0, 344.0), (0.0, -0.28, 0.96), 28.0),
        ((0.0, 56.0, 344.0), (0.0, 0.25, 0.96), 28.0),
        ((0.0, 100.0, 392.0), (0.0, -0.42, 0.90), 28.0),
        ((0.0, 184.0, 392.0), (0.0, 0.42, 0.90), 28.0),
        ((0.0, 218.0, 326.0), (0.0, -0.35, 0.94), 26.0),
        ((0.0, 266.0, 324.0), (0.0, 0.35, 0.94), 26.0),
        ((0.0, 320.0, 268.0), (0.0, 0.22, 0.98), 24.0),
        ((0.0, 366.0, 198.0), (0.0, -0.25, 0.96), 24.0),
    ]
    for bp, dv, blen in bristles:
        bp_v = V(bp)
        dv_n = V(dv).normalized()
        for s in (-1, 1):
            p0 = bp_v + V((s * 22.0, 0.0, -8.0))
            p1 = p0 + (dv_n + V((s * 0.24, 0.0, 0.0))).normalized() * blen
            add_bristle_hair(g, p0, p1, r_base=2.8, r_tip=1.5)


# ---------------------------------------------------------------------------
# 3. Front Little Raised Hands & Short Stubby Striped Legs + Jellybean Boots
# ---------------------------------------------------------------------------
def build_arms_and_legs(g):
    # A. Cute front little raised hands/paws tucked cheerfully on the orange chest!
    # Right (-X): red-white striped sleeve + glossy yellow mitten hand
    # Left (+X): green-white striped sleeve + glossy purple mitten hand
    hand_specs = [
        (-1, STRIPE_RED, BOOT_YELLOW, V((-58.0, -296.0, 178.0)), V((-76.0, -334.0, 168.0))),
        (1, STRIPE_GREEN, BOOT_PURPLE, V((58.0, -296.0, 178.0)), V((80.0, -338.0, 174.0))),
    ]
    for s, scol, hcol, p0, p1 in hand_specs:
        add_banded_leg_tube(g, p0, p1, 13.5, 11.8, scol, CREAM_HI, n=7)
        hc = p1 + V((s * 6.0, -14.0, -1.0))
        h_dk = tint(hcol, "2d1222", 0.30)
        h_hi = tint(hcol, "ffffff", 0.44)
        g.egg(
            hc,
            (21.0, 24.5, 19.5),
            lambda q, dk=h_dk, bs=hcol, hi=h_hi: tint(
                tint(dk, bs, smooth(q.z * 0.6 + 0.55)),
                hi,
                smooth(q.z * 0.5 - q.y * 0.4) * 0.55,
            ),
            "Root",
            10,
            7,
            rot=rotation(z=s * 18.0),
        )
        g.egg(hc + V((s * 6.0, -14.0, 9.0)), (4.8, 5.8, 3.2), "ffffff", "Root", 6, 4)

    # B. Eight pairs of SHORT, CHUBBY horizontal-striped candy legs + sculpted jellybean boots!
    # Every single leg has a cute short ~32mm exposed striped stalk hugging right under its segment!
    # Pairs 1, 2 (front) and Pair 8 (rear) plant cleanly at Z=0; mid pairs arch naturally with the hump!
    leg_pairs = [
        # (y, top_z, boot_floor_z, x_top, x_boot, pitch_deg, stripe_R, boot_R, stripe_L, boot_L, scale)
        (-236.0, 82.0, 0.0, 48.0, 60.0, 0.0, STRIPE_RED, BOOT_BLUE, STRIPE_RED, BOOT_ORANGE, 1.04),
        (-152.0, 84.0, 0.0, 56.0, 68.0, 0.0, STRIPE_GREEN, BOOT_YELLOW, STRIPE_GREEN, BOOT_PURPLE, 1.04),
        (-66.0, 114.0, 32.0, 54.0, 66.0, 8.0, STRIPE_YELLOW, BOOT_RED, STRIPE_YELLOW, BOOT_CORAL, 1.00),
        (30.0, 168.0, 88.0, 52.0, 62.0, 12.0, STRIPE_PINK, BOOT_BLUE, STRIPE_PINK, BOOT_MINT, 1.00),
        (140.0, 194.0, 114.0, 48.0, 60.0, 10.0, STRIPE_YELLOW, BOOT_GREEN, STRIPE_YELLOW, BOOT_YELLOW, 1.00),
        (238.0, 174.0, 92.0, 50.0, 60.0, 8.0, STRIPE_PINK, BOOT_ORANGE, STRIPE_PINK, BOOT_BLUE, 1.00),
        (302.0, 128.0, 48.0, 48.0, 58.0, 6.0, STRIPE_PINK, BOOT_PURPLE, STRIPE_TEAL, BOOT_MINT, 0.96),
        (376.0, 80.0, 0.0, 44.0, 54.0, 0.0, STRIPE_TEAL, BOOT_RED, STRIPE_PINK, BOOT_YELLOW, 0.96),
    ]
    for y, tz, fz, xt, xb, pitch, sr, br, sl, bl, sc in leg_pairs:
        for s, scol, bcol in [(-1, sr, br), (1, sl, bl)]:
            p0 = V((s * xt, y, tz))
            p1 = V((s * xb, y - 4.0, fz + 24.0 * sc))
            add_banded_leg_tube(g, p0, p1, 14.5 * sc, 12.8 * sc, scol, CREAM_HI, n=7)
            add_jellybean_boot(
                g,
                ankle_pos=V((s * xb, y - 6.0, fz)),
                boot_col=bcol,
                side_sign=s,
                yaw_deg=14.0,
                pitch_deg=pitch,
                scale=sc,
            )


def build():
    g = CandyShowcase("red_worm", unit=0.001, triangle_budget=18000)

    build_head_and_antennae(g)
    build_dessert_segments(g)
    build_pink_open_donut(g)
    build_rear_dessert_segments(g)
    build_arms_and_legs(g)

    g.export_showcase(target_height=620, ground=True)


if __name__ == "__main__":
    build()
