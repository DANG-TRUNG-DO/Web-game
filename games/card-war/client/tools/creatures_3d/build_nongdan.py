"""Nông Dân Kẹo (nongdan) — Showcase Static 3D Model v3 (1-star Common, M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/1star/M_size/nongdan_x.png

v3 final polish over v2:
- Routed apron back shoulder straps along 7 exact surface points over BOTH marshmallow puffs
  (zero clipping into upper/lower marshmallow puffs in Back view, zero gap in Side view).
- Seated kawaii eyes 3mm deeper into the smooth pink macaron cheek contour for a sleeker Side
  profile while lifting the delicate arched eyebrows slightly to frame the glossy eyes.
- Snuggled straw sunhat brim 6mm tighter over the pistachio-green macaron and switched crown
  UVs to uniform 1:1 aspect-ratio meridional woven straw hatching (zero vertical stretch).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    V,
    angles,
    clamp,
    pastry,
    rotation,
    smooth,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    basis_from_forward,
)

# ── Palette closely matched to nongdan_x.png ──────────────────────────────────
# Yellow bottom macaron
YEL_HI = "fae07c"
YEL_MID = "f0c14b"
YEL_DK = "c98e26"
YEL_PIED = "e2aa3a"
CREAM_YEL = "fdf4d0"
CREAM_YEL_DK = "e6d49c"

# White double-puff marshmallow torso
MARSH_HI = "fffdf9"
MARSH_MID = "f4ece2"
MARSH_DK = "d8cabd"

# Pink macaron head
PINK_HI = "fbc6d4"
PINK_MID = "f49fb4"
PINK_DK = "d97992"
PINK_PIED = "e58da4"
PINK_BLUSH = "ea6884"
CREAM_PINK = "fdf3d6"
CREAM_PINK_DK = "e4d1a0"

# Pistachio-green top macaron
GRN_HI = "bfe59c"
GRN_MID = "9dd174"
GRN_DK = "72a84e"
GRN_PIED = "8bc062"
CREAM_GRN = "fbf5cc"
CREAM_GRN_DK = "dfd69c"

# Woven straw sunhat & floral trim
STRAW_HI = "f5d588"
STRAW_MID = "dfb25e"
STRAW_DK = "b6823c"
STRAW_UNDER = "96632e"
HAT_RIBBON = "df8238"
HAT_RIBBON_DK = "b25b1d"
FLW_YELLOW = "ffdc52"
FLW_YELLOW_HI = "fff29c"
FLW_PINK = "f4769c"
FLW_PINK_HI = "ffb4ca"
FLW_BLUE = "6ac2f0"
FLW_BLUE_HI = "b4e6ff"
LEAF_HI = "70c256"
LEAF_DK = "478f34"

# Patchwork apron & accessories
Q_PINK = "f292a8"
Q_MINT = "7cd2b8"
Q_TEAL = "6bc4bc"
Q_YELLOW = "f8d86c"
Q_PEACH = "f4a272"
Q_CREAM = "fff4dc"
APRON_TRIM = "e48278"
STRAP_COL = "e88878"
STRAP_DK = "c46658"
BOW_HI = "f4a870"
BOW_MID = "e2864c"
BOW_DK = "b8602c"
BTN_GOLD = "e49b42"
BTN_HI = "fce08b"
SEED_CREAM = "fff3d2"
SEED_MINT = "a6dab0"
SEED_PRINT = "e87c46"

# Pretzel limbs & orange rain boots
PRETZEL_HI = "e09a56"
PRETZEL_MID = "be7232"
PRETZEL_DK = "88481c"
BOOT_HI = "f6b058"
BOOT_MID = "e4822e"
BOOT_DK = "b6581a"
BOOT_SOLE = "8c3e12"
BOOT_CUFF = "f6ba68"
BOOT_IN = "4a2210"

# Melted chocolate watering can & water
CAN_HI = "905536"
CAN_MID = "643620"
CAN_DK = "3c1c10"
CAN_IN = "240f08"
CAN_DRIP_HI = "68341c"
CAN_DRIP = "461f10"
ROSE_MID = "a86c42"
ROSE_FACE = "c88e60"
ROSE_HOLE = "3a1a0e"
WATER_HI = "e4f8ff"
WATER_MID = "8edcf8"
WATER_DK = "58b4e2"

# Kawaii face
EYE_SCLERA = "2a1218"
EYE_IRIS = "401f29"
EYE_RIM = "1a090e"
LASH_COL = "2a1218"
MOUTH_IN = "5c1d2a"
MOUTH_RIM = "40131c"
TONGUE_COL = "f0748c"
TONGUE_HI = "fba4b8"


# ── Parametric Body & Head Surface Helpers ───────────────────────────────────
# Cozy stocky vertical stack (total height ~836mm raw, scaled cleanly to target_height=880mm)
YELLOW_ZC = 216.0
YELLOW_H = 148.0
YELLOW_RX = 160.0
YELLOW_RY = 142.0

TORSO_Z0 = 282.0
TORSO_ZMID = 352.0
TORSO_Z1 = 424.0

HEAD_C = V((0.0, 0.0, 500.0))
HEAD_RX = 156.0
HEAD_RY = 138.0
HEAD_H = 154.0
HEAD_RZ = HEAD_H * 0.5

GREEN_ZC = 631.0
GREEN_H = 104.0
GREEN_RX = 144.0
GREEN_RY = 130.0


def body_profile(z):
    """Exact (rx, ry) envelope of the yellow macaron (z<286) + double marshmallow torso (z>=286)."""
    if z >= 286.0:
        if z < TORSO_ZMID:
            u = (z - 319.0) / 33.0
            bulge = sqrt(max(0.18, 1.0 - 0.34 * u * u))
            return 146.0 * bulge, 128.0 * bulge
        else:
            u = (z - 388.0) / 36.0
            bulge = sqrt(max(0.16, 1.0 - 0.42 * u * u))
            return 144.0 * bulge, 126.0 * bulge
    else:
        u = clamp(abs(z - YELLOW_ZC) / (YELLOW_H * 0.5))
        bulge = sqrt(max(0.18, 1.0 - 0.52 * (u ** 2.2)))
        return YELLOW_RX * bulge, YELLOW_RY * bulge


def body_surface(theta, z, push=0.0):
    """Exact point & outward normal on marshmallow torso or yellow macaron at azimuth theta (0 = -Y)."""
    rx, ry = body_profile(z)
    sx, cy = sin(theta), -cos(theta)
    p = V((rx * sx, ry * cy, z))
    n = V((sx / rx, cy / ry, 0.0)).normalized()
    return p + n * push, n


def apron_profile(z):
    """Smooth cloth-draped (rx, ry) envelope over torso & hips so apron flows naturally without dipping."""
    rx_b, ry_b = body_profile(z)
    t_skirt = smooth((320.0 - z) / 140.0)
    rx_drape = 142.0 + 24.0 * t_skirt
    ry_drape = 126.0 + 24.0 * t_skirt
    return max(rx_b + 5.5, rx_drape), max(ry_b + 6.5, ry_drape)


def apron_surface(theta, z, push=0.0):
    """Exact point & outward normal on apron cloth at azimuth theta (0 = front -Y, + = +X) and height z."""
    rx, ry = apron_profile(z)
    sx, cy = sin(theta), -cos(theta)
    p = V((rx * sx, ry * cy, z))
    n = V((sx / rx, cy / ry, 0.0)).normalized()
    return p + n * push, n


def head_front(x, z, push=0.0):
    """Exact point & outward unit normal on the seamless front pink face of the macaron head."""
    nx = max(-0.88, min(0.88, (x - HEAD_C.x) / HEAD_RX))
    nz = max(-0.88, min(0.88, (z - HEAD_C.z) / HEAD_RZ))
    # Matches the exact smooth super-rounded front face profile of add_pink_macaron_head!
    r_z = sqrt(max(0.08, 1.0 - (abs(nz) ** 2.15) * 0.96))
    r_x_norm = clamp(nx / max(0.15, r_z))
    ny_mag = sqrt(max(0.06, 1.0 - r_x_norm * r_x_norm)) * r_z
    p = V((HEAD_C.x + nx * HEAD_RX, HEAD_C.y - ny_mag * HEAD_RY, HEAD_C.z + nz * HEAD_RZ))
    n = V((nx / HEAD_RX, -ny_mag / HEAD_RY, nz / HEAD_RZ)).normalized()
    return p + n * push, n


# ── Custom Showcase Builders ─────────────────────────────────────────────────
def add_rain_boot(g, center_xy, yaw_deg):
    """Sculpted glazed caramel-orange rain boot grounded solidly at Z=0 with plump toe & rolled cuff."""
    rot = rotation(z=yaw_deg)
    cx, cy = center_xy
    base = V((cx, cy, 0.0))

    sections = [
        # (ly, wx, zb, zt, col_top)
        (26.0, 18.5, 2.0, 35.0, BOOT_MID),
        (14.0, 25.0, 0.0, 45.0, BOOT_MID),
        (-3.0, 25.5, 0.0, 45.0, BOOT_HI),
        (-24.0, 26.8, 0.0, 41.0, BOOT_HI),
        (-41.0, 23.5, 1.5, 33.0, BOOT_HI),
        (-50.0, 15.0, 6.5, 23.0, BOOT_MID),
    ]
    n_f = 10
    rows = []
    for ly, wx, zb, zt, top_c in sections:
        zc = 0.5 * (zb + zt)
        hz = 0.5 * (zt - zb)
        row = []
        for a in angles(n_f):
            ca, sa = cos(a), sin(a)
            lx = wx * ca
            lz = zc + hz * (sa if sa >= 0 else -((-sa) ** 0.52))
            if sa < -0.35:
                col = BOOT_SOLE
            else:
                col = tint(BOOT_DK, top_c, smooth(0.32 + 0.68 * max(0.0, sa)))
            row.append(g.point(base + rot @ V((lx, ly, lz)), col, "Root"))
        rows.append(row)
    g.loft(rows)

    shaft_rings = [
        (26.0, 24.0, 24.5, BOOT_MID),
        (46.0, 23.0, 23.5, BOOT_MID),
        (68.0, 24.4, 24.8, BOOT_HI),
        (84.0, 25.8, 26.2, BOOT_CUFF),
    ]
    s_rows = []
    for zs, rx, ry, col_s in shaft_rings:
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.35 + 0.48 * (-sa) + 0.20 * (zs / 84.0))
            col = tint(BOOT_DK, col_s, 0.35 + 0.65 * lit)
            row.append(g.point(base + rot @ V((rx * ca, 2.0 + ry * sa, zs)), col, "Root"))
        s_rows.append(row)
    g.loft(s_rows)

    g.ring(base + rot @ V((0.0, 2.0, 84.0)), 25.5, 6.2, BOOT_CUFF, "Root", rot=rot, n=14, m=5)
    g.disc(base + rot @ V((0.0, 2.0, 80.0)), 20.5, 20.5, 4.0, BOOT_IN, "Root", rot=rot, n=10)
    g.egg(base + rot @ V((-5.0, -32.0, 34.0)), (7.4, 9.5, 4.2), "ffd48a", "Root", 6, 4, rot=rot @ rotation(x=24))


def add_french_macaron(
    g,
    z_center,
    rx,
    ry,
    total_h,
    shell_hi,
    shell_mid,
    shell_dk,
    pied_col,
    cream_hi,
    cream_dk,
    n=24,
):
    """Authentic 3-part French macaron: lower shell+ruffled pied, cream filling, upper shell+ruffled pied."""
    hh = total_h * 0.5

    def build_shell(sign):
        prof = [
            (0.24, 0.99, False),
            (0.58, 0.94, False),
            (0.84, 0.80, False),
            (0.98, 0.56, False),
            (1.01, 0.36, False),
            (0.99, 0.25, True),
            (0.94, 0.16, True),
        ]
        if sign < 0:
            prof = list(reversed(prof))
        rows = []
        for r_s, z_f, is_pied in prof:
            z = z_center + sign * hh * z_f
            row = []
            for a in angles(n):
                ca, sa = cos(a), sin(a)
                ruffle = (1.0 + 0.028 * sin(14.0 * a) + 0.014 * cos(22.0 * a)) if is_pied else 1.0
                px = rx * r_s * ruffle * ca
                py = ry * r_s * ruffle * sa
                if is_pied:
                    col = tint(shell_dk, pied_col, smooth(0.45 + 0.40 * (-sa) + 0.18 * sin(14.0 * a)))
                else:
                    lit = smooth(0.35 + 0.42 * (-sa) + 0.28 * (0.5 + 0.5 * sign * z_f))
                    col = tint(shell_dk, shell_hi, lit * 0.88)
                    col = tint(col, shell_mid, 0.22)
                row.append(g.point((px, py, z), col, "Root"))
            rows.append(row)
        g.loft(rows)

    build_shell(-1)
    build_shell(+1)

    cream_prof = [
        (0.84, -0.22, cream_dk),
        (0.96, -0.10, cream_hi),
        (0.985, 0.0, cream_hi),
        (0.96, 0.10, cream_hi),
        (0.84, 0.22, cream_dk),
    ]
    c_rows = []
    for r_s, z_f, c_base in cream_prof:
        z = z_center + hh * z_f
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            wave = 1.0 + 0.012 * cos(10.0 * a)
            col = tint(cream_dk, c_base, smooth(0.40 + 0.52 * (-sa)))
            row.append(g.point((rx * r_s * wave * ca, ry * r_s * wave * sa, z), col, "Root"))
        c_rows.append(row)
    g.loft(c_rows)


def add_pink_macaron_head(g):
    """Single continuous closed lofted pink macaron head!
    Across the front (-Y, |theta| < ~36 deg), it forms a 100% seamless, smooth, outline-free
    pastel-pink kawaii face with richly painted soft rosy blush cheeks.
    Across both flanks & back (|theta| > ~52 deg), it smoothly sculpts the authentic French
    macaron upper ruffled pied, pale buttercream filling band, and lower ruffled pied!
    """
    zc = HEAD_C.z
    hh = HEAD_RZ
    rx, ry = HEAD_RX, HEAD_RY

    # Vertical stations (z_frac in [-1, 1], side_r_scale, band_type)
    # Tight seam pairs around pied & cream give razor-sharp macaron bands on flanks/back!
    stations = [
        (-0.99, 0.24, "shell"),
        (-0.93, 0.58, "shell"),
        (-0.78, 0.85, "shell"),
        (-0.56, 0.98, "shell"),
        (-0.36, 1.01, "shell"),
        (-0.27, 0.99, "pied"),
        (-0.18, 0.93, "pied"),
        (-0.14, 0.955, "cream"),
        (0.00,  0.985, "cream"),
        (0.14,  0.955, "cream"),
        (0.18,  0.93, "pied"),
        (0.27,  0.99, "pied"),
        (0.36,  1.01, "shell"),
        (0.56,  0.98, "shell"),
        (0.78,  0.85, "shell"),
        (0.93,  0.58, "shell"),
        (0.99,  0.24, "shell"),
    ]
    n = 32
    rows = []
    for z_f, r_side, btype in stations:
        z = zc + hh * z_f
        # Smooth continuous front-face radius profile at z_f (matches head_front!)
        r_face = sqrt(max(0.06, 1.0 - (abs(z_f) ** 2.15) * 0.96))
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            # Front (-Y) corresponds to sa = -1, ca = 0 -> azimuth from front:
            front_cos = -sa  # +1 at front (-Y), 0 at sides, -1 at back (+Y)
            # side_mask = 0 on front face (|theta| < ~36 deg, front_cos > 0.81),
            # ramping smoothly to 1 on flanks & back (|theta| > ~56 deg, front_cos < 0.56)
            side_mask = smooth((0.80 - front_cos) / 0.24)

            ruffle = (1.0 + 0.026 * sin(16.0 * a) + 0.012 * cos(24.0 * a)) if btype == "pied" else 1.0
            r_eff = r_face * (1.0 - side_mask) + (r_side * ruffle) * side_mask

            px = rx * r_eff * ca
            py = ry * r_eff * sa

            # Base smooth pink face shading + soft rosy watercolor blush cheeks!
            lit = smooth(0.36 + 0.40 * front_cos + 0.26 * (0.5 + 0.5 * z_f))
            face_c = tint(PINK_DK, PINK_HI, lit * 0.88)
            face_c = tint(face_c, PINK_MID, 0.16)

            # Soft coral-pink oval blush cheeks around |ca| ~ 0.54, z_f ~ -0.14 on front face
            bx = (abs(ca) - 0.54) / 0.21
            bz = (z_f + 0.14) / 0.22
            blush_w = smooth(1.0 - bx * bx - bz * bz) * smooth((front_cos - 0.42) / 0.40) * (1.0 - side_mask * 0.75)
            face_c = tint(face_c, PINK_BLUSH, 0.68 * blush_w)

            # Blend smoothly to authentic macaron pied / buttercream filling on sides & back!
            if btype == "cream":
                cream_c = tint(CREAM_PINK_DK, CREAM_PINK, smooth(0.38 + 0.52 * front_cos))
                col = tint(face_c, cream_c, smooth((side_mask - 0.15) / 0.55))
            elif btype == "pied":
                pied_c = tint(PINK_DK, PINK_PIED, smooth(0.42 + 0.38 * front_cos + 0.20 * sin(16.0 * a)))
                col = tint(face_c, pied_c, smooth((side_mask - 0.10) / 0.60))
            else:
                col = face_c

            row.append(g.point((px, py, z), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_double_marshmallow_torso(g):
    """Plush double-puff white marshmallow torso (z=282..424) with soft mid-waist crease."""
    z_rings = [
        282.0, 294.0, 308.0, 324.0, 340.0,
        TORSO_ZMID,  # mid marshmallow waist crease
        366.0, 384.0, 402.0, 416.0, 424.0,
    ]
    n = 22
    rows = []
    for z in z_rings:
        rx, ry = body_profile(z)
        if z <= 284.0 or z >= 422.0:
            rx *= 0.72
            ry *= 0.72
        crease_shade = smooth(1.0 - abs(z - TORSO_ZMID) / 13.0)
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.35 + 0.42 * (-sa) + 0.20 * ((z - TORSO_Z0) / (TORSO_Z1 - TORSO_Z0)))
            col = tint(MARSH_DK, MARSH_HI, 0.36 + 0.64 * lit)
            col = tint(col, MARSH_DK, 0.34 * crease_shade)
            row.append(g.point((rx * ca, ry * sa, z), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_patchwork_apron(g):
    """Seamless thick curved patchwork farmer apron, snug torso-hugging straps, bib pocket,
    lower-right pocket with 2 seed packets, waist tie ribbon, and fuller back bow."""
    patch_grid = [
        [Q_MINT,   Q_CREAM,  Q_PINK,   Q_PEACH],
        [Q_MINT,   Q_YELLOW, Q_PINK,   Q_CREAM],
        [Q_PINK,   Q_PEACH,  Q_MINT,   Q_YELLOW],
        [Q_PEACH,  Q_PINK,   Q_MINT,   Q_PINK],
        [Q_MINT,   Q_YELLOW, Q_TEAL,   Q_PINK],
    ]
    z_bounds = [408.0, 362.0, 316.0, 268.0, 220.0, 174.0]
    n_rows = 5
    n_cols = 4

    v_samples = []
    for r in range(n_rows):
        z0, z1 = z_bounds[r], z_bounds[r + 1]
        eps_z = 2.0
        v_samples.append((z0 if r == 0 else z0 - eps_z, r))
        v_samples.append((0.5 * (z0 + z1), r))
        v_samples.append((z1 if r == n_rows - 1 else z1 + eps_z, r))

    u_samples = []
    for c in range(n_cols):
        u0 = -1.0 + (2.0 * c) / n_cols
        u1 = -1.0 + (2.0 * (c + 1)) / n_cols
        eps_u = 0.018
        u_samples.append((u0 if c == 0 else u0 + eps_u, c))
        u_samples.append((0.5 * (u0 + u1), c))
        u_samples.append((u1 if c == n_cols - 1 else u1 - eps_u, c))

    def half_angle(z):
        if z >= 316.0:
            t = clamp((408.0 - z) / 92.0)
            return radians(35.0 + 11.0 * smooth(t))
        else:
            t = clamp((316.0 - z) / 142.0)
            return radians(46.0 + 12.0 * smooth(t ** 0.85))

    thick = 7.2
    front_grid = []
    back_grid = []
    for z, r_idx in v_samples:
        ha = half_angle(z)
        frow, brow = [], []
        for u_norm, c_idx in u_samples:
            th = u_norm * ha
            p_base, n = apron_surface(th, z, push=2.0)
            col_p = patch_grid[r_idx][c_idx]
            lit = smooth(0.42 + 0.36 * cos(th) + 0.18 * ((z - 174.0) / 234.0))
            col_lit = tint(tint(col_p, "8a6a66", 0.18), col_p, 0.35 + 0.65 * lit)
            frow.append(g.point(p_base + n * (thick * 0.55), col_lit, "Root"))
            brow.append(g.point(p_base - n * (thick * 0.45), Q_CREAM, "Root"))
        front_grid.append(frow)
        back_grid.append(brow)

    nv = len(v_samples) - 1
    nu = len(u_samples) - 1
    for iv in range(nv):
        for iu in range(nu):
            g.faces.append((front_grid[iv][iu], front_grid[iv + 1][iu], front_grid[iv + 1][iu + 1], front_grid[iv][iu + 1]))
            g.faces.append((back_grid[iv][iu], back_grid[iv][iu + 1], back_grid[iv + 1][iu + 1], back_grid[iv + 1][iu]))
    for iu in range(nu):
        g.faces.append((front_grid[0][iu], front_grid[0][iu + 1], back_grid[0][iu + 1], back_grid[0][iu]))
        g.faces.append((front_grid[nv][iu + 1], front_grid[nv][iu], back_grid[nv][iu], back_grid[nv][iu + 1]))
    for iv in range(nv):
        g.faces.append((front_grid[iv + 1][0], front_grid[iv][0], back_grid[iv][0], back_grid[iv + 1][0]))
        g.faces.append((front_grid[iv][nu], front_grid[iv + 1][nu], back_grid[iv + 1][nu], back_grid[iv][nu]))

    # Delicate coral-pink stitched hem piping around apron border
    top_edge = [apron_surface((k / 6.0 * 2.0 - 1.0) * half_angle(408.0), 408.0, push=6.2)[0] for k in range(7)]
    bot_edge = [apron_surface((k / 8.0 * 2.0 - 1.0) * half_angle(174.0), 174.0, push=6.2)[0] for k in range(9)]
    g.tube(top_edge, 3.2, APRON_TRIM, "Root", n=5)
    g.tube(bot_edge, 3.4, APRON_TRIM, "Root", n=5)
    for s in (-1, 1):
        side_edge = [
            apron_surface(s * half_angle(z), z, push=6.0)[0]
            for z in (408.0, 362.0, 316.0, 268.0, 220.0, 174.0)
        ]
        g.tube(side_edge, 3.1, APRON_TRIM, "Root", n=5)

    # Coral-salmon shoulder straps hugging BOTH marshmallow puffs cleanly on shoulders & back!
    for s in (-1, 1):
        p_bib, _ = apron_surface(s * radians(30.0), 404.0, push=7.5)
        p_sh_f, _ = body_surface(s * radians(35.0), 418.0, push=5.2)
        p_sh_t = V((s * 84.0, -6.0, 429.0))
        p_bk_top = V((s * 82.0, 62.0, 422.0))
        p_bk_u1, _ = body_surface(s * radians(142.0), 404.0, push=6.2)
        p_bk_u2, _ = body_surface(s * radians(145.0), 384.0, push=6.2)
        p_bk_mid, _ = body_surface(s * radians(147.0), 352.0, push=5.5)
        p_bk_l1, _ = body_surface(s * radians(149.0), 322.0, push=6.2)
        p_bk_lo, _ = body_surface(s * radians(152.0), 296.0, push=5.5)
        strap_pts = [p_bib, p_sh_f, p_sh_t, p_bk_top, p_bk_u1, p_bk_u2, p_bk_mid, p_bk_l1, p_bk_lo]
        g.tube(
            strap_pts,
            [(10.0, 4.4)] * len(strap_pts),
            lambda t, a: tint(STRAP_DK, STRAP_COL, 0.40 + 0.50 * (1.0 - t)),
            "Root",
            n=6,
            steps=1,
        )
        # Glossy caramel-gold button at each bib strap corner
        p_btn, n_btn = apron_surface(s * radians(30.0), 399.0, push=10.0)
        mat_b, rv, uv, fv = basis_from_forward(n_btn)
        g.egg(p_btn, (9.8, 9.8, 6.2), BTN_GOLD, "Root", 9, 5, rot=mat_b)
        g.egg(p_btn + fv * 4.5 - rv * 2.2 + uv * 2.2, 2.9, BTN_HI, "Root", 6, 4)

    # Small cute upper chest bib pocket
    p_bp, n_bp = apron_surface(radians(4.0), 350.0, push=7.5)
    mat_bp, _, uv_bp, fv_bp = basis_from_forward(n_bp)
    g.box(p_bp, (34.0, 30.0, 5.5), 3.0, Q_YELLOW, "Root", rot=mat_bp)
    g.tube(
        [p_bp + mat_bp @ V((-16.0, 14.0, 2.6)), p_bp + mat_bp @ V((16.0, 14.0, 2.6))],
        2.2,
        APRON_TRIM,
        "Root",
        n=4,
    )

    # Lower-right curved patch pocket (+X) + 2 crisp tilted seed packets peeking out!
    p_pk, n_pk = apron_surface(radians(24.0), 228.0, push=9.5)
    mat_pk, rv_pk, uv_pk, fv_pk = basis_from_forward(n_pk)
    g.box(p_pk, (54.0, 46.0, 9.5), 6.0, Q_YELLOW, "Root", rot=mat_pk)
    g.box(p_pk - uv_pk * 13.0 + fv_pk * 1.4, (49.0, 14.0, 8.2), 3.2, Q_PINK, "Root", rot=mat_pk)
    g.tube(
        [p_pk - rv_pk * 26.0 + uv_pk * 22.0 + fv_pk * 3.5, p_pk + rv_pk * 26.0 + uv_pk * 22.0 + fv_pk * 3.5],
        3.0,
        APRON_TRIM,
        "Root",
        n=5,
    )
    # Left seed packet (warm cream + coral carrot/flower icon)
    sp1_c = p_pk - rv_pk * 10.5 + uv_pk * 32.0 - fv_pk * 0.6
    sp1_rot = mat_pk @ rotation(z=10.0, x=-6.0)
    g.box(sp1_c, (25.0, 33.0, 5.4), 1.4, SEED_CREAM, "Root", rot=sp1_rot)
    g.egg(sp1_c + fv_pk * 3.2 - uv_pk * 1.0, (5.6, 6.8, 2.5), SEED_PRINT, "Root", 7, 4, rot=sp1_rot)
    # Right seed packet (sage-mint + pale label stripe)
    sp2_c = p_pk + rv_pk * 11.5 + uv_pk * 34.0 - fv_pk * 1.4
    sp2_rot = mat_pk @ rotation(z=-12.0, x=-5.0)
    g.box(sp2_c, (24.0, 34.0, 5.2), 1.4, SEED_MINT, "Root", rot=sp2_rot)
    g.box(sp2_c + fv_pk * 2.8 + uv_pk * 4.0, (14.5, 7.2, 2.2), 0.8, SEED_CREAM, "Root", rot=sp2_rot)

    # Coral-orange waist tie ribbon hugging exact waist crease around to back (+Y) + fuller bow!
    for s in (-1, 1):
        tie_pts = []
        for k in range(6):
            th = s * radians(46.0 + k * (134.0 / 5.0))
            pt, _ = body_surface(th, 296.0, push=4.5)
            tie_pts.append(pt)
        g.tube(tie_pts, [(8.5, 4.4)] * len(tie_pts), BOW_MID, "Root", n=6, steps=2)

    # Fuller playful back apron bow centered at back (+Y, z=298) so it peeks charmingly in 3/4 view!
    bow_c, _ = body_surface(pi, 298.0, push=11.0)
    g.egg(bow_c, (19.0, 15.0, 16.0), BOW_MID, "Root", 10, 6)
    for s in (-1, 1):
        loop_pts = [
            bow_c + V((s * 8.0, 2.0, 4.0)),
            bow_c + V((s * 42.0, 18.0, 24.0)),
            bow_c + V((s * 64.0, 22.0, 5.0)),
            bow_c + V((s * 42.0, 15.0, -16.0)),
            bow_c + V((s * 8.0, 2.0, -4.0)),
        ]
        g.tube(
            loop_pts,
            [(7.5, 4.5), (13.0, 5.5), (15.0, 5.8), (12.5, 5.2), (7.5, 4.5)],
            lambda t, a: tint(BOW_DK, BOW_HI, 0.40 + 0.52 * sin(pi * t)),
            "Root",
            n=6,
            steps=2,
        )
        tail_pts = [
            bow_c + V((s * 12.0, 5.0, -6.0)),
            bow_c + V((s * 40.0, 22.0, -30.0)),
            bow_c + V((s * 62.0, 30.0, -58.0)),
        ]
        g.tube(
            tail_pts,
            [(9.5, 4.0), (13.0, 4.4), (10.0, 3.2)],
            lambda t, a: tint(BOW_DK, BOW_HI, 0.55 - 0.25 * t),
            "Root",
            n=6,
            steps=2,
        )


def add_kawaii_face(g):
    """Expressive kawaii face on the seamless pink macaron front using add_goofy_eye."""
    for s, _suffix in SIDES:
        # Glossy dark kawaii eyes seated cleanly into pink cheek contour (sleek in Side & 3/4)
        eye_p, _ = head_front(s * 54.0, 509.0, push=-11.8)
        look_dir = V((s * 0.13, -0.99, 0.02)).normalized()
        add_goofy_eye(
            g,
            eye_p,
            r=19.2,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.80,
            dark_pupil=0.46,
            sclera_col=EYE_SCLERA,
            sclera_n=18,
            sclera_m=10,
        )

        # Two dainty, crisp tapered outer eyelashes flicking cleanly outward-up
        for dz_l, dx_end, dz_end in [(8.5, 11.5, 14.5), (2.5, 12.2, 7.2)]:
            l0, _ = head_front(s * 66.5, 509.0 + dz_l, push=2.6)
            l1, _ = head_front(s * (66.5 + dx_end * 0.55), 509.0 + dz_l + (dz_end - dz_l) * 0.50, push=3.8)
            l2, _ = head_front(s * (66.5 + dx_end), 509.0 + dz_end, push=2.6)
            g.tube([l0, l1, l2], [2.1, 1.5, 0.7], LASH_COL, "Root", n=5)

        # Tiny sweet arched eyebrow framing the glossy eye softly above
        b0, _ = head_front(s * 42.0, 540.5, push=1.8)
        b1, _ = head_front(s * 54.0, 545.5, push=2.2)
        b2, _ = head_front(s * 65.0, 541.5, push=1.6)
        g.tube([b0, b1, b2], [1.4, 2.0, 1.3], LASH_COL, "Root", n=4, steps=2)

    # Cheerful, fuller D-shaped open happy smile!
    mouth_c, mouth_n = head_front(0.0, 474.0, push=1.6)
    mat_m, rv_m, uv_m, fv_m = basis_from_forward(mouth_n)

    up_lip = [
        head_front(-29.0, 487.5, push=3.0)[0],
        head_front(-14.0, 485.0, push=3.4)[0],
        head_front(0.0, 484.2, push=3.6)[0],
        head_front(14.0, 485.0, push=3.4)[0],
        head_front(29.0, 487.5, push=3.0)[0],
    ]
    g.tube(up_lip, [2.0, 2.4, 2.6, 2.4, 2.0], MOUTH_RIM, "Root", n=5)

    lo_lip = [
        head_front(-29.0, 487.5, push=3.0)[0],
        head_front(-24.5, 470.0, push=3.0)[0],
        head_front(-14.0, 459.0, push=3.2)[0],
        head_front(0.0, 455.5, push=3.4)[0],
        head_front(14.0, 459.0, push=3.2)[0],
        head_front(24.5, 470.0, push=3.0)[0],
        head_front(29.0, 487.5, push=3.0)[0],
    ]
    g.tube(lo_lip, [1.8, 2.3, 2.5, 2.6, 2.5, 2.3, 1.8], MOUTH_RIM, "Root", n=5)

    # Deep berry-brown mouth cavity interior pad hugging face curvature cleanly
    g.egg(mouth_c + fv_m * 0.4, (27.5, 16.5, 5.2), MOUTH_IN, "Root", 14, 6, rot=mat_m)
    # Bright plump coral-pink tongue curving happily up in the lower smile
    g.egg(
        mouth_c - uv_m * 7.8 + fv_m * 3.4,
        (19.0, 10.2, 5.2),
        lambda q: tint(TONGUE_COL, TONGUE_HI, smooth(0.42 + 0.55 * q.y)),
        "Root",
        10,
        6,
        rot=mat_m,
    )


def add_candy_flower(g, center, normal, r, petal_col, petal_hi, center_col):
    """Crisp 5-petal candy blossom seated cleanly on surface normal."""
    center = V(center)
    mat, rv, uv, fv = basis_from_forward(normal)
    for k in range(5):
        a = k * (tau / 5.0) + 0.25
        p_dir = rv * cos(a) + uv * sin(a)
        petal_c = center + p_dir * (r * 0.58) + fv * 2.0
        p_rot = mat @ rotation(z=a * 180.0 / pi)
        g.egg(
            petal_c,
            (r * 0.44, r * 0.34, r * 0.22),
            lambda q, cb=petal_col, ch=petal_hi: tint(cb, ch, smooth(0.40 + 0.55 * q.z)),
            "Root",
            8,
            5,
            rot=p_rot,
        )
    g.egg(center + fv * (r * 0.24), (r * 0.30, r * 0.30, r * 0.24), center_col, "Root", 8, 5, rot=mat)


def add_straw_sunhat(g):
    """Cozy wide-brimmed woven straw sunhat nestling snugly over the green macaron,
    with fine woven texture (zero crown apex striping), caramel ribbon & 3 candy flowers."""
    # 1. Undulating double-sided woven straw brim hugging top of green macaron snugly (z ~ 640..700)
    brim_prof = [
        (0.46, 686.0, False),
        (0.68, 676.0, False),
        (0.88, 656.0, False),
        (0.99, 639.0, False),
        (1.015, 643.5, True),
        (0.97, 649.0, True),
        (0.84, 668.0, True),
        (0.64, 688.0, True),
        (0.48, 700.0, True),
    ]
    brim_rx = 264.0
    brim_ry = 244.0
    n_b = 30
    b_rows = []
    for r_s, z_base, is_top in brim_prof:
        outer_w = smooth((r_s - 0.50) / 0.50)
        row = []
        for a in angles(n_b):
            ca, sa = cos(a), sin(a)
            wave = (-10.0 * (ca * ca) + 9.0 * max(0.0, -sa) + 3.5 * cos(3.0 * a + 0.5)) * outer_w
            scallop = 1.0 + 0.010 * sin(18.0 * a) * outer_w
            px = brim_rx * r_s * scallop * ca
            py = brim_ry * r_s * scallop * sa
            pz = z_base + wave
            if is_top:
                lit = smooth(0.35 + 0.40 * (-sa) + 0.28 * (1.0 - outer_w))
                col = tint(STRAW_DK, STRAW_HI, 0.34 + 0.66 * lit)
                uv = pastry(px, py, 20.0, holes=False)
            else:
                col = tint(STRAW_UNDER, STRAW_DK, 0.30 + 0.55 * outer_w)
                uv = pastry(px, py, 24.0, holes=False)
            row.append(g.point((px, py, pz), col, "Root", uv))
        b_rows.append(row)
    g.loft(b_rows)

    # 2. Cozy lower-domed woven straw crown (z = 690..798) with uniform 1:1 woven cross-hatch UV
    crown_rx = 134.0
    crown_ry = 124.0
    crown_z0 = 690.0
    crown_h = 108.0
    c_rows = []
    m_c = 10
    n_c = 24
    for j in range(m_c + 1):
        lat = (j / m_c) * (pi * 0.495)
        cl, sl = cos(lat), sin(lat)
        r_f = cl ** 0.84
        z = crown_z0 + crown_h * (sl ** 0.90)
        row = []
        for a in angles(n_c):
            ca, sa = cos(a), sin(a)
            px = crown_rx * r_f * ca
            py = crown_ry * r_f * sa
            lit = smooth(0.35 + 0.38 * (-sa) + 0.32 * sl)
            col = tint(STRAW_DK, STRAW_HI, 0.36 + 0.64 * lit)
            # Uniform meridional woven straw hatch around the entire dome (zero vertical stretch!)
            uv = pastry(a * 118.0, lat * 118.0 - 90.0, 24.0, holes=False)
            row.append(g.point((px, py, z), col, "Root", uv))
        c_rows.append(row)
    g.loft(c_rows)

    # 3. Smooth caramel-orange hatband ribbon hugging base of crown (z = 696..722)
    band_prof = [
        (695.0, 1.015, HAT_RIBBON_DK),
        (699.0, 1.035, HAT_RIBBON),
        (716.0, 1.015, HAT_RIBBON),
        (721.0, 0.985, HAT_RIBBON_DK),
    ]
    rb_rows = []
    for zb, rf, col_b in band_prof:
        row = []
        for a in angles(n_c):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.38 + 0.45 * (-sa))
            col = tint(HAT_RIBBON_DK, col_b, 0.40 + 0.60 * lit)
            row.append(g.point((crown_rx * rf * ca, crown_ry * rf * sa, zb), col, "Root"))
        rb_rows.append(row)
    g.loft(rb_rows)

    # 4. 3 Five-Petal Candy Flowers + 2 Green Leaves pinned on front-right (+X) of hatband!
    def band_anchor(az_deg, z_pos, push=4.0):
        th = radians(az_deg)
        sx, cy = sin(th), -cos(th)
        r_f = 1.015 if z_pos < 716.0 else 0.96
        p = V((crown_rx * r_f * sx, crown_ry * r_f * cy, z_pos))
        n = V((sx / crown_rx, cy / crown_ry, 0.28 / crown_h)).normalized()
        return p + n * push, n

    for az_l, z_l, pitch_l, yaw_l, l_len in [
        (56.0, 724.0, -32.0, 14.0, 34.0),
        (68.0, 716.0, -14.0, 26.0, 28.0),
    ]:
        pl, nl = band_anchor(az_l, z_l, push=2.0)
        mat_l, _, _, _ = basis_from_forward(nl)
        leaf_rot = mat_l @ rotation(z=pitch_l, y=yaw_l)
        g.egg(
            pl + leaf_rot @ V((l_len * 0.45, l_len * 0.35, 3.0)),
            (l_len * 0.56, l_len * 0.24, 5.2),
            lambda q: tint(LEAF_DK, LEAF_HI, smooth(0.45 + 0.50 * q.z + 0.20 * q.x)),
            "Root",
            8,
            5,
            rot=leaf_rot @ rotation(z=36.0),
        )

    for az_f, z_f, r_f, col_p, col_hi, col_c in [
        (25.0, 711.0, 19.5, FLW_YELLOW, FLW_YELLOW_HI, HAT_RIBBON),
        (44.0, 712.0, 23.0, FLW_PINK, FLW_PINK_HI, FLW_YELLOW),
        (62.0, 705.0, 17.5, FLW_BLUE, FLW_BLUE_HI, FLW_YELLOW),
    ]:
        pf, nf = band_anchor(az_f, z_f, push=5.5)
        add_candy_flower(g, pf, nf, r_f, col_p, col_hi, col_c)


def add_watering_can_and_arms(g):
    """Bolder, snugly-held melted dark-chocolate watering can, water streams, and pretzel arms."""
    can_c = V((-142.0, -160.0, 250.0))
    can_rot = rotation(y=-25.0, z=22.0)

    def can_pt(lx, ly, lz):
        return can_c + can_rot @ V((lx, ly, lz))

    # 1. Tapered glossy chocolate watering can body (bolder 1.1x silhouette)
    body_rings = [
        (-56.0, 45.0, CAN_DK),
        (-49.0, 61.0, CAN_DK),
        (-16.0, 59.5, CAN_MID),
        (24.0,  54.0, CAN_HI),
        (50.0,  50.5, CAN_HI),
        (55.0,  47.0, CAN_MID),
    ]
    n_can = 18
    c_rows = []
    for lz, r, col_c in body_rings:
        row = []
        for a in angles(n_can):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.32 + 0.48 * (-sa) + 0.25 * (ca * 0.5 + 0.5))
            col = tint(CAN_DK, col_c, 0.35 + 0.65 * lit)
            row.append(g.point(can_pt(r * ca, r * sa, lz), col, "Root"))
        c_rows.append(row)
    g.loft(c_rows)

    g.disc(can_pt(4.0, 0.0, 53.0), 42.0, 42.0, 4.0, CAN_IN, "Root", rot=can_rot, n=14)
    g.egg(can_pt(-15.0, 0.0, 53.5), (32.0, 42.0, 9.0), CAN_MID, "Root", 12, 6, rot=can_rot)

    # 2. Thick melted dark-chocolate rim + 7 plump scalloped drips
    g.ring(can_pt(0.0, 0.0, 53.0), 50.5, 8.2, CAN_DRIP, "Root", rot=can_rot, n=18, m=6)
    drip_specs = [
        (-140.0, 28.0, 9.5, 6.6),
        (-95.0,  40.0, 10.2, 7.4),
        (-45.0,  24.0, 9.0, 6.2),
        (5.0,    35.0, 9.6, 7.0),
        (60.0,   26.0, 9.0, 6.2),
        (115.0,  32.0, 9.2, 6.6),
        (165.0,  22.0, 8.6, 5.8),
    ]
    for ang_d, dlen, r_top, r_tip in drip_specs:
        a = radians(ang_d)
        ca, sa = cos(a), sin(a)
        p0 = can_pt(52.0 * ca, 52.0 * sa, 50.0)
        p1 = can_pt(54.2 * ca, 54.2 * sa, 50.0 - dlen * 0.55)
        p2 = can_pt(55.5 * ca, 55.5 * sa, 50.0 - dlen)
        g.tube(
            [p0, p1, p2],
            [r_top, r_top * 0.72, r_tip],
            lambda t, _a: tint(CAN_DRIP, CAN_DRIP_HI, 0.30 + 0.55 * t),
            "Root",
            n=6,
        )
        g.egg(p2, r_tip * 1.14, CAN_DRIP_HI, "Root", 7, 5)

    # 3. Top arched carry handle (gripped by Right Hand -X)
    top_handle_pts = [
        can_pt(-40.0, 0.0, 52.0),
        can_pt(-36.0, 0.0, 92.0),
        can_pt(-4.0,  0.0, 108.0),
        can_pt(30.0,  0.0, 94.0),
        can_pt(40.0,  0.0, 52.0),
    ]
    g.tube(top_handle_pts, 7.6, CAN_MID, "Root", n=7, steps=2)

    # 4. Rear D-shaped pouring handle on +X side (gripped by Left Hand +X)
    back_handle_pts = [
        can_pt(47.0, 0.0, 38.0),
        can_pt(80.0, 0.0, 36.0),
        can_pt(86.0, 0.0, 6.0),
        can_pt(76.0, 0.0, -26.0),
        can_pt(53.0, 0.0, -36.0),
    ]
    g.tube(back_handle_pts, 7.6, CAN_MID, "Root", n=7, steps=2)

    # 5. Long tapered spout + flared biscuit-bronze rose sprinkler head
    spout_pts = [
        can_pt(-48.0, 0.0, -28.0),
        can_pt(-92.0, 0.0, 2.0),
        can_pt(-136.0, 0.0, 32.0),
    ]
    g.tube(
        spout_pts,
        [17.5, 12.0, 9.2],
        lambda t, a: tint(CAN_DK, CAN_HI, 0.35 + 0.50 * max(0.0, -sin(a))),
        "Root",
        n=10,
    )
    spout_dir = (spout_pts[-1] - spout_pts[-2]).normalized()
    mat_sp, rv_sp, uv_sp, fv_sp = basis_from_forward(spout_dir)
    rose_end = spout_pts[-1] + fv_sp * 23.0
    g.tube([spout_pts[-1] - fv_sp * 2.0, rose_end], [10.0, 24.0], ROSE_MID, "Root", n=12)
    g.disc(rose_end + fv_sp * 1.2, 23.5, 23.5, 4.5, ROSE_FACE, "Root", rot=mat_sp, n=12)
    hole_offsets = [(0.0, 0.0)] + [(12.2 * cos(a), 12.2 * sin(a)) for a in angles(6)]
    for hx, hy in hole_offsets:
        hp = rose_end + fv_sp * 3.8 + rv_sp * hx + uv_sp * hy
        g.egg(hp, 2.4, ROSE_HOLE, "Root", 5, 4)

    # 6. Sleek arcing ice-blue water streams & delicate droplets (all cleanly above Z=70!)
    stream_specs = [
        # (offset_u, offset_v, out_dist, drop_z)
        (0.0,  5.0,  64.0, 108.0),
        (-6.0, -3.0, 48.0, 94.0),
        (7.0,  -2.0, 36.0, 80.0),
    ]
    for su, sv, out_d, dz_drop in stream_specs:
        w0 = rose_end + fv_sp * 8.0 + rv_sp * su + uv_sp * sv
        w1 = w0 + V((-out_d * 0.48, -6.0, -dz_drop * 0.26))
        w2 = w0 + V((-out_d * 0.85, -10.0, -dz_drop * 0.66))
        w3 = w0 + V((-out_d, -12.0, -dz_drop))
        g.tube(
            [w0, w1, w2, w3],
            [2.0, 3.0, 2.4, 1.2],
            lambda t, _a: tint(WATER_HI, WATER_MID, 0.25 + 0.65 * t),
            "Root",
            n=6,
            steps=2,
        )
    for d_off, d_r in [
        (V((-56.0, -10.0, -132.0)), 5.8),
        (V((-34.0, -8.0, -116.0)), 4.8),
        (V((-72.0, -14.0, -124.0)), 4.2),
    ]:
        dp = rose_end + d_off
        g.egg(dp, (d_r * 0.72, d_r * 0.72, d_r * 1.40), WATER_MID, "Root", 7, 5)
        g.drop(dp + V((-1.4, -2.8, 2.0)), d_r * 0.28, WATER_HI, "Root")

    # 7. Pretzel Arms & Plump Pretzel Hands Routed Directly to Exact Handle Anchors
    r_grip = can_pt(-4.0, 0.0, 108.0)
    l_grip = can_pt(84.0, -2.0, 10.0)

    def pretzel_col(t, a):
        return tint(PRETZEL_DK, PRETZEL_HI, smooth(0.35 + 0.45 * max(0.0, -sin(a)) + 0.20 * (1.0 - t)))

    # Right arm (-X): emerges cleanly from right marshmallow shoulder -> bends neatly to top handle
    r_arm = [
        V((-122.0, -16.0, 386.0)),
        V((-156.0, -68.0, 376.0)),
        V((-168.0, -124.0, 362.0)),
        r_grip + V((8.0, 10.0, 6.0)),
    ]
    g.tube(r_arm, [13.0, 12.2, 11.6, 10.8], pretzel_col, "Root", n=8, steps=2)
    g.egg(r_grip + V((0.0, 0.0, 4.0)), (19.5, 16.5, 15.5), PRETZEL_MID, "Root", 10, 6, rot=can_rot)
    g.egg(r_grip + V((12.0, -10.0, -2.0)), (8.5, 7.5, 7.5), PRETZEL_HI, "Root", 7, 5)

    # Left arm (+X): emerges from left marshmallow shoulder -> sweeps cleanly clear of apron to rear handle!
    l_arm = [
        V((122.0, -16.0, 386.0)),
        V((108.0, -110.0, 342.0)),
        V((26.0, -170.0, 308.0)),
        V((-32.0, -178.0, 298.0)),
        l_grip + V((14.0, -8.0, 4.0)),
    ]
    g.tube(l_arm, [13.0, 12.2, 11.8, 11.4, 10.8], pretzel_col, "Root", n=8, steps=2)
    g.egg(l_grip + V((2.0, -3.0, 2.0)), (19.5, 17.0, 16.0), PRETZEL_MID, "Root", 10, 6, rot=can_rot)
    g.egg(l_grip + V((8.0, -12.0, 10.0)), (8.5, 7.5, 7.5), PRETZEL_HI, "Root", 7, 5)


def build():
    g = CandyShowcase("nongdan", unit=0.001, triangle_budget=18000)

    # ── 1. Glazed Caramel-Orange Rain Boots (Grounded at Z=0) & Pretzel Legs ─
    add_rain_boot(g, (-56.0, -4.0), yaw_deg=-16.0)
    add_rain_boot(g, (56.0, -4.0), yaw_deg=14.0)

    for s in (-1, 1):
        g.tube(
            [(s * 56.0, -2.0, 158.0), (s * 56.0, -2.0, 74.0)],
            [12.8, 12.0],
            lambda t, a: tint(PRETZEL_DK, PRETZEL_HI, smooth(0.35 + 0.48 * max(0.0, -sin(a)))),
            "Root",
            n=9,
        )

    # ── 2. Bottom Butter-Yellow French Macaron (Hips/Skirt, z=142..290) ──────
    add_french_macaron(
        g,
        z_center=YELLOW_ZC,
        rx=YELLOW_RX,
        ry=YELLOW_RY,
        total_h=YELLOW_H,
        shell_hi=YEL_HI,
        shell_mid=YEL_MID,
        shell_dk=YEL_DK,
        pied_col=YEL_PIED,
        cream_hi=CREAM_YEL,
        cream_dk=CREAM_YEL_DK,
        n=24,
    )

    # ── 3. Middle Double-Puff White Marshmallow Torso (z=282..424) ───────────
    add_double_marshmallow_torso(g)

    # ── 4. Seamless Patchwork Farmer Apron, Straps, Pockets, Seed Packets & Bow
    add_patchwork_apron(g)

    # ── 5. Seamless Closed-Loft Pastel-Pink Macaron Head (Smooth Face + Pied)
    add_pink_macaron_head(g)

    # ── 6. Expressive Kawaii Face (add_goofy_eye, Lashes, Brows, Open Smile) ─
    add_kawaii_face(g)

    # ── 7. Top Pistachio-Green Macaron (Nestled Snugly Under Straw Hat) ──────
    add_french_macaron(
        g,
        z_center=GREEN_ZC,
        rx=GREEN_RX,
        ry=GREEN_RY,
        total_h=GREEN_H,
        shell_hi=GRN_HI,
        shell_mid=GRN_MID,
        shell_dk=GRN_DK,
        pied_col=GRN_PIED,
        cream_hi=CREAM_GRN,
        cream_dk=CREAM_GRN_DK,
        n=22,
    )

    # ── 8. Cozy Wide-Brimmed Woven Straw Sunhat + Ribbon + 3 Candy Flowers ───
    add_straw_sunhat(g)

    # ── 9. Bolder Melted Chocolate Watering Can + Water Streams + Pretzel Arms
    add_watering_can_and_arms(g)

    g.export_showcase(target_height=880, ground=True)


if __name__ == "__main__":
    build()
