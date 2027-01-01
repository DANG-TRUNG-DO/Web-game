"""Cá Voi Kẹo (whale) — Showcase Static 3D Model v2 (2-star Rare, XL_size).

Refinements from v1 visual review against whale_x.png:
1. Wide, open, adorable sky-blue face: moved Band 1 cotton-candy crown BACK & UP above the
   brows so zero cloud puffs squash the eyes; larger warm chocolate-brown eyes via
   add_goofy_eye with cute arched eyebrows and soft airbrushed rosy cheeks.
2. Tight surface-hugging gentle smile (no floating -Y gap in 3/4 view).
3. Seamless, pillowy cotton-candy fleece: added continuous sculpted cotton-candy mantle loft
   underneath flatter, broader, softer-shaded cloud waves so rear/side views read as lush
   spun cotton candy instead of separated bubble balls.
4. Prominent golden waffle pectoral flippers (wider cambered paddle, raised crust rim) and
   fully exposed dark-chocolate scalloped cookie rear fins with raised chips.
5. Taller, wider, boldly flared heart-leaf waffle tail flukes canted slightly outward so
   golden waffle + smooth wavy dark-chocolate dips read vividly in 3/4, side, and back views.
6. Raised strawberry-frosted donut blowhole fully cleared of cloud clipping + fluffier S-curve
   pastel rainbow mist spout + slightly wider flanking candy canes.
7. Curvier, more playful S-wave pastel ribbons & pearl-bead strands gracefully touching Z=0.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, sin, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    SPRINKLES,
    V,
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
    add_candy_cane,
    add_donut_ring,
    add_goofy_eye,
    add_sprinkle_pill,
    basis_from_forward,
)
from mathutils import Matrix

# ── Palette closely matched to whale_x.png ────────────────────────────────────
BLUE_FACE_HI = "d6f2fc"
BLUE_FACE = "b3e2f5"
BLUE_FACE_SHADE = "8dcce8"
BLUSH_CHEEK = "f9a8be"
SMILE_LINE = "494d5f"
BROW_LINE = "617996"

BELLY_RIDGE = "fde4ee"
BELLY_PINK = "f6c4d8"
BELLY_VALLEY = "d98cab"

# Softer cloud shading contrast so waves blend like fluffy cotton candy
CLOUD_PINK_HI = "fee6f0"
CLOUD_PINK = "f9c7dc"
CLOUD_PINK_DK = "eeabc7"

CLOUD_BLUE_HI = "dbf4fd"
CLOUD_BLUE = "b2e1f4"
CLOUD_BLUE_DK = "90cbe7"

DONUT_DOUGH = "e4a45c"
DONUT_DK = "b26e32"
DONUT_ICING = "f78cb8"
DONUT_ICING_HI = "ffc9df"

MIST_BLUE = "c8effa"
MIST_BLUE_HI = "effcff"
MIST_PINK = "f9d2e5"
MIST_PINK_HI = "fff1f8"
MIST_CREAM = "fff2c4"

STAR_GOLD = "ffe068"
STAR_BLUE = "8de0f7"
STAR_PINK = "f8a0cb"
STAR_MINT = "95e6d2"

WAFER_HI = "f7cf86"
WAFER = "e8b262"
WAFER_RIM = "c37f3b"

CHOCO_DIP_HI = "864c2e"
CHOCO_DIP = "663720"
CHOCO_DIP_DK = "472214"
COOKIE_CHIP = "381a10"

RIBBON_COLORS = [
    ("c9a2ea", "ad84d4"),  # lavender
    ("8de2d0", "6ac5b0"),  # mint-aqua
    ("f8afc9", "e08aad"),  # blush pink
    ("9cd5f4", "78b8dd"),  # baby sky-blue
]
PEARL_COLORS = ["f79ec2", "ffe066", "8ce0cc", "98d4f5", "f58fa0", "d2a6f0", "ffd280"]

# Spine stations: (y, z, rx, rz_top, rz_bot)
# Taller, rounder head with smooth graceful taper into upturned tail peduncle
BODY_STATIONS = [
    (-358.0, 412.0, 14.0, 12.0, 10.0),
    (-342.0, 414.0, 104.0, 82.0, 64.0),
    (-292.0, 420.0, 174.0, 140.0, 110.0),
    (-218.0, 422.0, 218.0, 172.0, 148.0),
    (-120.0, 416.0, 240.0, 184.0, 178.0),
    (-5.0, 408.0, 238.0, 180.0, 182.0),
    (112.0, 410.0, 208.0, 158.0, 148.0),
    (225.0, 428.0, 158.0, 122.0, 108.0),
    (328.0, 464.0, 104.0, 86.0, 74.0),
    (416.0, 512.0, 66.0, 56.0, 50.0),
    (480.0, 554.0, 42.0, 38.0, 36.0),
]

_SAMPLES_Y = spline([V((s[0], s[1], s[2])) for s in BODY_STATIONS], 6)
_SAMPLES_R = spline([V((s[3], s[4], 0.0)) for s in BODY_STATIONS], 6)


def sample_station(t):
    t = clamp(t)
    n = len(_SAMPLES_Y) - 1
    f = t * n
    i = min(n - 1, int(f))
    u = f - i
    a = _SAMPLES_Y[i].lerp(_SAMPLES_Y[i + 1], u)
    b = _SAMPLES_R[i].lerp(_SAMPLES_R[i + 1], u)
    return a.x, a.y, a.z, b.x, b.y


def smile_boundary_z(x_abs, t):
    u = clamp(x_abs / 192.0)
    return 350.0 + 44.0 * (u ** 1.72) - 5.0 * smooth((t - 0.16) / 0.16)


def body_point(t, theta, include_pleats=True):
    y, zc, rx, rz_top, rz_bot = sample_station(t)
    ct, st = cos(theta), sin(theta)
    rz = rz_top if st >= 0.0 else rz_bot
    # Soft plump upper-lip / cheek brow silhouette on front face
    brow_puff = 0.0
    if 0.03 < t < 0.25 and st > -0.15:
        brow_puff = 12.0 * smooth((t - 0.03) / 0.07) * smooth((0.25 - t) / 0.10) * smooth(st + 0.15)
    x = ct * (rx + brow_puff * 0.42)
    z = zc + st * (rz + brow_puff * 0.26)
    if t < 0.16:
        z += 10.0 * (1.0 - t / 0.16) * (0.4 + 0.6 * max(0.0, st))

    # Crisp rorqual belly pleats wrapping chin & chest
    pleat = 0.0
    if include_pleats and st < -0.14 and 0.03 < t < 0.62:
        env_t = smooth((t - 0.03) / 0.07) * smooth((0.62 - t) / 0.18)
        env_s = smooth((-st - 0.14) / 0.24)
        ang_from_bot = theta if theta <= pi else theta - tau
        u_ventral = (ang_from_bot + pi * 0.5) / (pi * 0.5)
        if abs(u_ventral) < 0.94:
            env_u = smooth((0.94 - abs(u_ventral)) / 0.16)
            pleat = cos(u_ventral * 6.5 * pi) * env_t * env_s * env_u
            disp = 5.6 * pleat
            x += ct * disp * 0.42
            z += st * disp
    # Subtle lip crease tuck
    if 0.02 < t < 0.23:
        sb = smile_boundary_z(abs(x), t)
        dist = abs(z - sb)
        if dist < 12.0 and st < 0.06:
            tuck = (1.0 - dist / 12.0) * smooth((0.23 - t) / 0.06)
            y += 3.2 * tuck * smooth((0.18 - t) / 0.10)
            z -= 1.0 * tuck
    return V((x, y, z)), pleat


def body_normal(t, theta):
    p = body_point(t, theta, False)[0]
    pt = body_point(clamp(t + 0.008), theta, False)[0] - body_point(clamp(t - 0.008), theta, False)[0]
    pa = body_point(t, theta + 0.025, False)[0] - body_point(t, theta - 0.025, False)[0]
    n = pt.cross(pa)
    if n.length < 1e-5:
        return (p - V((0.0, p.y, sample_station(t)[1]))).normalized()
    n.normalize()
    yc, zc = sample_station(t)[0], sample_station(t)[1]
    if n.dot(p - V((0.0, yc, zc))) < 0.0:
        n = -n
    return n


def build_whale_core(g):
    nt = 22
    na = 32
    rows = []
    nose_idx = g.point(body_point(0.0, 0.0, False)[0], BLUE_FACE_HI, "Root")
    tail_idx = g.point(body_point(1.0, 0.0, False)[0], CLOUD_PINK, "Root")

    for i in range(1, nt):
        t = i / nt
        row = []
        for j in range(na):
            theta = tau * j / na
            p, pleat = body_point(t, theta, include_pleats=True)
            st = sin(theta)
            sb = smile_boundary_z(abs(p.x), t)
            # Generous open sky-blue whale face wrapping brow, eyes & cheeks (feathered edge!)
            if p.y < 15.0 and p.z >= sb - 8.0:
                face_mask = smooth((15.0 - p.y) / 68.0) * smooth((p.z - (sb - 8.0)) / 18.0)
                blue_col = tint(BLUE_FACE_SHADE, BLUE_FACE, smooth((st + 0.42) / 0.85))
                blue_col = tint(blue_col, BLUE_FACE_HI, smooth((st - 0.15) / 0.68) * smooth((-p.y - 90.0) / 190.0))
                # Airbrushed rosy blush cheeks below & outer to eyes
                for s, _ in SIDES:
                    d_blush = ((p.x - s * 166.0) / 56.0) ** 2 + ((p.y + 228.0) / 52.0) ** 2 + (
                        (p.z - 392.0) / 38.0
                    ) ** 2
                    if d_blush < 1.35:
                        blue_col = tint(blue_col, BLUSH_CHEEK, 0.72 * smooth(1.35 - d_blush))
                if p.z < sb + 8.0:
                    blue_col = tint(blue_col, BELLY_PINK, 0.35 * smooth((sb + 8.0 - p.z) / 14.0))
                # Underlying body color for seamless feathered transition
                if st < 0.08 and t < 0.72:
                    c_base = tint(BELLY_PINK, BELLY_RIDGE, smooth(pleat * 0.70 + 0.35))
                    under_col = tint(BELLY_VALLEY, c_base, smooth(pleat * 0.75 + 0.56))
                else:
                    under_col = CLOUD_PINK
                col = tint(under_col, blue_col, face_mask)
            elif st < 0.12 and t < 0.74:
                c_base = tint(BELLY_PINK, BELLY_RIDGE, smooth(pleat * 0.70 + 0.35))
                col = tint(BELLY_VALLEY, c_base, smooth(pleat * 0.75 + 0.56))
                col = tint(col, CLOUD_PINK, 0.55 * smooth((t - 0.50) / 0.22))
            else:
                col = CLOUD_PINK
            row.append(g.point(p, col, "Root"))
        rows.append(row)

    for a, b in zip(rows, rows[1:]):
        for j in range(na):
            g.faces.append((a[j - 1], a[j], b[j], b[j - 1]))
    first_row, last_row = rows[0], rows[-1]
    for j in range(na):
        g.faces.append((nose_idx, first_row[j], first_row[j - 1]))
        g.faces.append((tail_idx, last_row[j - 1], last_row[j]))


def build_cotton_candy_mantle(g):
    """Smooth softly scalloped cotton-candy blanket loft hugging back, flanks & tail.

    Eliminates dark sphere-to-sphere gaps so outer cloud puffs blend like fluffy spun sugar!
    """
    nt = 18
    na = 20
    rows = []
    for i in range(nt):
        t = 0.22 + 0.76 * (i / (nt - 1))
        # Taper softly in at front & cuff
        edge_env = smooth((t - 0.22) / 0.10) * smooth((0.98 - t) / 0.08)
        row = []
        for j in range(na):
            # Wrap upper 225 deg of body, leaving face & pleated belly cleanly uncovered
            u = j / (na - 1)
            if t < 0.38:
                # High crown behind the blue forehead
                span_ang = 0.58 * pi
            elif t < 0.62:
                # Sweeps further down the flanks behind the head
                span_ang = (0.58 + 0.24 * smooth((t - 0.38) / 0.24)) * pi
            else:
                # Wraps completely around rear tail peduncle!
                span_ang = (0.82 + 0.18 * smooth((t - 0.62) / 0.18)) * pi
            theta = pi * 0.5 + (u * 2.0 - 1.0) * span_ang
            p, _ = body_point(t, theta, False)
            n = body_normal(t, theta)
            # Soft cotton-candy wave undulation in thickness
            scallop = 0.5 + 0.5 * sin(t * 22.0 + cos(theta * 5.0) * 1.6)
            edge_taper = smooth(1.0 - abs(u * 2.0 - 1.0)) if t < 0.72 else 1.0
            puff = (18.0 + 18.0 * scallop) * edge_env * (0.45 + 0.55 * edge_taper)
            # Wavy, softly blended alternating pink/blue cloud bands (no hard stripes!)
            shade_t = smooth(0.42 + 0.45 * sin(theta) + 0.15 * scallop)
            c_pk = tint(CLOUD_PINK_DK, CLOUD_PINK_HI, shade_t)
            c_bl = tint(CLOUD_BLUE_DK, CLOUD_BLUE_HI, shade_t)
            diag = t - 0.07 * (1.0 - sin(theta)) - 0.03 * sin(theta * 3.0)
            # Soft smooth blend across each wave boundary
            b_mix = (
                smooth((diag - 0.38) / 0.07) * (1.0 - smooth((diag - 0.52) / 0.07))
                + smooth((diag - 0.67) / 0.07) * (1.0 - smooth((diag - 0.80) / 0.07))
            )
            col = tint(c_pk, c_bl, clamp(b_mix))
            row.append(g.point(p + n * puff, col, "Root"))
        rows.append(row)

    for a, b in zip(rows, rows[1:]):
        for j in range(na - 1):
            g.faces.append((a[j], a[j + 1], b[j + 1], b[j]))


def add_star_flat(g, center, r, thick, col, rot_mat, rim_col=None):
    center = V(center)
    edge_col = rim_col if rim_col is not None else tint(col, "906880", 0.14)
    rows = []
    for s_r, lz, c in [
        (0.86, -thick * 0.50, edge_col),
        (1.00, -thick * 0.16, edge_col),
        (1.00, thick * 0.24, col),
        (0.76, thick * 0.50, tint(col, "ffffff", 0.22)),
    ]:
        row = []
        for i, a in enumerate(angles(10)):
            rad = r * s_r * (1.0 if i % 2 == 0 else 0.50)
            q = V((cos(a) * rad, sin(a) * rad, lz))
            row.append(g.point(center + rot_mat @ q, c, "Root"))
        rows.append(row)
    g.loft(rows)


def add_diamond_sparkle(g, center, r, thick, col, rot_mat):
    center = V(center)
    rows = []
    for s_r, lz, c in [
        (0.72, -thick * 0.45, tint(col, "d8b8c8", 0.16)),
        (1.00, 0.0, col),
        (0.72, thick * 0.45, tint(col, "ffffff", 0.35)),
    ]:
        row = []
        for i, a in enumerate(angles(8)):
            rad = r * s_r * (1.0 if i % 2 == 0 else 0.32)
            q = V((cos(a) * rad, sin(a) * rad, lz))
            row.append(g.point(center + rot_mat @ q, c, "Root"))
        rows.append(row)
    g.loft(rows)


def add_cloud_puff(g, records, pos, rad, col_dk, col_mid, col_hi, rot=None, n=12, m=7):
    pos = V(pos)
    rx, ry, rz = rad

    def puff_col(q):
        t = smooth(q.z * 0.48 + 0.52 - 0.10 * q.y)
        c = tint(col_dk, col_mid, smooth(q.z * 0.55 + 0.68))
        return tint(c, col_hi, t * 0.68)

    g.egg(pos, (rx, ry, rz), puff_col, "Root", n=n, m=m, rot=rot, shape=0.95)
    records.append((pos, V((rx, ry, rz)), rot if rot is not None else Matrix.Identity(3)))


def place_cloud_topping(cloud_pos, cloud_rad, cloud_rot, local_dir, embed=2.5):
    ld = V(local_dir).normalized()
    local_p = V((ld.x * cloud_rad.x, ld.y * cloud_rad.y, ld.z * cloud_rad.z))
    local_n = V((
        ld.x / max(1.0, cloud_rad.x),
        ld.y / max(1.0, cloud_rad.y),
        ld.z / max(1.0, cloud_rad.z),
    )).normalized()
    wn = (cloud_rot @ local_n).normalized()
    wp = cloud_pos + cloud_rot @ local_p - wn * embed
    return wp, wn


def build_waffle_flipper(g, root_pos, side_s):
    """Wider, chunkier cambered golden waffle paddle flipper with raised crust rim."""
    root_pos = V(root_pos)
    stations = [
        (0.0, 46.0, 19.0, 6.0, 0.0),
        (46.0, 56.0, 17.5, -14.0, 14.0),
        (108.0, 72.0, 16.0, -44.0, 34.0),
        (168.0, 76.0, 14.5, -72.0, 56.0),
        (212.0, 56.0, 11.5, -88.0, 74.0),
        (234.0, 26.0, 7.0, -94.0, 82.0),
    ]
    n_ring = 14
    rows = []
    # Cant face outward/slightly forward so broad golden waffle grid shines in BOTH 3/4 and side views!
    chord_dir = V((-side_s * 0.24, 0.70, -0.68)).normalized()
    for f_idx, (u_d, h_chord, h_th, z_drop, y_back) in enumerate(stations):
        f = f_idx / (len(stations) - 1)
        c_pt = root_pos + V((side_s * u_d, y_back, z_drop))
        span_tan = V((side_s, 0.34, -0.46)).normalized()
        normal = chord_dir.cross(span_tan).normalized()
        if normal.z < 0.0:
            normal = -normal
        chord_v = span_tan.cross(normal).normalized()
        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            th_profile = (1.0 - abs(ca) ** 2.6) ** 0.55 if abs(ca) < 0.999 else 0.0
            rim_bump = 1.15 if abs(ca) > 0.78 else 1.0
            q = chord_v * (ca * h_chord) + normal * (
                (1.0 if sa >= 0 else -1.0) * h_th * (0.28 + 0.72 * th_profile) * rim_bump
            )
            is_rim = abs(ca) > 0.80 or f > 0.90
            col = WAFER_RIM if is_rim else tint(WAFER, WAFER_HI, smooth(0.45 + 0.45 * (1.0 if sa >= 0 else -1.0)))
            uv = pastry(u_d * 0.90, ca * h_chord * 0.92, 22, holes=False) if not is_rim else (0.5, 0.07)
            row.append(g.point(c_pt + q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def build_cookie_fin(g, root_pos, side_s):
    """Clearly protruding scalloped dark-chocolate cookie rear fin with raised chips."""
    root_pos = V(root_pos)
    rot_m = rotation(x=16, y=side_s * 14, z=-side_s * 22)
    center = root_pos + V((side_s * 74.0, 26.0, -14.0))
    n = 16
    rows = []
    for s_r, lz, c in [
        (0.86, -13.0, CHOCO_DIP_DK),
        (1.02, -5.5, CHOCO_DIP),
        (1.02, 5.5, CHOCO_DIP),
        (0.88, 13.0, CHOCO_DIP_HI),
    ]:
        row = []
        for a in angles(n):
            scallop = 1.0 + 0.105 * cos(7.0 * a)
            lx = 72.0 * s_r * scallop * cos(a)
            ly = 44.0 * s_r * scallop * sin(a)
            uv = pastry(lx, ly, 16, holes=True) if abs(lz) > 9.5 else (0.5, 0.07)
            row.append(g.point(center + rot_m @ V((lx, ly, lz)), c, "Root", uv))
        rows.append(row)
    g.loft(rows)
    for cx, cy in [(-30, 12), (8, -16), (34, 14), (-6, 20), (36, -8)]:
        chip_p = center + rot_m @ V((side_s * cx * 0.78, cy * 0.78, 11.5))
        g.egg(chip_p, (10.5, 9.5, 5.8), COOKIE_CHIP, "Root", n=7, m=4, rot=rot_m)


def build_tail_fluke(g, wrist_pos, side_s):
    """Bold V-flared heart-leaf waffle tail fluke with smooth wavy dark-chocolate dipped tip."""
    wrist_pos = V(wrist_pos)
    n_span = 12
    n_ring = 14
    rows = []
    for i in range(n_span):
        f = i / (n_span - 1)
        # Wider, taller upward sweep matching whale_x.png silhouette
        sx = side_s * (8.0 + 212.0 * (f ** 0.94))
        sy = 20.0 + 78.0 * f + 18.0 * sin(f * pi * 0.85)
        sz = -4.0 + 150.0 * (f ** 1.32)
        c_pt = wrist_pos + V((sx, sy, sz))

        if f < 0.70:
            h_chord = 38.0 + 62.0 * smooth(f / 0.60)
        else:
            h_chord = 100.0 * (1.0 - 0.76 * ((f - 0.70) / 0.30) ** 1.32)
        h_th = 17.5 - 8.0 * (f ** 1.1)

        f2 = min(1.0, f + 0.04)
        p2 = wrist_pos + V((
            side_s * (8.0 + 212.0 * (f2 ** 0.94)),
            20.0 + 78.0 * f2 + 18.0 * sin(f2 * pi * 0.85),
            -4.0 + 150.0 * (f2 ** 1.32),
        ))
        tang = (p2 - c_pt).normalized()
        # Cant blade outward/forward so waffle & chocolate read boldly in 3/4 view!
        ref = V((-side_s * 0.25, 0.78, -0.58)).normalized()
        normal = ref.cross(tang).normalized()
        if normal.y > 0.35:
            normal = -normal
        if normal.z < 0.0:
            normal = -normal
        chord_v = tang.cross(normal).normalized()

        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            # Clean gentle wavy dip line across outer ~40% of fluke
            drip_line = 0.59 + 0.065 * cos(ca * 2.5 * pi)
            in_choco = f >= drip_line
            drip_band = abs(f - drip_line) < 0.055

            th_prof = (1.0 - abs(ca) ** 2.6) ** 0.55 if abs(ca) < 0.999 else 0.0
            puff = 1.32 if in_choco else (1.16 if drip_band else 1.0)
            if abs(ca) > 0.80 and not in_choco:
                puff *= 1.10
            q = chord_v * (ca * h_chord * (1.04 if in_choco else 1.0)) + normal * (
                (1.0 if sa >= 0 else -1.0) * h_th * (0.28 + 0.72 * th_prof) * puff
            )
            if in_choco:
                col = tint(CHOCO_DIP_DK, CHOCO_DIP, smooth(0.45 + 0.45 * (1.0 if sa >= 0 else -1.0)))
                col = tint(col, CHOCO_DIP_HI, 0.42 * smooth((f - drip_line) / 0.24) * max(0.0, sa))
                uv = (0.5, 0.07)
            elif drip_band and f >= drip_line - 0.025:
                col = CHOCO_DIP_DK
                uv = (0.5, 0.07)
            elif abs(ca) > 0.82:
                col = WAFER_RIM
                uv = (0.5, 0.07)
            else:
                col = tint(WAFER, WAFER_HI, smooth(0.45 + 0.45 * (1.0 if sa >= 0 else -1.0)))
                uv = pastry(f * 225.0, ca * h_chord * 0.94, 24, holes=False)
            row.append(g.point(c_pt + q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def build():
    g = CandyShowcase("whale", triangle_budget=18000)

    # ── 1. Core Pleated Whale Body & Smooth Cotton-Candy Mantle ───────────────
    build_whale_core(g)
    build_cotton_candy_mantle(g)

    # ── 2. Sweet Nested Eyes (add_goofy_eye), Soft Happy Brows & Tight Smile ──
    for s, _ in SIDES:
        t_eye = 0.145
        th_eye = (0.10 * pi) if s > 0 else (0.90 * pi)
        ep, _ = body_point(t_eye, th_eye, False)
        en = body_normal(t_eye, th_eye)
        # Slightly wider/forward gaze with eye firmly NESTLED in the blue cheek (no bug-eye bulge!)
        look_dir = (en * 0.72 + V((s * 0.12, -0.68, 0.04))).normalized()
        eye_c = ep - en * 17.5
        add_goofy_eye(
            g,
            eye_c,
            r=44.0,
            iris_col="7c4327",
            iris_rim="361a11",
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.58,
            dark_pupil=0.28,
            sclera_col="fffbff",
            sclera_n=20,
            sclera_m=12,
        )
        # Delicate sweet arched eyebrows peaking ABOVE the eye center in world Z (happy ⌒!)
        brow_pts = []
        for k in range(5):
            u = k / 4.0  # 0 (inner/front) -> 1 (outer/back)
            tb = t_eye - 0.022 + 0.052 * u
            thb = (0.21 * pi) if s > 0 else (0.79 * pi)
            bp, _ = body_point(tb, thb, False)
            bn = body_normal(tb, thb)
            # Explicit world-Z gentle smile arch peaking right above the eye!
            bp.z += 11.0 * (1.0 - (2.0 * u - 1.0) ** 2) - 4.0 * u
            brow_pts.append(bp + bn * 1.4)
        g.tube(brow_pts, [2.0, 3.0, 3.2, 2.6, 1.6], BROW_LINE, "Root", n=6, steps=2)

    # Tight surface-hugging gentle smile (NO extra -Y gap in 3/4 view!)
    smile_pts = []
    smile_rads = []
    n_smile = 15
    for i in range(n_smile):
        u = (i / (n_smile - 1)) * 2.0 - 1.0
        th_m = -pi * 0.5 + u * (0.35 * pi)
        t_m = 0.016 + 0.145 * (u ** 2)
        mp, _ = body_point(t_m, th_m, False)
        sb = smile_boundary_z(abs(mp.x), t_m)
        corner_lift = 16.0 * smooth((abs(u) - 0.72) / 0.28)
        mp.z = sb + corner_lift
        mn = body_normal(t_m, th_m)
        smile_pts.append(mp + mn * 1.8)
        smile_rads.append(3.8 + 1.4 * (1.0 - abs(u) * 0.45))
    g.tube(smile_pts, smile_rads, SMILE_LINE, "Root", n=6, steps=2)
    for s, _ in SIDES:
        idx = -1 if s > 0 else 0
        end_p = smile_pts[idx]
        tick_dir = V((-s * 0.24, -0.22, 0.94)).normalized()
        g.tube([end_p - tick_dir * 3.0, end_p + tick_dir * 11.0], [3.6, 2.0], SMILE_LINE, "Root", n=5)

    # ── 3. Lush Softly Blended Cotton-Candy Crown & Scalloped Cloud Waves ─────
    clouds = []
    pink = (CLOUD_PINK_DK, CLOUD_PINK, CLOUD_PINK_HI)
    blue = (CLOUD_BLUE_DK, CLOUD_BLUE, CLOUD_BLUE_HI)

    def body_cloud(t, theta, rad, cols, lift=0.08, n=12, m=7):
        bp, _ = body_point(t, theta, False)
        bn = body_normal(t, theta)
        pos = bp + bn * (rad[2] * lift)
        add_cloud_puff(g, clouds, pos, rad, cols[0], cols[1], cols[2], n=n, m=m)

    # Band 1 — PINK fluffy crown pushed UP & BACK behind the blue forehead/eyes!
    body_cloud(0.27, 0.50 * pi, (162, 134, 96), pink, lift=0.20, n=14, m=8)  # 0: front brow halo
    body_cloud(0.36, 0.50 * pi, (176, 138, 102), pink, lift=0.22, n=14, m=8)  # 1: donut pedestal
    for s, _ in SIDES:
        # Frame sides of the forehead cleanly BEHIND the eyebrows
        body_cloud(0.29, 0.50 * pi - s * 0.20 * pi, (118, 108, 78), pink, lift=0.14, n=12, m=7)  # 2,3
        body_cloud(0.36, 0.50 * pi - s * 0.30 * pi, (124, 114, 80), pink, lift=0.12, n=12, m=7)  # 4,5

    # Band 2 — Baby BLUE scalloped cloud wave draping behind head & above flippers
    body_cloud(0.49, 0.50 * pi, (172, 134, 92), blue, lift=0.18, n=12, m=7)  # 6
    for s, _ in SIDES:
        body_cloud(0.47, 0.50 * pi - s * 0.26 * pi, (126, 116, 78), blue, lift=0.12, n=12, m=7)  # 7,8
        body_cloud(0.49, 0.50 * pi - s * 0.42 * pi, (112, 108, 70), blue, lift=0.06, n=10, m=6)  # 9,10

    # Band 3 — Lush PINK mid-torso billows behind flippers
    body_cloud(0.61, 0.50 * pi, (154, 128, 86), pink, lift=0.18, n=12, m=7)  # 11
    for s, _ in SIDES:
        body_cloud(0.60, 0.50 * pi - s * 0.28 * pi, (118, 108, 72), pink, lift=0.10, n=10, m=6)  # 12,13
        body_cloud(0.62, 0.50 * pi - s * 0.48 * pi, (98, 94, 62), pink, lift=0.04, n=10, m=6)   # 14,15

    # Band 4 — Baby BLUE rear-body cloud collar
    body_cloud(0.73, 0.50 * pi, (124, 112, 76), blue, lift=0.14, n=10, m=6)  # 16
    for s, _ in SIDES:
        body_cloud(0.73, 0.50 * pi - s * 0.34 * pi, (96, 92, 62), blue, lift=0.08, n=10, m=6)  # 17,18

    # Band 5 — PINK tail stalk scallops + compact cuff around fluke base
    body_cloud(0.84, 0.50 * pi, (96, 88, 62), pink, lift=0.12, n=10, m=6)  # 19
    for s, _ in SIDES:
        body_cloud(0.85, 0.50 * pi - s * 0.38 * pi, (76, 72, 52), pink, lift=0.06, n=9, m=6)  # 20,21
    # Soft blush-pink rear-underside cloud puffs so back view looks plush & cohesive
    body_cloud(0.75, -0.50 * pi, (78, 72, 46), pink, lift=-0.04, n=10, m=6)
    wrist_c = V((0.0, sample_station(0.97)[0], sample_station(0.97)[1]))
    add_cloud_puff(g, clouds, wrist_c + V((0, 0, 10)), (62, 58, 52), pink[0], pink[1], pink[2], n=10, m=6)
    add_cloud_puff(g, clouds, wrist_c + V((0, 10, -14)), (50, 46, 40), pink[0], pink[1], pink[2], n=9, m=5)

    # ── 4. Scattered 3D Pastel Candy Stars & Sprinkles on Cloud Surfaces ──────
    star_specs = [
        (0, (-0.54, -0.74, 0.48), 21.0, STAR_BLUE),
        (0, (0.56, -0.68, 0.52), 18.0, STAR_GOLD),
        (2, (-0.68, -0.42, 0.64), 19.0, STAR_PINK),
        (3, (0.70, -0.40, 0.62), 19.0, STAR_BLUE),
        (6, (0.04, -0.25, 0.94), 17.0, STAR_GOLD),
        (7, (-0.82, -0.22, 0.50), 18.0, STAR_PINK),
        (8, (0.84, -0.20, 0.50), 19.0, STAR_GOLD),
        (12, (-0.84, -0.14, 0.48), 18.0, STAR_BLUE),
        (13, (0.86, -0.12, 0.48), 18.0, STAR_PINK),
        (17, (-0.75, 0.12, 0.66), 16.0, STAR_GOLD),
        (18, (0.76, 0.14, 0.64), 16.0, STAR_PINK),
    ]
    for c_idx, ldir, sr, scol in star_specs:
        cpos, crad, crot = clouds[c_idx]
        wp, wn = place_cloud_topping(cpos, crad, crot, ldir, embed=2.2)
        smat, _, _, _ = basis_from_forward(wn)
        add_star_flat(g, wp, sr, 9.5, scol, smat)

    sprinkle_specs = [
        (0, (-0.25, -0.78, 0.60), 0.3),
        (0, (0.22, -0.76, 0.62), -0.5),
        (1, (-0.52, -0.56, 0.68), 0.8),
        (1, (0.52, -0.54, 0.68), -0.4),
        (4, (-0.80, -0.38, 0.46), 0.6),
        (5, (0.80, -0.36, 0.48), -0.7),
        (6, (-0.48, -0.18, 0.86), 0.2),
        (6, (0.46, -0.16, 0.86), -0.3),
        (7, (-0.64, 0.28, 0.70), 0.5),
        (8, (0.66, 0.26, 0.68), -0.8),
        (9, (-0.88, -0.10, 0.42), 0.4),
        (10, (0.88, -0.08, 0.44), -0.5),
        (11, (-0.30, 0.10, 0.94), 0.9),
        (11, (0.26, -0.14, 0.95), -0.2),
        (14, (-0.88, 0.12, 0.38), 0.7),
        (15, (0.88, 0.14, 0.40), -0.6),
        (17, (-0.48, 0.42, 0.76), 0.3),
        (18, (0.50, 0.40, 0.78), -0.4),
        (20, (-0.70, 0.22, 0.66), 0.6),
        (21, (0.72, 0.20, 0.64), -0.7),
    ]
    for idx, (c_idx, ldir, ang) in enumerate(sprinkle_specs):
        cpos, crad, crot = clouds[c_idx]
        wp, wn = place_cloud_topping(cpos, crad, crot, ldir, embed=1.8)
        smat, rv, uv, _ = basis_from_forward(wn)
        sdir = (rv * cos(ang) + uv * sin(ang)) * 18.0
        add_sprinkle_pill(g, wp, sdir, SPRINKLES[idx % len(SPRINKLES)], r=5.0, n=6)

    # ── 5. Raised Strawberry-Frosted Donut Blowhole + Fluffy Mist Spout ───────
    donut_pedestal = clouds[1][0]
    donut_c = donut_pedestal + V((0.0, -14.0, clouds[1][1].z + 12.0))
    donut_rot = rotation(x=13)
    major_r, minor_r = 78.0, 35.0
    add_donut_ring(
        g,
        donut_c,
        major_r,
        minor_r,
        dough_col=DONUT_DOUGH,
        dough_dk=DONUT_DK,
        icing_col=DONUT_ICING,
        icing_hi=DONUT_ICING_HI,
        rot_mat=donut_rot,
        n=22,
        m=12,
        drip_freq=8,
        drip_amp=0.20,
    )
    for i in range(12):
        a = tau * i / 12.0 + 0.14
        b = 0.90 + 0.36 * sin(i * 2.1)
        r_ring = major_r + minor_r * 1.05 * cos(b)
        lp = V((r_ring * cos(a), r_ring * sin(a), minor_r * 1.05 * sin(b)))
        ln = V((cos(b) * cos(a), cos(b) * sin(a), sin(b))).normalized()
        tang_a = V((-sin(a), cos(a), 0.0)).normalized()
        tang_b = ln.cross(tang_a).normalized()
        ang_s = i * 1.15
        sdir = donut_rot @ ((tang_a * cos(ang_s) + tang_b * sin(ang_s)) * 17.0)
        add_sprinkle_pill(g, donut_c + donut_rot @ lp, sdir, SPRINKLES[i % len(SPRINKLES)], r=4.8, n=6)

    # Fluffier swirling pastel rainbow mist spout emerging cleanly from donut hole
    hole_base = donut_c + donut_rot @ V((0.0, 0.0, -6.0))
    spout_blue = [
        hole_base + V((0.0, 0.0, 0.0)),
        hole_base + V((-16.0, 8.0, 56.0)),
        hole_base + V((26.0, 20.0, 114.0)),
        hole_base + V((-18.0, 36.0, 168.0)),
        hole_base + V((18.0, 50.0, 206.0)),
    ]
    g.tube(
        spout_blue,
        [22.0, 28.0, 26.0, 20.0, 7.0],
        lambda t, a: tint(MIST_BLUE, MIST_BLUE_HI, smooth(t * 0.8 + 0.2)),
        "Root",
        n=9,
        steps=3,
    )
    spout_pink = [
        hole_base + V((6.0, -4.0, 0.0)),
        hole_base + V((24.0, 4.0, 52.0)),
        hole_base + V((-24.0, 18.0, 108.0)),
        hole_base + V((28.0, 28.0, 158.0)),
        hole_base + V((-2.0, 40.0, 192.0)),
    ]
    g.tube(
        spout_pink,
        [18.0, 22.0, 20.0, 14.0, 5.0],
        lambda t, a: tint(MIST_PINK, MIST_PINK_HI, smooth(t * 0.75 + 0.25)),
        "Root",
        n=8,
        steps=3,
    )
    spout_cream = [
        hole_base + V((-6.0, 4.0, 6.0)),
        hole_base + V((-28.0, 12.0, 64.0)),
        hole_base + V((10.0, 24.0, 124.0)),
        hole_base + V((-28.0, 38.0, 164.0)),
    ]
    g.tube(spout_cream, [13.0, 16.0, 13.0, 5.0], MIST_CREAM, "Root", n=7, steps=3)

    spout_stars = [
        (spout_cream[1] + V((-16.0, -4.0, 10.0)), 21.0, STAR_BLUE, rotation(x=82, z=-18)),
        (spout_pink[2] + V((-16.0, -6.0, 12.0)), 19.0, STAR_GOLD, rotation(x=80, z=22)),
        (spout_blue[2] + V((18.0, -4.0, 10.0)), 19.0, STAR_PINK, rotation(x=85, z=-12)),
        (spout_pink[3] + V((12.0, -6.0, 8.0)), 17.0, STAR_GOLD, rotation(x=78, z=16)),
        (spout_blue[4] + V((0.0, -4.0, -6.0)), 19.0, STAR_MINT, rotation(x=84, z=-8)),
    ]
    for spos, sr, scol, srot in spout_stars:
        add_star_flat(g, spos, sr, 9.0, scol, srot)
    for dpos, dr, dcol in [
        (spout_cream[1] + V((16.0, -6.0, 20.0)), 14.0, STAR_GOLD),
        (spout_blue[3] + V((-18.0, -4.0, -6.0)), 13.0, STAR_PINK),
        (spout_pink[1] + V((16.0, -6.0, 14.0)), 13.0, STAR_BLUE),
    ]:
        add_diamond_sparkle(g, dpos, dr, 7.5, dcol, rotation(x=84, z=12))

    # ── 6. Two Peppermint Candy Canes Flanking the Donut ──────────────────────
    for s, _ in SIDES:
        cane_base = donut_pedestal + V((s * 150.0, -16.0, 20.0))
        cane_rot = rotation(x=-8, y=s * 24, z=0 if s > 0 else 180)
        add_candy_cane(g, cane_base, cane_rot, scale=1.38, r_base=13.5, stripe_period=23.0)

    # ── 7. Prominent Waffle Flippers & Exposed Chocolate Cookie Rear Fins ─────
    for s, _ in SIDES:
        flip_anchor, _ = body_point(0.36, 0.04 * pi if s > 0 else 0.96 * pi, False)
        build_waffle_flipper(g, flip_anchor - V((s * 32.0, 0.0, 28.0)), s)

        cookie_anchor, _ = body_point(0.60, -0.10 * pi if s > 0 else 1.10 * pi, False)
        build_cookie_fin(g, cookie_anchor - V((s * 24.0, 0.0, 18.0)), s)

    # ── 8. Bold Flared Chocolate-Dipped Waffle Tail Flukes ────────────────────
    fluke_wrist = V((0.0, sample_station(0.97)[0] + 6.0, sample_station(0.97)[1] + 6.0))
    for s, _ in SIDES:
        build_tail_fluke(g, fluke_wrist, s)

    # ── 9. Curvier S-Wave Pastel Ribbons & Attached Pearl Bead Strands ────────
    ribbon_paths = [
        [(-56, -32, 256), (-98, 12, 168), (-32, 82, 108), (-92, 168, 52), (-46, 242, 20)],
        [(-18, -14, 248), (22, 34, 152), (-24, 102, 78), (34, 186, 26), (-4, 266, 8)],
        [(20, -4, 248), (68, 46, 156), (14, 122, 84), (72, 208, 34), (36, 288, 12)],
        [(54, -26, 256), (18, 22, 162), (76, 94, 96), (26, 178, 42), (66, 252, 16)],
    ]
    for idx, (col_top, col_edge) in enumerate(RIBBON_COLORS):
        pts = [V(p) for p in ribbon_paths[idx]]
        rads = [(14.0, 4.6), (15.0, 4.8), (13.5, 4.4), (11.0, 4.0), (7.0, 3.4)]
        g.tube(
            pts,
            rads,
            lambda t, a, ct=col_top, ce=col_edge: tint(ce, ct, smooth(0.45 + 0.55 * sin(a))),
            "Root",
            n=7,
            steps=3,
        )

    bead_strands = [
        [(-84, -52, 264), (-118, -8, 192), (-70, 52, 130), (-106, 118, 72), (-74, 174, 34)],
        [(84, -44, 266), (118, 4, 194), (72, 66, 132), (110, 132, 76), (82, 188, 38)],
    ]
    for s_idx, raw_pts in enumerate(bead_strands):
        pts = [V(p) for p in raw_pts]
        g.tube(pts, [4.2, 4.0, 3.8, 3.6, 3.2], "f4dce6", "Root", n=6, steps=3)
        dense = spline(pts, 4)
        for k in range(7):
            u = 0.14 + 0.84 * (k / 6.0)
            p = dense[min(len(dense) - 1, int(u * (len(dense) - 1)))]
            pr = 13.5 if k % 2 == 0 else 11.0
            g.egg(p, (pr, pr, pr), PEARL_COLORS[(k + s_idx * 3) % len(PEARL_COLORS)], "Root", n=9, m=6)

    g.export_showcase(target_height=920, ground=True)


if __name__ == "__main__":
    build()
