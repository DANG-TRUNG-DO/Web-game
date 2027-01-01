"""Chuồn Chuồn Kẹo (dragonfly) — Showcase Static 3D Model v3 (1★ Thường, S_size).

Zero-decimation CandyShowcase rebuild closely matched to dragonfly_x.png:
- v3 final polish from v2 5-view OpenGL3 QA:
  1. Eliminated discontinuous UV band seam on biscuit forehead (smooth clean toasted
     cookie shading across the entire head cranium).
  2. Brightened underside rainbow wing vertex colors + tuned wing sweep/roll
     (forewing yaw=18 pitch=30 roll=-28, hindwing yaw=34 pitch=13 roll=-30) so wings
     glow airily luminous pastel pink->yellow->cyan from Front, 3/4, Side, and Back
     with natural diagonal dragonfly sweep instead of steep vertical side profile.
  3. Enhanced chocolate truffle swirl contrast & tucked waffle plates 4mm lower so
     the swirled chocolate bonbon crowns the thorax cleanly above the white frosting.
  1. Broadside-angled watertight manifold rainbow spun-sugar wings (roll=-34/-36 deg,
     wider paddle chords, leading caramel frame + pink band on TOP, yellow mid, aqua-cyan
     trailing lobe on BOTTOM) so all 4 wings showcase full stained-glass rainbow color &
     caramel veins across Front, 3/4, Side, and Back views!
  2. Smooth unbroken glassy compound-eye silhouettes: replaced protruding spherical beads
     with ultra-flush curved rainbow nonpareil lens-spots + larger crescent white highlights
     & luminous cyan-to-pearl-to-peach iridescence.
  3. Prouder swirled chocolate truffle bonbon dome on thorax + larger angled golden
     waffle-grid side cakes with clearly visible diamond waffle grid on the lower 45% and
     wavy sculpted dripping white vanilla frosting + crisp sprinkles on the upper 55%.
  4. Wider, rounder smiling golden biscuit face, cleaner sleek curved antennae, and
     expressive red/white helical peppermint candy-cane mandibles.
  5. Plumper, tighter-packed 12-segment curving J-arc candy abdomen sweeping down closer
     to the bottom baseline with twin curved pink pincers.
  6. Lively splayed insect-basket pretzel legs with crisp bent knees, dark-chocolate
     dipped knee/ankle cuffs, sparkling white salt crystals, and grounded rear feet (Z=0).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) tilts front (-Y) UP; +deg tilts DOWN.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    clamp,
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)

# ── Palette matched to dragonfly_x.png ─────────────────────────────────────────
BISCUIT_HI = "f8d28e"
BISCUIT_MAIN = "e8ae5e"
BISCUIT_SHADE = "be7c36"

CHOCO_HI = "b06a48"
CHOCO_MID = "743e28"
CHOCO_DARK = "482114"
CHOCO_DEEP = "32150b"

WAFFLE_HI = "f4c67a"
WAFFLE_MAIN = "dfa454"
WAFFLE_EDGE = "a86a2e"

ICING_HI = "fffdf8"
ICING_MAIN = "faf0e4"
ICING_SHADE = "e5d4c2"

PINK_FROST_HI = "ffc2d6"
PINK_FROST_MAIN = "f58db0"
PINK_FROST_DK = "d8668c"

MOUTH_PINK = "eb5974"
MOUTH_RIM = "9e2d44"
ANTENNA_COL = "d06874"
ANTENNA_TIP = "a64250"

# Iridescent compound eyes
EYE_CYAN = "76e2f8"
EYE_CYAN_HI = "d2faff"
EYE_PEARL = "f8d0ec"
EYE_PEACH = "f8b088"
EYE_RIM_SHADOW = "6690b6"

# Pretzel legs (warm golden-amber pretzel + rich dark chocolate cuffs)
PRETZEL_HI = "eba452"
PRETZEL_MAIN = "cc7a2e"
PRETZEL_DARK = "94501a"

# Rainbow spun-sugar wings
WING_PINK = "fc8eb4"
WING_PINK_HI = "ffc4da"
WING_YELLOW = "ffe06e"
WING_YELLOW_HI = "fff2a6"
WING_CYAN = "74dcf4"
WING_CYAN_HI = "b8f2ff"
WING_VEIN_HI = "e2a862"
WING_VEIN_MAIN = "c2823e"
WING_VEIN_DARK = "8c5422"
WING_STIGMA = "703e1a"

# Tail gummy / candy palette
GUMMY_MINT = "6cd49c"
GUMMY_MINT_HI = "b4f4ce"
GUMMY_CORAL = "f47a60"
GUMMY_CORAL_HI = "ffb49c"
GUMMY_YELLOW = "ffd848"
GUMMY_YELLOW_HI = "fff2a4"
GUMMY_BLUE = "5ab6e8"
GUMMY_BLUE_HI = "a6e2ff"
GUMMY_PINK = "f272a0"
GUMMY_PINK_HI = "ffb6d2"
GUMMY_ORANGE = "f89036"
GUMMY_ORANGE_HI = "ffc886"
GUMMY_AMBER = "ea7824"
GUMMY_AMBER_HI = "ffbe66"

MARSH_PINK = "fab2ca"
MARSH_WHITE = "fff8f2"
MARSH_BLUE = "a4dcf4"

PEPPERMINT_TOP = "fffaf4"
PEPPERMINT_SHADE = "ebd0d4"

BEAD_COLS = ["f65878", "ffd23c", "4ed0ee", "60d68a", "ff943c", "ffffff", "b87ef0"]
SPRINKLE_COLS = ["f46284", "52cce8", "ffd440", "5ed08a", "f8923c", "ae80e8"]


def tri_count(g):
    return g.raw_triangles()


def report_part(g, label, before):
    now = tri_count(g)
    print(f"  [tris] {label:24s}: +{now - before:5d}  (total={now:5d})")
    return now


def helical_peppermint_tube(
    g,
    path,
    r,
    n=10,
    steps=2,
    period=22.0,
    twist_turns=1.0,
    cap_start=True,
    cap_end=True,
):
    """Seam-free diagonal red/white peppermint tube using UV v=0.91 stripe band."""
    pts = [V(p) for p in path]
    radii = r if isinstance(r, list) else [r] * len(pts)
    radii = [V(a if isinstance(a, tuple) else (a, a)) for a in radii]
    if steps > 1 and len(pts) >= 2:
        pts = spline(pts, steps)
        radii = spline(radii, steps)

    rows = []
    length = 0.0
    axis = None
    m_rings = len(pts)
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        after = pts[min(m_rings - 1, i + 1)]
        tangent = (after - prev).normalized()
        if axis is None:
            axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent).normalized()
        else:
            axis = axis - tangent * axis.dot(tangent)
            if axis.length < 1e-4:
                axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
            axis.normalize()
        other = tangent.cross(axis)
        w, h = radii[i]
        row = []
        for k in range(n + 1):
            frac = k / n
            a = tau * frac
            ca, sa = cos(a), sin(a)
            pos = p + max(0.35, w) * ca * axis + max(0.35, h) * sa * other
            col = tint(PEPPERMINT_SHADE, PEPPERMINT_TOP, smooth(sa * 0.5 + 0.55))
            u = (length / period + twist_turns * frac) / 8.0
            row.append(g.point(pos, col, "Root", (u, 0.91)))
        rows.append(row)

    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    if cap_start:
        g.faces.append(tuple(rows[0][:n][::-1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:n]))


def add_glossy_gummy_ring(g, center, major_r, minor_r, col_base, col_hi, rot_mat, n=16, m=9):
    """Plump glossy translucent-look gummy lifesaver ring."""
    center = V(center)
    rows = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        row = []
        for b in angles(m):
            cb, sb = cos(b), sin(b)
            r = major_r + minor_r * (cb * 1.06)
            q = V((r * ca, r * sa, minor_r * sb * 0.98))
            hi_w = smooth(0.45 + 0.44 * cb + 0.26 * sa)
            col = tint(col_base, col_hi, hi_w * 0.74)
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)


def add_chocolate_truffle_dome(g, center, rx, ry, rz):
    """Glossy swirled dark-chocolate truffle bonbon crowning top of thorax."""
    center = V(center)
    n = 20
    rings = 11
    rows = []
    for i in range(rings):
        t = i / (rings - 1)
        lat = -0.18 * pi + 0.66 * pi * t
        clat, slat = cos(lat), sin(lat)
        row = []
        for a in angles(n):
            # Pronounced chocolate-truffle swirl ridges wrapping up to the peak
            swirl = sin(2.0 * a + t * 10.5)
            ridge = 1.0 + 0.068 * swirl * smooth(t * 2.0) * (1.0 - 0.30 * t)
            q = V((rx * clat * ridge * cos(a), ry * clat * ridge * sin(a), rz * slat))
            hi = smooth(0.24 + 0.52 * slat + 0.32 * swirl)
            col = tint(CHOCO_DARK, CHOCO_HI, hi)
            row.append(g.point(center + q, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Raised glossy cocoa spiral ribbon hugging the top dome (iconic truffle piping!)
    swirl_pts = []
    swirl_r = []
    for k in range(11):
        u = k / 10.0
        ang = u * tau * 1.15 - 0.6
        rad = (1.0 - 0.88 * u) * (rx * 0.68)
        z_h = rz * (0.64 + 0.38 * sqrt(max(0.0, 1.0 - (rad / rx) ** 2)))
        swirl_pts.append(center + V((rad * cos(ang), rad * sin(ang) * (ry / rx), z_h)))
        swirl_r.append(4.6 * (1.0 - 0.45 * u))
    g.tube(swirl_pts, swirl_r, CHOCO_HI, "Root", n=6, steps=1)


def add_frosted_waffle_plate(g, center, rot_mat, side_sign):
    """Golden waffle-grid side cake plate with clearly exposed diamond waffle grid on
    the lower ~45% and thick dripping white vanilla frosting + sprinkles on the upper ~55%."""
    s = side_sign
    center = V(center)
    sx, sy, sz = 40.0, 102.0, 82.0
    g.box(
        center,
        (sx, sy, sz),
        6.8,
        WAFFLE_MAIN,
        "Root",
        rot=rot_mat,
        uv=lambda q: pastry(q.y, q.z, 17.5, holes=False),
    )

    # Sculpted wavy dripping white vanilla frosting blanket covering top + upper ~55% of outer face
    ny = 12
    u_vals = [i / (ny - 1) for i in range(ny)]
    rows = []
    for u in u_vals:
        ly = (u - 0.5) * (sy + 7.0)
        end_taper = sin(clamp(u) * pi) ** 0.24
        # 3-lobe scalloped drip hem sitting high enough to reveal crisp golden waffle grid below!
        drip_wave = (
            13.0 * sin(u * pi * 3.0 + 0.2)
            + 5.5 * cos(u * pi * 6.0 - 0.5)
        ) * end_taper
        drip_z_outer = 4.0 - max(-8.0, drip_wave)  # stays in middle-to-upper half (waffle shows below!)
        top_z = sz * 0.5 + 8.0 * end_taper
        inner_x = -s * (sx * 0.44)
        outer_x = s * (sx * 0.5 + 7.5 * end_taper)
        mid_x = s * (sx * 0.14)
        sec_pts = [
            V((outer_x * 0.94, ly, drip_z_outer)),
            V((outer_x * 1.03, ly, drip_z_outer + 9.0)),
            V((outer_x * 1.04, ly, top_z - 10.0)),
            V((outer_x * 0.74, ly, top_z)),
            V((mid_x, ly, top_z + 2.4 * end_taper)),
            V((inner_x, ly, top_z - 4.0)),
            V((inner_x, ly, sz * 0.22)),
            V((outer_x * 0.62, ly, drip_z_outer + 3.0)),
        ]
        row = []
        for q in sec_pts:
            hi = smooth(0.46 + 0.44 * (q.z / max(1.0, top_z)))
            col = tint(ICING_SHADE, ICING_HI, hi)
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Plump glossy teardrop drip scallops hanging neatly onto the upper waffle face
    for uy, dz, dr in [(0.22, -6.0, 9.2), (0.50, -11.0, 10.5), (0.78, -5.0, 9.0)]:
        ly = (uy - 0.5) * (sy + 1.0)
        q_drop = V((s * (sx * 0.5 + 4.8), ly, dz))
        g.egg(center + rot_mat @ q_drop, (6.2, dr * 0.85, dr * 1.12), ICING_HI, "Root", 8, 5, rot=rot_mat)

    # Crisp well-spaced colorful sprinkles on the white icing (matching dragonfly_x.png!)
    sprinkle_layout = [
        (-34, 24, 34, 0),
        (-18, 12, -48, 1),
        (-4, 28, 18, 2),
        (14, 15, 62, 3),
        (30, 26, -24, 4),
        (-24, 2, -16, 5),
        (4, 3, 44, 0),
        (24, 6, -54, 1),
    ]
    for ly, lz, ang_d, cidx in sprinkle_layout:
        q_p = V((s * (sx * 0.5 + 8.6), ly, lz))
        dir_local = V((0.0, cos(radians(ang_d)), sin(radians(ang_d)))) * 12.5
        add_sprinkle_pill(
            g,
            center + rot_mat @ q_p,
            rot_mat @ dir_local,
            SPRINKLE_COLS[(cidx + (0 if s > 0 else 2)) % len(SPRINKLE_COLS)],
            r=3.1,
            n=5,
        )
    for k, (ly, lx_off, ang_d) in enumerate([(-22, 0.16, 25), (4, 0.22, -38), (26, 0.14, 52)]):
        q_p = V((s * (sx * lx_off), ly, sz * 0.5 + 9.2))
        dir_local = V((sin(radians(ang_d)), cos(radians(ang_d)), 0.0)) * 12.0
        add_sprinkle_pill(
            g,
            center + rot_mat @ q_p,
            rot_mat @ dir_local,
            SPRINKLE_COLS[(k + 3) % len(SPRINKLE_COLS)],
            r=3.1,
            n=5,
        )


def build_thorax(g):
    t0 = tri_count(g)
    thorax_c = V((0.0, -24.0, 358.0))
    g.egg(
        thorax_c,
        (74.0, 88.0, 74.0),
        lambda q: tint(CHOCO_DEEP, CHOCO_MID, smooth(0.42 + 0.52 * q.z - 0.15 * q.y)),
        "Root",
        n=18,
        m=11,
        rot=rotation(x=-12),
    )

    # Prouder swirled dark-chocolate truffle bonbon dome crowning top-front of thorax
    add_chocolate_truffle_dome(g, thorax_c + V((0.0, -14.0, 56.0)), 56.0, 58.0, 49.0)

    # Pink strawberry-frosting rear cushion nestled between the wing roots behind the truffle
    pink_c = thorax_c + V((0.0, 48.0, 46.0))
    g.egg(
        pink_c,
        (54.0, 42.0, 35.0),
        lambda q: tint(PINK_FROST_DK, PINK_FROST_HI, smooth(0.45 + 0.50 * q.z)),
        "Root",
        n=14,
        m=8,
        rot=rotation(x=18),
    )
    for k, (sx_o, sy_o, sz_o, dx, dy) in enumerate([
        (-16, 50, 75, 10, 4),
        (14, 54, 73, -8, 7),
        (0, 64, 65, 10, -3),
        (-22, 62, 61, 6, 8),
        (22, 60, 61, -7, 8),
    ]):
        add_sprinkle_pill(
            g,
            thorax_c + V((sx_o, sy_o, sz_o)),
            V((dx, dy, 2.0)),
            SPRINKLE_COLS[k % len(SPRINKLE_COLS)],
            r=3.1,
            n=5,
        )

    # Left & right proud golden waffle-grid cake plates with thick dripping white frosting
    for s, _ in SIDES:
        plate_c = thorax_c + V((s * 64.0, 4.0, -3.0))
        rot_p = rotation(x=-16, y=s * 12, z=-s * 9)
        add_frosted_waffle_plate(g, plate_c, rot_p, s)

    report_part(g, "thorax_truffle_waffle", t0)
    return thorax_c


def build_head_and_eyes(g, thorax_c):
    t0 = tri_count(g)
    head_c = thorax_c + V((0.0, -114.0, -6.0))
    head_r = (58.0, 54.0, 54.0)

    def head_surf(dir_vec, off=0.0):
        d = V(dir_vec).normalized()
        p_local = V((d.x * head_r[0], d.y * head_r[1], d.z * head_r[2]))
        n_dir = V((d.x / head_r[0], d.y / head_r[1], d.z / head_r[2])).normalized()
        return head_c + p_local + n_dir * off, n_dir

    # Main golden biscuit cranium (clean continuous shading — zero UV atlas jump!)
    g.egg(
        head_c,
        head_r,
        lambda q: tint(BISCUIT_SHADE, BISCUIT_HI, smooth(0.45 + 0.45 * q.z - 0.18 * q.y)),
        "Root",
        n=18,
        m=11,
    )

    # Softer, wider golden-biscuit face muzzle / cheek bun on front face (-Y)
    muzzle_c = head_c + V((0.0, -34.0, -11.0))
    g.egg(
        muzzle_c,
        (41.0, 25.0, 32.0),
        lambda q: tint(BISCUIT_MAIN, BISCUIT_HI, smooth(0.50 + 0.40 * q.z - 0.25 * q.y)),
        "Root",
        n=14,
        m=9,
    )
    # Soft rosy cheek blushes flanking the smile
    for s, _ in SIDES:
        bl_p = muzzle_c + V((s * 27.0, -15.5, -2.5))
        rm_b = basis_from_forward(V((s * 0.48, -0.87, -0.05)))[0]
        g.egg(bl_p, (9.5, 6.2, 2.0), "f49488", "Root", n=8, m=4, rot=rm_b)

    # Two cute tiny dark-chocolate bead eyes + crisp white catchlights
    for s, _ in SIDES:
        be_p = muzzle_c + V((s * 16.5, -21.5, 8.5))
        be_n = V((s * 0.28, -0.95, 0.14)).normalized()
        rm_e, rv_e, uv_e, fv_e = basis_from_forward(be_n)
        g.egg(be_p, (6.4, 5.2, 6.4), CHOCO_DEEP, "Root", n=10, m=6, rot=rm_e)
        g.disc(
            be_p + fv_e * 4.4 + rv_e * (-s * 1.6) + uv_e * 1.8,
            2.2,
            2.2,
            1.4,
            "ffffff",
            "Root",
            rot=rm_e,
            n=8,
        )

    # Cheerful wider curved pink-frosting smile with crisp darker rim!
    smile_pts = [
        muzzle_c + V((-19.0, -20.5, -4.5)),
        muzzle_c + V((-10.0, -24.8, -10.8)),
        muzzle_c + V((0.0, -26.0, -12.5)),
        muzzle_c + V((10.0, -24.8, -10.8)),
        muzzle_c + V((19.0, -20.5, -4.5)),
    ]
    g.tube(smile_pts, [2.6, 4.5, 5.0, 4.5, 2.6], MOUTH_PINK, "Root", n=7, steps=2)
    lip_pts = [p + V((0.0, -1.2, 2.9)) for p in smile_pts]
    g.tube(lip_pts, [1.4, 2.0, 2.2, 2.0, 1.4], MOUTH_RIM, "Root", n=5, steps=2)

    # Twin red-and-white peppermint candy-cane mandibles curving cleanly under the chin!
    for s, _ in SIDES:
        m_root = muzzle_c + V((s * 25.0, -11.0, -17.0))
        mand_path = [
            m_root,
            m_root + V((s * 10.0, -11.0, -14.0)),
            m_root + V((s * 6.0, -20.0, -27.0)),
            m_root + V((-s * 6.0, -22.5, -32.0)),
        ]
        helical_peppermint_tube(
            g,
            mand_path,
            [7.4, 7.0, 6.2, 4.2],
            n=9,
            steps=2,
            period=15.0,
            twist_turns=0.85,
        )
        g.egg(mand_path[-1], 4.2, "e64454", "Root", 7, 4)

    # Sleek slender curved antennae rising from top of biscuit head
    for s, _ in SIDES:
        a_root, _ = head_surf(V((s * 0.22, -0.22, 0.95)), -6.0)
        ant_pts = [
            a_root,
            a_root + V((s * 5.0, -8.0, 18.0)),
            a_root + V((s * 14.0, -20.0, 32.0)),
            a_root + V((s * 24.0, -30.0, 38.0)),
        ]
        g.tube(ant_pts, [3.6, 2.9, 2.4, 2.1], ANTENNA_COL, "Root", n=6, steps=1)
        g.egg(ant_pts[-1], 3.2, ANTENNA_TIP, "Root", 6, 4)

    # ── TWO HUGE Smooth Glassy Iridescent Gumball Compound Eyes! ───────────────
    for s, _ in SIDES:
        ec = head_c + V((s * 62.0, 6.0, 14.0))
        er = (47.0, 53.0, 54.0)
        rot_eye = rotation(y=-s * 8, z=-s * 10)

        def eye_col(q, side=s):
            out_w = clamp(0.5 + 0.5 * (side * q.x))
            top_w = smooth(0.46 + 0.68 * q.z)
            base = tint(EYE_PEACH, EYE_PEARL, smooth(0.56 + 0.56 * q.z))
            base = tint(base, EYE_CYAN, top_w * 0.88)
            base = tint(base, EYE_CYAN_HI, smooth(q.z * 0.82 - q.y * 0.48 - 0.08) * 0.60)
            base = tint(EYE_RIM_SHADOW, base, smooth(0.24 + 0.76 * out_w))
            return base

        g.egg(ec, er, eye_col, "Root", n=24, m=14, rot=rot_eye)

        # Big curved glossy white specular highlight hugging upper-front-outer dome cleanly
        hi_dir = V((s * 0.56, -0.60, 0.57)).normalized()
        hi_local = V((hi_dir.x * er[0], hi_dir.y * er[1], hi_dir.z * er[2]))
        hi_pos = ec + rot_eye @ (hi_local * 0.992)
        hi_nrm = (rot_eye @ V((hi_dir.x / er[0], hi_dir.y / er[1], hi_dir.z / er[2]))).normalized()
        rm_hi = basis_from_forward(hi_nrm)[0] @ rotation(z=-s * 24)
        g.egg(hi_pos, (23.5, 14.5, 3.2), "ffffff", "Root", n=12, m=6, rot=rm_hi)

        # Secondary crisp specular dot
        hi2_dir = V((s * 0.82, -0.18, 0.54)).normalized()
        hi2_local = V((hi2_dir.x * er[0], hi2_dir.y * er[1], hi2_dir.z * er[2]))
        hi2_pos = ec + rot_eye @ (hi2_local * 0.992)
        hi2_nrm = (rot_eye @ V((hi2_dir.x / er[0], hi2_dir.y / er[1], hi2_dir.z / er[2]))).normalized()
        rm_hi2 = basis_from_forward(hi2_nrm)[0]
        g.egg(hi2_pos, (9.5, 6.5, 2.4), "ffffff", "Root", n=8, m=4, rot=rm_hi2)

        # Ultra-flush curved rainbow nonpareil sugar-bead spots embedded inside the lower hemisphere
        # (ZERO bumpy silhouette protrusion — keeps the gumball eye outline 100% glassy & smooth!)
        bead_dirs = [
            (0.68, -0.62, -0.10, 5.4, 0),
            (0.82, -0.45, -0.22, 5.0, 1),
            (0.54, -0.74, -0.34, 5.2, 2),
            (0.76, -0.36, -0.48, 5.6, 3),
            (0.88, -0.12, -0.38, 4.8, 4),
            (0.62, -0.52, -0.56, 5.0, 5),
            (0.84, 0.16, -0.44, 5.2, 0),
            (0.92, -0.18, -0.12, 4.6, 1),
            (0.46, -0.78, -0.14, 4.5, 4),
            (0.74, 0.34, -0.50, 5.0, 2),
            (0.94, 0.08, -0.22, 4.8, 6),
            (0.52, -0.64, -0.54, 4.6, 3),
            (0.86, -0.30, 0.04, 4.3, 5),
            (0.78, 0.42, -0.24, 4.6, 1),
            (0.66, 0.56, -0.38, 4.6, 0),
            (0.90, -0.02, -0.42, 4.8, 2),
        ]
        for bx, by, bz, br, cidx in bead_dirs:
            bd = V((s * bx, by, bz)).normalized()
            bl = V((bd.x * er[0], bd.y * er[1], bd.z * er[2]))
            bn = (rot_eye @ V((bd.x / er[0], bd.y / er[1], bd.z / er[2]))).normalized()
            bp = ec + rot_eye @ (bl * 0.996)
            rm_bd = basis_from_forward(bn)[0]
            g.disc(
                bp,
                br,
                br,
                2.0,
                BEAD_COLS[(cidx + (0 if s > 0 else 3)) % len(BEAD_COLS)],
                "Root",
                rot=rm_bd,
                n=8,
            )

    report_part(g, "head_and_compound_eyes", t0)
    return head_c


def build_segmented_tail(g, thorax_c):
    """Graceful curving J-arc 12-segment candy abdomen matching dragonfly_x.png sequence."""
    t0 = tri_count(g)
    # Sweeps gracefully back (+Y) and curves down toward bottom baseline (Z~24 at tip pincers!)
    ctrl = [
        thorax_c + V((0.0, 42.0, -10.0)),
        thorax_c + V((0.0, 122.0, -82.0)),
        thorax_c + V((0.0, 210.0, -170.0)),
        thorax_c + V((0.0, 304.0, -252.0)),
        thorax_c + V((0.0, 390.0, -310.0)),
        thorax_c + V((0.0, 434.0, -334.0)),
    ]
    pts = spline(ctrl, 6)
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total_len = cum[-1]

    def sample_tail(frac):
        s_len = clamp(frac) * total_len
        idx = 0
        for i in range(len(cum) - 1):
            if cum[i + 1] >= s_len:
                idx = i
                break
        else:
            idx = len(cum) - 2
        seg = max(1e-5, cum[idx + 1] - cum[idx])
        u = (s_len - cum[idx]) / seg
        p = pts[idx].lerp(pts[idx + 1], u)
        p_prev = pts[max(0, idx - 1)]
        p_next = pts[min(len(pts) - 1, idx + 2)]
        tang = (p_next - p_prev).normalized()
        return p, tang

    # Inner cream-icing spine seamlessly anchoring all 12 segments
    spine_pts = [sample_tail(i / 14.0)[0] for i in range(15)]
    spine_r = [31.0 - 20.5 * (i / 14.0) for i in range(15)]
    g.tube(spine_pts, spine_r, ICING_MAIN, "Root", n=10, steps=1)

    # Exact tighter-packed plump candy sequence from dragonfly_x.png
    segments = [
        (0.052, 51.0, "ring", GUMMY_MINT, GUMMY_MINT_HI, 0.0),
        (0.142, 46.5, "ring", GUMMY_CORAL, GUMMY_CORAL_HI, 0.0),
        (0.236, 39.0, "cane", None, None, 0.048),
        (0.352, 40.0, "marsh", None, None, 0.072),
        (0.460, 38.0, "ring", GUMMY_YELLOW, GUMMY_YELLOW_HI, 0.0),
        (0.538, 32.5, "cane", None, None, 0.044),
        (0.614, 33.5, "ring", GUMMY_BLUE, GUMMY_BLUE_HI, 0.0),
        (0.680, 31.5, "ring", GUMMY_PINK, GUMMY_PINK_HI, 0.0),
        (0.744, 29.5, "ring", GUMMY_ORANGE, GUMMY_ORANGE_HI, 0.0),
        (0.818, 27.0, "marsh", None, None, 0.048),
        (0.892, 25.5, "ring", GUMMY_MINT, GUMMY_MINT_HI, 0.0),
    ]

    for f_c, rad, style, col_a, col_b, span_h in segments:
        p_c, tang = sample_tail(f_c)
        rm = basis_from_forward(tang)[0]
        if style == "ring":
            add_glossy_gummy_ring(
                g,
                p_c,
                major_r=rad * 0.54,
                minor_r=rad * 0.46,
                col_base=col_a,
                col_hi=col_b,
                rot_mat=rm,
                n=16,
                m=9,
            )
        elif style == "cane":
            p0, _ = sample_tail(f_c - span_h)
            p1, _ = sample_tail(f_c)
            p2, _ = sample_tail(f_c + span_h)
            helical_peppermint_tube(
                g,
                [p0, p1, p2],
                [rad * 0.90, rad * 0.99, rad * 0.88],
                n=12,
                steps=2,
                period=26.0,
                twist_turns=1.0,
            )
        elif style == "marsh":
            m_pts = [sample_tail(f_c + span_h * (-1.0 + 2.0 * k / 4.0))[0] for k in range(5)]
            m_rads = [rad * (0.96 + 0.08 * sin(k * pi / 4.0)) for k in range(5)]
            add_twisted_rope(
                g,
                m_pts,
                m_rads,
                [MARSH_PINK, MARSH_WHITE, MARSH_BLUE],
                turns=0.95,
                steps=2,
                n=6,
                shade_col="c49eb2",
            )

    # Seg 12: Glossy amber-orange ridged hard-candy tail tip cap
    p_tip0, _ = sample_tail(0.922)
    _, tang_end = sample_tail(0.965)
    p_tip2, _ = sample_tail(1.0)
    rm_end = basis_from_forward(tang_end)[0]
    cap_profile = [
        (0.00, 16.5, GUMMY_AMBER),
        (0.28, 24.0, GUMMY_ORANGE_HI),
        (0.54, 21.0, GUMMY_AMBER),
        (0.76, 18.5, GUMMY_AMBER_HI),
        (1.00, 10.5, GUMMY_AMBER),
    ]
    cap_rows = []
    for frac, rr, col in cap_profile:
        pc = p_tip0.lerp(p_tip2, frac)
        row = []
        for a in angles(12):
            q = V((rr * cos(a), rr * sin(a), 0.0))
            row.append(g.point(pc + rm_end @ q, col, "Root"))
        cap_rows.append(row)
    g.loft(cap_rows)

    # Twin cute curved inward-hugging pink candy pincers (cerci)
    _, r_end, _, f_end = basis_from_forward(tang_end)
    for s, _ in SIDES:
        cer_pts = [
            p_tip2 + r_end * (s * 6.0) - f_end * 2.0,
            p_tip2 + r_end * (s * 14.0) + f_end * 12.0 - Z * 7.0,
            p_tip2 + r_end * (s * 11.5) + f_end * 25.0 - Z * 17.0,
            p_tip2 + r_end * (s * 3.5) + f_end * 28.0 - Z * 22.0,
        ]
        g.tube(cer_pts, [5.5, 4.6, 3.4, 1.8], PINK_FROST_MAIN, "Root", n=6, steps=1)

    report_part(g, "segmented_tail", t0)


def add_manifold_candy_wing(
    g,
    origin,
    side_sign,
    length,
    max_chord,
    yaw_back_deg,
    pitch_up_deg,
    roll_deg,
    is_forewing=True,
):
    """Build a 100% closed watertight manifold rainbow spun-sugar dragonfly wing
    with sculpted caramel frame, nodus notch, pterostigma, branching veins, & sparkles."""
    s = side_sign
    origin = V(origin)
    # Local wing frame: +X*s = span outward, +Y = chord (lead=-1 -> trail=+1), +Z = thickness normal
    # Negative roll_deg tilts leading edge (-Y) UP and trailing edge (+Y) DOWN so pink+caramel
    # leading edge stays on TOP and aqua-cyan trailing lobe stays on BOTTOM across all views!
    rot = rotation(x=roll_deg, y=-s * pitch_up_deg, z=s * yaw_back_deg)

    def chord_bounds(u):
        tip_round = sqrt(max(0.025, 1.0 - max(0.0, (u - 0.82) / 0.18) ** 2))
        root_taper = smooth(u / 0.22)
        nodus_jog = 6.0 * smooth((u - 0.43) / 0.06)
        lead = -max_chord * (0.30 + 0.14 * root_taper) * tip_round + nodus_jog
        if is_forewing:
            belly = sin(clamp(u) * pi) ** 0.48 * (0.76 + 0.34 * u)
        else:
            belly = sin(clamp(u) * pi) ** 0.44 * (0.88 + 0.18 * u)
        trail = max_chord * 0.64 * belly * tip_round + nodus_jog * 0.3
        if trail - lead < 8.0:
            mid = 0.5 * (lead + trail)
            lead, trail = mid - 4.0, mid + 4.0
        return lead, trail

    def wing_pt(u, v_norm, z_off=0.0):
        lead, trail = chord_bounds(u)
        y_chord = lead + (trail - lead) * (0.5 * (v_norm + 1.0))
        x_span = s * (u * length)
        z_arch = 18.0 * sin(u * pi) - 4.5 * (v_norm * v_norm - 0.5) * sin(u * pi)
        return origin + rot @ V((x_span, y_chord, z_arch + z_off))

    def wing_color(u, v_norm, is_top):
        """Luminous pastel rainbow spun-sugar gradient: rosy-pink -> butter-yellow -> aqua-cyan."""
        tip_pink = smooth((u - 0.72) / 0.28) * 0.65
        root_warm = (1.0 - smooth(u / 0.28)) * 0.30
        if v_norm < -0.05:
            col = tint(WING_PINK, WING_YELLOW, smooth((v_norm + 1.0) / 0.95))
        else:
            col = tint(WING_YELLOW, WING_CYAN, smooth((v_norm + 0.05) / 1.05))
        col = tint(col, WING_PINK_HI, tip_pink)
        col = tint(col, WING_YELLOW_HI, root_warm)
        # Compensate underside cel-shadow so Front & 3/4 views glow bright airy spun-sugar!
        if is_top:
            col = tint(col, "ffffff", 0.15 * (1.0 - abs(v_norm) * 0.42))
        else:
            col = tint(col, "ffffff", 0.32 * (1.0 - abs(v_norm) * 0.28))
        return col

    # ── 1. Watertight Closed Manifold Wing Membrane Loft ──────────────────────
    u_stations = [
        0.00, 0.06, 0.14, 0.24, 0.35, 0.45, 0.55, 0.66, 0.76, 0.85, 0.92, 0.97, 0.996
    ]
    nv_loop = 12
    rows = []
    for u in u_stations:
        half_th = (3.6 - 1.2 * u) * (0.55 + 0.45 * sin(clamp(u) * pi) ** 0.35)
        row = []
        for k in range(nv_loop):
            ang = tau * (k / nv_loop) if s > 0 else tau * (-k / nv_loop)
            v_norm = -cos(ang)
            sa = sin(ang)
            p = wing_pt(u, v_norm, sa * half_th)
            col = wing_color(u, v_norm, sa >= 0.0)
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # ── 2. Sculpted Caramel Leading Spar + Pterostigma + Slender Trailing Rim ─
    lead_us = [0.00, 0.14, 0.30, 0.44, 0.48, 0.64, 0.80, 0.92, 0.985]
    lead_pts = [wing_pt(u, -1.0, 0.0) for u in lead_us]
    lead_r = [7.2, 6.8, 6.4, 6.1, 5.6, 5.4, 5.0, 4.2, 3.2]
    g.tube(
        lead_pts,
        lead_r,
        lambda t, a: tint(WING_VEIN_DARK, WING_VEIN_HI, smooth(0.45 + 0.50 * sin(a))),
        "Root",
        n=6,
        steps=1,
    )
    stigma_pts = [wing_pt(u, -0.94, 0.0) for u in (0.74, 0.81, 0.88)]
    g.tube(stigma_pts, [5.2, 6.0, 4.4], WING_STIGMA, "Root", n=6, steps=1)

    rim_pts = [
        wing_pt(0.985, -1.0, 0.0),
        wing_pt(1.00, -0.25, 0.0),
        wing_pt(0.985, 0.45, 0.0),
        wing_pt(0.92, 0.94, 0.0),
        wing_pt(0.76, 1.00, 0.0),
        wing_pt(0.54, 1.00, 0.0),
        wing_pt(0.32, 1.00, 0.0),
        wing_pt(0.14, 0.98, 0.0),
        wing_pt(0.02, 0.88, 0.0),
    ]
    rim_r = [3.0, 3.0, 2.9, 2.8, 2.8, 2.9, 3.1, 3.4, 4.0]
    g.tube(rim_pts, rim_r, WING_VEIN_MAIN, "Root", n=5, steps=1)

    # ── 3. Internal Branching Caramel Stained-Glass Veins ─────────────────────
    mid_us = [0.02, 0.22, 0.46, 0.70, 0.88, 0.97]
    mid_pts = [wing_pt(u, -0.22 + 0.08 * u, 0.0) for u in mid_us]
    g.tube(mid_pts, [4.5, 4.1, 3.7, 3.3, 2.9, 2.3], WING_VEIN_MAIN, "Root", n=5, steps=1)

    low_us = [0.16, 0.36, 0.58, 0.78, 0.90]
    low_pts = [wing_pt(u, 0.30 - 0.06 * u, 0.0) for u in low_us]
    g.tube(low_pts, [3.6, 3.4, 3.1, 2.7, 2.2], WING_VEIN_MAIN, "Root", n=5, steps=1)

    cross_specs = [
        ((0.26, -0.96), (0.28, -0.20)),
        ((0.46, -0.96), (0.48, 0.28)),
        ((0.66, -0.96), (0.68, 0.26)),
        ((0.42, -0.18), (0.36, 0.96)),
        ((0.62, 0.26), (0.58, 0.96)),
        ((0.80, -0.16), (0.78, 0.94)),
    ]
    for (u0, v0), (u1, v1) in cross_specs:
        g.tube(
            [wing_pt(u0, v0, 0.0), wing_pt(u1, v1, 0.0)],
            [2.6, 2.4],
            WING_VEIN_HI,
            "Root",
            n=4,
            steps=1,
        )

    # Flush spun-sugar sparkle flecks visible on BOTH front-facing & back-facing wing surfaces!
    sparkle_uvs = [
        (0.38, -0.52, 4.5),
        (0.58, 0.58, 4.8),
        (0.74, -0.44, 4.2),
        (0.84, 0.14, 4.6),
    ]
    for su, sv, sr in sparkle_uvs:
        for z_s in (-3.2, 3.2):
            sp = wing_pt(su, sv, z_s)
            g.egg(sp, (sr, sr, 1.3), "ffffff", "Root", n=6, m=3, rot=rot)


def build_rainbow_wings(g, thorax_c):
    t0 = tri_count(g)
    for s, _ in SIDES:
        # Forewings: sweeping gracefully up & diagonally back, rolled -28 deg for luminous
        # broadside visibility across Front, 3/4, Side, and Back!
        add_manifold_candy_wing(
            g,
            origin=thorax_c + V((s * 30.0, 2.0, 48.0)),
            side_sign=s,
            length=475.0,
            max_chord=136.0,
            yaw_back_deg=18.0,
            pitch_up_deg=30.0,
            roll_deg=-28.0,
            is_forewing=True,
        )
        # Hindwings: wider fuller base swept further back & lower for iconic 4-wing silhouette!
        add_manifold_candy_wing(
            g,
            origin=thorax_c + V((s * 32.0, 44.0, 26.0)),
            side_sign=s,
            length=430.0,
            max_chord=130.0,
            yaw_back_deg=34.0,
            pitch_up_deg=13.0,
            roll_deg=-30.0,
            is_forewing=False,
        )
    report_part(g, "rainbow_wings_4x", t0)


def build_pretzel_legs(g, thorax_c):
    """6 splayed golden pretzel-stick legs with chocolate socket bosses, bent knees,
    chocolate-dipped knee & ankle cuffs, white salt crystals, and grounded rear feet (Z=0)."""
    t0 = tri_count(g)
    # Lively staggered insect-basket spread so Front, 3/4, and Side views all show 6 crisp legs!
    leg_specs = [
        # (name, socket_off, knee_off, ankle_off, foot_off, r_fem, r_tib)
        # Front pair (shortest, curling playfully forward toward chin)
        (
            "front",
            (28.0, -58.0, -52.0),
            (54.0, -96.0, -148.0),
            (46.0, -158.0, -196.0),
            (40.0, -176.0, -210.0),
            8.2,
            6.8,
        ),
        # Middle pair (wider splayed knee, bending forward-down clearly above rear foot!)
        (
            "mid",
            (36.0, -16.0, -58.0),
            (82.0, -34.0, -174.0),
            (66.0, -110.0, -264.0),
            (58.0, -128.0, -286.0),
            8.8,
            7.2,
        ),
        # Rear pair (longest & widest knee sweeping slightly back, then forward-down to Z=0!)
        (
            "rear",
            (38.0, 24.0, -54.0),
            (98.0, 42.0, -184.0),
            (74.0, -32.0, -334.0),
            (66.0, -48.0, -358.0),
            9.4,
            7.6,
        ),
    ]

    for s, _ in SIDES:
        for _, sock_o, knee_o, ank_o, foot_o, r_fem, r_tib in leg_specs:
            p0 = thorax_c + V((s * sock_o[0], sock_o[1], sock_o[2]))
            p1 = thorax_c + V((s * knee_o[0], knee_o[1], knee_o[2]))
            p2 = thorax_c + V((s * ank_o[0], ank_o[1], ank_o[2]))
            p3 = thorax_c + V((s * foot_o[0], foot_o[1], foot_o[2]))

            # Chocolate socket boss where leg plugs into thorax underside
            g.egg(p0, (12.5, 12.5, 11.5), CHOCO_DARK, "Root", n=8, m=5)

            # Upper golden pretzel femur (p0 -> p1)
            g.tube(
                [p0, p0.lerp(p1, 0.5) + V((s * 4.0, 0.0, 0.0)), p1],
                [r_fem, r_fem * 0.94, r_fem * 0.90],
                lambda t, a: tint(PRETZEL_DARK, PRETZEL_HI, smooth(0.42 + 0.52 * sin(a))),
                "Root",
                n=7,
                steps=1,
            )

            # Glossy dark-chocolate dipped knee cuff
            kn_a = p1.lerp(p0, 0.22)
            kn_b = p1.lerp(p2, 0.20)
            g.tube([kn_a, p1, kn_b], [r_fem * 1.05, r_fem * 1.24, r_tib * 1.08], CHOCO_DARK, "Root", n=8, steps=1)

            # Lower golden pretzel tibia (p1 -> p2)
            g.tube(
                [p1, p1.lerp(p2, 0.5), p2],
                [r_tib * 0.98, r_tib * 0.90, r_tib * 0.80],
                lambda t, a: tint(PRETZEL_DARK, PRETZEL_HI, smooth(0.42 + 0.52 * sin(a))),
                "Root",
                n=7,
                steps=1,
            )

            # Chocolate-dipped lower shin cuff + curved pretzel foot tip (p2 -> p3)
            sh_a = p2.lerp(p1, 0.28)
            g.tube([sh_a, p2], [r_tib * 0.98, r_tib * 1.08], CHOCO_DARK, "Root", n=7, steps=1)
            g.tube(
                [p2, p2.lerp(p3, 0.55) + V((0, -2, -3)), p3],
                [r_tib * 0.82, r_tib * 0.62, 2.8],
                PRETZEL_DARK,
                "Root",
                n=6,
                steps=1,
            )

            # Sparkling white pretzel salt crystals along shaft & frosted sugar-crystal ankle collar!
            salt_spots = [
                (p0.lerp(p1, 0.45), r_fem * 0.92, 3.0),
                (p1.lerp(p2, 0.48), r_tib * 0.90, 2.9),
                (p2.lerp(p3, 0.25), r_tib * 0.86, 3.3),
                (p2.lerp(p3, 0.48), r_tib * 0.72, 3.1),
            ]
            for idx_s, (sp_c, rad_off, sr) in enumerate(salt_spots):
                ang_s = 0.6 if idx_s % 2 == 0 else -0.8
                g.egg(
                    sp_c + V((s * rad_off * cos(ang_s), -rad_off * sin(ang_s) - 1.5, 0.0)),
                    (sr, sr * 0.85, sr * 0.95),
                    "fffbf4",
                    "Root",
                    n=5,
                    m=3,
                )

    report_part(g, "pretzel_legs_6x", t0)


def main():
    g = CandyShowcase("dragonfly", triangle_budget=18000)
    thorax_c = build_thorax(g)
    build_head_and_eyes(g, thorax_c)
    build_segmented_tail(g, thorax_c)
    build_rainbow_wings(g, thorax_c)
    build_pretzel_legs(g, thorax_c)
    g.export_showcase(target_height=740, ground=True)


if __name__ == "__main__":
    main()
