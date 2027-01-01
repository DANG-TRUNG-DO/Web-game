"""Quái Vật Hỗn Hợp (quaivathonhop) — Showcase Static 3D GLB v3 (3★ Sử Thi, L_size).

Refinements from v2 visual inspection:
1. Smooth zero-decimation silhouettes (spending unused budget on body/donut/glaze/cotton segs while
   staying comfortably <= 18000 raw_tris).
2. Enlarged & pulled forward both overlapping belly waffle crackers so diamond grids read boldly.
3. Reshaped mid-belly chocolate glaze into rounded glossy teardrop drips flowing cleanly beneath
   the donut mouth (no angular flap beside cheek oval biscuit).
4. Tilted top square waffle slightly forward so its crisp waffle grid reads unmistakably from front;
   lengthened upper-left peppermint straw; nudged green side eye slightly outward; thickened X-eye.
5. Applied waffle UV pattern to right (+X) upper arm tube to match the waffle-cone claw.
6. Softened lower-back pink overhang puffs so back view rump reads plump & organic.
7. Nudged cheek oval biscuit, peppermint swirl, and smoothed tongue tip for extra crisp readability.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) pitches front (-Y) DOWN.
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from mathutils import Matrix

from candy_sculpt import (
    COCOA,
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
    tint,
)
from candy_showcase import (
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_MID,
    CHOCO_TOP,
    CandyShowcase,
    add_candy_cane,
    add_candy_corn,
    add_chocolate_tablet,
    add_goofy_eye,
    add_gumdrop,
    add_oreo,
    add_scalloped_biscuit_patch,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)

# --- Tuned palette matching quaivathonhop_x.webp ---
DOUGH_LT = "f4c17e"
DOUGH = "e4a05b"
DOUGH_DK = "b67238"

BELLY_PINK_LT = "fbb4ca"
BELLY_PINK = "f08ba8"
BELLY_PINK_DK = "cf6080"

GLAZE_TOP = "6d3823"
GLAZE = "542919"
GLAZE_DK = "3a1a10"

ICING_HI = "ffb8d0"
ICING_PINK = "f06c9b"
ICING_EDGE = "cc4475"

MOUTH_DARK = "380d19"
MOUTH_MID = "681d30"
TONGUE_LT = "ff9ab8"
TONGUE = "ee688e"
TONGUE_GROOVE = "bc345a"

COTTON_PK_LT = "ffd4e4"
COTTON_PK = "f6a8c6"
COTTON_PL_LT = "e2cbf5"
COTTON_PL = "c29ee0"

WAFER_LT = "f7ce85"
WAFER = "e7b15e"
WAFER_DK = "b0702e"

TAFFY_CREAM = "f6e6d5"
TAFFY_PK = "ef7c98"
TAFFY_PK_DK = "c4506d"

LICORICE_RED = "de3949"
LICORICE_DK = "9e1d2b"

ORANGE_LT = "ffb04c"
ORANGE = "f5761e"
LILAC_LT = "d4a5ea"
LILAC = "a76ec4"
GREEN_EYE = "67b84c"
GREEN_EYE_RIM = "2f6120"
BLUE_EYE = "4ca4d6"
BLUE_EYE_RIM = "21557a"
GREEN_BEAN_LT = "84db70"
GREEN_BEAN = "46a63f"
MINT_MARSH = "8adce8"
YELLOW_MARSH = "ffe066"
PINK_MARSH = "ff9ec0"

# Main body ellipsoid parameters (mm) — chunkier & slightly lower for authentic squat monster feel
BODY_C = V((0.0, 0.0, 480.0))
BODY_RX, BODY_RY, BODY_RZ = 248.0, 214.0, 246.0


def ellip_pt(center, rx, ry, rz, dir_vec, offset=0.0):
    """Exact point & outward unit normal on an ellipsoid along ray dir_vec."""
    d = V(dir_vec).normalized()
    t = 1.0 / sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    local = d * t
    nrm = V((local.x / (rx * rx), local.y / (ry * ry), local.z / (rz * rz))).normalized()
    return V(center) + local + nrm * offset, nrm


def body_pt(dx, dy, dz, offset=0.0):
    return ellip_pt(BODY_C, BODY_RX, BODY_RY, BODY_RZ, (dx, dy, dz), offset=offset)


def frame_from_normal(nrm, up_hint=Z):
    """Orthonormal Matrix with local +Z along nrm and local +Y biased toward up_hint."""
    f = V(nrm).normalized()
    ref = V(up_hint).normalized()
    if abs(f.dot(ref)) > 0.94:
        ref = Y if abs(f.y) < 0.8 else X
    r = ref.cross(f).normalized()
    u = f.cross(r).normalized()
    return Matrix((r, u, f)).transposed()


def patch_frame(nrm, up_hint=Z):
    """Orthonormal Matrix for add_scalloped_biscuit_patch: local +X = nrm, local +Z biased toward up_hint."""
    out = V(nrm).normalized()
    ref = V(up_hint).normalized()
    if abs(out.dot(ref)) > 0.94:
        ref = Y if abs(out.y) < 0.8 else X
    right = ref.cross(out).normalized()
    up = out.cross(right).normalized()
    return Matrix((out, right, up)).transposed()


def add_beveled_block(g, center, size, bevel, col, rot_mat=None):
    """Crisp low-poly beveled rectangular block (~44 tris vs 168 tris for g.box)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    hx, hy, hz = V(size) * 0.5
    b = min(bevel, hx * 0.45, hy * 0.45, hz * 0.45)
    # 4 vertical levels, 4 corners per level (octagonal chamfered corners? 4 pts = ultra crisp!)
    levels = [
        (hx - b, hy - b, -hz),
        (hx, hy, -hz + b),
        (hx, hy, hz - b),
        (hx - b, hy - b, hz),
    ]
    rows = []
    for cx, cy, z in levels:
        row = []
        for sx, sy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((sx * cx, sy * cy, z))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_golden_waffle_slab(g, center, rot_mat, sx, sy, th):
    """Low-poly beveled waffle-grid cracker (~52 tris!) with crisp waffle UV on front & back."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    hx, hy, hz = sx * 0.5, sy * 0.5, th * 0.5
    b = min(4.5, hx * 0.25, hy * 0.25, hz * 0.55)
    uv_step = max(9.0, min(sx, sy) * 0.28)
    levels = [
        (hx - b, hy - b, -hz, WAFER_LT),
        (hx, hy, -hz * 0.55, WAFER_DK),
        (hx, hy, hz * 0.55, WAFER_DK),
        (hx - b, hy - b, hz, WAFER_LT),
    ]
    rows = []
    for cx, cy, z, col in levels:
        row = []
        for sx_s, sy_s in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((sx_s * cx, sy_s * cy, z))
            uv = pastry(q.x, q.y, uv_step, holes=False) if abs(z) > hz * 0.7 else (0.5, 0.07)
            row.append(g.point(center + rm @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_glaze_cap(g):
    """Single sculpted dark-chocolate glaze cap draping top/back & heavily down +X shoulder.
    Front rim stays cleanly ABOVE both forehead eyes so golden cookie face breathes nicely!"""
    n_az = 32
    n_el = 8

    def drip_lat(a):
        # a = atan2(y, x): -pi/2 is front (-Y), 0 is +X (viewer right), +pi/2 is back, pi is -X
        front_fac = max(0.0, -sin(a)) ** 1.3
        right_shld = max(0.0, cos(a)) ** 1.35   # heavy drape down +X shoulder
        left_shld = max(0.0, -cos(a)) ** 1.8
        back_fac = max(0.0, sin(a))
        base = 0.24 + 0.44 * front_fac - 0.34 * right_shld - 0.04 * left_shld - 0.14 * back_fac
        drip = (
            0.12 * sin(8.0 * a + 0.5)
            + 0.07 * sin(13.0 * a - 0.9)
            + 0.04 * cos(5.0 * a + 1.1)
        )
        return max(-0.18, min(0.86, base - abs(drip) * 0.78))

    rows = []
    for j in range(1, n_el + 1):
        frac = j / n_el
        row = []
        for a in angles(n_az):
            rim_lat = drip_lat(a)
            lat = (pi * 0.47) * (1.0 - frac) + rim_lat * frac
            bulge = 1.044 + (0.032 if j == n_el else (0.022 if j == n_el - 1 else 0.006))
            ca, sa = cos(a), sin(a)
            cl, sl = cos(lat), sin(lat)
            local = V((BODY_RX * bulge * cl * ca, BODY_RY * bulge * cl * sa, BODY_RZ * bulge * sl))
            col = tint(GLAZE_DK, GLAZE_TOP, smooth((sl + 0.18) * 0.9))
            row.append(g.point(BODY_C + local, col, "Root"))
        rows.append(row)

    # Tucked inner edge ring for thick glossy drip edge
    in_row = []
    for a in angles(n_az):
        rim_lat = drip_lat(a)
        ca, sa = cos(a), sin(a)
        cl, sl = cos(rim_lat), sin(rim_lat)
        local = V((BODY_RX * 0.985 * cl * ca, BODY_RY * 0.985 * cl * sa, BODY_RZ * 0.985 * sl))
        in_row.append(g.point(BODY_C + local, GLAZE_DK, "Root"))
    rows.append(in_row)

    top_idx = g.point(BODY_C + V((0.0, 0.0, BODY_RZ * 1.052)), GLAZE_TOP, "Root")
    for a_i in range(n_az):
        g.faces.append((top_idx, rows[0][a_i - 1], rows[0][a_i]))
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n_az):
            g.faces.append((r0[i - 1], r0[i], r1[i], r1[i - 1]))


def add_mid_belly_glaze_curtain(g):
    """Glossy chocolate drip droplets flowing right under the pink donut mouth onto pink belly
    (organic rounded teardrops — no angular flap!)."""
    drip_specs = [
        (-0.36, -0.88, -0.34, 48, 22),
        (-0.18, -0.92, -0.36, 56, 24),
        (0.02, -0.92, -0.38, 64, 26),
        (0.20, -0.90, -0.35, 54, 23),
        (0.36, -0.86, -0.32, 42, 20),
    ]
    for dx, dy, dz, length, r in drip_specs:
        p, nrm = body_pt(dx, dy, dz, offset=8.0)
        g.tube(
            [p + V((0, -2, length * 0.42)), p + V((0, 0, 0)), p + V((0, -2, -length * 0.46))],
            [r * 1.15, r * 0.82, r * 0.96],
            lambda t, a: tint(GLAZE_DK, GLAZE_TOP, smooth(0.45 + 0.55 * sin(a))),
            "Root",
            n=8,
            steps=1,
        )
        g.egg(p + V((0, -2, -length * 0.50)), r * 0.96, GLAZE, "Root", 8, 5)


def add_oval_donut_mouth(g, center, rx, rz, minor_r, rot_mat):
    """Chunky oval golden donut ring with glossy pink frosting, scalloped outer drips,
    colorful sprinkles, dark plum mouth cavity, jagged fangs, and long curved ribbon tongue."""
    n, m = 24, 12
    rows = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        mr_x, mr_z = rx * ca, rz * sa
        drip_edge = -0.14 + 0.15 * sin(8.0 * a + 0.35)
        row = []
        for b in angles(m):
            cb, sb = cos(b), sin(b)
            rad_dir = V((ca, sa, 0.0))
            base = V((mr_x, mr_z, 0.0))
            tube_off = rad_dir * (minor_r * cb) + Z * (minor_r * sb)
            if sb > drip_edge:
                q = base + tube_off * 1.10
                col = tint(ICING_PINK, ICING_HI, smooth((sb - drip_edge) * 1.1))
            else:
                q = base + tube_off
                col = tint(DOUGH_DK, DOUGH_LT, smooth(cb * 0.5 + 0.5))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)

    # Colorful sprinkles strictly on exact outer frosted surface of donut!
    for i in range(14):
        a = tau * i / 14.0 + 0.14
        b = radians(34.0 + 28.0 * sin(i * 2.1))
        ca, sa, cb, sb = cos(a), sin(a), cos(b), sin(b)
        rad_dir = V((ca, sa, 0.0))
        q_local = V((rx * ca, rz * sa, 0.0)) + (rad_dir * (minor_r * cb) + Z * (minor_r * sb)) * 1.125
        tang = V((-rz * sa, rx * ca, 0.0)).normalized()
        twist = radians(56.0 * sin(i * 2.7))
        d_local = (tang * cos(twist) + rad_dir * sin(twist)).normalized() * 18.0
        add_sprinkle_pill(g, center + rot_mat @ q_local, rot_mat @ d_local, SPRINKLES[i % len(SPRINKLES)], r=5.0, n=4)

    # Deep mouth cavity tucked smoothly inside ring
    cav_c = center + rot_mat @ V((0.0, 0.0, -minor_r * 0.72))
    g.egg(
        cav_c,
        (rx * 0.90, rz * 0.88, minor_r * 1.10),
        lambda q: tint(MOUTH_DARK, MOUTH_MID, smooth(q.y * 0.6 + 0.4)),
        "Root",
        12,
        6,
        rot=rot_mat,
    )

    # Jagged sharp white candy teeth (upper + lower uneven row)
    upper_teeth = [
        (-56, 40, -48, 16, 14),
        (-28, 46, -24, 10, 16),
        (2, 48, 4, 20, 14),
        (32, 44, 28, 8, 17),
        (56, 36, 48, 16, 13),
    ]
    for bx, bz, tx, tz, r in upper_teeth:
        b = center + rot_mat @ V((bx, bz, -4.0))
        t = center + rot_mat @ V((tx, tz, 15.0))
        add_sharp_tooth(g, b, t, r, n=6)

    lower_teeth = [
        (-44, -38, -38, -12, 14),
        (-12, -44, -10, -20, 13),
        (22, -42, 18, -16, 14),
        (48, -36, 42, -14, 12),
    ]
    for bx, bz, tx, tz, r in lower_teeth:
        b = center + rot_mat @ V((bx, bz, -4.0))
        t = center + rot_mat @ V((tx, tz, 13.0))
        add_sharp_tooth(g, b, t, r, n=6)

    # Flatter wider curved goofy pink tongue hanging out toward viewer's right (+X)
    t_path = [
        center + rot_mat @ V((10, -10, -12)),
        center + rot_mat @ V((28, -28, 36)),
        center + rot_mat @ V((54, -64, 58)),
        center + rot_mat @ V((72, -108, 60)),
        center + rot_mat @ V((82, -138, 50)),
    ]
    t_rads = [(32, 10), (38, 11), (36, 10), (28, 9), (14, 5)]
    g.tube(
        t_path,
        t_rads,
        lambda t, a: tint(TONGUE, TONGUE_LT, smooth(0.4 + 0.55 * sin(a)))
        if abs(cos(a)) > 0.22 or sin(a) < 0.1
        else TONGUE_GROOVE,
        "Root",
        n=10,
        steps=3,
    )
    g.egg(t_path[-1], (15.0, 8.0, 12.0), TONGUE_LT, "Root", 8, 5, rot=rot_mat)


def add_x_eye(g, center, r, look_dir):
    """Smooth white bulging eyeball with bold dark-cocoa stitched X pupil on front surface."""
    center = V(center)
    mat, _, _, fwd = basis_from_forward(look_dir)
    g.egg(center, (r, r, r), "fffaff", "Root", 18, 10)
    x_pos = center + fwd * (r * 0.94 + 2.2)
    for ang in (44.0, -44.0):
        add_beveled_block(g, x_pos, (r * 0.86, r * 0.22, 8.8), 2.5, COCOA, mat @ rotation(z=ang))


def add_smiling_cookie_badge(g, center, nrm, r=54.0):
    """Cheerful round chocolate-chip cookie badge stuck flush & right-side up on +X lower belly."""
    center = V(center)
    rm = patch_frame(nrm, up_hint=Z)
    add_scalloped_biscuit_patch(g, center, rm, r, r, thick=15.0, lobes=10, out_sign=1, n=14)
    out = rm @ X
    right = rm @ Y
    up = rm @ Z
    face_c = center + out * 15.0
    # Two dark chocolate chip eyes (right-side UP!)
    for s in (-1, 1):
        g.egg(face_c + right * (s * r * 0.30) + up * (r * 0.22), (7.5, 6.5, 8.5), CHOCO_DARK, "Root", 7, 4, rot=rm)
    # Big happy D-shaped grin + inner pink tongue
    g.egg(face_c + up * (-r * 0.18), (6.5, r * 0.42, r * 0.26), CHOCO_DARK, "Root", 9, 5, rot=rm)
    g.egg(face_c + out * 2.5 + up * (-r * 0.26), (5.0, r * 0.24, r * 0.13), TONGUE, "Root", 7, 4, rot=rm)
    # Cute chocolate chip freckles around rim
    for dy, dz, sr in [(-0.56, 0.42, 5.5), (0.58, 0.34, 5.0), (-0.54, -0.44, 5.5), (0.54, -0.46, 5.0)]:
        g.egg(face_c + right * (dy * r) + up * (dz * r), (4.5, sr, sr), CHOCO_BASE, "Root", 5, 3, rot=rm)


def add_peppermint_swirl(g, center, rot_mat, r=28.0, thick=14.0):
    """Flat red-and-white spiral peppermint candy disc."""
    def swirl_c(q):
        ang = atan2(q.y, q.x)
        rad = sqrt(q.x * q.x + q.y * q.y) / max(1.0, r)
        return LICORICE_RED if sin(ang * 3.0 + rad * 11.0) > 0.0 else WHITE

    g.disc(center, r, r, thick, swirl_c, "Root", rot=rot_mat, n=14)


def add_cotton_cluster(g, center, base_r, col_base, col_lt, seed=0):
    """Soft puffy 3-lobe cotton candy tuft (tightened segs for zero-decimation budget)."""
    c = V(center)
    offs = [
        (V((0, 0, 0)), base_r, (1.0, 0.88, 0.90)),
        (V((cos(seed) * base_r * 0.52, sin(seed * 1.3) * base_r * 0.24, base_r * 0.36)), base_r * 0.72, (0.95, 0.85, 0.95)),
        (V((cos(seed + 2.3) * base_r * 0.48, -base_r * 0.14, -base_r * 0.28)), base_r * 0.64, (0.92, 0.82, 0.88)),
    ]
    for off, r, sc in offs:
        g.egg(
            c + off,
            (r * sc[0], r * sc[1], r * sc[2]),
            lambda q, cb=col_base, cl=col_lt: tint(cb, cl, smooth(q.z * 0.65 + 0.45)),
            "Root",
            10,
            6,
        )


def add_choco_bar_grid(g, center, rot_mat, cols, rows_n, tile_y, tile_z, base_thick=36.0, normal_axis="x", normal_sign=1, both_sides=False):
    """Chunky chocolate bar block with crisp raised beveled tablets on front (or both sides!)."""
    sy = cols * tile_y + 12.0
    sz = rows_n * tile_z + 12.0
    if normal_axis == "x":
        bsize = (base_thick, sy, sz)
    elif normal_axis == "y":
        bsize = (sy, base_thick, sz)
    else:
        bsize = (sy, sz, base_thick)
    add_beveled_block(g, center, bsize, 6.0, CHOCO_DARK, rot_mat)

    sides = (1, -1) if both_sides else (normal_sign,)
    for sgn in sides:
        for ic in range(cols):
            for ir in range(rows_n):
                oy = (ic - (cols - 1) * 0.5) * tile_y
                oz = (ir - (rows_n - 1) * 0.5) * tile_z
                if normal_axis == "x":
                    local = V((sgn * base_thick * 0.46, oy, oz))
                elif normal_axis == "y":
                    local = V((oy, sgn * base_thick * 0.46, oz))
                else:
                    local = V((oy, oz, sgn * base_thick * 0.46))
                add_chocolate_tablet(
                    g,
                    V(center) + rot_mat @ local,
                    rot_mat,
                    tile_y * 0.90,
                    tile_z * 0.90,
                    depth=14.0,
                    normal_axis=normal_axis,
                    normal_sign=sgn,
                )


def add_marsh_cuff(g, center, axis_dir, major_r, minor_r, colors=(PINK_MARSH, WHITE, MINT_MARSH)):
    """Twisted 3-strand pastel marshmallow joint cuff wrapping an arm segment."""
    _, right, up, _ = basis_from_forward(axis_dir)
    n_pts = 9
    loop_pts = [V(center) + (right * cos(tau * i / n_pts) + up * sin(tau * i / n_pts)) * major_r for i in range(n_pts)]
    add_twisted_rope(g, loop_pts, [minor_r] * n_pts, colors, turns=3.0, steps=1, n=5, loop=True, shade_col="c4a0b2")


def add_waffle_prong(g, path, radii):
    """Curved tapered golden waffle-cone claw prong with crisp waffle pattern."""
    first = len(g.pts)
    g.tube(path, radii, WAFER_LT, "Root", n=8, steps=2)
    for i in range(first, len(g.pts)):
        p = g.pts[i] * (1.0 / g.unit)
        g.uv[i] = pastry(p.x, p.z, 26.0, holes=False)


def build():
    g = CandyShowcase("quaivathonhop", triangle_budget=18000)

    # =========================================================================
    # 1. BODY CORE: Golden cookie upper/face + rosy strawberry frosting belly
    # =========================================================================
    def body_col(q):
        pink_line = -0.22 + 0.07 * sin(atan2(q.y, q.x) * 4.0)
        if q.z < pink_line:
            t_pk = smooth((pink_line - q.z) * 4.5)
            base_pk = tint(BELLY_PINK_DK, BELLY_PINK_LT, smooth(q.z * 0.6 + 0.55 - 0.15 * q.y))
            return tint(DOUGH, base_pk, t_pk)
        return tint(DOUGH_DK, DOUGH_LT, smooth(q.z * 0.55 + 0.45 - 0.25 * q.y))

    g.egg(BODY_C, (BODY_RX, BODY_RY, BODY_RZ), body_col, "Root", 26, 16)

    # Lumpy pink lower-belly overhang puffs & bottom frosting drips (organic back blend!)
    for dx, dy, dz, r, sc in [
        (-0.38, -0.58, -0.78, 56, (1.15, 0.90, 0.90)),
        (0.02, -0.62, -0.84, 62, (1.18, 0.92, 0.86)),
        (0.38, -0.52, -0.76, 56, (1.10, 0.88, 0.90)),
        (-0.28, 0.46, -0.74, 58, (1.15, 0.95, 0.86)),
        (0.28, 0.46, -0.74, 58, (1.15, 0.95, 0.86)),
    ]:
        p, _ = body_pt(dx, dy, dz, offset=-14.0)
        g.egg(p, (r * sc[0], r * sc[1], r * sc[2]), lambda q: tint(BELLY_PINK_DK, BELLY_PINK_LT, smooth(q.z * 0.6 + 0.5)), "Root", 10, 6)
    # Dangling pink belly icing drip under center-right
    p_drip, _ = body_pt(0.28, -0.52, -0.88, offset=0.0)
    g.tube([p_drip + V((0, 0, 12)), p_drip + V((6, -4, -36)), p_drip + V((8, -4, -64))], [14, 9, 11], BELLY_PINK, "Root", n=6, steps=1)
    g.egg(p_drip + V((8, -4, -68)), 11, BELLY_PINK_LT, "Root", 6, 4)

    # Chocolate glaze cap sweeping across top, back, and heavy +X shoulder (clear of face eyes!)
    add_glaze_cap(g)
    add_mid_belly_glaze_curtain(g)

    # Colorful sprinkles scattered across top glaze, forehead, and cookie cheeks
    sprinkle_dirs = [
        (-0.28, -0.45, 0.85), (0.05, -0.56, 0.82), (0.28, -0.42, 0.85), (-0.52, -0.22, 0.82),
        (0.18, -0.72, 0.65), (-0.15, -0.76, 0.62), (0.48, -0.60, 0.64), (-0.42, -0.65, 0.63),
        (0.0, -0.86, 0.48), (-0.56, -0.76, 0.30), (0.56, -0.76, 0.30), (-0.10, -0.94, 0.28),
        (0.12, -0.94, 0.26), (0.64, -0.56, 0.50), (0.78, -0.40, 0.44), (-0.64, -0.56, 0.48),
        # Back sprinkles
        (-0.25, 0.65, 0.72), (0.22, 0.68, 0.68), (0.0, 0.82, 0.54), (0.46, 0.62, 0.62),
        (-0.48, 0.58, 0.64), (0.18, 0.90, 0.34), (-0.22, 0.88, 0.36), (0.58, 0.52, 0.48),
    ]
    for i, (dx, dy, dz) in enumerate(sprinkle_dirs):
        off = 11.5 if dz > 0.45 else 4.0
        p, nrm = body_pt(dx, dy, dz, offset=off)
        rm = frame_from_normal(nrm)
        ang = radians(i * 47.0 + 18.0)
        d_vec = rm @ V((cos(ang), sin(ang), 0.0)) * 20.0
        add_sprinkle_pill(g, p, d_vec, SPRINKLES[i % len(SPRINKLES)], r=5.2, n=4)

    # Cotton candy tufts on shoulders and lower sides
    cc_specs = [
        ((-0.90, -0.22, 0.36), 54, COTTON_PK, COTTON_PK_LT, 0.2),   # -X upper shoulder
        ((-0.96, -0.10, 0.24), 38, COTTON_PK, COTTON_PK_LT, 1.8),
        ((0.88, -0.34, 0.16), 54, COTTON_PK, COTTON_PK_LT, 0.9),    # +X right shoulder
        ((0.92, -0.18, -0.06), 46, COTTON_PL, COTTON_PL_LT, 2.2),   # +X right lilac mid
        ((-0.58, -0.64, -0.58), 44, COTTON_PK, COTTON_PK_LT, 1.4),  # lower -X belly fluff
        ((0.46, -0.68, -0.58), 48, COTTON_PK, COTTON_PK_LT, 2.7),   # lower +X belly fluff
        ((0.18, -0.78, -0.68), 44, COTTON_PL, COTTON_PL_LT, 0.5),   # bottom center-right lilac
    ]
    for dvec, r, cb, cl, sd in cc_specs:
        p, _ = body_pt(*dvec, offset=8.0)
        add_cotton_cluster(g, p, r, cb, cl, seed=sd)

    # =========================================================================
    # 2. FACE: Huge pink donut mouth, mismatched eyes, giant stalked eye, side eye
    # =========================================================================
    mouth_p, mouth_n = body_pt(0.0, -0.99, -0.06, offset=16.0)
    mouth_rm = frame_from_normal(mouth_n, up_hint=Z)
    add_oval_donut_mouth(g, mouth_p, rx=106.0, rz=64.0, minor_r=29.0, rot_mat=mouth_rm)

    # Tiny vertical oval biscuit tucked cleanly beside viewer's LEFT edge of donut mouth (-X)
    lb_p, lb_n = body_pt(-0.64, -0.76, -0.05, offset=14.0)
    add_scalloped_biscuit_patch(g, lb_p, patch_frame(lb_n, up_hint=Z), rx=24.0, rz=46.0, thick=15.0, lobes=9, out_sign=1, n=14)

    # Striped blue/yellow/pink marshmallow roll tucked at viewer's RIGHT upper rim of mouth (+X)
    mr_p, mr_n = body_pt(0.59, -0.78, 0.22, offset=16.0)
    mr_d = V((0.62, -0.25, 0.74)).normalized()
    add_twisted_rope(
        g,
        [mr_p - mr_d * 24.0, mr_p + mr_d * 28.0],
        [24.0, 22.0],
        (MINT_MARSH, YELLOW_MARSH, PINK_MARSH),
        turns=1.4,
        steps=2,
        n=5,
        shade_col="a098a8",
    )

    # Viewer's LEFT eye (-X): Big bulging round googly eye (cleanly below glaze drips!)
    re_p, _ = body_pt(-0.34, -0.88, 0.34, offset=15.0)
    add_goofy_eye(
        g,
        re_p,
        r=45.0,
        iris_col="3a241f",
        iris_rim="241410",
        look_dir=(-0.22, -0.96, 0.14),
        side_sign=-1,
        iris_scale=0.28,
        dark_pupil=0.18,
        sclera_n=18,
        sclera_m=10,
    )

    # Viewer's RIGHT eye (+X): Slightly smaller round white eye with stitched dark X
    le_p, _ = body_pt(0.32, -0.88, 0.35, offset=14.0)
    add_x_eye(g, le_p, r=36.0, look_dir=(0.18, -0.97, 0.10))

    # GIANT stalked third blue eyeball erupting from upper-left (-X) chocolate glaze!
    sk_base, _ = body_pt(-0.48, -0.22, 0.85, offset=-12.0)
    sk_mid = sk_base + V((-34.0, -18.0, 74.0))
    sk_top = sk_base + V((-72.0, -34.0, 142.0))
    g.tube(
        [sk_base, sk_mid, sk_top],
        [30.0, 18.0, 34.0],
        lambda t, a: tint(TAFFY_PK_DK, TAFFY_PK, smooth(0.4 + 0.55 * sin(a))),
        "Root",
        n=10,
        steps=2,
    )
    sk_dir = (sk_top - sk_mid).normalized()
    sk_rm = frame_from_normal(sk_dir, up_hint=Y)
    g.ring(sk_top - sk_dir * 6.0, 38.0, 12.0, TAFFY_PK_DK, "Root", rot=sk_rm, n=12, m=6)
    eye3_c = sk_top + sk_dir * 34.0
    add_goofy_eye(
        g,
        eye3_c,
        r=60.0,
        iris_col=BLUE_EYE,
        iris_rim=BLUE_EYE_RIM,
        look_dir=(-0.38, -0.91, 0.18),
        side_sign=-1,
        iris_scale=0.40,
        dark_pupil=0.19,
        sclera_n=20,
        sclera_m=11,
    )

    # Small side green eyeball peeking from upper-RIGHT (+X) chocolate drape!
    e4_p, _ = body_pt(0.80, -0.44, 0.42, offset=16.0)
    add_goofy_eye(
        g,
        e4_p,
        r=35.0,
        iris_col=GREEN_EYE,
        iris_rim=GREEN_EYE_RIM,
        look_dir=(0.48, -0.87, 0.08),
        side_sign=1,
        iris_scale=0.40,
        dark_pupil=0.17,
        sclera_n=16,
        sclera_m=9,
    )

    # =========================================================================
    # 3. CROWN, BACK, & BELLY EMBEDDED CANDY PROPS
    # =========================================================================
    # Top square waffle cracker tilted slightly forward toward viewer (-Y) on crown
    wf_p, wf_n = body_pt(0.06, -0.28, 0.96, offset=22.0)
    wf_rm = frame_from_normal((wf_n + V((0, -0.26, 0))).normalized(), up_hint=-Y) @ rotation(z=32.0)
    add_golden_waffle_slab(g, wf_p, wf_rm, sx=114.0, sy=114.0, th=24.0)

    # Upper-right (+X) chunky 3x2 chocolate bar patch embedded diagonally in glaze!
    cb_p, cb_n = body_pt(0.56, -0.34, 0.74, offset=14.0)
    cb_rm = frame_from_normal(cb_n, up_hint=Z) @ rotation(z=-22.0)
    add_choco_bar_grid(
        g, cb_p, cb_rm, cols=2, rows_n=3, tile_y=40.0, tile_z=38.0, base_thick=24.0, normal_axis="z", normal_sign=1
    )

    # Tiny red-white candy cane poking out top just left of top waffle (-X)
    cc_base, _ = body_pt(-0.18, -0.16, 0.96, offset=-10.0)
    add_candy_cane(g, cc_base, rotation(x=6, y=-12, z=18), scale=0.70, r_base=11.0, stripe_period=24)

    # Small red-white peppermint straw sticking diagonally out upper-left (-X)
    st_base, st_n = body_pt(-0.70, -0.30, 0.65, offset=-6.0)
    g.tube([st_base, st_base + st_n * 68.0], [11.0, 11.0], WHITE, "Root", n=8, steps=1, stripe=24)

    # 5 crisp stepped 3-band candy-corn spikes around silhouette (spaced cleanly from chocolate bar!)
    corn_specs = [
        ((0.36, -0.18, 0.90), 96.0, 32.0),     # top-right upper horn
        ((0.76, -0.22, 0.62), 92.0, 30.0),     # top-right lower horn (cleanly beside chocolate bar!)
        ((-0.80, -0.44, 0.42), 94.0, 31.0),    # viewer's left upper spike
        ((-0.78, -0.52, -0.36), 88.0, 29.0),   # viewer's left lower belly spike
        ((0.86, -0.44, -0.32), 86.0, 28.0),    # viewer's right lower spike
    ]
    for dvec, length, rb in corn_specs:
        p, nrm = body_pt(*dvec, offset=-14.0)
        add_candy_corn(g, p, p + nrm * length, rb, n=7)

    # Two overlapping golden waffle crackers on lower-center belly (enlarged & pulled cleanly forward!)
    w1_p, w1_n = body_pt(-0.14, -0.88, -0.42, offset=28.0)
    w1_rm = frame_from_normal(w1_n, up_hint=Z) @ rotation(z=-20.0)
    add_golden_waffle_slab(g, w1_p, w1_rm, sx=76.0, sy=106.0, th=20.0)

    w2_p, w2_n = body_pt(0.16, -0.88, -0.48, offset=18.0)
    w2_rm = frame_from_normal(w2_n, up_hint=Z) @ rotation(z=18.0)
    add_golden_waffle_slab(g, w2_p, w2_rm, sx=68.0, sy=96.0, th=18.0)

    # Tiny pink marshmallow sugar cube beside left belly wafer (-X)
    sq_p, sq_n = body_pt(-0.42, -0.80, -0.42, offset=12.0)
    add_beveled_block(g, sq_p, (30.0, 30.0, 28.0), 5.0, "ffd4e4", frame_from_normal(sq_n) @ rotation(z=24))

    # Cheerful smiling round chocolate-chip cookie badge on viewer's right lower belly (+X, RIGHT-SIDE UP!)
    sc_p, sc_n = body_pt(0.64, -0.74, -0.18, offset=15.0)
    add_smiling_cookie_badge(g, sc_p, sc_n, r=52.0)

    # Green glossy jelly bean + peppermint swirl disc tucked below smiling cookie
    gb_p, gb_n = body_pt(0.32, -0.88, -0.38, offset=12.0)
    add_gumdrop(g, gb_p, frame_from_normal(gb_n), 21.0, 18.0, 17.0, GREEN_BEAN, GREEN_BEAN_LT, n=9, m=5)

    pm_p, pm_n = body_pt(0.56, -0.74, -0.52, offset=15.0)
    add_peppermint_swirl(g, pm_p, frame_from_normal(pm_n), r=27.0, thick=14.0)

    # Thick diagonal red licorice stick on lower -X belly
    lic_p, _ = body_pt(-0.62, -0.58, -0.54, offset=-6.0)
    add_twisted_rope(
        g,
        [lic_p, lic_p + V((-28, -14, -56)), lic_p + V((-42, -16, -98))],
        [15.0, 13.5, 11.0],
        (LICORICE_RED, LICORICE_DK),
        turns=2.2,
        steps=1,
        n=5,
        shade_col="70101c",
    )
    # Squiggly red licorice worms near upper +X green eye
    lw_base, _ = body_pt(0.76, -0.14, 0.64, offset=-6.0)
    g.tube(
        [lw_base, lw_base + V((36, -6, 36)), lw_base + V((68, -14, 18)), lw_base + V((96, -12, 34))],
        [7.5, 7.0, 6.5, 5.5],
        LICORICE_RED,
        "Root",
        n=5,
        steps=1,
    )
    g.tube(
        [lw_base + V((-10, 16, 12)), lw_base + V((26, 12, 48)), lw_base + V((58, 10, 64))],
        [6.5, 6.0, 5.0],
        LICORICE_DK,
        "Root",
        n=5,
        steps=1,
    )
    # Dangling red licorice strings underneath lower belly
    for dx, dy, offx, dz_len in [(-0.26, -0.35, -18, 68), (-0.06, -0.45, 22, 60), (0.72, -0.50, 44, 48)]:
        lp, _ = body_pt(dx, dy, -0.82, offset=-6.0)
        g.tube(
            [lp, lp + V((offx * 0.5, -10, -dz_len * 0.5)), lp + V((offx, -6, -dz_len))],
            [7.0, 6.0, 5.0],
            LICORICE_RED,
            "Root",
            n=5,
            steps=1,
        )

    # Bright cohesive decorative candy on BACK (+Y) — pops crisply against chocolate glaze!
    bk_w_p, bk_w_n = body_pt(-0.24, 0.92, 0.14, offset=14.0)
    add_golden_waffle_slab(g, bk_w_p, frame_from_normal(bk_w_n) @ rotation(z=18), sx=78.0, sy=78.0, th=18.0)
    bk_pm_p, bk_pm_n = body_pt(0.32, 0.88, -0.02, offset=14.0)
    add_peppermint_swirl(g, bk_pm_p, frame_from_normal(bk_pm_n), r=42.0, thick=18.0)
    bk_c_p, bk_c_n = body_pt(0.05, 0.90, -0.46, offset=-10.0)
    add_candy_corn(g, bk_c_p, bk_c_p + bk_c_n * 72.0, 26.0, n=7)

    # Dangling cream taffy noodles hanging out of BOTH armpits
    for side_s, n_str in ((-1, 4), (1, 4)):
        for i in range(n_str):
            ax, _ = body_pt(side_s * 0.90, -0.26 + i * 0.14, 0.06 - (i % 2) * 0.08, offset=-6.0)
            drop_len = 88.0 + 36.0 * (i % 3)
            out_x = side_s * (26.0 + 14.0 * sin(i * 1.9))
            g.tube(
                [
                    ax,
                    ax + V((out_x * 0.7, -18.0, -drop_len * 0.38)),
                    ax + V((out_x * 1.1, -6.0, -drop_len * 0.74)),
                    ax + V((out_x * 0.65, -14.0, -drop_len)),
                ],
                [8.5, 7.5, 6.5, 5.0],
                TAFFY_CREAM,
                "Root",
                n=5,
                steps=1,
            )

    # =========================================================================
    # 4. ASYMMETRIC ARMS
    # =========================================================================
    # --- RIGHT ARM (-X, viewer's left): HEAVY CHOCOLATE BAR ARM ---
    r_shld, _ = body_pt(-0.92, -0.14, 0.04, offset=-14.0)
    r_elbow = r_shld + V((-98.0, -18.0, -74.0))
    r_ua_mid = r_shld.lerp(r_elbow, 0.52)
    r_ua_dir = (r_elbow - r_shld).normalized()
    r_ua_rm = frame_from_normal(r_ua_dir, up_hint=Y)
    add_choco_bar_grid(
        g, r_ua_mid, r_ua_rm, cols=1, rows_n=2, tile_y=64.0, tile_z=62.0, base_thick=68.0, normal_axis="x", normal_sign=-1, both_sides=True
    )

    add_marsh_cuff(g, r_elbow, r_ua_dir, major_r=38.0, minor_r=17.0, colors=(PINK_MARSH, WHITE, MINT_MARSH))

    r_fa_dir = V((-0.32, -0.22, -0.92)).normalized()
    r_fa_mid = r_elbow + r_fa_dir * 94.0
    r_fa_rm = frame_from_normal(r_fa_dir, up_hint=-Y)
    add_choco_bar_grid(
        g, r_fa_mid, r_fa_rm, cols=2, rows_n=3, tile_y=50.0, tile_z=48.0, base_thick=68.0, normal_axis="y", normal_sign=-1, both_sides=True
    )
    # 4 blocky chunky chocolate fingers + naturally tucked inner thumb
    r_palm = r_elbow + r_fa_dir * 166.0
    r_right = r_fa_rm @ X
    r_fwd = r_fa_rm @ Y
    for fi, ox in enumerate((-42.0, -14.0, 14.0, 42.0)):
        f_len = 64.0 if fi in (1, 2) else 54.0
        f0 = r_palm + r_right * ox
        f1 = f0 + r_fa_dir * (f_len * 0.55) - r_fwd * 14.0
        f2 = f1 + r_fa_dir * (f_len * 0.45) - r_fwd * 26.0 + r_right * (12.0 if ox < 0 else 2.0)
        add_beveled_block(g, f0.lerp(f1, 0.5), (22.0, 26.0, f_len * 0.62), 4.0, CHOCO_BASE, r_fa_rm @ rotation(x=16))
        add_beveled_block(g, f1.lerp(f2, 0.5), (20.0, 23.0, f_len * 0.52), 4.0, CHOCO_DARK, r_fa_rm @ rotation(x=42))
    # Tucked inner thumb curling down & slightly forward along palm
    th0 = r_palm + r_right * 52.0 + r_fa_dir * (-30.0) - r_fwd * 14.0
    add_beveled_block(g, th0 + V((10, -16, -24)), (22.0, 24.0, 50.0), 4.5, CHOCO_MID, r_fa_rm @ rotation(x=28, y=-22))

    # --- LEFT ARM (+X, viewer's right): WAFFLE & MARSHMALLOW CLAW ARM ---
    l_shld, _ = body_pt(0.92, -0.14, 0.04, offset=-14.0)
    l_elbow = l_shld + V((94.0, -18.0, -66.0))
    l_ua_dir = (l_elbow - l_shld).normalized()
    first_ua = len(g.pts)
    g.tube([l_shld, l_shld.lerp(l_elbow, 0.5) + V((0, 0, 8)), l_elbow], [28.0, 22.0, 24.0], WAFER_LT, "Root", n=9, steps=2)
    for i in range(first_ua, len(g.pts)):
        p = g.pts[i] * (1.0 / g.unit)
        g.uv[i] = pastry(p.x, p.z, 26.0, holes=False)
    add_marsh_cuff(g, l_elbow, l_ua_dir, major_r=36.0, minor_r=17.0, colors=(PINK_MARSH, WHITE, MINT_MARSH))

    l_fa_dir = V((0.30, -0.20, -0.93)).normalized()
    l_fa_mid = l_elbow + l_fa_dir * 72.0
    l_fa_rm = frame_from_normal(l_fa_dir, up_hint=-Y)
    add_choco_bar_grid(
        g, l_fa_mid, l_fa_rm, cols=2, rows_n=2, tile_y=40.0, tile_z=42.0, base_thick=62.0, normal_axis="y", normal_sign=-1, both_sides=True
    )
    l_wrist = l_elbow + l_fa_dir * 126.0
    g.ring(l_elbow + l_fa_dir * 26.0, 44.0, 9.0, LICORICE_RED, "Root", rot=l_fa_rm, n=12, m=6)
    g.ring(l_wrist - l_fa_dir * 24.0, 44.0, 9.0, LICORICE_RED, "Root", rot=l_fa_rm, n=12, m=6)
    add_marsh_cuff(g, l_wrist, l_fa_dir, major_r=32.0, minor_r=14.0, colors=(GREEN_BEAN_LT, PINK_MARSH, YELLOW_MARSH))

    # 3-prong JAGGED WAFFLE-CONE CRAB CLAW (fanned slightly wider!)
    l_palm = l_wrist + l_fa_dir * 42.0
    l_right = l_fa_rm @ X
    l_fwd = l_fa_rm @ Y
    add_golden_waffle_slab(g, l_palm, l_fa_rm @ rotation(x=90), sx=100.0, sy=74.0, th=42.0)
    prongs = [
        ([l_palm - l_right * 36 + l_fa_dir * 14,
          l_palm - l_right * 68 + l_fa_dir * 52 - l_fwd * 12,
          l_palm - l_right * 44 + l_fa_dir * 98 - l_fwd * 24],
         [23.0, 19.0, 5.0]),
        ([l_palm + l_fa_dir * 22,
          l_palm + l_right * 4 + l_fa_dir * 70 - l_fwd * 14,
          l_palm - l_right * 4 + l_fa_dir * 118 - l_fwd * 26],
         [24.0, 19.0, 5.0]),
        ([l_palm + l_right * 38 + l_fa_dir * 14,
          l_palm + l_right * 72 + l_fa_dir * 54 - l_fwd * 10,
          l_palm + l_right * 46 + l_fa_dir * 100 - l_fwd * 22],
         [23.0, 19.0, 5.0]),
    ]
    for p_path, p_rads in prongs:
        add_waffle_prong(g, p_path, p_rads)

    # =========================================================================
    # 5. ASYMMETRIC 3 LEGS (Shorter, chunkier silhouette matching reference!)
    # =========================================================================
    # --- RIGHT LEG (-X, viewer's left): Wafer-roll + Oreo knee + cookie sole + ORANGE GUMDROP TOE ---
    rl_hip, _ = body_pt(-0.44, -0.18, -0.82, offset=-20.0)
    rl_knee = V((-146.0, -34.0, 166.0))
    rl_ankle = V((-114.0, -24.0, 46.0))
    g.wafer_stick([rl_hip, rl_knee], [34.0, 30.0], stripe_period=20, n=9, steps=1)
    g.wafer_stick([rl_knee, rl_ankle], [29.0, 28.0], stripe_period=20, n=9, steps=1)
    rl_krm = frame_from_normal((rl_hip - rl_ankle).normalized(), up_hint=Y)
    add_oreo(g, rl_knee, r=42.0, thickness=26.0, rot=rl_krm, n=14)
    g.disc(
        V((-112.0, -34.0, 16.0)),
        60.0,
        68.0,
        24.0,
        lambda q: tint(BISCUIT_RIM, BISCUIT_LT, smooth(q.z / 24.0 + 0.5)),
        "Root",
        n=14,
        uv=lambda q: pastry(q.x, q.y, 18.0, holes=True),
    )
    add_gumdrop(g, V((-142.0, -76.0, 34.0)), rotation(x=6, z=-18), 38.0, 40.0, 38.0, ORANGE, ORANGE_LT, n=10, m=6)

    # --- MIDDLE 3RD LEG (+X inner): Spindly candy-cane leg + LILAC GUMDROP SHOE ---
    ml_hip, _ = body_pt(0.28, -0.14, -0.86, offset=-12.0)
    ml_nub = ml_hip + V((14.0, 0.0, -30.0))
    ml_knee = V((112.0, -8.0, 144.0))
    ml_ankle = V((86.0, -14.0, 38.0))
    g.egg(ml_hip.lerp(ml_nub, 0.5), (18.0, 18.0, 22.0), "d8d0a4", "Root", 7, 4)
    g.tube([ml_nub, ml_knee, ml_ankle], [15.5, 13.5, 13.0], WHITE, "Root", n=8, steps=2, stripe=26)
    g.disc(V((96.0, -28.0, 12.0)), 38.0, 48.0, 20.0, "9278bd", "Root", n=10)
    add_gumdrop(g, V((98.0, -44.0, 28.0)), rotation(z=12), 29.0, 31.0, 29.0, LILAC, LILAC_LT, n=9, m=5)

    # --- LEFT LEG (+X, viewer's right): Scalloped cookie hip + wafer-roll + Oreo + big tilted cookie foot ---
    lh_p, lh_n = body_pt(0.68, -0.44, -0.60, offset=-2.0)
    add_scalloped_biscuit_patch(g, lh_p, patch_frame(lh_n, up_hint=Z), rx=58.0, rz=58.0, thick=22.0, lobes=11, out_sign=1, n=14)

    ll_hip = lh_p + lh_n * 6.0
    ll_knee = V((234.0, -48.0, 184.0))
    ll_ankle = V((218.0, -32.0, 62.0))
    g.wafer_stick([ll_hip, ll_knee], [32.0, 30.0], stripe_period=20, n=9, steps=1)
    g.wafer_stick([ll_knee, ll_ankle], [29.0, 29.0], stripe_period=20, n=9, steps=1)
    ll_krm = frame_from_normal((ll_hip - ll_knee).normalized(), up_hint=Y)
    add_oreo(g, ll_knee, r=42.0, thickness=26.0, rot=ll_krm, n=14)

    # Lively tilted big scalloped cookie sole (heel kissing Z~0 for grounded stomping energy!)
    foot_rm = rotation(x=-34.0, y=-16.0, z=20.0)
    g.disc(
        ll_ankle + V((10.0, -18.0, -12.0)),
        68.0,
        76.0,
        26.0,
        lambda q: tint(BISCUIT_RIM, BISCUIT_LT, smooth(q.z / 26.0 + 0.5)),
        "Root",
        rot=foot_rm,
        n=16,
        uv=lambda q: pastry(q.x, q.y, 18.0, holes=True),
    )

    g.export_showcase(target_height=1050, ground=True)


if __name__ == "__main__":
    build()
