"""Rùa Cá Sấu (rua_ca_sau) — Showcase Static 3D Model v2 (3-star Sử Thi, XL_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/3star/XL_size/rua_ca_sau_x.png

v2 Refinements after v1 5-view visual inspection:
1. ZERO DECIMATION: Replaced bulky hanging chocolate drip tubes with flush-hugged
   melted-fudge teardrop caps, streamlined candy-corn claw/fang rings, and tightened
   secondary segment counts so raw_tris lands cleanly under 18,000 with zero decimate.
2. Hugged Chocolate Shoulder Caps & Ankle Cuffs: Short scalloped drips hug tightly
   against the upper muscular limb curve ABOVE the big rainbow lollipop shoulder/thigh
   swirls — zero floating vertical stalactites, swirls prominently visible on all 4 legs!
3. Steep Diagonal Rainbow Stripes: Adjusted 3D UV axis weights so torso/head/leg bands
   slant boldly diagonally matching the 2D art rather than running horizontally.
4. Lush Shell & Raised Jellybean Flanks: Larger, tighter-packed jawbreaker orbs cradled
   directly above an overlapping scalloped whipped-cream frosting border; bright glossy
   jellybean cabochons pushed out cleanly on the visible rainbow flank below the cream.
5. Chunkier Head, Fiercer Brows/Eyes, Bolder S-Curved Horns, Clearer Chest Armor:
   Slightly larger head with deeper-set glowing golden-amber eyes (add_goofy_eye), bolder
   flared candy-cane horns, wider forward-bowed muscular legs, exposed sprinkle-studded
   ice-cream sandwich chest panels + waffle bib, higher tail mace separation.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) DOWN.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import numpy as np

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
    clamp,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_twisted_rope,
    basis_from_forward,
)

# Palette tuned directly to rua_ca_sau_x.png
CREAM = "fff7e6"
CREAM_SHADE = "ebdcc4"
CHOCO_DARK = "482214"
CHOCO_MID = "683520"
CHOCO_TOP = "87492e"
WAFER_BASE = "e8b058"
TAIL_BELLY = "dca262"
TAIL_BELLY_DK = "aa6e38"
FOOT_PINK = "ec6780"
FOOT_ORANGE = "fa9c52"
MOUTH_DARK = "42121e"
MOUTH_CHEEK = "cf6278"
MOUTH_CHEEK_DK = "9a3b52"

# Distinct vibrant bands for tail segments (matching reference)
TAIL_RING_COLS = [
    "f2667a",  # coral pink
    "55cbe6",  # sky cyan
    "ffd94d",  # golden yellow
    "ff9c4e",  # tangerine
    "78d88e",  # mint green
    "fff2dc",  # cream white
    "f2667a",  # coral pink
]

# Waffle UV band geometry calibration (exact 1:1 square diamond pockets)
WAFFLE_U_HALF = 0.46
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)

# 2D pinwheel swirl disc center & radius inside free digestive-biscuit zone
SWIRL_CX = 0.25
SWIRL_CY = 0.65
SWIRL_R = 0.138

RAINBOW_HEX = [
    "f2576b",  # vivid coral-pink
    "fff4dd",  # creamy white
    "ffd945",  # golden yellow
    "49cce8",  # bright sky cyan
    "78d98f",  # soft mint green
    "ff9848",  # warm tangerine
]


def srgb_hex_list(hex_cols):
    return np.array([[v / 255.0 for v in bytes.fromhex(h)] for h in hex_cols], dtype=np.float32)


def _smooth_rainbow_sample(phase):
    """Smooth periodic RGB interpolation across RAINBOW_HEX with crisp candy bands."""
    arr = srgb_hex_list(RAINBOW_HEX)
    n = len(arr)
    t = (phase % 1.0) * n
    idx = np.floor(t).astype(int) % n
    nxt = (idx + 1) % n
    frac = t - np.floor(t)
    blend = np.clip((frac - 0.72) / 0.26, 0.0, 1.0)
    blend = blend * blend * (3.0 - 2.0 * blend)
    return arr[idx] * (1.0 - blend[..., None]) + arr[nxt] * blend[..., None]


class RuaCaSauShowcase(CandyShowcase):
    def __init__(self):
        super().__init__("rua_ca_sau", unit=0.001, triangle_budget=18000)

    def _material(self, mesh):
        super()._material(mesh)
        nodes = mesh.materials[0].node_tree.nodes
        image = next((n.image for n in nodes if n.type == "TEX_IMAGE"), None)
        if image is not None:
            w, h = image.size
            pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
            yy, xx = np.mgrid[:h, :w]
            y_norm = yy / float(h)
            x_norm = xx / float(w)

            # 1. Warm wafer-roll stripe band (y < 0.044)
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [0.97, 0.84, 0.60]
            stripe_mask = (np.arange(w) * 8) % w < int(w * 0.42)
            pixels[:band_h, stripe_mask, :3] = [0.56, 0.31, 0.16]

            # 2. Seamless 1D Rainbow Taffy Strip (y in [0.093, 0.154])
            rb_zone = (y_norm > 0.093) & (y_norm < 0.154)
            pixels[rb_zone, :3] = _smooth_rainbow_sample(x_norm[rb_zone])

            # 3. Crisp ISOTROPIC 1:1 golden waffle-cone diamond grid (y in [0.155, 0.485])
            wf_zone = (y_norm > 0.155) & (y_norm < 0.485)
            u = (x_norm - 0.5) * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            d1 = np.abs(((u + v) % 1.0) - 0.5)
            d2 = np.abs(((u - v) % 1.0) - 0.5)
            edge = np.minimum(d1, d2)
            rib = np.clip((0.14 - edge) / 0.055, 0.0, 1.0)
            bevel = np.exp(-((edge - 0.14) / 0.045) ** 2)
            pocket_floor = np.clip((edge - 0.17) / 0.12, 0.0, 1.0)
            lum = 0.72 + 0.30 * rib - 0.12 * pocket_floor + 0.05 * bevel
            pixels[wf_zone, 0] = np.clip(lum[wf_zone] ** 0.56, 0.0, 1.0)
            pixels[wf_zone, 1] = np.clip(lum[wf_zone] ** 1.02, 0.0, 1.0)
            pixels[wf_zone, 2] = np.clip(lum[wf_zone] ** 1.62, 0.0, 1.0)

            # 4. Crisp 2D Rainbow Pinwheel Swirl disc at (SWIRL_CX, SWIRL_CY)
            dx = x_norm - SWIRL_CX
            dy = y_norm - SWIRL_CY
            rad = np.sqrt(dx * dx + dy * dy)
            sw_zone = (y_norm > 0.495) & (y_norm < 0.805) & (x_norm < 0.495)
            ang = np.arctan2(dy, dx) / tau
            sw_phase = rad * 7.8 + ang * 2.0 + 0.08 * np.sin(rad * 28.0)
            pixels[sw_zone, :3] = _smooth_rainbow_sample(sw_phase[sw_zone])

            # 5. Vibrant peppermint candy-cane red/white stripe band (y > 0.82)
            cc_zone = y_norm > 0.82
            cc_x = (x_norm * 8.0) % 1.0
            pixels[cc_zone, :3] = [1.0, 0.98, 0.95]
            red_mask = cc_zone & (cc_x < 0.42)
            pixels[red_mask, :3] = [0.95, 0.20, 0.27]
            thin_mask = cc_zone & (cc_x > 0.52) & (cc_x < 0.62)
            pixels[thin_mask, :3] = [0.98, 0.42, 0.48]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


# --- GEOMETRY & UV HELPERS ---


def ellipsoid_surface(center, radii, direction):
    """Exact surface point and outward unit normal on an axis-aligned ellipsoid."""
    c = V(center)
    rx, ry, rz = radii
    d = V(direction).normalized()
    scale = 1.0 / sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    p = c + d * scale
    n = V(((p.x - c.x) / (rx * rx), (p.y - c.y) / (ry * ry), (p.z - c.z) / (rz * rz))).normalized()
    return p, n


def rainbow_uv_3d(p, period=195.0, axis_w=(0.46, 0.92, 0.56), warp_amp=0.18):
    """Continuous seam-free 3D diagonal rainbow-taffy stripe UV."""
    dot = p.x * axis_w[0] + p.y * axis_w[1] + p.z * axis_w[2]
    warp = warp_amp * sin(p.x * 0.017 + p.y * 0.014) + warp_amp * 0.55 * cos(p.z * 0.021 - p.x * 0.011)
    u = dot / period + warp
    return (u, 0.124)


def swirl_disc_uv(local_a, local_b, radius):
    """Map local 2D offset cleanly inside the 2D rainbow swirl disc."""
    r = sqrt(local_a * local_a + local_b * local_b)
    max_r = max(1.0, radius)
    k = (SWIRL_R * 0.96) / max(r, max_r)
    return (SWIRL_CX + local_a * k, SWIRL_CY + local_b * k)


def add_rainbow_egg(g, center, radii, n=16, m=10, rot=None, period=195.0, axis_w=(0.46, 0.92, 0.56), warp=0.18):
    """Smooth egg textured with seam-free diagonal rainbow-taffy UV stripes."""
    center = V(center)
    rx, ry, rz = radii if isinstance(radii, (tuple, list)) else (radii,) * 3
    g.egg(
        center,
        (rx, ry, rz),
        WHITE,
        "Root",
        n,
        m,
        rot=rot,
        uv=lambda off: rainbow_uv_3d(center + (rot @ off if rot else off), period, axis_w, warp),
    )


def add_swirl_orb(g, center, radii, n=12, m=8, rot=None, plane="yz"):
    """Glossy rainbow-swirl jawbreaker/lollipop orb mapped to the 2D pinwheel disc."""
    center = V(center)
    rx, ry, rz = radii if isinstance(radii, (tuple, list)) else (radii,) * 3
    if plane == "yz":
        r_ref = max(ry, rz)
        uv_fn = lambda off: swirl_disc_uv(off.y, off.z, r_ref)
    elif plane == "xz":
        r_ref = max(rx, rz)
        uv_fn = lambda off: swirl_disc_uv(off.x, off.z, r_ref)
    else:
        r_ref = max(rx, ry)
        uv_fn = lambda off: swirl_disc_uv(off.x, off.y, r_ref)
    g.egg(center, (rx, ry, rz), WHITE, "Root", n, m, rot=rot, uv=uv_fn)


def add_crisp_candy_corn(g, base, tip, r_base, n=6):
    """Crisp stepped 3-band candy-corn cone optimized for zero-decimation budget."""
    base, tip = V(base), V(tip)
    fracs = [0.0, 0.36, 0.42, 0.72, 0.78, 1.0]
    cols = ["ffc814", "ffc814", "f4660c", "f4660c", WHITE, WHITE]
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, col in zip(fracs, cols):
        p = base.lerp(tip, f)
        r = max(1.4, r_base * (1.0 - 0.87 * (f ** 1.04)))
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    g.loft(rows)


def add_waffle_cone(g, base, tip, r_base, r_tip=3.5, n=9, col_base="e8b363", col_tip="fff0cc"):
    """Crisp waffle-textured cone spike with a split UV seam (zero wrap smear)."""
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)

    rings = [0.0, 0.45, 0.82, 1.0]
    rows = []
    for f in rings:
        p = base.lerp(tip, f)
        r = max(1.8, r_base + (r_tip - r_base) * (f ** 1.02))
        col = tint(col_base, col_tip, f * 0.25)
        row = []
        for i in range(n + 1):
            a = tau * i / n
            u_norm = 0.04 + 0.92 * (i / n)
            v_norm = 0.175 + 0.285 * f
            pt = p + (cos(a) * axis + sin(a) * other) * r
            row.append(g.point(pt, col, "Root", (u_norm, v_norm)))
        rows.append(row)

    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n):
            g.faces.append((r0[i], r0[i + 1], r1[i + 1], r1[i]))
    g.faces.append(tuple(rows[0][n - 1 :: -1]))
    g.faces.append(tuple(rows[-1][:n]))


def add_cream_collar(g, center, normal, r_major, r_minor=16.0, lobes=6, n=10, m=4):
    """Plump scalloped whipped-cream rosette collar seated orthogonal to normal."""
    center = V(center)
    mat, _, _, _ = basis_from_forward(normal)
    rows = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        lobe_k = 1.0 + 0.14 * sin(lobes * a)
        r_m = r_major * (1.0 + 0.06 * cos(lobes * a))
        row = []
        for b in angles(m):
            cb, sb = cos(b), sin(b)
            rad = r_m + r_minor * lobe_k * cb
            q = V((rad * ca, rad * sa, r_minor * lobe_k * sb * 0.85))
            col = tint(CREAM_SHADE, CREAM, smooth(sb * 0.5 + 0.6))
            row.append(g.point(center + mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)


def add_cream_dollop(g, center, normal, r_xy, h, n=7, m=4):
    """Lush overlapping whipped-cream tuft oriented along normal."""
    center = V(center)
    mat, _, _, _ = basis_from_forward(normal)
    g.egg(
        center + V(normal).normalized() * (h * 0.30),
        (r_xy, r_xy * 1.08, h),
        lambda q: tint(CREAM_SHADE, CREAM, smooth(q.z * 0.72 + 0.55)),
        "Root",
        n,
        m,
        rot=mat,
        shape=0.78,
    )


def add_striped_horn(g, pts, radii, n=9, steps=3, turns=3.6, tip_col="e62f3b"):
    """Smooth S-curved red-and-white peppermint horn with split UV seam (zero smear)."""
    path = spline([V(p) for p in pts], steps)
    rads = spline([V((r, 0, 0)) for r in radii], steps)
    rows = []
    axis = None
    for i, p in enumerate(path):
        prev = path[max(0, i - 1)]
        nxt = path[min(len(path) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        r = max(2.2, rads[i].x)
        t = i / max(1, len(path) - 1)
        row = []
        for k in range(n + 1):
            a = tau * k / n
            u = t * (turns / 8.0) + (k / n) * (1.0 / 8.0)
            col = tint(WHITE, tip_col, smooth((t - 0.85) / 0.15))
            pt = p + (cos(a) * axis + sin(a) * other) * r
            row.append(g.point(pt, col, "Root", (u, 0.91)))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((r0[k], r0[k + 1], r1[k + 1], r1[k]))
    g.faces.append(tuple(rows[0][n - 1 :: -1]))
    g.faces.append(tuple(rows[-1][:n]))


def add_hugged_choco_drip(g, center, radii, n=6, m=4, rot=None):
    """Short glossy melted-fudge teardrop bead hugged flush against the limb."""
    g.egg(
        V(center),
        radii,
        lambda q: tint(CHOCO_DARK, CHOCO_TOP, smooth(q.z * 0.7 + 0.4)),
        "Root",
        n,
        m,
        rot=rot,
    )


# --- BUILD SECTIONS ---


BODY_CENTER = V((0, 22, 312))
BODY_RADII = (218, 276, 174)

SHELL_CENTER = V((0, 34, 424))
SHELL_RADII = (196, 256, 126)


def build_body_and_chest(g):
    # Main muscular barrel torso with bold STEEP diagonal rainbow-taffy stripes
    add_rainbow_egg(g, BODY_CENTER, BODY_RADII, n=20, m=11, period=190.0, axis_w=(0.44, 0.92, 0.56), warp=0.18)
    # Soft rear rump transition connecting smoothly into tail base
    add_rainbow_egg(g, (0, 212, 318), (144, 130, 124), n=12, m=7, period=175.0, axis_w=(0.48, 0.85, 0.62), warp=0.16)

    # Lower golden tan belly keel
    g.egg(
        (0, 16, 206),
        (150, 220, 62),
        lambda q: tint(TAIL_BELLY_DK, TAIL_BELLY, smooth(q.y * -0.4 + 0.55)),
        "Root",
        10,
        5,
    )

    # Bright glossy JELLYBEAN cabochons clearly visible on BOTH flanks below cream ruffle!
    flank_specs = [
        (-152, 368, "ff4f74"),   # front upper flank (clears front chocolate cap!)
        (-98, 386, "44cce8"),    # cyan right over front shoulder edge
        (-36, 390, "72d95e"),    # lime green mid-front
        (24, 388, "ffd232"),     # bright yellow mid
        (82, 382, "ff8838"),     # orange mid-back
        (-20, 344, "ff5ea0"),    # pink lower-mid flank
        (44, 346, "b474e6"),     # lavender lower-mid back flank
    ]
    for sx, _ in SIDES:
        for by, bz, col in flank_specs:
            d = V((sx * 1.0, (by - BODY_CENTER.y) / BODY_RADII[1], (bz - BODY_CENTER.z) / BODY_RADII[2]))
            surf_p, surf_n = ellipsoid_surface(BODY_CENTER, BODY_RADII, d)
            mat, _, _, _ = basis_from_forward(surf_n)
            # Push slightly proud so every bean pops brightly in side & 3/4 views
            jb_pos = surf_p + surf_n * 3.0
            g.egg(
                jb_pos,
                (19, 25, 16),
                lambda q, c=col: tint(c, "ffffff", smooth(q.z * 0.6 + 0.1) * 0.25),
                "Root",
                8,
                4,
                rot=mat,
            )

    # --- LAYERED CHEST ARMOR (Positioned clearly BETWEEN front legs!) ---
    chest_rot = rotation(x=18)
    chest_c = V((0, -254, 248))

    # Lower golden waffle-cone bib apron
    g.box(
        chest_c + V((0, 6, -42)),
        (178, 36, 92),
        10,
        WAFER_BASE,
        "Root",
        rot=chest_rot,
        uv=lambda q: (
            0.5 + WAFFLE_U_HALF * (clamp(q.x / 178.0 + 0.5) * 1.8 - 0.9),
            0.32 + WAFFLE_V_HALF * (clamp(q.z / 92.0 + 0.5) * 1.8 - 0.9),
        ),
    )

    # Two prominent side-by-side white ice-cream sandwich panels with colorful sprinkles
    for sx, _ in SIDES:
        p_c = chest_c + chest_rot @ V((sx * 48, -14, 22))
        # Dark cocoa backing trim
        g.box(p_c + chest_rot @ V((0, 11, 0)), (84, 18, 66), 5, CHOCO_MID, "Root", rot=chest_rot)
        # Bright frosted white biscuit front face
        g.box(p_c, (76, 18, 58), 6, CREAM, "Root", rot=chest_rot)
        for k, (lx, lz, dx, dz) in enumerate([
            (-20, 14, 11, 6), (12, 16, -10, 8), (20, -6, 8, -10),
            (-14, -12, 11, -4), (2, -2, 10, 8),
        ]):
            sp = p_c + chest_rot @ V((lx, -11, lz))
            add_sprinkle_pill(
                g,
                sp,
                chest_rot @ V((dx, 0, dz)),
                SPRINKLES[(k + (0 if sx < 0 else 2)) % len(SPRINKLES)],
                r=3.8,
                n=4,
            )

    # Twisted pastel marshmallow ropes framing chest armor top & bottom
    top_rope = [
        (-102, -210, 314),
        (-56, -258, 304),
        (0, -274, 294),
        (56, -258, 304),
        (102, -210, 314),
    ]
    add_twisted_rope(g, top_rope, [13, 14, 15, 14, 13], ("f89eb8", "7adff0", "fff6de"), turns=2.5, steps=2, n=5)
    bot_rope = [
        (-92, -206, 188),
        (-42, -254, 174),
        (0, -264, 170),
        (42, -254, 174),
        (92, -206, 188),
    ]
    add_twisted_rope(g, bot_rope, [11, 12, 13, 12, 11], ("ffd966", "f89eb8", "fff6de"), turns=2.5, steps=2, n=5)


def build_shell(g):
    # Chocolate-brown shell base dome (tucked snugly so body flanks + cream border dominate)
    g.egg(
        SHELL_CENTER,
        SHELL_RADII,
        lambda q: tint(CHOCO_DARK, CHOCO_MID, smooth(q.z * 0.8 + 0.35)),
        "Root",
        16,
        9,
    )

    # Lush OVERLAPPING scalloped whipped-cream frosting ruffle around shell perimeter!
    num_ruffles = 22
    for i in range(num_ruffles):
        a = tau * i / num_ruffles
        d = V((cos(a) * 0.99, sin(a) * 0.99, -0.02 + 0.05 * sin(i * 2.0)))
        sp, sn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, d)
        add_cream_dollop(g, sp - sn * 4.0, sn + V((0, 0, 0.38)), 48, 36, n=7, m=4)

    # 3 LARGE, tightly-packed glossy rainbow-swirl JAWBREAKER ORBS on each side!
    jawbreaker_specs = [
        (-0.38, 0.28, 82),   # front HERO jawbreaker orb!
        (0.14, 0.34, 72),    # middle orb
        (0.58, 0.24, 56),    # rear orb
    ]
    for sx, _ in SIDES:
        for dy, dz, jr in jawbreaker_specs:
            d = V((sx * 0.84, dy, dz)).normalized()
            sp, sn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, d)
            orb_c = sp + sn * (jr * 0.20)
            add_swirl_orb(g, orb_c, (jr * 0.92, jr, jr * 0.94), n=12, m=8, plane="yz")
            # Cozy cream tufts nestled directly under each orb's base
            cd = V((sx * 0.94, dy - 0.14, dz - 0.26)).normalized()
            cp, cn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, cd)
            add_cream_dollop(g, cp + cn * 3.0, cn + V((0, 0, 0.45)), jr * 0.40, jr * 0.32, n=7, m=4)
        # Front-corner whipped-cream tuft bridging front jawbreaker & front shell rim
        fd = V((sx * 0.62, -0.68, 0.28)).normalized()
        fp, fn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, fd)
        add_cream_dollop(g, fp + fn * 2.0, fn + V((0, -0.2, 0.45)), 38, 30, n=7, m=4)

    # Tall graduated golden WAFFLE-CONE SPIKES crowning the shell (1:1 crisp waffle grid!)
    center_cones = [
        ((0.0, -0.58, 0.82), 192, 54),   # frontmost center cone
        ((0.0, -0.22, 0.97), 240, 64),   # front-peak cone
        ((0.0, 0.14, 0.99), 266, 70),    # HERO tallest center spike!
        ((0.0, 0.50, 0.87), 218, 60),    # rear-mid cone
        ((0.0, 0.78, 0.62), 168, 50),    # rear tail-slope cone
    ]
    for dvec, length, rb in center_cones:
        sp, sn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, dvec)
        base = sp - sn * 14.0
        tip = sp + sn * length
        add_waffle_cone(g, base, tip, rb, r_tip=3.5, n=9)
        add_cream_collar(g, sp + sn * 5.0, sn, rb * 0.94, r_minor=15.0, lobes=6, n=9, m=4)

    # Inner flank row cones (3 per side, angled cleanly outward in bold sunburst crest!)
    side_cones = [
        (-0.46, 0.84, 162, 46),   # front flank spike peeking beside front jawbreaker
        (0.06, 0.86, 188, 50),    # mid flank spike
        (0.54, 0.72, 148, 42),    # rear flank spike
    ]
    for sx, _ in SIDES:
        for dy, dz, length, rb in side_cones:
            dvec = V((sx * 0.50, dy, dz)).normalized()
            sp, sn = ellipsoid_surface(SHELL_CENTER, SHELL_RADII, dvec)
            out_dir = (sn + V((sx * 0.34, 0.0, 0.12))).normalized()
            base = sp - out_dir * 12.0
            tip = sp + out_dir * length
            add_waffle_cone(g, base, tip, rb, r_tip=3.2, n=8)
            add_cream_collar(g, sp + out_dir * 4.0, out_dir, rb * 0.92, r_minor=13.0, lobes=6, n=8, m=4)


def build_head(g):
    head_c = V((0, -318, 392))
    # Thick rainbow neck collar connecting head solidly into chest & shell front
    add_rainbow_egg(g, (0, -242, 362), (118, 96, 92), n=12, m=7, period=156.0, axis_w=(0.55, 0.82, 0.62), warp=0.18)

    # Larger, chunkier fierce upper skull & slightly hooked snapping-turtle snout
    upper_rot = rotation(x=-5)  # tilts front snout slightly UP for roaring pose
    add_rainbow_egg(g, head_c + V((0, 0, 28)), (118, 134, 88), n=16, m=9, rot=upper_rot, period=136.0, axis_w=(0.68, 0.74, 0.62), warp=0.26)
    snout_c = head_c + V((0, -112, 18))
    add_rainbow_egg(g, snout_c, (86, 84, 58), n=14, m=8, rot=rotation(x=6), period=118.0, axis_w=(0.72, 0.68, 0.64), warp=0.24)
    # Hooked snapping beak front lip
    add_rainbow_egg(g, snout_c + V((0, -68, -14)), (42, 30, 28), n=9, m=5, period=108.0, axis_w=(0.65, 0.72, 0.6))

    # Recessed flared nostrils
    for sx, _ in SIDES:
        np_pos = snout_c + V((sx * 30, -60, 24))
        g.egg(np_pos, (10, 12, 8), MOUTH_DARK, "Root", 6, 4, rot=rotation(x=18, z=sx * -18))

    # Heavy angry brow ridges + deeper-set glowing golden-amber eyes (add_goofy_eye!)
    for sx, _ in SIDES:
        brow_pts = [
            head_c + V((sx * 54, -96, 62)),
            head_c + V((sx * 84, -68, 82)),
            head_c + V((sx * 102, -30, 72)),
        ]
        b_first = len(g.pts)
        g.tube(brow_pts, [18, 25, 18], WHITE, "Root", n=8, steps=2)
        for i in range(b_first, len(g.pts)):
            g.uv[i] = rainbow_uv_3d(g.pts[i] * 1000.0, 126.0, (0.65, 0.7, 0.65), 0.22)

        eye_p = head_c + V((sx * 82, -62, 48))
        look_dir = V((sx * 0.66, -0.74, -0.06)).normalized()
        add_goofy_eye(
            g,
            eye_p,
            29,
            iris_col="ffe646",
            iris_rim="9e280c",
            look_dir=look_dir,
            side_sign=sx,
            iris_scale=0.58,
            dark_pupil=0.0,
            sclera_col="ff8c14",
            sclera_n=14,
            sclera_m=9,
        )

    # WIDE-OPEN ROARING LOWER JAW (+x rotation pitches front -Y down!)
    jaw_rot = rotation(x=28)
    jaw_c = head_c + V((0, -60, -82))
    add_rainbow_egg(g, jaw_c, (92, 118, 44), n=14, m=8, rot=jaw_rot, period=124.0, axis_w=(0.68, 0.72, 0.62), warp=0.24)
    add_rainbow_egg(g, jaw_c + jaw_rot @ V((0, -98, 12)), (38, 30, 30), n=8, m=5, period=110.0)

    # Dark maroon mouth cavity + tucked fleshy cheek hinges (pulled back for wider fierce roar!)
    g.egg(head_c + V((0, -56, -24)), (72, 92, 56), MOUTH_DARK, "Root", 10, 6, rot=rotation(x=12))
    for sx, _ in SIDES:
        cheek_pts = [
            head_c + V((sx * 56, -20, 10)),
            head_c + V((sx * 58, -28, -26)),
            head_c + V((sx * 54, -22, -62)),
        ]
        g.tube(
            cheek_pts,
            [16, 19, 16],
            lambda t, a: tint(MOUTH_CHEEK_DK, MOUTH_CHEEK, 0.5 + 0.3 * sin(a)),
            "Root",
            n=7,
            steps=1,
        )

    # Thick curved rainbow tongue nestled inside lower jaw
    t_first = len(g.pts)
    tongue_pts = [
        head_c + V((0, -34, -38)),
        head_c + V((0, -84, -50)),
        head_c + V((0, -126, -70)),
    ]
    g.tube(tongue_pts, [(46, 19), (42, 17), (28, 12)], WHITE, "Root", n=9, steps=2)
    for i in range(t_first, len(g.pts)):
        g.uv[i] = rainbow_uv_3d(g.pts[i] * 1000.0, 96.0, (0.95, 0.25, 0.45), 0.12)

    # Upper & lower sharp teeth + bold candy-corn fangs rooted directly on gum arcs
    upper_arc = [
        (-1.12, 11, 28, False),
        (-0.76, 12, 30, False),
        (-0.36, 16, 48, True),   # big front-right fang
        (0.00, 10, 26, False),
        (0.36, 16, 48, True),    # big front-left fang
        (0.76, 12, 30, False),
        (1.12, 11, 28, False),
    ]
    for a, rb, h, is_fang in upper_arc:
        bx = 74 * sin(a)
        by = snout_c.y - 60 * cos(a)
        bz = snout_c.z - 24
        base = V((bx, by, bz))
        tip = base + V((sin(a) * 4, -cos(a) * 6, -h))
        if is_fang:
            add_crisp_candy_corn(g, base + V((0, 0, 8)), tip, rb, n=6)
        else:
            add_sharp_tooth(g, base + V((0, 0, 8)), tip, rb, n=5)

    # Lower teeth slightly taller & sharper for unmistakable roaring silhouette
    lower_arc = [
        (-1.05, 11, 30, False),
        (-0.68, 12, 34, False),
        (-0.34, 16, 46, True),   # big lower fang
        (0.00, 11, 28, False),
        (0.34, 16, 46, True),    # big lower fang
        (0.68, 12, 34, False),
        (1.05, 11, 30, False),
    ]
    for a, rb, h, is_fang in lower_arc:
        local_b = V((70 * sin(a), -90 * cos(a), 20))
        base = jaw_c + jaw_rot @ local_b
        tip = base + jaw_rot @ V((sin(a) * 3, -cos(a) * 5, h))
        if is_fang:
            add_crisp_candy_corn(g, base - jaw_rot @ V((0, 0, 8)), tip, rb, n=6)
        else:
            add_sharp_tooth(g, base - jaw_rot @ V((0, 0, 8)), tip, rb, n=5)

    # Bolder S-CURVED red-and-white peppermint candy-cane brow horns (exact X=0 mirror!)
    for sx, _ in SIDES:
        horn_pts = [
            head_c + V((sx * 68, 4, 78)),
            head_c + V((sx * 114, 20, 132)),
            head_c + V((sx * 144, 26, 184)),
            head_c + V((sx * 128, 4, 228)),
            head_c + V((sx * 102, -26, 268)),
        ]
        add_striped_horn(g, horn_pts, [30, 23, 17, 10, 2.2], n=9, steps=3, turns=3.8)


def build_single_leg(g, sx, top_y, foot_y, is_front):
    """Build one muscular rainbow-banded leg with prominent lollipop swirl shoulder/thigh,
    tightly-hugged dripping chocolate cap & ankle cuff, wide taffy foot & candy-corn claws.
    """
    # Bowed sturdy stance: shoulders blended cleanly into torso, elbows/knees bowed out
    x_hip = sx * (174 if is_front else 168)
    x_mid = sx * (232 if is_front else 216)
    x_ank = sx * (218 if is_front else 208)

    p_top = V((x_hip, top_y, 286 if is_front else 294))
    p_mid = V((x_mid, top_y - (26 if is_front else 12), 178))
    p_ank = V((x_ank, foot_y, 76))

    # Muscular curved rainbow-banded limb column
    l_first = len(g.pts)
    g.tube(
        [p_top, p_mid, p_ank],
        [(80, 84), (62, 66), (54, 56)],
        WHITE,
        "Root",
        n=12,
        steps=2,
    )
    for i in range(l_first, len(g.pts)):
        # Crisp diagonal stripes sweeping across arm/leg
        g.uv[i] = rainbow_uv_3d(g.pts[i] * 1000.0, 116.0, (0.34, 0.72, 0.88), 0.14)

    # Big iconic rainbow lollipop SWIRL bulge prominently exposed on outer shoulder / thigh!
    sw_c = p_top + V((sx * 40, -14 if is_front else -4, -40))
    sw_rx, sw_ry, sw_rz = 64, 76, 76
    add_swirl_orb(g, sw_c, (sw_rx, sw_ry, sw_rz), n=12, m=8, plane="yz")

    # SEAMLESS melted DARK CHOCOLATE fudge cap enveloping top of shoulder/hip swirl!
    # Zero gap between cap dome and scalloped drips — swirl gleams cleanly BELOW the drip edge!
    cap_c = sw_c + V((-sx * 2, 0, 34))
    cap_r = (67, 79, 52)
    g.egg(
        cap_c,
        cap_r,
        lambda q: tint(CHOCO_DARK, CHOCO_TOP, smooth(q.z * 0.75 + 0.45)),
        "Root",
        11,
        6,
    )
    # 5 plump scalloped fudge drips overlapping the cap rim & hugging the swirl surface!
    for k in range(5):
        ang = -1.18 + k * 0.59
        dy = sin(ang)
        d_dir = V((sx * 0.90, dy * 0.88, -0.18 - 0.10 * (k % 2))).normalized()
        dp, dn = ellipsoid_surface(sw_c, (sw_rx, sw_ry, sw_rz), d_dir)
        # Overlap firmly INTO cap_c lower rim so it reads as ONE continuous poured glaze!
        d_pos = V((dp.x, dp.y, cap_c.z - 22.0 - 6.0 * (k % 2)))
        add_hugged_choco_drip(g, d_pos, (16, 17, 22 + 9 * (k % 2)), n=6, m=4)
    # Sprinkles seated directly on the chocolate shoulder cap surface
    for k in range(4):
        ang = -0.85 + k * 0.57
        s_dir = V((sx * (0.48 + 0.16 * cos(ang)), 0.52 * sin(ang), 0.78)).normalized()
        sp, sn = ellipsoid_surface(cap_c, cap_r, s_dir)
        add_sprinkle_pill(
            g,
            sp + sn * 1.5,
            V((sx * 6, 12, -3)),
            SPRINKLES[(k + (0 if is_front else 2)) % len(SPRINKLES)],
            r=4.2,
            n=4,
        )

    # Snug tilted DARK CHOCOLATE wrist/ankle cuff wrapping the lower leg right above foot
    cuff_c = p_ank + V((sx * 4, -8, 16))
    g.ring(
        cuff_c,
        52,
        17,
        lambda q: tint(CHOCO_DARK, CHOCO_MID, smooth(q.z * 0.7 + 0.5)),
        "Root",
        rot=rotation(x=10),
        n=11,
        m=5,
    )
    # Short plump chocolate fudge scallops merged directly into the cuff lower rim
    for k in range(4):
        ca = (-1.1 + k * 0.74) * sx - pi * 0.5
        dp = cuff_c + V((cos(ca) * 54, sin(ca) * 54, -7))
        add_hugged_choco_drip(g, dp, (13, 13, 15 + 6 * (k % 2)), n=6, m=3)
    for k in range(3):
        ca = (-0.85 + k * 0.85) * sx - pi * 0.5
        sp = cuff_c + V((cos(ca) * 63, sin(ca) * 63, 4))
        add_sprinkle_pill(g, sp, V((12, 4, 6)), SPRINKLES[(k * 2 + 1) % len(SPRINKLES)], r=3.8, n=4)

    # Broad splayed pink-to-orange taffy FOOT grounded cleanly at Z=0!
    foot_rz = 44.0
    foot_c = V((x_ank + sx * 12, foot_y - 38, foot_rz))
    g.egg(
        foot_c,
        (78, 88, foot_rz),
        lambda q: tint(FOOT_PINK, FOOT_ORANGE, smooth(-q.y * 0.65 + 0.25)),
        "Root",
        11,
        6,
    )
    # 3 bold sharp stepped CANDY-CORN CLAWS fanned widely forward & kissing ground!
    for ti in (-1, 0, 1):
        claw_dir = V((ti * 0.42 + sx * 0.10, -0.89, -0.22)).normalized()
        base = foot_c + V((ti * 40, -58, -6))
        tip = base + claw_dir * 66.0
        tip.z = max(6.0, tip.z)
        add_crisp_candy_corn(g, base, tip, 20.5, n=6)


def build_legs(g):
    build_single_leg(g, -1, top_y=-138, foot_y=-198, is_front=True)
    build_single_leg(g, 1, top_y=-138, foot_y=-198, is_front=True)
    build_single_leg(g, -1, top_y=146, foot_y=124, is_front=False)
    build_single_leg(g, 1, top_y=146, foot_y=124, is_front=False)


def build_tail_and_mace(g):
    # Higher, bolder S-arched tail curve giving clear silhouette separation for mace!
    tail_ctrl = [
        V((0, 232, 298)),
        V((0, 368, 292)),
        V((0, 472, 358)),
        V((0, 514, 474)),
        V((0, 500, 590)),
    ]
    t_pts = spline(tail_ctrl, 3)
    t_rads = [r.x for r in spline([V((x, 0, 0)) for x in [68, 56, 46, 36, 28]], 3)]

    rows = []
    axis = None
    for i, p in enumerate(t_pts):
        prev = t_pts[max(0, i - 1)]
        nxt = t_pts[min(len(t_pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = X
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        r = t_rads[i]
        band_col = TAIL_RING_COLS[i % len(TAIL_RING_COLS)]
        row = []
        for a in angles(11):
            local_up = other.z * sin(a)
            col = TAIL_BELLY if local_up < -0.35 else band_col
            pt = p + (cos(a) * axis + sin(a) * other) * r
            row.append(g.point(pt, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Golden armored tail underbelly overlapping ridge scales
    for i in (1, 3, 5, 7, 9):
        p = t_pts[i]
        nxt = t_pts[min(len(t_pts) - 1, i + 1)]
        tang = (nxt - p).normalized()
        down_n = V((0, tang.z, -tang.y)).normalized()
        if down_n.z > 0:
            down_n = -down_n
        mat, _, _, _ = basis_from_forward(down_n)
        g.egg(
            p + down_n * (t_rads[i] * 0.78),
            (t_rads[i] * 0.78, 26, 14),
            lambda q: tint(TAIL_BELLY_DK, TAIL_BELLY, smooth(q.z * 0.6 + 0.5)),
            "Root",
            7,
            4,
            rot=mat,
        )

    # 4 sharp dorsal candy-corn spikes along the TOP/INNER curve of the tail
    for i in (2, 4, 6, 8):
        p = t_pts[i]
        nxt = t_pts[min(len(t_pts) - 1, i + 1)]
        tang = (nxt - p).normalized()
        up_n = V((0, -tang.z, tang.y)).normalized()
        if up_n.z < 0 and i < 6:
            up_n = -up_n
        base = p + up_n * (t_rads[i] * 0.72)
        tip = base + up_n * (52 - i * 1.5)
        add_crisp_candy_corn(g, base, tip, 16 - i * 0.4, n=6)

    # Collar joining tail tip cleanly into spiky mace club
    club_r = 96.0
    tip_p = t_pts[-1]
    tip_tang = (t_pts[-1] - t_pts[-2]).normalized()
    club_c = tip_p + tip_tang * (club_r * 0.80)
    add_cream_collar(g, tip_p + tip_tang * 10.0, tip_tang, 32, 12, lobes=6, n=9, m=4)

    # Huge glossy RAINBOW-SWIRL JAWBREAKER MACE CLUB!
    add_swirl_orb(g, club_c, (club_r, club_r, club_r), n=14, m=9, plane="yz")

    # 12 crisp golden waffle-cone spikes radiating via Fibonacci sphere (skipping tail attachment)
    attach_dir = (tip_p - club_c).normalized()
    n_fib = 14
    for i in range(n_fib):
        z_v = 1.0 - 2.0 * (i + 0.5) / n_fib
        r_xy = sqrt(max(0.0, 1.0 - z_v * z_v))
        phi = i * 2.399963229728653
        d = V((r_xy * cos(phi), r_xy * sin(phi), z_v)).normalized()
        if d.dot(attach_dir) > 0.72:
            continue
        base = club_c + d * (club_r * 0.80)
        tip = club_c + d * (club_r + 56.0)
        add_waffle_cone(g, base, tip, 22.0, r_tip=3.0, n=7)


def build():
    g = RuaCaSauShowcase()
    prev = 0
    for label, fn in [
        ("body+chest", build_body_and_chest),
        ("shell", build_shell),
        ("head", build_head),
        ("legs", build_legs),
        ("tail+mace", build_tail_and_mace),
    ]:
        fn(g)
        cur = g.raw_triangles()
        print(f"  [tris] {label}: +{cur - prev} (total {cur})")
        prev = cur
    g.export_showcase(target_height=1150, ground=True)


if __name__ == "__main__":
    build()
