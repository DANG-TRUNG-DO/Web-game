"""Khủng Long Gai (khunglonggai) — Showcase Static 3D Model v2 (3-star Epic L_size).

Zero-decimation build using CandyShowcase (raw_tris <= 18,000), matched closely to:
  assets/art/creatures/candy_creature/formatted/3star/L_size/khunglonggai_x.webp

Refinements in v2 (from v1 5-view visual QA):
1. Glaze cap shrunk & lifted (z=442, rz=88) so ALL 2x4 beveled chocolate-bar tablets,
   the full golden flank waffle patch, and the full triangular digestive crumb stay
   100% exposed and crisp with ZERO swallowing!
2. Flank waffle patch & triangular crumb moved cleanly outward along exact body normal
   so they sit flush on top of the chocolate bar without clipping.
3. Dorsal plates: raised & fanned out slightly, taller middle golden waffle plates peeking
   clearly between the 3 thick iced cookie plates (pink, cream, pink). Puffy dripping icing
   and larger sprinkles (r=4.6) on BOTH faces of every iced plate.
4. Scalloped digestive biscuit hip/shoulder patches repositioned cleanly OUTSIDE the lower
   chocolate shell rim so the full round cookie frames each wafer leg top!
5. Wafer-roll leg stripes widened (stripe_period=50 instead of 20) into classic gentle
   diagonal wafer-roll spirals instead of tight tiger bands.
6. Head enlarged ~18%, plumper snout & bigger open smile with clearly visible buck teeth
   and curled pink tongue; eyes shifted outward/up/forward for stronger side readability;
   chocolate bangs smoothed; bigger colorful sprinkles.
7. Whipped cream dollop made plumper & brighter pink/cream soft-serve swirl seated high on
   the neck glaze.
8. Tail pink/cream marshmallow braid pushed outward/upward and thickened dramatically so it
   hugs the entire upper tail spine cleanly from all 5 views; tail candy-cane spikes ~10%
   thicker for tabletop readability.
9. Gumdrop feet plumped slightly with clearer rounded cream toes and brighter gloss dots;
   Oreo cuffs thickened slightly so the white cream filling pops.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; +deg pitches DOWN.
"""

import sys
from math import cos, pi, sin, sqrt
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    SPRINKLES,
    WHITE,
    V,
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
    add_candy_cane,
    add_chocolate_tablet,
    add_goofy_eye,
    add_oreo,
    add_scalloped_biscuit_patch,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)
from mathutils import Matrix

# Palette tuned directly to khunglonggai_x.webp
SHELL_CORE = "5e3120"
SHELL_CRUMB = "7c442c"
GLAZE_MAIN = "6a3421"
GLAZE_HI = "8a4b32"
GLAZE_EDGE = "4e2315"

TAB_TRENCH = "3f1c11"
TAB_BASE = "6c3722"
TAB_MID = "8a4b31"
TAB_TOP = "a86445"

WAFER_FACE = "fff0ca"    # warm bright neutral tint so pastry() grid stays golden
WAFER_EDGE = "b87a38"
COOKIE_FACE = "ffe8c0"   # warm bright neutral tint so pastry(holes=True) stays golden
COOKIE_SOLID = "e8ae65"
COOKIE_LT = "f6ce88"
COOKIE_RIM = "b87536"

BELLY_LT = "f8d99e"
BELLY_DK = "cb8c4d"

ICING_PINK = "ff96b6"
ICING_PINK_HI = "ffcbd9"
ICING_PINK_EDGE = "dc648b"
ICING_CREAM = "fff9ec"
ICING_CREAM_HI = "ffffff"
ICING_CREAM_EDGE = "e6d0ae"

WHIP_PINK = "ff94b8"
WHIP_CREAM = "fffaf0"
MARSH_PINK = "ff9ec0"
MARSH_CREAM = "fff8e8"

MOUTH_DARK = "4a1824"
TONGUE_COL = "f77a9b"
TONGUE_HI = "ffb0c6"
TONGUE_LINE = "c9496e"

EYE_LEFT_IRIS = "56687f"   # near side (+X) dark slate-blue pupil look from ref
EYE_LEFT_RIM = "2a3340"
EYE_RIGHT_IRIS = "67b8f0"  # far side (-X) bright sky-blue iris from ref
EYE_RIGHT_RIM = "2b5c8c"

CANE_TIP = "df4150"

# Foot jelly colors: (base, highlight, toe_color)
FOOT_ORANGE = ("f28836", "ffc67d", "fff4de")
FOOT_PURPLE = ("a15cbc", "d5a4eb", "fff4de")
FOOT_PINK = ("ed6278", "ffaab8", "fff4de")
FOOT_YELLOW = ("f7c234", "ffeb96", "fff6e0")

# Torso ellipsoid parameters (mm)
BODY_C = V((0.0, 18.0, 344.0))
RX, RY, RZ = 192.0, 272.0, 170.0


def body_pos_nrm(side, ny, nz, out=0.0):
    """Exact point and unit outward normal on the domed torso ellipsoid."""
    r2 = min(0.95, ny * ny + nz * nz)
    nx = side * sqrt(max(0.04, 1.0 - r2))
    q = V((nx, ny, nz))
    p = V((BODY_C.x + q.x * RX, BODY_C.y + q.y * RY, BODY_C.z + q.z * RZ))
    nrm = V((q.x / RX, q.y / RY, q.z / RZ)).normalized()
    return p + nrm * out, nrm


def mat_from_x_normal(nrm, up_hint=Z):
    """Orthonormal basis whose local +X is nrm, +Z aligns toward up_hint."""
    nx = V(nrm).normalized()
    uh = V(up_hint)
    if abs(nx.dot(uh.normalized())) > 0.94:
        uh = Y
    ny = uh.cross(nx).normalized()
    nz = nx.cross(ny).normalized()
    return Matrix((nx, ny, nz)).transposed()


def add_slab_profile(g, center, rot_mat, profile_yz, thick, face_col, edge_col, uv_fn=None, bevel_frac=0.20):
    """Loft a thick beveled polygon plate centered on local X=0 from a CCW (y, z) outline."""
    center = V(center)
    h = thick * 0.5
    cy = sum(p[0] for p in profile_yz) / len(profile_yz)
    cz = sum(p[1] for p in profile_yz) / len(profile_yz)

    def ring_pts(x_off, scale_yz, col, use_uv):
        row = []
        for py, pz in profile_yz:
            ly = cy + (py - cy) * scale_yz
            lz = cz + (pz - cz) * scale_yz
            q = V((x_off, ly, lz))
            uv = uv_fn(ly, lz) if (use_uv and uv_fn) else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ q, col, "Root", uv))
        return row

    rows = [
        ring_pts(-h, 1.0 - bevel_frac * 0.55, face_col, True),
        ring_pts(-h * 0.72, 1.0, edge_col, False),
        ring_pts(h * 0.72, 1.0, edge_col, False),
        ring_pts(h, 1.0 - bevel_frac * 0.55, face_col, True),
    ]
    g.loft(rows)


def add_icing_cap_on_plate(g, center, rot_mat, width, height, plate_thick, icing_col, icing_hi, icing_edge, side, seed=0):
    """Puffy scalloped dripping icing layer hugging one face of a Stegosaurus biscuit plate."""
    half_w = width * 0.45
    drips = 3
    outline = [
        (0.0, height * 0.96),
        (half_w * 0.44, height * 0.78),
        (half_w * 0.80, height * 0.56),
        (half_w * 0.95, height * 0.34),
    ]
    drip_steps = drips * 2 + 1
    for i in range(drip_steps):
        t = i / (drip_steps - 1)
        yy = half_w * 0.90 * (1.0 - 2.0 * t)
        if i % 2 == 0:
            zz = height * (0.20 + 0.06 * sin(i * 1.9 + seed))
        else:
            zz = height * (0.36 + 0.05 * cos(i * 2.3 + seed))
        outline.append((yy, zz))
    outline.extend([
        (-half_w * 0.95, height * 0.34),
        (-half_w * 0.80, height * 0.56),
        (-half_w * 0.44, height * 0.78),
    ])

    cy = 0.0
    cz = height * 0.56
    base_x = side * (plate_thick * 0.40)
    mid_x = side * (plate_thick * 0.50 + 7.5)
    outer_x = side * (plate_thick * 0.50 + 13.5)

    def make_ring(lx, scale_yz, col):
        row = []
        for py, pz in outline:
            ly = cy + (py - cy) * scale_yz
            lz = cz + (pz - cz) * scale_yz
            row.append(g.point(center + rot_mat @ V((lx, ly, lz)), col, "Root"))
        return row

    rows = [
        make_ring(base_x, 1.0, icing_edge),
        make_ring(mid_x, 1.04, icing_col),
        make_ring(outer_x, 0.88, icing_hi),
    ]
    if side < 0:
        rows.reverse()
    g.loft(rows)

    sprinkle_pts = [
        (0.02, 0.78, 0.35),
        (-0.28, 0.64, -0.5),
        (0.28, 0.61, 0.85),
        (-0.46, 0.45, 0.25),
        (0.04, 0.51, -0.8),
        (0.42, 0.42, -0.35),
        (-0.18, 0.37, 1.1),
        (0.20, 0.33, 0.4),
    ]
    for k, (fy, fz, ang) in enumerate(sprinkle_pts):
        ly = fy * half_w
        lz = fz * height
        lx = side * (plate_thick * 0.50 + 14.5)
        d = rot_mat @ V((0.0, 19.0 * cos(ang), 19.0 * sin(ang)))
        col = SPRINKLES[(k + seed) % len(SPRINKLES)]
        add_sprinkle_pill(g, center + rot_mat @ V((lx, ly, lz)), d, col, r=4.6, n=5)


def add_iced_stego_plate(g, base_center, rot_mat, width, height, thick, icing_col, icing_hi, icing_edge, seed=0):
    hw = width * 0.5
    profile = [
        (-hw * 0.58, -38.0),
        (hw * 0.58, -38.0),
        (hw * 0.94, height * 0.30),
        (hw * 0.82, height * 0.58),
        (hw * 0.40, height * 0.83),
        (0.0, height),
        (-hw * 0.40, height * 0.83),
        (-hw * 0.82, height * 0.58),
        (-hw * 0.94, height * 0.30),
    ]
    add_slab_profile(
        g,
        base_center,
        rot_mat,
        profile,
        thick,
        COOKIE_SOLID,
        COOKIE_RIM,
        uv_fn=lambda y, z: pastry(y, z, 28, holes=True),
        bevel_frac=0.18,
    )
    for s in (1, -1):
        add_icing_cap_on_plate(
            g, base_center, rot_mat, width, height, thick, icing_col, icing_hi, icing_edge, s, seed=seed + (0 if s > 0 else 3)
        )


def add_waffle_stego_plate(g, base_center, rot_mat, width, height, thick=20.0):
    hw = width * 0.5
    profile = [
        (-hw * 0.56, -40.0),
        (hw * 0.56, -40.0),
        (hw * 0.98, height * 0.38),
        (hw * 0.72, height * 0.76),
        (0.0, height),
        (-hw * 0.72, height * 0.76),
        (-hw * 0.98, height * 0.38),
    ]
    add_slab_profile(
        g,
        base_center,
        rot_mat,
        profile,
        thick,
        WAFER_FACE,
        WAFER_EDGE,
        uv_fn=lambda y, z: pastry(y, z, 22, holes=False),
        bevel_frac=0.18,
    )


def add_triangle_crumb(g, center, rot_mat, size=68.0, thick=16.0):
    r = size * 0.56
    profile = [
        (-r * 0.86, -r * 0.48),
        (r * 0.90, -r * 0.42),
        (r * 0.10, r * 0.94),
    ]
    add_slab_profile(
        g,
        center,
        rot_mat,
        profile,
        thick,
        COOKIE_FACE,
        COOKIE_RIM,
        uv_fn=lambda y, z: pastry(y, z, 24, holes=True),
        bevel_frac=0.22,
    )


def add_flank_waffle_patch(g, center, rot_mat, sy=102.0, sz=134.0, thick=18.0):
    hy, hz = sy * 0.5, sz * 0.5
    profile = [
        (-hy, -hz),
        (hy, -hz),
        (hy, hz),
        (-hy, hz),
    ]
    add_slab_profile(
        g,
        center,
        rot_mat,
        profile,
        thick,
        WAFER_FACE,
        WAFER_EDGE,
        uv_fn=lambda y, z: pastry(y, z, 21, holes=False),
        bevel_frac=0.16,
    )


def add_whipped_dollop(g, base_pos, height=74.0, r_base=37.0):
    """Plump pink-and-cream swirled soft-serve frosting rosette sitting proudly on neck glaze."""
    base_pos = V(base_pos)
    rows = []
    rings = 8
    segs = 14
    for j in range(rings):
        t = j / (rings - 1)
        z_off = height * t
        y_curl = 7.0 * (t ** 2.0)
        # Keep belly fat and curl smoothly to a cute peaked tip
        r = max(1.8, r_base * sin((1.0 - t * 0.88) * pi * 0.62) * (1.0 + 0.10 * sin(t * pi * 3.0)))
        row = []
        for a in angles(segs):
            flute = 1.0 + 0.22 * cos(6.0 * a + t * 5.8)
            px = r * flute * cos(a)
            py = r * flute * sin(a) + y_curl
            col = tint(WHIP_PINK, WHIP_CREAM, smooth(0.5 + 0.5 * sin(2.0 * a + t * 6.0)))
            row.append(g.point(base_pos + V((px, py, z_off)), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_gumdrop_foot(g, center, foot_colors, yaw_deg=0.0, rx=50.0, ry=56.0, rz=42.0):
    """Plump translucent-look frosted gumdrop foot with bright gloss dot and 3 cream toes."""
    base_col, hi_col, toe_col = foot_colors
    center = V(center)
    rm = rotation(x=0.0, y=0.0, z=yaw_deg)

    def col_fn(q):
        return tint(base_col, hi_col, smooth(q.z * 0.72 + 0.36 - 0.14 * q.y))

    g.egg(center, (rx, ry, rz), col_fn, "Root", 12, 8, rot=rm, shape=0.78)
    g.egg(center + rm @ V((rx * 0.35, -ry * 0.42, rz * 0.48)), 8.2, "ffffff", "Root", 6, 4)

    for ti in (-1, 0, 1):
        toe_base = center + rm @ V((ti * (rx * 0.48), -ry * 0.70, -rz * 0.40))
        toe_tip = center + rm @ V((ti * (rx * 0.56), -ry * 1.04, -rz * 0.50))
        g.tube([toe_base, toe_tip], [12.5, 7.0], toe_col, "Root", n=7)
        g.egg(toe_tip, 7.0, toe_col, "Root", 6, 4)


def build():
    g = CandyShowcase("khunglonggai", triangle_budget=18000)

    # =====================================================================
    # 1. BODY: Chunky brownie/chocolate-bar shell + striped wafer belly
    # =====================================================================
    g.egg(
        BODY_C,
        (RX, RY, RZ),
        lambda q: tint(SHELL_CORE, SHELL_CRUMB, smooth(0.5 + 0.5 * sin(q.x * 6.0 + q.y * 5.0 + q.z * 6.0)) * 0.45),
        "Root",
        22,
        12,
        shape=0.90,
    )
    # Warm golden striped wafer underbelly tucked neatly under the chocolate rim
    g.egg(
        V((0.0, 2.0, 234.0)),
        (170.0, 252.0, 88.0),
        lambda q: tint(BELLY_DK, BELLY_LT, smooth(0.60 + 0.40 * sin(q.y * 14.0))),
        "Root",
        18,
        8,
        shape=0.90,
    )
    # Subtle brownie sponge edge caps front (-Y) and rear (+Y) — lifted on front so tan chest peeks out
    for end_s in (-1, 1):
        ez = 342.0 if end_s < 0 else 318.0
        erz = 74.0 if end_s < 0 else 92.0
        end_c = V((0.0, BODY_C.y + end_s * 240.0, ez))
        g.egg(end_c, (104.0, 38.0, erz), SHELL_CORE, "Root", 12, 7)
        for k in range(4):
            a = -0.9 + k * 0.62
            cp = end_c + V((82.0 * sin(a), end_s * 28.0, 48.0 * cos(a) - 12.0))
            g.egg(cp, 8.5, COOKIE_SOLID if k % 2 == 0 else SHELL_CRUMB, "Root", 6, 4)

    # Raised beveled chocolate-bar tablets wrapping BOTH flanks (2 full rows x 4 cols)
    for side, _ in SIDES:
        row_specs = [
            (-0.24, 108.0, 84.0),
            (0.18, 108.0, 82.0),
        ]
        for row_i, (nz, sy_t, sz_t) in enumerate(row_specs):
            for col_i, ny in enumerate([-0.57, -0.19, 0.19, 0.57]):
                p, nrm = body_pos_nrm(side, ny, nz, out=-6.0)
                rot_m = mat_from_x_normal(nrm, up_hint=Z)
                scale_end = 0.85 if col_i in (0, 3) else 1.0
                add_chocolate_tablet(
                    g,
                    p,
                    rot_m,
                    sy=sy_t * scale_end,
                    sz=sz_t,
                    depth=24.0,
                    normal_axis="x",
                    normal_sign=1,
                    trench_col=TAB_TRENCH,
                    base_col=TAB_BASE,
                    mid_col=TAB_MID,
                    top_col=TAB_TOP if (row_i + col_i) % 2 == 0 else TAB_MID,
                )

        # Signature golden waffle-grid rectangular patch sitting completely ON TOP of tablets
        wp, wnrm = body_pos_nrm(side, -0.02, 0.08, out=25.0)
        wrot = mat_from_x_normal(wnrm, up_hint=V((0.0, 0.22, 1.0)))
        add_flank_waffle_patch(g, wp, wrot, sy=102.0, sz=134.0, thick=19.0)

        # Small golden triangular pinhole-cookie crumb clear of glaze drips
        tp, tnrm = body_pos_nrm(side, 0.36, 0.26, out=25.0)
        trot = mat_from_x_normal(tnrm, up_hint=V((0.0, -0.42, 1.0)))
        add_triangle_crumb(g, tp, trot, size=72.0, thick=16.0)

    # =====================================================================
    # 2. MELTED CHOCOLATE GLAZE CAP (Higher & tighter so tablets stay crisp!)
    # =====================================================================
    glaze_c = V((0.0, 18.0, 444.0))
    glaze_rx, glaze_ry, glaze_rz = 178.0, 246.0, 86.0
    g.egg(
        glaze_c,
        (glaze_rx, glaze_ry, glaze_rz),
        lambda q: tint(GLAZE_EDGE, GLAZE_HI, smooth(q.z * 0.72 + 0.38)),
        "Root",
        22,
        10,
        shape=0.90,
    )
    # Crisp scalloped drips ONLY along upper ridge (not covering the chocolate bar grid!)
    n_drips = 22
    for i, a in enumerate(angles(n_drips)):
        dx = glaze_rx * 0.96 * cos(a)
        dy = glaze_c.y + glaze_ry * 0.95 * sin(a)
        drip_len = 36.0 + 24.0 * (0.5 + 0.5 * sin(i * 2.5 + 0.3))
        drip_w = 22.0 + 7.0 * (0.5 + 0.5 * cos(i * 1.9))
        dz = glaze_c.z - 8.0 - drip_len * 0.32
        g.egg(
            V((dx, dy, dz)),
            (drip_w, drip_w, drip_len * 0.62),
            lambda q: tint(GLAZE_EDGE, GLAZE_MAIN, smooth(q.z * 0.5 + 0.5)),
            "Root",
            7,
            4,
        )

    # Colorful sprinkle pills embedded cleanly on the glaze dome
    for i in range(26):
        t = (i + 0.5) / 26.0
        a = i * 2.39996
        r = 0.36 + 0.56 * sqrt(t)
        sx = glaze_rx * 0.88 * r * cos(a)
        sy = glaze_c.y + glaze_ry * 0.88 * r * sin(a)
        inside = max(0.05, 1.0 - (sx / glaze_rx) ** 2 - ((sy - glaze_c.y) / glaze_ry) ** 2)
        sz = glaze_c.z + glaze_rz * sqrt(inside) + 2.0
        tang = V((cos(a + 1.25), sin(a + 1.25), 0.0)).normalized()
        nrm = V((sx / (glaze_rx ** 2), (sy - glaze_c.y) / (glaze_ry ** 2), (sz - glaze_c.z) / (glaze_rz ** 2))).normalized()
        tang = (tang - nrm * tang.dot(nrm)).normalized()
        add_sprinkle_pill(g, V((sx, sy, sz)), tang * 20.0, SPRINKLES[i % len(SPRINKLES)], r=4.6, n=5)

    # =====================================================================
    # 3. DORSAL CREST PLATES (Staggered double row from surface + normal)
    # =====================================================================
    def seat_plate_on_glaze(x, y):
        inside = max(0.04, 1.0 - (x / glaze_rx) ** 2 - ((y - glaze_c.y) / glaze_ry) ** 2)
        z = glaze_c.z + glaze_rz * sqrt(inside)
        return V((x, y, z))

    # Hero LEFT (+X) row: 3 thick iced Stegosaurus biscuit plates (pink, cream, pink)
    iced_specs = [
        (42.0, -110.0, 134.0, 158.0, 26.0, ICING_PINK, ICING_PINK_HI, ICING_PINK_EDGE, -18.0, 12.0, 1),
        (44.0, 22.0, 160.0, 208.0, 28.0, ICING_CREAM, ICING_CREAM_HI, ICING_CREAM_EDGE, -2.0, 11.0, 4),
        (40.0, 146.0, 130.0, 154.0, 26.0, ICING_PINK, ICING_PINK_HI, ICING_PINK_EDGE, 18.0, 12.0, 7),
    ]
    for px, py, pw, ph, pth, ic, ihi, ie, pitch, roll, seed in iced_specs:
        bp = seat_plate_on_glaze(px, py)
        add_iced_stego_plate(g, bp, rotation(x=pitch, y=roll, z=0.0), pw, ph, pth, ic, ihi, ie, seed=seed)

    # Far RIGHT (-X) row: 5 tall golden waffle-grid diamond plates clearly peeking between iced plates!
    waffle_specs = [
        (-42.0, -172.0, 82.0, 114.0, -28.0, -14.0),
        (-46.0, -112.0, 92.0, 146.0, -18.0, -12.0),
        (-48.0, -44.0, 112.0, 206.0, -7.0, -10.0),
        (-46.0, 86.0, 112.0, 212.0, 10.0, -10.0),
        (-40.0, 188.0, 86.0, 124.0, 24.0, -14.0),
    ]
    for wx, wy, ww, wh, pitch, roll in waffle_specs:
        bp = seat_plate_on_glaze(wx, wy)
        add_waffle_stego_plate(g, bp, rotation(x=pitch, y=roll, z=0.0), ww, wh, thick=20.0)

    # =====================================================================
    # 4. NECK, WHIPPED CREAM DOLLOP, ENLARGED HEAD & GOOFY FACE (-Y is front)
    # =====================================================================
    neck_pts = [
        V((0.0, -212.0, 326.0)),
        V((0.0, -278.0, 342.0)),
        V((0.0, -346.0, 370.0)),
        V((0.0, -396.0, 400.0)),
    ]
    g.tube(
        neck_pts,
        [68.0, 56.0, 48.0, 48.0],
        lambda t, a: tint(BELLY_DK, COOKIE_LT, smooth(0.52 + 0.48 * sin(t * 15.0 + 0.4))),
        "Root",
        n=14,
        steps=2,
    )
    # Melted chocolate glaze draped over upper neck
    g.egg(
        V((0.0, -274.0, 372.0)),
        (60.0, 74.0, 44.0),
        lambda q: tint(GLAZE_EDGE, GLAZE_HI, smooth(q.z * 0.7 + 0.35)),
        "Root",
        12,
        7,
    )
    for i, (sx, sy, sz, ang) in enumerate([
        (-28, -262, 408, 0.4), (26, -276, 406, -0.5), (4, -252, 415, 0.9),
        (-36, -292, 396, -0.3), (36, -258, 404, 0.6),
    ]):
        add_sprinkle_pill(g, V((sx, sy, sz)), V((15 * cos(ang), 15 * sin(ang), 2)), SPRINKLES[(i + 2) % len(SPRINKLES)], r=4.0, n=5)

    # Dark chocolate collar ring encircling mid-neck
    g.ring(V((0.0, -326.0, 362.0)), 52.0, 11.0, GLAZE_EDGE, "Root", rot=rotation(x=66), n=16, m=8)

    # Plump swirled pink-and-cream whipped frosting dollop clearly perched on top of the neck
    add_whipped_dollop(g, V((0.0, -290.0, 408.0)), height=74.0, r_base=37.0)
    # Tiny cream cookie nub peeking right in front of dollop
    g.cone(V((0.0, -342.0, 412.0)), V((0.0, -348.0, 446.0)), 13.5, 3.5, COOKIE_LT, "Root", n=7)

    # Enlarged bulbous golden-cookie head (smooth warm cookie shade so eyes & nostrils read crisp!)
    head_c = V((0.0, -438.0, 410.0))
    g.egg(
        head_c,
        (86.0, 96.0, 74.0),
        lambda q: tint(COOKIE_SOLID, COOKIE_LT, smooth(q.z * 0.65 + 0.45 - 0.15 * q.y)),
        "Root",
        18,
        10,
    )
    snout_c = head_c + V((0.0, -80.0, -16.0))
    g.egg(
        snout_c,
        (64.0, 62.0, 44.0),
        lambda q: tint(COOKIE_SOLID, COOKIE_LT, smooth(q.z * 0.6 + 0.5)),
        "Root",
        14,
        8,
    )

    # Glossy chocolate frosting hair cap with smooth bangs framing crown & forehead
    g.egg(
        head_c + V((0.0, 10.0, 34.0)),
        (89.0, 95.0, 50.0),
        lambda q: tint(GLAZE_EDGE, GLAZE_HI, smooth(q.z * 0.72 + 0.36)),
        "Root",
        16,
        8,
    )
    for i, a in enumerate(angles(10)):
        dx = 81.0 * cos(a)
        dy = head_c.y + 10.0 + 86.0 * sin(a)
        dz = head_c.z + 28.0 - (9.0 if abs(sin(a)) < 0.7 else 4.0)
        g.egg(V((dx, dy, dz)), (19.0, 19.0, 20.0 + 6.0 * (i % 2)), GLAZE_MAIN, "Root", 6, 4)
    # Colorful sprinkles across the chocolate hair cap
    for i in range(10):
        a = -pi * 0.85 + i * 0.56
        sp = head_c + V((54.0 * cos(a), 54.0 * sin(a) + 8.0, 76.0 - 7.0 * (i % 2)))
        add_sprinkle_pill(g, sp, V((16.0 * cos(a + 1.0), 16.0 * sin(a + 1.0), 2.0)), SPRINKLES[(i + 1) % len(SPRINKLES)], r=4.2, n=5)

    # Two cute red-and-white candy cane horns curling outward from top of the head
    for side, _ in SIDES:
        add_candy_cane(
            g,
            head_c + V((side * 34.0, -4.0, 62.0)),
            rotation(x=-10.0, y=side * 24.0, z=0.0 if side > 0 else 180.0),
            scale=0.78,
            r_base=14.8,
            stripe_period=28,
            tip_col=CANE_TIP,
        )

    # Bulging forward-stacked goofy eyes — shifted outward/forward/up for strong 3/4 read
    add_goofy_eye(
        g,
        head_c + V((54.0, -56.0, 24.0)),
        r=29.0,
        iris_col=EYE_LEFT_IRIS,
        iris_rim=EYE_LEFT_RIM,
        look_dir=(0.48, -0.86, 0.14),
        side_sign=1,
        iris_scale=0.38,
        dark_pupil=0.19,
        sclera_n=18,
        sclera_m=10,
    )
    add_goofy_eye(
        g,
        head_c + V((-54.0, -56.0, 26.0)),
        r=28.0,
        iris_col=EYE_RIGHT_IRIS,
        iris_rim=EYE_RIGHT_RIM,
        look_dir=(-0.48, -0.86, 0.18),
        side_sign=-1,
        iris_scale=0.42,
        dark_pupil=0.18,
        sclera_n=18,
        sclera_m=10,
    )

    # Cute dark recessed nostrils on snout tip
    for side, _ in SIDES:
        g.egg(snout_c + V((side * 23.0, -55.0, 12.0)), (6.5, 4.2, 7.5), GLAZE_EDGE, "Root", 6, 4)

    # Wide happy open mouth cavity, rounded lower jaw, 2 big buck teeth, playful pink tongue
    mouth_c = head_c + V((0.0, -90.0, -40.0))
    g.egg(mouth_c, (46.0, 34.0, 25.0), MOUTH_DARK, "Root", 10, 6)
    g.egg(head_c + V((0.0, -82.0, -61.0)), (52.0, 44.0, 19.0), COOKIE_SOLID, "Root", 12, 6)
    # Two chunky white square buck teeth clearly hanging from upper front lip
    for side, _ in SIDES:
        g.box(head_c + V((side * 13.0, -120.0, -34.0)), (18.0, 11.0, 23.0), 3.5, WHITE, "Root")
    # Playful pink tongue draped out cleanly to front-left (+X, -Y)
    t_pts = [
        mouth_c + V((10.0, -10.0, -4.0)),
        mouth_c + V((22.0, -30.0, -14.0)),
        mouth_c + V((26.0, -38.0, -34.0)),
    ]
    g.tube(
        t_pts,
        [(19.0, 8.8), (17.5, 7.6), (13.0, 6.2)],
        lambda t, a: tint(TONGUE_LINE, TONGUE_HI, smooth(0.5 + 0.5 * sin(a))),
        "Root",
        n=8,
        steps=2,
    )
    g.egg(t_pts[-1], (13.0, 10.0, 6.5), TONGUE_COL, "Root", 6, 4)

    # =====================================================================
    # 5. TAIL (Wafer-grid sweep + prominent marshmallow braid + candy-cane spikes)
    # =====================================================================
    tail_pts = [
        V((0.0, 248.0, 318.0)),
        V((0.0, 338.0, 346.0)),
        V((0.0, 424.0, 412.0)),
        V((0.0, 482.0, 504.0)),
        V((0.0, 514.0, 604.0)),
    ]
    tail_r = [62.0, 48.0, 36.0, 25.0, 9.5]
    t_smooth = spline(tail_pts, 3)
    r_smooth = spline([V((r, 0, 0)) for r in tail_r], 3)
    tail_rows = []
    acc_len = 0.0
    prev_axis = V((1.0, 0.0, 0.0))
    for i, p in enumerate(t_smooth):
        if i:
            acc_len += (p - t_smooth[i - 1]).length
        prev = t_smooth[max(0, i - 1)]
        nxt = t_smooth[min(len(t_smooth) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        axis = (prev_axis - tang * prev_axis.dot(tang)).normalized()
        prev_axis = axis
        other = tang.cross(axis)
        rad = max(2.0, r_smooth[i].x)
        row = []
        for a in angles(10):
            q = axis * (rad * cos(a)) + other * (rad * sin(a))
            uv = pastry(acc_len * 0.72, rad * (a - pi) * 0.65, 22, holes=False)
            row.append(g.point(p + q, WAFER_FACE, "Root", uv))
        tail_rows.append(row)
    g.loft(tail_rows)

    # Prominent thick 2-strand pink & cream marshmallow braid riding proudly along upper tail spine
    braid_path = [
        V((0.0, 256.0, 384.0)),
        V((0.0, 330.0, 404.0)),
        V((0.0, 412.0, 456.0)),
    ]
    add_twisted_rope(
        g,
        braid_path,
        [52.0, 46.0, 36.0],
        [MARSH_PINK, MARSH_CREAM],
        turns=2.3,
        steps=4,
        n=6,
        shade_col="d899ad",
    )

    # Tiny golden waffle diamond perched cleanly above the marshmallow braid near rump
    add_waffle_stego_plate(
        g,
        V((-16.0, 342.0, 438.0)),
        rotation(x=34.0, y=-10.0, z=0.0),
        width=62.0,
        height=82.0,
        thick=18.0,
    )

    # 4 thicker straight diagonal-striped candy-cane thagomizer spikes (2 per side)
    spike_specs = [
        (V((14.0, 448.0, 458.0)), V((96.0, 480.0, 518.0)), 13.0),
        (V((12.0, 486.0, 518.0)), V((86.0, 516.0, 594.0)), 11.8),
    ]
    for s_base, s_tip, s_r in spike_specs:
        for side, _ in SIDES:
            b = V((side * s_base.x, s_base.y, s_base.z))
            tp = V((side * s_tip.x, s_tip.y, s_tip.z))
            g.tube([b, b.lerp(tp, 0.5), tp], [s_r, s_r * 0.96, s_r * 0.80], WHITE, "Root", n=8, steps=1, stripe=30)
            g.egg(tp, s_r * 0.80, CANE_TIP, "Root", 6, 4)

    # =====================================================================
    # 6. LEGS (Clean outside scalloped cookie joints + wide-spiral wafer sticks)
    # =====================================================================
    # (hip_x, hip_y, hip_z, knee_x, knee_y, knee_z, foot_x, foot_y, foot_z, foot_colors, yaw_deg)
    legs = [
        (-138.0, -138.0, 260.0, -162.0, -174.0, 146.0, -162.0, -216.0, 42.0, FOOT_YELLOW, -10.0),
        (138.0, -108.0, 262.0, 158.0, -112.0, 146.0, 156.0, -116.0, 42.0, FOOT_PINK, 6.0),
        (-142.0, 108.0, 260.0, -160.0, 100.0, 144.0, -158.0, 92.0, 42.0, FOOT_PURPLE, -4.0),
        (142.0, 146.0, 260.0, 162.0, 184.0, 146.0, 160.0, 226.0, 42.0, FOOT_ORANGE, 12.0),
    ]
    for hx, hy, hz, kx, ky, kz, fx, fy, fz, fcols, fyaw in legs:
        side = 1 if hx > 0 else -1
        hip_p = V((hx, hy, hz))
        knee_p = V((kx, ky, kz))
        foot_p = V((fx, fy, fz))

        # Round scalloped digestive biscuit joint seated flush on curved lower shell surface!
        ny_h = max(-0.82, min(0.82, (hy - BODY_C.y) / RY))
        nz_h = max(-0.68, min(0.20, (hz - BODY_C.z) / RZ))
        surf_p, surf_nrm = body_pos_nrm(side, ny_h, nz_h, out=10.0)
        patch_rot = mat_from_x_normal(surf_nrm, up_hint=Z)
        add_scalloped_biscuit_patch(
            g,
            surf_p,
            patch_rot,
            rx=56.0,
            rz=56.0,
            thick=18.0,
            lobes=12,
            out_sign=1,
            n=16,
        )

        # Smooth wide-spiral diagonal-striped wafer-roll leg shaft seated cleanly into biscuit hub
        leg_top = surf_p - surf_nrm * 16.0 + V((0.0, 0.0, -6.0))
        g.wafer_stick(
            [leg_top, knee_p, foot_p + V((0.0, 0.0, 18.0))],
            [35.0, 32.0, 31.0],
            stripe_period=52,
            n=10,
            steps=2,
        )

        # Fluted double chocolate-cream Oreo cuff angled perpendicular to lower shin
        shin_dir = (foot_p - knee_p).normalized()
        oreo_rot = basis_from_forward(shin_dir)[0]
        add_oreo(g, knee_p, r=44.0, thickness=36.0, rot=oreo_rot, n=14, cream_col=WHITE)

        # Plump frosted gumdrop foot with bright shine dot and 3 cream rounded toes
        add_gumdrop_foot(g, foot_p, fcols, yaw_deg=fyaw, rx=50.0, ry=56.0, rz=42.0)

    g.export_showcase(target_height=1050, ground=True)


if __name__ == "__main__":
    build()
