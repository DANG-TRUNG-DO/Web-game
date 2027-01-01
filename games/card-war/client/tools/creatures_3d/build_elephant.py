"""Voi Kẹo (Candy Elephant) — Showcase Static 3D Model v2 (3-star Epic, XL_size).

Zero-decimation CandyShowcase rebuild (raw_tris <= 18,000) fixing every defect from v1:
1. Triangle budget: tightened segment counts across legs, torso, head & trunk so
   raw_tris stays solidly under 18,000 — ZERO decimation, razor-sharp vertex colors!
2. Ears: flipped yaw sign (+s*28 deg) so the giant scalloped waffle fan ears sweep
   gracefully backward and show their FULL waffle faces in front & 3/4 views.
   Slightly larger & thicker with crisp rounded roots tucked flush into the head.
3. Trunk: shorter, chunkier, gracefully curved silhouette (~1.2x head top), real
   diagonal caramel-gold wafer-roll spiral UV (not zebra rings!), clean waffle-grid
   base emerging smoothly from pink frosting, and hollow rainbow-frosted curled tip
   angled subtly toward the viewer.
4. Head frosting: continuous sculpted wavy pink icing cap hugging the golden toasted
   donut head (no dangling sausage balls!), dense embedded rainbow sprinkles, clean
   heterochromia glossy candy eyes (add_goofy_eye, sky-blue RIGHT/-X & orange LEFT/+X).
5. Torso & saddle: continuous wavy melted white vanilla icing skirt draping smoothly
   over the two-tier waffle saddle (no straight piano-key tubes!), flush graham-biscuit
   flank sandwich panels, and clean rounded chocolate-bar chest & rump grids.
6. Legs: ZERO knee offsets or disconnected shins! Upper column and lower shin share
   exact knee center inside the pastel marshmallow twist band; rounded flush iced
   biscuit shoulder/hip caps (no mailbox blocks!); sturdy cookie feet grounded at Z=0
   with 3 plump jellybean toenails each.
7. Tail: thicker braided ruby-red licorice rope curving gracefully into a fuller
   pastel cotton-candy swirl tuft.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) DOWN.
Right-hand rule around +Z: for LEFT (+X) ear, rotation(z=+deg) sweeps outer tip BACK (+Y).
"""

import sys
from math import atan2, cos, degrees, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    SPRINKLES,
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
    CHOCO_BASE,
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
)

# Palette closely matched to elephant_x.png
PINK_BASE = "f67ca8"
PINK_HI = "ffadcc"
PINK_EDGE = "d45084"

WAFER_GOLD = "f4c87e"
WAFER_MID = "e0a254"
WAFER_RIM = "b87436"
WAFER_ROLL_V = "fff1d6"  # bright vertex tint so wafer band stays warm golden/caramel
WAFER_ROLL_SHADE = "e8bc7e"
WAFER_GAP = "5e2e19"

GRAHAM = "dd9b56"
GRAHAM_LT = "f0bd7c"
GRAHAM_RIM = "ab6830"

CREAM = "fff9ed"
CREAM_SHADE = "ecdac3"
CREAM_FILL = "ffebf0"

MOUTH_DARK = "4a1626"
TONGUE = "f26890"

NECKLACE_COLS = [
    "9a52c7",  # purple
    "34ba7c",  # green
    "24a4c4",  # teal
    "f58c25",  # orange
    "ffcf2e",  # yellow
    "f65d9c",  # pink
    "7c6ee6",  # lavender
]

PASTEL_TAFFY = ("ffb3cc", "fff6df", "9de5f5")
RAINBOW_TIP = ("f571a1", "ffd447", "7be0b4", "6cc7f2", "f9a8c8", "ffdf7a")
RED_LICORICE = ("d8283e", "ab1629", "eb4b5e")


def waffle_uv(u_mm, v_mm, span=145.0):
    """Map local coordinates cleanly inside Confection atlas waffle band [0.165, 0.475]."""
    scale = 0.150 / max(1.0, span)
    u = 0.5 + (u_mm / span) * (4.6 / 16.0)
    v = 0.32 + max(-0.150, min(0.150, v_mm * scale))
    return (u, v)


def biscuit_uv(u_mm, v_mm, span=95.0):
    """Map local coordinates cleanly inside Confection atlas digestive biscuit band [0.515, 0.785]."""
    scale = 0.125 / max(1.0, span)
    u = 0.5 + (u_mm / span) * (3.2 / 16.0)
    v = 0.65 + max(-0.125, min(0.125, v_mm * scale))
    return (u, v)


def add_slab(g, center, rot_mat, sx, sy, sz, col_body, col_rim, uv_axis=None, uv_fn=None):
    """Lightweight beveled rectangular block (only ~44 tris vs g.box's 140 tris!)."""
    center = V(center)
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    b = min(hx, hy, hz) * 0.24
    rows = []
    for s_z, xy_s, z_pos, col in [
        (-1, 0.88, -hz, col_rim),
        (-1, 1.00, -hz + b, col_body),
        (1, 1.00, hz - b, col_body),
        (1, 0.88, hz, col_rim),
    ]:
        row = []
        for ix, iy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((ix * hx * xy_s, iy * hy * xy_s, z_pos))
            if uv_fn and uv_axis == "x":
                uv = uv_fn(q.y, q.z)
            elif uv_fn and uv_axis == "y":
                uv = uv_fn(q.x, q.z)
            elif uv_fn and uv_axis == "z":
                uv = uv_fn(q.x, q.y)
            else:
                uv = (0.5, 0.07)
            row.append(g.point(center + rot_mat @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_wavy_slab(g, center, rot_mat, sx, sy, sz, col_body, col_rim, uv_fn=None):
    """Beveled slab whose front/back ±X faces carry clean waffle/biscuit UVs without corner pinch."""
    center = V(center)
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    b = min(hx, hy, hz) * 0.28
    # Sweep along X so ±X faces are true flat end-caps with clean YZ UVs!
    rows = []
    for s_x, yz_s, x_pos, col in [
        (-1, 0.86, -hx, col_rim),
        (-1, 1.00, -hx + b, col_body),
        (1, 1.00, hx - b, col_body),
        (1, 0.86, hx, col_rim),
    ]:
        row = []
        for iy, iz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((x_pos, iy * hy * yz_s, iz * hz * yz_s))
            uv = uv_fn(q.y, q.z) if (uv_fn and abs(x_pos) > hx - 0.1) else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def build_torso(g):
    """Multi-layered candy elephant torso with continuous sculpted saddle icing skirt."""
    tc = V((0, 38, 438))
    # Stout rounded chocolate torso core
    g.box(tc, (284, 376, 240), 48, CHOCO_TRENCH, "Root")
    g.egg(tc + V((0, -148, -6)), (134, 58, 108), CHOCO_BASE, "Root", 12, 6)
    g.egg(tc + V((0, 148, 8)), (136, 68, 110), CHOCO_BASE, "Root", 12, 6)

    # Front chest 3x3 beveled chocolate bar grid (curved smoothly across front)
    for lz in (-64, 0, 64):
        for lx in (-70, 0, 70):
            yaw = -lx * 0.16
            pitch = -lz * 0.09
            cy = -194 + abs(lx) * 0.16 + abs(lz) * 0.12
            add_chocolate_tablet(
                g, tc + V((lx, cy, lz)), rotation(x=pitch, z=yaw), 66, 58, depth=17, normal_axis="y", normal_sign=-1
            )

    # Rear rump 3x3 beveled chocolate bar grid (seated snugly on curved rear dome)
    for lz in (-56, 6, 68):
        for lx in (-66, 0, 66):
            yaw = lx * 0.18
            pitch = lz * 0.10
            cy = 200 - abs(lx) * 0.18 - abs(lz) * 0.14
            add_chocolate_tablet(
                g, tc + V((lx, cy, lz + 2)), rotation(x=pitch, z=yaw), 64, 58, depth=17, normal_axis="y", normal_sign=1
            )

    # Front-side chocolate tablets between shoulder and saddle
    for sx, _ in SIDES:
        for lz in (-50, 16, 78):
            add_chocolate_tablet(
                g, tc + V((sx * 138, -82, lz)), rotation(z=sx * 6), 68, 60, depth=14, normal_axis="x", normal_sign=sx
            )

    # Lower flank graham-biscuit sandwich panels with cream edge & sprinkles
    for sx, _ in SIDES:
        f_rot = rotation(y=sx * -6, z=sx * -2)
        add_wavy_slab(g, tc + V((sx * 138, 28, -56)), f_rot, 24, 186, 106, CREAM_FILL, CREAM_SHADE)
        for ly_off, sy_len in [(-46, 86), (48, 86)]:
            p_pos = tc + V((sx * 149, 28 + ly_off, -56))
            add_wavy_slab(
                g, p_pos, f_rot, 16, sy_len, 96, GRAHAM_LT, GRAHAM_RIM,
                uv_fn=lambda uy, uz, sy=sy_len: biscuit_uv(uy, uz, span=max(sy * 0.55, 50)),
            )
            for si, (dy, dz, dvec) in enumerate([
                (-20, 20, (0, 14, 6)),
                (16, 10, (0, -10, 12)),
                (-10, -20, (0, 12, -8)),
            ]):
                sp = p_pos + f_rot @ V((sx * 8.5, dy, dz))
                add_sprinkle_pill(
                    g, sp, f_rot @ V(dvec), SPRINKLES[(si + (0 if ly_off < 0 else 2)) % len(SPRINKLES)], r=3.8, n=5
                )

    # --- TWO-TIER DRAPED WAFFLE-GRID SADDLE BLANKET ---
    saddle_c = tc + V((0, 34, 120))
    saddle_rot = rotation(x=-4)
    add_slab(
        g, saddle_c, saddle_rot, 286, 186, 42, WAFER_GOLD, WAFER_RIM,
        uv_axis="z", uv_fn=lambda ux, uy: waffle_uv(ux, uy, span=140),
    )
    for sx, _ in SIDES:
        # Lower tucked waffle flap
        add_wavy_slab(
            g, tc + V((sx * 147, 34, 14)), rotation(y=sx * 2), 20, 174, 98, WAFER_MID, WAFER_RIM,
            uv_fn=lambda uy, uz: waffle_uv(uy, uz, span=84),
        )
        # Cream icing trim band between lower and upper waffle flaps
        add_wavy_slab(g, tc + V((sx * 152, 34, 60)), rotation(y=sx * 4), 18, 184, 22, CREAM, CREAM_SHADE)
        # Upper waffle flap
        add_wavy_slab(
            g, tc + V((sx * 149, 34, 96)), rotation(y=sx * 8), 22, 188, 84, WAFER_GOLD, WAFER_RIM,
            uv_fn=lambda uy, uz: waffle_uv(uy, uz, span=86),
        )

    # --- CONTINUOUS SCULPTED MELTED WHITE ICING SKIRT DRAPING OVER SADDLE ---
    # Expands cleanly OUTSIDE upper waffle flaps (lx_base=169 > flap outer ~161) so wavy drips show clearly!
    n_u = 24
    n_v = 6
    rows = []
    for j in range(n_v):
        v = j / (n_v - 1)  # 0 = top crown center -> 1 = lower scalloped drip edge
        row = []
        for i in range(n_u):
            a = tau * i / n_u
            ca, sa = cos(a), sin(a)
            r_rect = (abs(ca) ** 2.6 + abs(sa) ** 2.6) ** (-1.0 / 2.6)
            lx_base = 171.0 * ca * r_rect
            ly_base = 104.0 * sa * r_rect
            # Lush wavy melted drip lobes draping visibly down both flanks and front/back
            drip = 34.0 + 30.0 * (0.5 + 0.5 * sin(8.0 * a + 0.5))
            if v < 0.52:
                t = v / 0.52
                lx = lx_base * t
                ly = ly_base * t
                lz = 40.0 * sqrt(max(0.04, 1.0 - 0.80 * t * t))
                col = tint(CREAM_SHADE, CREAM, smooth(1.0 - t * 0.40))
            else:
                t = (v - 0.52) / 0.48
                out_push = 1.0 + 0.03 * sin(pi * t)
                lx = lx_base * out_push
                ly = ly_base * out_push
                lz = 20.0 - t * drip - (14.0 * (abs(lx_base) / 171.0))
                col = tint(CREAM_SHADE, CREAM, smooth(0.88 - t * 0.30))
            row.append(g.point(saddle_c + saddle_rot @ V((lx, ly, lz + 18.0)), col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Crisp colorful sprinkles embedded across saddle icing crown
    for i in range(14):
        a = i * 2.39996
        r = 0.16 + 0.66 * sqrt((i + 0.5) / 14.0)
        sx_p = 118 * r * cos(a)
        sy_p = 34 + 70 * r * sin(a)
        sz_p = saddle_c.z + 58.0 - 20.0 * (r * r)
        ang = a + 1.1
        add_sprinkle_pill(
            g,
            (sx_p, sy_p, sz_p),
            (19 * cos(ang), 19 * sin(ang), -2.5 * r),
            SPRINKLES[i % len(SPRINKLES)],
            r=5.0,
            n=5,
        )

    # Neck/collar core tucked behind gumball necklace
    g.egg((0, -148, 496), (120, 90, 102), CHOCO_BASE, "Root", 10, 6)
    return tc


def build_head(g):
    """Golden toasted donut head with continuous scalloped pink frosting cap,
    embedded sprinkles, open happy mouth, and crisp glossy heterochromia eyes.
    """
    head_c = V((0, -214, 610))
    head_rot = rotation(x=-6)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    # Golden toasted donut biscuit skull (clearly visible on lower cheeks, chin & behind drips)
    g.egg(
        hp(0, 6, -12),
        (160, 152, 156),
        lambda q: tint(WAFER_RIM, WAFER_GOLD, smooth(q.z * 0.6 + 0.55)),
        "Root",
        18,
        10,
        rot=head_rot,
    )

    # Continuous sculpted strawberry-pink frosting cap with wavy scalloped drip edge!
    # Zero dangling sausage balls — smooth cohesive icing shell hugging the donut skull.
    n_u = 20
    n_v = 7
    rows = []
    for j in range(n_v):
        v = j / (n_v - 1)  # 0 = top pole crown -> 1 = wavy drip hem around cheek/chin
        row = []
        for i in range(n_u):
            a = tau * i / n_u
            ca, sa = cos(a), sin(a)
            front_mask = max(0.0, -sa)
            chin_lift = 0.25 * (front_mask ** 2.0) * max(0.0, 1.0 - abs(ca) * 1.4)
            wave = 0.11 * sin(7.0 * a + 0.35)
            lat_end = -0.38 + chin_lift + wave
            lat = (pi * 0.48) * (1.0 - v) + lat_end * v
            cl, sl = cos(lat), sin(lat)
            r_x, r_y, r_z = 167.0, 160.0, 156.0
            swell = 1.0 + 0.036 * smooth((v - 0.72) / 0.28)
            lx = r_x * swell * cl * ca
            ly = -6.0 + r_y * swell * cl * sa
            lz = 24.0 + r_z * sl
            col = tint(PINK_EDGE if v > 0.85 else PINK_BASE, PINK_HI, smooth(sl * 0.9 + 0.22))
            row.append(g.point(hp(lx, ly, lz), col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Soft pink frosting lip framing top of trunk root seamlessly
    g.egg(
        hp(0, -124, 10),
        (82, 58, 56),
        lambda q: tint(PINK_BASE, PINK_HI, smooth(q.z * 0.7 + 0.3)),
        "Root",
        12,
        6,
        rot=head_rot,
    )

    # Cute open happy mouth tucked under trunk root between the two tusks!
    g.egg(hp(0, -138, -88), (44, 34, 28), MOUTH_DARK, "Root", 10, 5, rot=head_rot)
    g.egg(hp(0, -148, -102), (26, 22, 13), TONGUE, "Root", 8, 4, rot=head_rot)

    # Dense colorful rainbow sprinkles embedded cleanly ON the pink frosting dome
    n_sprinkles = 28
    for i in range(n_sprinkles):
        z_f = -0.14 + 1.12 * ((i + 0.5) / n_sprinkles)
        z_f = max(-0.14, min(0.98, z_f))
        r_xy = sqrt(max(0.0, 1.0 - z_f * z_f))
        phi = i * 2.399963
        nx, ny, nz = r_xy * cos(phi), r_xy * sin(phi), z_f
        # Clear trunk root & eye sockets
        if ny < -0.66 and abs(nx) < 0.44 and nz < 0.34:
            continue
        if ny < -0.32 and 0.42 < abs(nx) < 0.86 and -0.12 < nz < 0.38:
            continue
        px, py, pz = nx * 165.0, -6.0 + ny * 158.0, 24.0 + nz * 154.0
        n_vec = V((nx, ny, nz)).normalized()
        ref = Z if abs(nz) < 0.9 else X
        t1 = ref.cross(n_vec).normalized()
        t2 = n_vec.cross(t1).normalized()
        ang = (i * 1.37) % pi
        tang = (cos(ang) * t1 + sin(ang) * t2) * 20.0
        add_sprinkle_pill(g, hp(px, py, pz), head_rot @ tang, SPRINKLES[i % len(SPRINKLES)], r=5.4, n=5)

    # --- Crisp glossy heterochromia candy eyes (zero concentric shell bleed!) ---
    # Character's RIGHT eye (-X): vivid sky-blue
    add_goofy_eye(
        g,
        hp(-96, -112, 16),
        40,
        "1ca8ff",
        "104885",
        head_rot @ V((-0.52, -0.84, 0.14)),
        -1,
        iris_scale=0.66,
        dark_pupil=0.18,
        sclera_col="f4fbff",
        sclera_n=16,
        sclera_m=10,
    )
    # Character's LEFT eye (+X): vivid warm orange-amber
    add_goofy_eye(
        g,
        hp(96, -112, 16),
        42,
        "ff6f14",
        "992b08",
        head_rot @ V((0.52, -0.84, 0.14)),
        1,
        iris_scale=0.66,
        dark_pupil=0.18,
        sclera_col="fffaf2",
        sclera_n=16,
        sclera_m=10,
    )

    return head_c, head_rot


def build_necklace(g, head_c):
    """Chunky colorful gumball bead necklace wrapping cleanly across chest/neck."""
    n_beads = 9
    for i in range(n_beads):
        t = (i / (n_beads - 1)) * 2.0 - 1.0
        ang = t * 1.18
        nx = 148 * sin(ang)
        ny = head_c.y + 40 - 74 * cos(ang)
        nz = 472 + 38 * (t * t)
        col = NECKLACE_COLS[i % len(NECKLACE_COLS)]
        g.egg(
            (nx, ny, nz),
            (26, 26, 26),
            lambda q, c=col: tint(c, WHITE, smooth(q.z * 0.45 + 0.18) * 0.28),
            "Root",
            9,
            6,
        )


def build_ears(g, head_c, head_rot):
    """Giant scalloped fan-shaped golden waffle ears swept BACK (+s*28 deg!) so full
    waffle face reads gloriously in front, 3/4, side, and back views!
    """
    for s, _ in SIDES:
        ear_pivot = head_c + head_rot @ V((s * 126, 18, 12))
        # Right-hand rule +Z: +s*deg rotates outer (+s*X) ear tip BACKWARD (+Y)
        ear_rot = head_rot @ rotation(x=6, y=s * 8, z=s * 26)

        n_theta = 20
        profiles = [
            (0.08, -14.0, WAFER_MID, True),
            (0.56, -19.0, WAFER_GOLD, True),
            (0.92, -16.0, WAFER_GOLD, True),
            (1.03, -7.0, WAFER_RIM, False),
            (1.05, 0.0, WAFER_RIM, False),
            (1.03, 7.0, WAFER_RIM, False),
            (0.92, 16.0, WAFER_GOLD, True),
            (0.56, 19.0, WAFER_GOLD, True),
            (0.08, 14.0, WAFER_GOLD, True),
        ]

        rows = []
        for r_frac, ly_base, col, is_face in profiles:
            row = []
            for a in angles(n_theta):
                ca, sa = cos(a), sin(a)
                out_dir = s * ca
                base_rx = 148.0 if out_dir > -0.2 else 92.0
                base_rz = 166.0 if sa > 0 else 150.0
                scallop = 1.0 + (0.055 * cos(9.0 * a) * max(0.0, out_dir) if out_dir > -0.15 else 0.0)
                flare = 1.0 + 0.14 * max(0.0, sa) * max(0.0, out_dir)
                lx = s * 116.0 + r_frac * base_rx * scallop * flare * ca
                lz = 8.0 + r_frac * base_rz * scallop * sa
                # Gentle forward cup so outer rim curves slightly forward toward -Y
                cup = -24.0 * (r_frac ** 1.6) * (max(0.0, out_dir) ** 1.2)
                ly = ly_base + cup
                uv = waffle_uv(lx - s * 116.0, lz, span=158.0) if is_face else (0.5, 0.07)
                c_out = tint(WAFER_MID, WAFER_GOLD, smooth(sa * 0.5 + 0.55)) if is_face else col
                row.append(g.point(ear_pivot + ear_rot @ V((lx, ly, lz)), c_out, "Root", uv))
            rows.append(row)
        g.loft(rows)

        # Solid golden biscuit hinge knuckle embedding ear cleanly into side of head
        g.egg(
            ear_pivot + ear_rot @ V((s * 18, 0, 4)),
            (46, 36, 74),
            WAFER_MID,
            "Root",
            9,
            5,
            rot=ear_rot,
        )


def add_diagonal_wafer_segment(g, pts, radii, start_len=0.0, n=10):
    """Wafer-roll tube with TRUE seamless diagonal spiral UV in y < 0.044 band.
    Stripe texture repeats 8x per u=1.0 (period = 0.125). Using 0.25 twist around
    circumference with duplicated seam vertex (k=n) guarantees ZERO backward-UV
    chevron seam AND adds zero extra triangles!
    """
    rows = []
    length = start_len
    axis = None
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        after = pts[min(len(pts) - 1, i + 1)]
        tangent = (after - prev).normalized()
        if axis is None:
            axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent).normalized()
        else:
            axis = (axis - tangent * axis.dot(tangent)).normalized()
        other = tangent.cross(axis)
        r = max(0.35, radii[i])
        row = []
        for k in range(n + 1):
            a = tau * k / n
            ca, sa = cos(a), sin(a)
            # Chunky ~36mm caramel-gold wafer-roll stripes spiraling seamlessly!
            u = (length / 288.0) + 0.25 * (k / n)
            col = tint(WAFER_ROLL_SHADE, WAFER_ROLL_V, smooth(sa * 0.4 + 0.6))
            row.append(g.point(p + r * (ca * axis + sa * other), col, "Root", (u, 0.021)))
        rows.append(row)
    for a_row, b_row in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((a_row[k], a_row[k + 1], b_row[k + 1], b_row[k]))
    # End caps (excluding duplicated seam vertex k=n)
    g.faces.append(tuple(rows[0][:n][::-1]))
    g.faces.append(tuple(rows[-1][:n]))
    return length


def build_trunk(g, head_c, head_rot):
    """Chunky curved segmented wafer-roll trunk (~1.2x head top), waffle base root,
    warm chunky diagonal spiral stripes, and hollow rainbow-frosted curled tip!
    """
    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    # Wide tapered waffle root emerging seamlessly from front of pink frosting
    root_pts = [
        hp(0, -108, -26),
        hp(0, -168, -46),
        hp(0, -228, -46),
    ]
    first_root = len(g.pts)
    g.tube(
        root_pts,
        [72, 60, 50],
        lambda t, a: tint(WAFER_MID, WAFER_GOLD, smooth(sin(a) * 0.5 + 0.55)),
        "Root",
        n=12,
        steps=2,
    )
    for idx in range(first_root, len(g.pts)):
        p = g.pts[idx] * (1.0 / g.unit)
        g.uv[idx] = waffle_uv(p.y - root_pts[0].y, p.z - root_pts[0].z, span=88.0)

    # Graceful compact J-curve rising proudly ~210mm above head dome top (closer to elephant_x.png!)
    spine_pts = [
        hp(0, -214, -44),
        hp(0, -280, -26),
        hp(0, -330, 26),
        hp(0, -352, 102),
        hp(0, -346, 190),
        hp(0, -334, 262),
        hp(0, -354, 314),
    ]
    spine_rads = [49, 44, 40, 36, 33, 31, 29]
    dense_pts = spline([V(p) for p in spine_pts], 2)
    dense_rads = spline([V((r, 0, 0)) for r in spine_rads], 2)

    n_segs = 6
    total = len(dense_pts) - 1
    cum_len = 0.0
    for s_i in range(n_segs):
        i0 = int(round(s_i * total / n_segs))
        i1 = int(round((s_i + 1) * total / n_segs))
        sub_pts = dense_pts[i0 : i1 + 1]
        sub_rads = []
        for j, idx in enumerate(range(i0, i1 + 1)):
            f = j / max(1, i1 - i0)
            barrel = 0.90 + 0.14 * sin(pi * f)
            sub_rads.append(dense_rads[idx].x * barrel)
        cum_len = add_diagonal_wafer_segment(g, sub_pts, sub_rads, start_len=cum_len, n=10)

        # Clean dark recessed cocoa wafer groove between segments
        if s_i < n_segs - 1:
            p_j = dense_pts[i1]
            tang = (dense_pts[min(total, i1 + 1)] - dense_pts[max(0, i1 - 1)]).normalized()
            pitch = degrees(atan2(tang.y, tang.z))
            g.ring(
                p_j, dense_rads[i1].x * 0.72, dense_rads[i1].x * 0.22, WAFER_GAP, "Root",
                rot=rotation(x=-pitch), n=10, m=4,
            )

    # --- Hollow curled trunk tip with pastel rainbow frosting lip ---
    tip_p = dense_pts[-1]
    prev_p = dense_pts[-2]
    tip_tang = (tip_p - prev_p).normalized()
    tip_pitch = degrees(atan2(tip_tang.y, tip_tang.z))
    tip_rot = rotation(x=-tip_pitch)
    tip_r = dense_rads[-1].x
    # Dark cocoa hollow interior
    g.egg(tip_p - tip_tang * 3.0, (tip_r * 0.68, tip_r * 0.68, 9.0), WAFER_GAP, "Root", 10, 5, rot=tip_rot)
    # Rainbow pastel lip
    g.ring(
        tip_p + tip_tang * 3.0,
        tip_r * 0.82,
        10.5,
        lambda q: RAINBOW_TIP[int(((atan2(q.y, q.x) + pi) / tau) * len(RAINBOW_TIP)) % len(RAINBOW_TIP)],
        "Root",
        rot=tip_rot,
        n=14,
        m=6,
    )

    # Pink frosting drip tongue flowing smoothly onto top of trunk root
    g.tube(
        [hp(0, -138, 12), hp(0, -178, -2), hp(0, -206, -12)],
        [(46, 26), (34, 20), (18, 12)],
        PINK_BASE,
        "Root",
        n=9,
        steps=1,
    )


def build_tusks(g, head_c, head_rot):
    """Two bold curved red-and-white striped candy-cane tusks embedded in cheek sockets."""
    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    for s, _ in SIDES:
        g.egg(hp(s * 68, -118, -76), (30, 26, 28), WAFER_RIM, "Root", 9, 5, rot=head_rot)
        tusk_pts = [
            hp(s * 66, -110, -76),
            hp(s * 86, -190, -128),
            hp(s * 100, -270, -140),
            hp(s * 104, -338, -116),
            hp(s * 98, -378, -82),
        ]
        g.tube(tusk_pts, [26, 23, 20, 14, 6.0], WHITE, "Root", n=10, steps=3, stripe=46)
        g.egg(tusk_pts[-1], 6.4, "e03848", "Root", 6, 4)


def build_legs(g, tc):
    """Continuous articulated 4-pillar candy elephant legs — ZERO knee offsets!
    Flush rounded iced biscuit shoulder/hip caps, crisp chocolate-bar columns,
    pastel marshmallow knee twists, Oreo/biscuit ankle stacks, plump cookie feet.
    """
    leg_specs = [
        ("FR", -1, (-118, -108, 412), (-118, -174, 258), (-118, -214, 134), (-118, -220), ("e8453c", "ffd23f", "3bb5e8")),
        ("FL", 1, (122, -96, 412), (122, -98, 258), (122, -98, 134), (122, -98), ("3bb5e8", "ffd23f", "e8453c")),
        ("BR", -1, (-118, 132, 412), (-118, 114, 258), (-118, 102, 134), (-118, 100), ("f58a2c", "ffd23f", "3bb5e8")),
        ("BL", 1, (120, 146, 412), (120, 190, 258), (120, 214, 134), (120, 218), ("f58a2c", "4ec968", "f266a7")),
    ]

    for name, s, hip_p, knee_p, ankle_p, (fx, fy), toe_cols in leg_specs:
        hip = V(hip_p)
        knee = V(knee_p)
        ankle = V(ankle_p)

        # 1. Flush rounded shoulder/hip graham-biscuit cap hugging flank curve
        cap_c = hip + V((s * 24, 0, -4))
        cap_rot = rotation(y=s * 12)
        add_wavy_slab(
            g, cap_c, cap_rot, 62, 108, 86, GRAHAM_LT, GRAHAM_RIM,
            uv_fn=lambda uy, uz: biscuit_uv(uy, uz, span=60),
        )
        # Lush smooth melted white icing cap hugging top & outer rim cleanly
        g.egg(cap_c + V((s * 8, 0, 38)), (44, 58, 22), CREAM, "Root", 10, 5, rot=cap_rot)
        for dy, dl in [(-24, 18), (24, 18)]:
            g.egg(cap_c + V((s * 32, dy, 22)), (14, 22, dl), CREAM, "Root", 6, 4)

        # 2. Upper chocolate-bar leg column running cleanly FROM hip CENTER TO knee CENTER
        # Right-hand rule around +X: rotation(x=+deg) swings -Z toward +Y!
        # So pitch = degrees(atan2(vec.y, -vec.z)) aligns local -Z EXACTLY along vec!
        col_vec = knee - hip
        col_mid = hip.lerp(knee, 0.5)
        col_len = col_vec.length * 1.04
        col_pitch = degrees(atan2(col_vec.y, -col_vec.z))
        col_rot = rotation(x=col_pitch)
        add_slab(g, col_mid, col_rot, 96, 98, col_len, CHOCO_TRENCH, CHOCO_BASE)

        # Crisp beveled chocolate-bar tablets on front/back AND outer sides (2x3)
        for rz in (-col_len * 0.28, 0.0, col_len * 0.28):
            for ny_s in (-1, 1):
                for rx_off in (-22, 22):
                    add_chocolate_tablet(
                        g, col_mid + col_rot @ V((rx_off, ny_s * 46, rz)), col_rot,
                        42, col_len * 0.27, depth=12, normal_axis="y", normal_sign=ny_s,
                    )
            for ry_off in (-22, 22):
                add_chocolate_tablet(
                    g, col_mid + col_rot @ V((s * 45, ry_off, rz)), col_rot,
                    42, col_len * 0.27, depth=12, normal_axis="x", normal_sign=s,
                )

        # 3. Twisted pastel marshmallow knee joint band wrapping cleanly around EXACT knee!
        knee_pts = [knee + V((cos(tau * i / 10) * 44, sin(tau * i / 10) * 44, 0)) for i in range(11)]
        add_twisted_rope(g, knee_pts, [16] * len(knee_pts), PASTEL_TAFFY, turns=2.5, steps=1, n=4, loop=True)
        g.egg(knee, (42, 42, 24), "f7e4ec", "Root", 7, 4)

        # 4. Lower chocolate-bar shin running cleanly FROM knee CENTER TO ankle CENTER
        shin_vec = ankle - knee
        shin_mid = knee.lerp(ankle, 0.5)
        shin_pitch = degrees(atan2(shin_vec.y, -shin_vec.z))
        shin_rot = rotation(x=shin_pitch)
        add_slab(g, shin_mid, shin_rot, 88, 88, shin_vec.length * 1.06, CHOCO_TRENCH, CHOCO_BASE)
        for ny_s in (-1, 1):
            for rx_off in (-20, 20):
                add_chocolate_tablet(
                    g, shin_mid + shin_rot @ V((rx_off, ny_s * 41, 0)), shin_rot,
                    38, 60, depth=10, normal_axis="y", normal_sign=ny_s,
                )
        for ry_off in (-20, 20):
            add_chocolate_tablet(
                g, shin_mid + shin_rot @ V((s * 41, ry_off, 0)), shin_rot,
                38, 60, depth=10, normal_axis="x", normal_sign=s,
            )

        # 5. Stacked biscuit / dark-fudge / biscuit ankle cuff rings seated seamlessly over foot
        g.egg((fx, fy, 122), (45, 45, 48), OREO_MID, "Root", 8, 4)
        g.ring((fx, fy, 152), 45, 16, GRAHAM_LT, "Root", n=10, m=5)
        g.ring((fx, fy, 122), 48, 17, OREO_DARK, "Root", n=10, m=5)
        g.ring((fx, fy, 92), 46, 15, GRAHAM, "Root", n=10, m=5)

        # 6. Wide plump golden cookie foot grounded FLAT at Z = 0
        foot_rows = []
        for s_r, lz, col in [
            (0.96, 0.0, GRAHAM_RIM),
            (1.03, 18.0, GRAHAM),
            (0.98, 46.0, GRAHAM_LT),
            (0.84, 72.0, GRAHAM_LT),
            (0.55, 86.0, GRAHAM),
        ]:
            row = []
            for a in angles(12):
                front_b = 1.16 if sin(a) < 0 else 0.90
                lx = 62 * s_r * cos(a)
                ly = 72 * s_r * front_b * sin(a)
                uv = biscuit_uv(lx, ly, span=68) if lz > 40 else (0.5, 0.07)
                row.append(g.point(V((fx + lx, fy + ly, lz)), col, "Root", uv))
            foot_rows.append(row)
        g.loft(foot_rows)

        # 7. Three plump glossy jellybean toenails embedded solidly along front curve
        for ti, (tx_off, ty_off, yaw) in enumerate([
            (-36, -64, -24),
            (0, -76, 0),
            (36, -64, 24),
        ]):
            tcol = toe_cols[ti]
            t_rot = rotation(x=-18, z=yaw)
            tp = V((fx + tx_off, fy + ty_off, 21))
            g.egg(
                tp,
                (18.0, 22.5, 19.5),
                lambda q, c=tcol: tint(c, WHITE, smooth(q.z * 0.65 + 0.25) * 0.30),
                "Root",
                8,
                5,
                rot=t_rot,
            )


def build_tail(g, tc):
    """Braided ruby-red licorice tail ending in a fuller pastel cotton-candy swirl tuft."""
    tail_path = [
        tc + V((0, 188, 52)),
        tc + V((0, 236, -24)),
        tc + V((0, 276, -116)),
        tc + V((0, 304, -196)),
    ]
    add_twisted_rope(g, tail_path, [24, 20, 18, 16], RED_LICORICE, turns=3.6, steps=2, n=5, shade_col="6e0a16")

    tip = V(tail_path[-1])
    tuft_specs = [
        ((0, 12, -26), (29, 29, 46), "ffb2cc", rotation(x=-18, y=10)),
        ((-20, 16, -38), (24, 24, 42), "9be3f5", rotation(x=-24, y=-16)),
        ((20, 10, -36), (24, 24, 40), "fff1a8", rotation(x=-20, y=18)),
        ((2, 28, -50), (22, 26, 38), "fff7ea", rotation(x=-28, y=-6)),
    ]
    for off, rads, col, rot in tuft_specs:
        g.egg(
            tip + V(off),
            rads,
            lambda q, c=col: tint(c, CREAM, smooth(q.z * 0.6 + 0.3) * 0.30),
            "Root",
            8,
            5,
            rot=rot,
        )


def build():
    g = CandyShowcase("elephant", triangle_budget=18000)
    tc = build_torso(g)
    head_c, head_rot = build_head(g)
    build_necklace(g, head_c)
    build_ears(g, head_c, head_rot)
    build_trunk(g, head_c, head_rot)
    build_tusks(g, head_c, head_rot)
    build_legs(g, tc)
    build_tail(g, tc)
    g.export_showcase(target_height=1250, ground=True)


if __name__ == "__main__":
    build()
