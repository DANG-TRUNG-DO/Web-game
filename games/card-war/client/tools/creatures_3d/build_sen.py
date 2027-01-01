"""Ốc Sên Kẹo (sen) — Showcase Static 3D Model v3 (1★ Thường, M_size).

Rebuilt to the approved CandyShowcase zero-decimation standard (raw_tris <= 18,000)
matching reference:
  assets/art/creatures/candy_creature/formatted/1star/M_size/sen_x.png

v3 polish fixes from v2 5-view visual inspection:
1. Upgraded both shell swirl coils to smooth high-resolution banded spirals (36 steps,
   tightly packed turns, backing discs) nestled neatly INSIDE wider golden waffle framing rims
   so zero polygonal corners, zero internal gaps, and zero rim overflow appear in any view.
2. Replaced separate cylindrical frosting drips with ONE unified sculpted melted-frosting
   blanket featuring organic scalloped undulating lobes & plump rounded lower rim (matching
   creamy melted icing in sen_x.png with zero tube-seam artifacts!).
3. Softened and tucked the front-lower waffle shell collar snugly onto the shell surface
   with warm golden-toasted shading (eliminating protruding side handles in Front view).
4. Seated face eyes, delicate upper lashes, rosy cheeks, and smiling mouth smoothly into a
   plumper rounded cheek/chin profile so View 3 (Side) reads as an adorable sleek snail face.
5. Cleaned rear gable/pink-tower intersection in View 5 (Back) with a seated icing roof collar,
   rounded the upturned opalescent tail spatula, and exposed the biscuit staircase clearly.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP.
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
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
    pastry,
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

# ── Palette matched faithfully to sen_x.png ──────────────────────────────────
BODY_CREAM = "fff4df"      # warm pearlescent cream head & chest
BODY_YELLOW = "ffebba"     # soft butter-cream belly glow
BODY_PINK = "ffc8d8"       # iridescent blush-pink flank sheen
BODY_MINT = "bdf0e2"       # iridescent pastel-mint shimmer
BODY_SKY = "c2e3fa"        # iridescent pastel-sky shimmer
BODY_LAV = "decdfb"        # iridescent lavender shimmer
SKIRT_RIM = "e4a294"       # warm rosy-peach ruffled foot margin

CHEEK_PINK = "f99aa8"      # rosy blush ovals
EYE_IRIS = "5c2d17"        # rich warm chestnut eye iris
EYE_RIM = "291108"         # crisp cocoa iris rim
LASH_COL = "4a2315"        # delicate dark lash rim
MOUTH_DARK = "5a2024"      # happy open mouth cavity
TONGUE_COL = "e6747d"      # cute coral-pink tongue
TONGUE_HI = "f7a3aa"       # tongue center sheen

WAFFLE_HI = "efb567"       # lit golden waffle ridge
WAFFLE_MID = "d68e42"      # core toasted golden waffle
WAFFLE_DARK = "a45e24"     # rich toasted waffle shadow / collar
WAFFLE_DEEP = "784016"     # recessed shell crevice / spiral groove

SWIRL_PINK = "f599b2"      # strawberry swirl band
SWIRL_PINK_DK = "d97190"   # pink swirl crease shade
SWIRL_CREAM = "fff6ea"     # vanilla cream swirl band
SWIRL_CREAM_DK = "e6d5be"  # cream swirl crease shade
SWIRL_GOLD = "ffe596"      # butter-yellow swirl band
SWIRL_GOLD_DK = "dfb960"   # yellow swirl crease shade

GINGER_HI = "df9c59"       # lit gingerbread wall
GINGER_MID = "c88040"      # baked gingerbread body
GINGER_DK = "9a5926"       # shaded gingerbread lower wall

DOOR_WOOD = "7d4423"       # warm arched wooden door
DOOR_DARK = "522812"       # recessed plank groove
GOLD_METAL = "f4c14e"      # doorknob, flagpoles & finials

ICING_TOP = "fffaf4"       # glossy creamy white icing
ICING_SHADE = "ead6d0"     # soft underside frosting tint

PINK_TOWER = "f8a8c0"      # central pink castle tower
PINK_TOWER_DK = "de7c9b"   # shaded pink tower
ICE_CREAM_PK = "f798b4"    # strawberry soft-serve ribbon
ICE_CREAM_PK_HI = "ffc6d8" # strawberry soft-serve highlight
ICE_CREAM_CR = "fff8ee"    # vanilla soft-serve ribbon
ICE_CREAM_CR_SH = "ebd9cc" # vanilla soft-serve crease

WINDOW_DARK = "563022"     # castle tower arched window opening
GLASS_BLUE = "a8e8ff"      # stained glass pane 1
GLASS_YELLOW = "ffea8a"    # stained glass pane 2
GLASS_PINK = "ffb3cc"      # stained glass pane 3
GLASS_MINT = "b4f0cf"      # stained glass pane 4

FLAG_YELLOW = "f8c64d"     # right tower swallowtail flag
FLAG_YELLOW_DK = "d99a28"  # flag fold shade

CHERRY_HI = "eb384a"       # bright glossy red cherry top
CHERRY_DK = "7d0f1d"       # cherry underside shade
STEM_COL = "69341d"        # cherry stem

# Isotropic 1:1 diamond waffle UV band calibration (y in [0.155, 0.485])
WAFFLE_U_HALF = 0.45
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.5
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)

# ── Shared Parent Surface Anchors (all children derive from these!) ──────────
SHELL_CENTER = V((0.0, 88.0, 232.0))
SHELL_R = V((184.0, 198.0, 174.0))
CASTLE_BASE_Z = 416.0


def clamp01(v):
    return max(0.0, min(1.0, v))


def waffle_uv(x, y, span=145.0):
    """Map local (x, y) into the calibrated 1:1 square/diamond waffle UV band."""
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def frosting_surface_z(x, y):
    """Top surface Z of the unified sculpted white frosting blanket at (x, y)."""
    cx, cy, cz = 0.0, 90.0, 368.0
    rx, ry, rz = 186.0, 200.0, 66.0
    nx = (x - cx) / rx
    ny = (y - cy) / ry
    rem = max(0.02, 1.0 - nx * nx - ny * ny)
    return cz + rz * sqrt(rem)


class SenShowcase(CandyShowcase):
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

            # 1. Crisp strawberry-pink & cream stripes in y < 0.044 (right tower + flags)
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [1.0, 0.965, 0.935]
            stripe_phase = (np.arange(w) * 6.0 / w) % 1.0
            stripe_mask = stripe_phase < 0.46
            pixels[:band_h, stripe_mask, :3] = [0.97, 0.56, 0.69]
            edge_mask = (stripe_phase >= 0.44) & (stripe_phase < 0.48)
            pixels[:band_h, edge_mask, :3] = [0.89, 0.45, 0.59]

            # 2. Razor-sharp isotropic 1:1 golden waffle grid in y in (0.155, 0.485)
            zone = (y_norm > 0.155) & (y_norm < 0.485)
            u = (x_norm - 0.5) * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            d1 = np.abs(((u + v) % 1.0) - 0.5)
            d2 = np.abs(((u - v) % 1.0) - 0.5)
            edge = np.minimum(d1, d2)
            rib = np.clip((0.155 - edge) / 0.052, 0.0, 1.0)
            bevel = np.exp(-((edge - 0.155) / 0.042) ** 2)
            pocket = np.clip((edge - 0.175) / 0.145, 0.0, 1.0)
            lum = 0.72 + 0.31 * rib - 0.16 * pocket + 0.06 * bevel
            pixels[zone, 0] = np.clip(lum[zone] ** 0.54, 0.0, 1.0)
            pixels[zone, 1] = np.clip(lum[zone] ** 1.02, 0.0, 1.0)
            pixels[zone, 2] = np.clip(lum[zone] ** 1.72, 0.0, 1.0)

            # 3. Clean bright coral-red & cream peppermint stripes in y > 0.82
            pep_zone = y_norm > 0.82
            pep_phase = (x_norm * 8.0) % 1.0
            pixels[pep_zone, :3] = [1.0, 0.975, 0.945]
            red_mask = pep_zone & (pep_phase < 0.47)
            pixels[red_mask, :3] = [0.97, 0.30, 0.39]
            rim_mask = pep_zone & (pep_phase < 0.06)
            pixels[rim_mask, :3] = [0.84, 0.21, 0.31]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


# ── Custom Low-Tri Helpers ────────────────────────────────────────────────────
def loft_open_uv(g, rows, cap_start=True, cap_end=True):
    """Loft grid whose rows contain a duplicated UV seam column at index -1."""
    ncols = len(rows[0])
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(ncols - 1):
            g.faces.append((r0[i], r0[i + 1], r1[i + 1], r1[i]))
    if cap_start:
        g.faces.append(tuple(rows[0][:-1][::-1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:-1]))


def add_helical_striped_tube(
    g,
    path,
    radii,
    stripe_period=28.0,
    v_band=0.91,
    cycles_per_u=8.0,
    twist_turns=1.0,
    col=WHITE,
    n=9,
    steps=2,
):
    """True continuous barber-pole diagonal striped tube with zero seam jump."""
    pts = [V(p) for p in path]
    rads = radii if isinstance(radii, list) else [radii] * len(pts)
    rads = [V(r if isinstance(r, tuple) else (r, r)) for r in rads]
    if steps > 1:
        pts = spline(pts, steps)
        rads = spline(rads, steps)

    rows = []
    axis = None
    length = 0.0
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        w, h = rads[i]
        row = []
        for k in range(n + 1):
            frac = k / float(n)
            a = tau * frac
            pos = p + (w * cos(a)) * axis + (h * sin(a)) * other
            u = (length / max(1.0, stripe_period) + twist_turns * frac) / cycles_per_u
            c = col(i / max(1, len(pts) - 1), a) if callable(col) else col
            row.append(g.point(pos, c, "Root", (u, v_band)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


def add_waffle_cone_roof(g, base_center, height, r_base, r_tip=3.5, n=11, segs=3):
    """Pointed golden waffle-cone roof with isotropic diamond waffle UV."""
    base_center = V(base_center)
    rows = []
    for j in range(segs + 1):
        t = j / float(segs)
        z = base_center.z + height * t
        r = r_base + (r_tip - r_base) * (t ** 0.96)
        col = tint(WAFFLE_DARK, WAFFLE_HI, 0.35 + 0.55 * t)
        row = []
        for k in range(n + 1):
            frac = k / float(n)
            a = tau * frac
            x = base_center.x + r * cos(a)
            y = base_center.y + r * sin(a)
            u = 0.5 + WAFFLE_U_HALF * (2.0 * frac - 1.0) * 0.92
            v = 0.32 + WAFFLE_V_HALF * (2.0 * t - 1.0) * 0.82
            row.append(g.point((x, y, z), col, "Root", (u, v)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


def add_prism_box(g, center, size, col, rot=None, uv=None):
    """Ultra-lightweight crisp 12-tri rectangular prism."""
    center = V(center)
    hx, hy, hz = V(size) * 0.5
    rm = rot if rot is not None else rotation()
    rows = []
    for sz in (-1.0, 1.0):
        row = []
        for sx, sy in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            q = V((sx * hx, sy * hy, sz * hz))
            c = col(q) if callable(col) else col
            u = uv(q) if uv is not None else (0.5, 0.07)
            row.append(g.point(center + rm @ q, c, "Root", u))
        rows.append(row)
    g.loft(rows)


def add_arched_window(g, center, normal_dir, width, height, depth=10.0, col=WINDOW_DARK, sill_col=ICING_TOP):
    """Crisp arched castle tower/wall window oriented along outward normal_dir."""
    center = V(center)
    mat, right_v, up_v, fwd_v = basis_from_forward(normal_dir)
    hw = width * 0.5
    hh = height * 0.5
    arch_r = hw
    arch_z0 = hh - arch_r
    profile = [
        (-hw, -hh),
        (hw, -hh),
        (hw, arch_z0),
        (arch_r * 0.72, arch_z0 + arch_r * 0.70),
        (0.0, hh),
        (-arch_r * 0.72, arch_z0 + arch_r * 0.70),
        (-hw, arch_z0),
    ]
    rows = []
    for lz in (-depth * 0.45, depth * 0.55):
        row = [
            g.point(center + right_v * px + up_v * py + fwd_v * lz, col, "Root")
            for px, py in profile
        ]
        rows.append(row)
    g.loft(rows)
    if sill_col is not None:
        sill_c = center - up_v * (hh + 2.5) + fwd_v * (depth * 0.35)
        add_prism_box(g, sill_c, (width * 1.24, 6.5, depth * 0.85), sill_col, rot=mat)


def add_soft_serve_spire(
    g,
    base_center,
    base_r,
    height,
    turns=2.3,
    n_steps=20,
    tube_n=7,
    pink_col=ICE_CREAM_PK,
    pink_hi=ICE_CREAM_PK_HI,
    cream_col=ICE_CREAM_CR,
    cream_sh=ICE_CREAM_CR_SH,
    sprinkle_count=0,
):
    """Lush dual-ribbon continuous helical soft-serve ice cream roof/spire."""
    base_center = V(base_center)
    g.cone(
        base_center - Z * 6.0,
        base_center + Z * (height * 0.94),
        base_r * 0.76,
        4.0,
        cream_col,
        "Root",
        n=9,
        steps=1,
    )

    ribbon_surface = []
    for layer in range(2):
        rows = []
        for i in range(n_steps + 1):
            t = i / float(n_steps)
            ang = t * turns * tau + pi * layer + 0.55
            rad = base_r * 0.78 * ((1.0 - t) ** 1.08) + 2.5
            z_c = base_center.z + height * (0.04 + 0.88 * (t ** 0.96))
            end_fade = min(1.0, 0.45 + i / 3.0, 0.30 + (n_steps - i) / 3.5)
            rw = base_r * (0.37 - 0.24 * t) * end_fade
            rh = base_r * (0.32 - 0.20 * t) * end_fade
            row = []
            for a in angles(tube_n):
                flute = 1.0 + 0.08 * cos(3.0 * a + 1.5 * ang)
                rr = rad + rw * cos(a) * flute
                zz = z_c + rh * sin(a) * flute
                p = V((base_center.x + rr * cos(ang), base_center.y + rr * sin(ang), zz))
                if layer == 0:
                    c = tint(pink_col, pink_hi, 0.45 + 0.45 * sin(a))
                else:
                    c = tint(cream_sh, cream_col, 0.45 + 0.50 * sin(a))
                row.append(g.point(p, c, "Root"))
                if sprinkle_count > 0 and cos(a) > 0.55 and 0.14 < t < 0.78 and i % 2 == 0:
                    ribbon_surface.append((p, V((cos(ang), sin(ang), 0.32)).normalized()))
            rows.append(row)
        g.loft(rows)

    tip_base = base_center + Z * (height * 0.90)
    g.tube(
        [
            tip_base,
            tip_base + V((base_r * 0.06, 0.0, height * 0.08)),
            tip_base + V((base_r * 0.14, -base_r * 0.04, height * 0.13)),
        ],
        [base_r * 0.18, base_r * 0.10, 2.5],
        pink_col,
        "Root",
        n=6,
        steps=1,
    )

    if sprinkle_count > 0 and ribbon_surface:
        stride = max(1, len(ribbon_surface) // sprinkle_count)
        for idx in range(sprinkle_count):
            p, nrm = ribbon_surface[(idx * stride) % len(ribbon_surface)]
            tang = nrm.cross(Z).normalized()
            tilt_dir = (tang * 0.8 + Z * 0.6).normalized() * 11.0
            add_sprinkle_pill(g, p + nrm * 1.8, tilt_dir, SPRINKLES[idx % len(SPRINKLES)], r=3.5, n=5)


def add_swallowtail_flag(
    g,
    pole_base,
    pole_h,
    flag_len,
    flag_h,
    dir_xy=(0.45, 0.89),
    striped_pink=True,
    solid_col=FLAG_YELLOW,
    solid_dk=FLAG_YELLOW_DK,
):
    """Gold flagpole + finial + undulating 3D swallowtail pennant flag anchored cleanly at pole_top."""
    pole_base = V(pole_base)
    pole_top = pole_base + Z * pole_h
    g.tube([pole_base, pole_top], [3.6, 2.8], GOLD_METAL, "Root", n=6)
    g.egg(pole_top + Z * 3.5, 6.2, GOLD_METAL, "Root", 8, 5)

    d = V((dir_xy[0], dir_xy[1], 0.0)).normalized()
    perp = V((-d.y, d.x, 0.0))
    z_top = pole_top.z - 4.0
    z_bot = z_top - flag_h
    z_mid = 0.5 * (z_top + z_bot)

    stations = [0.0, 0.25, 0.52, 0.78, 1.0]
    thick = 2.6
    rows = []
    for t in stations:
        wave = sin(t * pi * 1.65) * (flag_len * 0.13)
        droop = -t * (flag_h * 0.08)
        half_h = flag_h * 0.5 * (1.0 - 0.14 * t)
        center = V((pole_base.x, pole_base.y, z_mid + droop)) + d * (t * flag_len) + perp * wave
        ring_pts = [
            (half_h, thick),
            (half_h, -thick),
            (-half_h, -thick),
            (-half_h, thick),
        ]
        row = []
        for dz, dp in ring_pts:
            pos = center + Z * dz + perp * dp
            if striped_pink:
                u = (t * 2.4 + (dz / max(1.0, flag_h)) * 0.45) / 6.0
                row.append(g.point(pos, WHITE, "Root", (u, 0.021)))
            else:
                c = tint(solid_col, solid_dk, 0.35 * max(0.0, -sin(t * pi * 1.65)))
                row.append(g.point(pos, c, "Root"))
        rows.append(row)
    g.loft(rows)

    wave_e = sin(pi * 1.65) * (flag_len * 0.13)
    droop_e = -(flag_h * 0.08)
    end_c = V((pole_base.x, pole_base.y, z_mid + droop_e)) + d * flag_len + perp * wave_e
    for s_tip in (-1.0, 1.0):
        base_pt = end_c + Z * (s_tip * flag_h * 0.22)
        tip_pt = end_c + d * (flag_len * 0.28) + Z * (s_tip * flag_h * 0.36) + perp * (wave_e * 0.25)
        c_tip = PINK_TOWER if striped_pink else solid_col
        g.tube([base_pt, tip_pt], [(flag_h * 0.19, thick), (2.0, 1.4)], c_tip, "Root", n=5)


# ── 1. Snail Body, Opalescent Ruffled Skirt, Head, Face & Eye Stalks ─────────
def build_snail_body(g):
    """Continuous pearlescent foot + undulating skirt + upright neck + plump smiling head."""

    def opal_color(x, y, z):
        """Iridescent pearlescent rainbow shimmer matching sen_x.png."""
        base = tint(BODY_CREAM, BODY_YELLOW, smooth((180.0 - z) / 200.0) * 0.38)
        flank = smooth((abs(x) - 30.0) / 82.0)
        tail_k = smooth((y - 55.0) / 225.0)
        shimmer_w = clamp01(flank * 0.88 + tail_k * 0.94)
        if shimmer_w > 0.01:
            phase = y * 0.019 + z * 0.016 + abs(x) * 0.013
            s1 = 0.5 + 0.5 * sin(phase)
            s2 = 0.5 + 0.5 * cos(phase * 1.25 - 0.8)
            pastel = tint(BODY_MINT, BODY_PINK, s1)
            pastel = tint(pastel, BODY_LAV if s2 > 0.5 else BODY_SKY, 0.46 * abs(s2 - 0.5) * 2.0)
            base = tint(base, pastel, shimmer_w * 0.80)
        if z < 35.0:
            edge_k = smooth((35.0 - z) / 35.0) * smooth((abs(x) + max(0.0, y - 115.0) - 92.0) / 88.0)
            base = tint(base, SKIRT_RIM, edge_k * 0.60)
        return base

    # --- A. Unified Grounded Foot Pad & Undulating Ruffled Skirt ---
    n_ang = 36
    ang_list = angles(n_ang)

    def foot_outline(a):
        ca, sa = cos(a), sin(a)
        if ca >= 0.0:
            ry = 262.0
            rx = 150.0 * (1.0 - 0.22 * (ca ** 1.6))
        else:
            t_back = -ca
            # Smoothly rounded upturned spatula tail (zero sharp pointy V-corner in View 5!)
            ry = 374.0 - 10.0 * (t_back ** 6.0)
            rx = 152.0 * (1.0 - 0.58 * (t_back ** 1.35)) + 22.0 * sin(t_back * pi)
        ruffle = (1.0 - 0.55 * max(0.0, ca)) * (11.5 * sin(a * 7.0) + 5.0 * cos(a * 11.0 + 0.6))
        px = sa * (rx + ruffle)
        py = 22.0 - ca * ry + (7.0 * sin(a * 5.0) * (1.0 - abs(ca)))
        tail_lift = 19.0 * (max(0.0, -ca) ** 3.6)
        wave_z = (1.0 - 0.65 * max(0.0, ca)) * (4.5 * sin(a * 7.0 + 0.4))
        return px, py, tail_lift, wave_z

    ring_specs = [
        (0.45, 0.0, 0.0),
        (0.86, 0.0, 0.15),
        (1.01, 13.0, 0.90),
        (1.02, 25.0, 1.00),
        (0.86, 46.0, 0.40),
        (0.68, 92.0, 0.05),
    ]
    foot_rows = []
    for s_xy, z_base, w_wave in ring_specs:
        row = []
        for a in ang_list:
            px, py, tail_lift, wave_z = foot_outline(a)
            back_t = max(0.0, -cos(a))
            z_scale = 1.0 - 0.62 * (back_t ** 1.5) if z_base > 25.0 else 1.0
            z = z_base * z_scale + tail_lift * (0.35 if z_base == 0.0 else 1.0) + wave_z * w_wave
            if z_base == 0.0 and back_t < 0.72:
                z = 0.0
            x = px * s_xy
            y = 22.0 + (py - 22.0) * s_xy
            row.append(g.point((x, y, z), opal_color(x, y, z), "Root"))
        foot_rows.append(row)
    g.loft(foot_rows)

    # --- B. Continuous Sculpted S-Curved Neck & Plump Cheeked Head ---
    # Fuller rounded front chin/cheeks so eyes & smile sit flush in profile (View 3)!
    neck_head_specs = [
        (-112.0,  58.0, 102.0,  98.0, 110.0, 0.00),
        (-148.0, 102.0,  90.0,  84.0,  96.0, 0.00),
        (-176.0, 152.0,  82.0,  78.0,  86.0, 0.00),
        (-193.0, 200.0,  83.0,  84.0,  84.0, 0.04),
        (-202.0, 238.0,  93.0,  96.0,  86.0, 0.12),  # Plump rounded chin!
        (-206.0, 272.0, 103.0, 103.0,  94.0, 0.16),  # Chubby cheeks framing mouth!
        (-205.0, 308.0,  99.0,  97.0,  92.0, 0.09),  # Eye level
        (-200.0, 344.0,  88.0,  85.0,  85.0, 0.02),  # Forehead curve
        (-192.0, 378.0,  67.0,  64.0,  66.0, 0.00),  # Upper forehead dome
        (-186.0, 402.0,  26.0,  25.0,  26.0, 0.00),  # Crown cap
    ]
    nh_rows = []
    n_head = 20
    for yc, zc, rx, ryf, ryb, puff in neck_head_specs:
        row = []
        for a in angles(n_head):
            ca, sa = cos(a), sin(a)
            ry = ryf if sa < 0.0 else ryb
            cheek = 1.0 + puff * (ca * ca) * max(0.0, -sa)
            x = rx * ca * cheek
            y = yc + ry * sa * (1.0 + 0.04 * puff * max(0.0, -sa))
            z = zc
            col = opal_color(x, y, z)
            if sa < -0.25 and z > 180.0:
                col = tint(col, BODY_CREAM, 0.68)
            row.append(g.point((x, y, z), col, "Root"))
        nh_rows.append(row)
    g.loft(nh_rows)

    # --- C. Expressive Cartoon Face Nestled Smoothly into Cheek Contour ---
    for s, _ in SIDES:
        # Seated cleanly into the rounded cheek so side profile (View 3) is sleek & adorable!
        eye_c = V((s * 43.0, -274.0, 311.0))
        look = V((s * 0.28, -0.955, 0.04)).normalized()
        add_goofy_eye(
            g,
            eye_c,
            r=24.5,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look,
            side_sign=s,
            iris_scale=0.61,
            dark_pupil=0.22,
            sclera_col="fffcf8",
            sclera_n=16,
            sclera_m=10,
        )
        # Delicate curved upper lash accent hugging upper sclera rim
        lash_pts = [
            (s * 26.0, -291.0, 326.0),
            (s * 44.0, -293.0, 336.0),
            (s * 61.0, -282.0, 325.0),
        ]
        g.tube(lash_pts, [1.7, 2.4, 1.7], LASH_COL, "Root", n=5, steps=2)

        # Soft rosy blush oval seated snugly on puffy cheek below-outside eye
        g.egg(
            (s * 70.0, -277.0, 274.0),
            (22.5, 9.5, 13.5),
            CHEEK_PINK,
            "Root",
            9,
            6,
            rot=rotation(z=s * 30),
        )

    # Happy open smile tucked neatly into the fuller lower-cheek curve (zero side snout poke!)
    g.tube(
        [
            (-35.0, -290.0, 273.0),
            (-17.0, -301.0, 266.5),
            (0.0, -304.0, 265.0),
            (17.0, -301.0, 266.5),
            (35.0, -290.0, 273.0),
        ],
        [3.6, 5.4, 5.8, 5.4, 3.6],
        BODY_CREAM,
        "Root",
        n=6,
        steps=2,
    )
    g.egg((0.0, -291.5, 254.0), (28.0, 11.5, 18.0), MOUTH_DARK, "Root", 12, 7)
    g.egg(
        (0.0, -295.0, 246.5),
        (18.0, 8.5, 9.5),
        lambda q: tint(TONGUE_COL, TONGUE_HI, smooth(q.z * 0.7 + 0.3)),
        "Root",
        9,
        6,
    )
    g.tube(
        [
            (-33.0, -290.0, 269.0),
            (-17.0, -301.5, 262.5),
            (0.0, -304.5, 261.0),
            (17.0, -301.5, 262.5),
            (33.0, -290.0, 269.0),
        ],
        [1.9, 2.2, 2.2, 2.2, 1.9],
        EYE_RIM,
        "Root",
        n=5,
        steps=2,
    )

    # --- D. Candy-Cane Diagonal Striped Eye Stalks + Stalk-Tip Eyes ---
    for s, _ in SIDES:
        stalk_path = [
            (s * 36.0, -195.0, 384.0),
            (s * 49.0, -206.0, 429.0),
            (s * 68.0, -218.0, 476.0),
            (s * 86.0, -228.0, 516.0),
        ]
        add_helical_striped_tube(
            g,
            stalk_path,
            [12.0, 10.6, 9.6, 9.0],
            stripe_period=25.0,
            v_band=0.91,
            cycles_per_u=8.0,
            twist_turns=1.0,
            col=WHITE,
            n=9,
            steps=2,
        )
        tip = V((s * 90.0, -231.0, 524.0))
        tip_look = V((s * 0.24, -0.96, 0.08)).normalized()
        add_goofy_eye(
            g,
            tip,
            r=17.0,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=tip_look,
            side_sign=s,
            iris_scale=0.52,
            dark_pupil=0.22,
            sclera_col="fffaf2",
            sclera_n=12,
            sclera_m=8,
        )

    # --- E. Pastel Sprinkles Hugging Neck Flanks, Body Sides & Tail ---
    body_sprinkles = [
        (-86.0, -142.0, 145.0, (5.0, 11.0, 13.0)),
        (86.0, -138.0, 148.0, (-5.0, 11.0, 13.0)),
        (-96.0, -96.0, 102.0, (8.0, 14.0, 8.0)),
        (96.0, -92.0, 104.0, (-8.0, 14.0, 8.0)),
        (-114.0, -34.0, 62.0, (10.0, 14.0, 5.0)),
        (114.0, -28.0, 64.0, (-10.0, 14.0, 5.0)),
        (-126.0, 42.0, 42.0, (10.0, 14.0, 3.0)),
        (126.0, 46.0, 42.0, (-10.0, 14.0, 3.0)),
        (-104.0, 178.0, 34.0, (12.0, 12.0, 3.0)),
        (104.0, 184.0, 34.0, (-12.0, 12.0, 3.0)),
        (-54.0, 276.0, 26.0, (14.0, 8.0, 2.0)),
        (58.0, 286.0, 26.0, (-12.0, 10.0, 2.0)),
        (14.0, 326.0, 24.0, (14.0, 5.0, 2.0)),
        (-22.0, 310.0, 25.0, (10.0, -10.0, 2.0)),
    ]
    for idx, (x, y, z, dv) in enumerate(body_sprinkles):
        add_sprinkle_pill(g, (x, y, z), dv, SPRINKLES[idx % len(SPRINKLES)], r=4.6, n=5)


# ── 2. Waffle-Cone Shell, Smooth Banded Swirls, Unified Frosting Cap & Cherries ─
def build_waffle_shell(g):
    """Golden waffle shell, tucked collar, smooth banded swirls, unified scalloped frosting & cherries."""
    # --- A. Main Golden Waffle Shell with Crisp 1:1 Waffle Grid UV ---
    n_lon = 20
    n_lat = 10
    rows = []
    for j in range(n_lat + 1):
        lat = -pi * 0.48 + (pi * 0.96) * (j / float(n_lat))
        clat, slat = cos(lat), sin(lat)
        row = []
        for k in range(n_lon + 1):
            frac = k / float(n_lon)
            lon = tau * frac
            qx = cos(lon) * clat
            qy = sin(lon) * clat
            qz = slat
            p = SHELL_CENTER + V((qx * SHELL_R.x, qy * SHELL_R.y, qz * SHELL_R.z))
            col = tint(WAFFLE_DARK, WAFFLE_HI, smooth(qz * 0.55 + 0.45))
            u = 0.5 + WAFFLE_U_HALF * (2.0 * frac - 1.0) * 0.96
            v = 0.32 + WAFFLE_V_HALF * (slat * 0.90)
            row.append(g.point(p, col, "Root", (u, v)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)

    # --- B. Snug Diagonal Rolled Waffle Lip Hugging Front-Lower Shell Opening ---
    # Tucked flush into shell contour so zero handles protrude in Front view!
    for s in (-1, 1):
        rim_pts = []
        for i in range(10):
            t = i / 9.0
            ny = -0.94 + 0.96 * t
            nz = 0.24 - 1.02 * (t ** 0.95)
            nx_sq = max(0.04, 1.0 - ny * ny - nz * nz)
            nx = s * sqrt(nx_sq)
            # Inset smoothly so it hugs the shell skin cleanly from Front AND Side views
            inset = -11.0 * (1.0 - 0.55 * t)
            p = SHELL_CENTER + V((nx * (SHELL_R.x + inset), ny * (SHELL_R.y + inset), nz * (SHELL_R.z + inset)))
            rim_pts.append(p)
        g.tube(
            rim_pts,
            [9.5, 12.5, 14.0, 14.5, 14.0, 13.5, 12.5, 11.5, 10.0, 7.5],
            lambda t, a: tint(WAFFLE_DARK, WAFFLE_HI, 0.38 + 0.45 * sin(a)),
            "Root",
            n=7,
            steps=1,
        )

    # --- C. Smooth Tightly-Packed Glossy Banded Swirl Coils on BOTH Flanks ---
    swirl_bands = [
        (SWIRL_PINK, SWIRL_PINK_DK),
        (SWIRL_CREAM, SWIRL_CREAM_DK),
        (SWIRL_GOLD, SWIRL_GOLD_DK),
    ]
    n_bands = 9
    segs_per_band = 4  # 36 smooth ring stations over 2.15 turns -> buttery circular swirl!

    for s in (-1, 1):
        swirl_cy = 118.0
        swirl_cz = 212.0
        # Recessed solid cream-caramel backing disc behind spiral so zero brown gap peeks between turns!
        g.disc(
            (s * 144.0, swirl_cy, swirl_cz),
            122.0,
            122.0,
            14.0,
            SWIRL_CREAM_DK,
            "Root",
            rot=rotation(y=90),
            n=18,
        )
        # Wider toasted-waffle framing rim cradling the entire outer spiral neatly!
        g.ring(
            (s * 136.0, swirl_cy, swirl_cz),
            134.0,
            21.0,
            lambda q: tint(WAFFLE_DARK, WAFFLE_MID, 0.48 + 0.42 * q.z),
            "Root",
            rot=rotation(y=90),
            n=22,
            m=6,
        )

        ring_defs = []
        for b in range(n_bands):
            t0 = b / float(n_bands)
            t1 = (b + 1) / float(n_bands)
            for j in range(segs_per_band + 1):
                tt = t0 + (t1 - t0) * (j / float(segs_per_band))
                ring_defs.append((tt, b % len(swirl_bands)))

        pts_3d = []
        rads_3d = []
        b_idxs = []
        for tt, b_idx in ring_defs:
            ang = tt * tau * 2.12 + 0.35
            # Tightly packed spiral radius so outer edge stays cleanly inside the 134mm framing rim!
            rad = 104.0 * (1.0 - 0.88 * tt)
            y = swirl_cy + rad * cos(ang)
            z = swirl_cz + rad * sin(ang)
            # Gentle rounded dome profile hugging the shell flank smoothly (great in View 5 too!)
            x = s * (146.0 + 26.0 * (tt ** 0.72))
            pts_3d.append(V((x, y, z)))
            # Plump tube radius so adjacent turns kiss smoothly with zero open hole!
            tube_r = 35.0 * (1.0 - 0.58 * tt) + 9.5
            rads_3d.append(tube_r)
            b_idxs.append(b_idx)

        rows_swirl = []
        axis = None
        for i, p in enumerate(pts_3d):
            prev = pts_3d[max(0, i - 1)]
            nxt = pts_3d[min(len(pts_3d) - 1, i + 1)]
            tang = (nxt - prev).normalized()
            if tang.length < 1e-4:
                tang = Y
            if axis is None:
                axis = X * s
                axis = (axis - tang * axis.dot(tang)).normalized()
            else:
                axis = (axis - tang * axis.dot(tang)).normalized()
            other = tang.cross(axis)
            tr = rads_3d[i]
            c_main, c_dk = swirl_bands[b_idxs[i]]
            row = []
            for a in angles(8):
                u_x, u_y = cos(a), sin(a)
                pos = p + (tr * 0.76 * u_x) * axis + (tr * 1.04 * u_y) * other
                shade = smooth(0.45 - 0.55 * u_x)
                col = tint(c_main, c_dk, shade * 0.48)
                row.append(g.point(pos, col, "Root"))
            rows_swirl.append(row)
        g.loft(rows_swirl)

        # Glossy center swirl cap button
        g.egg((s * 175.0, swirl_cy, swirl_cz), (14.0, 19.0, 19.0), SWIRL_PINK, "Root", 10, 6)

    # --- D. Unified Sculpted Creamy-White Melted Frosting Blanket (ZERO tube seams!) ---
    # Smooth continuous loft from top dome over the shell shoulder down into plump rounded lobes!
    n_frost = 52
    f_angles = angles(n_frost)
    frost_cx, frost_cy, frost_cz = 0.0, 90.0, 368.0
    frost_rx, frost_ry, frost_rz = 185.0, 199.0, 66.0

    def drip_lobe(a):
        """Plump rounded melted-icing scallops around shell perimeter, lifted cleanly at front stairs."""
        ca, sa = cos(a), sin(a)
        stair_lift = 1.0 - 0.84 * (max(0.0, -sa) ** 4.0) * (max(0.0, 1.0 - abs(ca) * 2.2))
        # Rounded broad marshmallow scallops (smooth flat-bottomed lobes, zero sharp V-spikes!)
        base_sc = 0.5 + 0.5 * sin(a * 9.0 + 0.4)
        mod_amp = 0.72 + 0.28 * cos(a * 3.0 - 0.7)
        # Smoothstep-rounded lobe profile gives creamy bulbous rounded drip bottoms!
        rounded = smooth(base_sc) * mod_amp
        return clamp01(0.14 + 0.86 * rounded) * stair_lift

    # 8 latitudinal rings from upper deck -> rounded shoulder -> thick plump lower drip edge -> inner tuck
    blanket_specs = [
        # (r_scale, z_dome_frac, drop_weight, out_bulge, shade_t)
        (0.28, 0.96, 0.00,  0.0, 1.00),  # Top deck center
        (0.62, 0.78, 0.00,  0.0, 0.96),  # Upper deck mid
        (0.86, 0.50, 0.04,  2.0, 0.92),  # Outer deck shoulder
        (0.99, 0.16, 0.25,  6.0, 0.86),  # Flowing over waffle rim
        (1.03, -0.04, 0.72, 10.0, 0.78), # Plump mid-drip curtain
        (1.04, -0.10, 1.00, 12.0, 0.65), # Bulbous glossy rounded drip bottom!
        (0.96, -0.14, 0.96,  2.0, 0.30), # Soft rounded underside lip
        (0.86, -0.06, 0.62, -10.0, 0.15),# Tucked cleanly inside waffle shell!
    ]
    frost_rows = []
    for r_s, z_f, d_w, bulge, sh_t in blanket_specs:
        row = []
        for a in f_angles:
            ca, sa = cos(a), sin(a)
            lobe = drip_lobe(a)
            # Deeper drops bulge slightly fuller like thick melted marshmallow/icing!
            rr_x = frost_rx * r_s + bulge * (0.45 + 0.55 * lobe)
            rr_y = frost_ry * r_s + bulge * (0.45 + 0.55 * lobe)
            x = frost_cx + rr_x * ca
            y = frost_cy + rr_y * sa
            z = frost_cz + frost_rz * z_f - (84.0 * lobe + 14.0) * d_w
            col = tint(ICING_SHADE, ICING_TOP, sh_t)
            row.append(g.point((x, y, z), col, "Root"))
        frost_rows.append(row)
    g.loft(frost_rows)

    # Colorful sprinkles scattered cleanly proud on the outer frosting rim
    for i, a in enumerate(angles(14)):
        ca, sa = cos(a), sin(a)
        if sa < -0.78 and abs(ca) < 0.42:
            continue
        sx = 158.0 * ca
        sy = 90.0 + 168.0 * sa
        sz = frosting_surface_z(sx, sy) + 3.5
        dv = (12.0 * -sa, 12.0 * ca, 2.0)
        add_sprinkle_pill(g, (sx, sy, sz), dv, SPRINKLES[i % len(SPRINKLES)], r=4.4, n=5)

    # --- E. Glossy Red Cherries Proudly Seated on Outer Frosting Rim ---
    cherry_specs = [
        ( 138.0,  10.0, ( 22.0, -10.0, 52.0)),  # Front-left (+X, hero cherry beside front turret!)
        ( 148.0, 194.0, ( 26.0,  22.0, 50.0)),  # Rear-left (+X, hero cherry beside rear turret!)
        (-138.0,  10.0, (-22.0, -10.0, 52.0)),  # Front-right (-X)
        (-148.0, 194.0, (-26.0,  22.0, 50.0)),  # Rear-right (-X)
    ]
    for cx, cy, (stx, sty, stz) in cherry_specs:
        cz = frosting_surface_z(cx, cy) + 17.5
        g.egg(
            (cx, cy, cz),
            (25.5, 25.5, 23.5),
            lambda q: tint(CHERRY_DK, CHERRY_HI, smooth(q.z * 0.65 + 0.50)),
            "Root",
            10,
            7,
        )
        g.egg((cx + (7.5 if cx > 0 else -7.5), cy - 13.5, cz + 10.5), 6.0, "ffadb6", "Root", 6, 4)
        g.tube(
            [
                (cx, cy, cz + 19.0),
                (cx + stx * 0.35, cy + sty * 0.35, cz + stz * 0.68),
                (cx + stx, cy + sty, cz + stz),
            ],
            [3.2, 2.5, 2.1],
            STEM_COL,
            "Root",
            n=5,
            steps=2,
        )

    # --- F. Biscuit Staircase Climbing Front of Shell Clearly to Castle Door ---
    for k in range(6):
        sy = -128.0 + k * 15.8
        sz = 296.0 + k * 23.5
        sw = 82.0 - k * 2.5
        add_prism_box(
            g,
            (0.0, sy, sz),
            (sw, 32.0, 18.0),
            lambda q: tint(WAFFLE_DARK, WAFFLE_HI, smooth(q.z / 18.0 + 0.55)),
        )
        add_prism_box(g, (0.0, sy - 15.5, sz + 6.0), (sw + 3.0, 4.5, 5.0), WAFFLE_HI)


# ── 3. Mini Gingerbread & Soft-Serve Ice-Cream Castle ────────────────────────
def build_candy_castle(g):
    """Gabled gingerbread keep, 4 waffle-cone corner turrets, curtain walls, 2 swirl towers & grand spire."""
    bz = CASTLE_BASE_Z

    # --- A. Central Gabled Gingerbread Keep ---
    keep_y = 38.0
    keep_w = 132.0
    keep_d = 144.0
    keep_h = 132.0
    wall_top = bz + keep_h
    ridge_z = wall_top + 96.0

    g.box(
        (0.0, keep_y, bz + keep_h * 0.5),
        (keep_w, keep_d, keep_h),
        6.0,
        GINGER_MID,
        "Root",
        uv=lambda q: pastry(q.x + q.y * 0.35, q.z, 26.0, holes=True),
    )

    hw = keep_w * 0.5
    hd = keep_d * 0.5
    gable_rows = []
    for gy in (keep_y - hd + 2.0, keep_y + hd - 2.0):
        row = [
            g.point((-hw, gy, wall_top - 4.0), GINGER_MID, "Root", pastry(-hw, 0.0, 26.0, True)),
            g.point(( hw, gy, wall_top - 4.0), GINGER_MID, "Root", pastry( hw, 0.0, 26.0, True)),
            g.point((  4.0, gy, ridge_z - 4.0), GINGER_HI, "Root", pastry(4.0, 90.0, 26.0, True)),
            g.point(( -4.0, gy, ridge_z - 4.0), GINGER_HI, "Root", pastry(-4.0, 90.0, 26.0, True)),
        ]
        gable_rows.append(row)
    g.loft(gable_rows)

    roof_len = 122.0
    roof_depth = keep_d + 16.0
    roof_slope_deg = 49.0
    for s in (-1, 1):
        rc = V((s * 42.0, keep_y - 2.0, wall_top + 48.0))
        rm = rotation(y=s * roof_slope_deg)
        add_prism_box(
            g,
            rc,
            (roof_len, roof_depth, 18.0),
            lambda q: tint(WAFFLE_DARK, WAFFLE_HI, 0.5 + 0.35 * (q.z / 18.0)),
            rot=rm,
            uv=lambda q: waffle_uv(q.x, q.y, span=125.0),
        )

    # White icing ridge + front gable eaves (rear roof meets central pink tower cleanly!)
    g.tube(
        [(0.0, keep_y - hd - 9.0, ridge_z + 10.0), (0.0, keep_y + hd - 14.0, ridge_z + 10.0)],
        [10.5, 10.5],
        ICING_TOP,
        "Root",
        n=7,
    )
    # Front gable icing eaves + scalloped icicle drips
    gy_front = keep_y - hd - 9.0
    for s in (-1, 1):
        eave_pts = [
            (0.0, gy_front, ridge_z + 9.0),
            (s * 44.0, gy_front, wall_top + 52.0),
            (s * 84.0, gy_front, wall_top + 4.0),
        ]
        g.tube(eave_pts, [10.0, 9.5, 10.5], ICING_TOP, "Root", n=6, steps=2)
        for frac in (0.30, 0.62, 0.90):
            ex = s * 84.0 * frac
            ez = (ridge_z + 6.0) * (1.0 - frac) + (wall_top + 2.0) * frac
            g.egg((ex, gy_front - 2.0, ez - 9.0), (6.5, 6.0, 10.0), ICING_TOP, "Root", 6, 4)

    # Rear lower roof eave segments (stop cleanly outside the central pink tower radius -> zero crossing in View 5!)
    gy_back = keep_y + hd + 4.0
    for s in (-1, 1):
        g.tube(
            [(s * 50.0, gy_back, wall_top + 44.0), (s * 84.0, gy_back, wall_top + 4.0)],
            [9.5, 10.0],
            ICING_TOP,
            "Root",
            n=6,
            steps=1,
        )

    # --- Front Facade Details (Y = -34.0) ---
    fy = keep_y - hd
    door_h = 84.0
    door_w = 46.0
    add_arched_window(
        g,
        (0.0, fy - 2.0, bz + door_h * 0.5 + 4.0),
        -Y,
        door_w,
        door_h,
        depth=12.0,
        col=DOOR_WOOD,
        sill_col=None,
    )
    for gx in (-11.0, 0.0, 11.0):
        add_prism_box(g, (gx, fy - 6.0, bz + 40.0), (2.2, 4.0, 68.0), DOOR_DARK)
    g.egg((13.0, fy - 9.5, bz + 42.0), 4.5, GOLD_METAL, "Root", 6, 4)

    arch_r = 28.0
    arch_z0 = bz + 64.0
    arch_pts = [(-arch_r, fy - 7.0, bz + 6.0), (-arch_r, fy - 7.0, arch_z0)]
    for i in range(1, 10):
        a = pi - pi * (i / 10.0)
        arch_pts.append((arch_r * cos(a), fy - 7.0, arch_z0 + arch_r * sin(a)))
    arch_pts += [(arch_r, fy - 7.0, arch_z0), (arch_r, fy - 7.0, bz + 6.0)]
    add_helical_striped_tube(
        g,
        arch_pts,
        6.8,
        stripe_period=18.0,
        v_band=0.91,
        cycles_per_u=8.0,
        twist_turns=1.0,
        col=WHITE,
        n=7,
        steps=1,
    )

    for s in (-1, 1):
        pc = V((s * 46.0, fy - 5.0, bz + 88.0))
        def pinwheel_col(q):
            ang = atan2(q.y, q.x)
            return "ef455c" if sin(ang * 4.0) > 0.0 else WHITE
        g.disc(pc, 11.5, 11.5, 7.0, pinwheel_col, "Root", rot=rotation(x=90), n=10)
        for k, dz in enumerate((62.0, 44.0, 26.0)):
            g.egg((s * 48.0, fy - 4.0, bz + dz), 4.6, SPRINKLES[(k + (0 if s > 0 else 2)) % len(SPRINKLES)], "Root", 6, 4)

    win_z = bz + 148.0
    add_arched_window(g, (0.0, fy - 2.0, win_z), -Y, 34.0, 42.0, depth=10.0, col=ICING_TOP, sill_col=ICING_TOP)
    for px, pz, pcol in [
        (-6.8, -7.5, GLASS_MINT),
        ( 6.8, -7.5, GLASS_YELLOW),
        (-6.8,  7.0, GLASS_BLUE),
        ( 6.8,  7.0, GLASS_PINK),
    ]:
        add_prism_box(g, (px, fy - 5.5, win_z + pz), (11.0, 5.0, 12.0), pcol)
    add_prism_box(g, (0.0, fy - 7.0, win_z), (3.4, 4.5, 34.0), ICING_TOP)
    add_prism_box(g, (0.0, fy - 7.0, win_z - 0.5), (28.0, 4.5, 3.4), ICING_TOP)

    for s in (-1, 1):
        add_arched_window(
            g,
            (s * (hw + 1.0), keep_y - 26.0, bz + 76.0),
            X * s,
            18.0,
            26.0,
            depth=8.0,
            col=GLASS_BLUE,
            sill_col=ICING_TOP,
        )

    # --- B. 4 Corner Waffle-Cone Turrets + Crenellated Curtain Walls ---
    turret_specs = [
        (-102.0,  20.0, bz - 10.0, 118.0, 92.0, 29.0, V((-0.55, -0.84, 0.0))),
        ( 102.0,  20.0, bz - 10.0, 118.0, 92.0, 29.0, V(( 0.55, -0.84, 0.0))),
        (-116.0, 162.0, bz - 18.0, 116.0, 88.0, 27.0, V((-0.75,  0.66, 0.0))),
        ( 116.0, 162.0, bz - 18.0, 116.0, 88.0, 27.0, V(( 0.75,  0.66, 0.0))),
    ]
    for tx, ty, zb, sh, ch, tr, wdir in turret_specs:
        rows_t = []
        for frac_z, rad in [(0.0, tr * 1.04), (0.85, tr * 0.96), (1.0, tr * 1.06)]:
            zz = zb + sh * frac_z
            col = tint(GINGER_DK, GINGER_HI, 0.25 + 0.65 * frac_z)
            row = []
            for k in range(11):
                a = tau * k / 10.0
                row.append(
                    g.point(
                        (tx + rad * cos(a), ty + rad * sin(a), zz),
                        col,
                        "Root",
                        pastry(a * tr, zz, 24.0, holes=True),
                    )
                )
            rows_t.append(row)
        loft_open_uv(g, rows_t, cap_start=True, cap_end=True)

        wn = wdir.normalized()
        add_arched_window(
            g,
            V((tx, ty, zb + sh * 0.60)) + wn * (tr * 0.94),
            wn,
            15.0,
            24.0,
            depth=8.0,
            col=WINDOW_DARK,
            sill_col=ICING_TOP,
        )
        g.ring((tx, ty, zb + sh + 2.0), tr * 0.96, 8.5, ICING_TOP, "Root", n=12, m=5)
        add_waffle_cone_roof(g, (tx, ty, zb + sh + 4.0), ch, tr * 1.12, r_tip=3.2, n=11, segs=3)

    wall_h = 84.0
    for s in (-1, 1):
        wx = s * 108.0
        wy = 91.0
        wlen = 114.0
        add_prism_box(
            g,
            (wx, wy, bz - 6.0 + wall_h * 0.5),
            (22.0, wlen, wall_h),
            GINGER_MID,
            uv=lambda q: waffle_uv(q.y, q.z, span=95.0),
        )
        for my in (56.0, 91.0, 126.0):
            add_prism_box(g, (wx, my, bz + wall_h + 4.0), (26.0, 19.0, 18.0), GINGER_HI)
            add_prism_box(g, (wx, my, bz + wall_h + 14.0), (28.0, 21.0, 5.5), ICING_TOP)

    # Rear crenellated curtain wall
    add_prism_box(
        g,
        (0.0, 162.0, bz - 10.0 + wall_h * 0.5),
        (206.0, 24.0, wall_h),
        GINGER_MID,
        uv=lambda q: waffle_uv(q.x, q.z, span=120.0),
    )
    for mx in (-68.0, -24.0, 24.0, 68.0):
        add_prism_box(g, (mx, 162.0, bz + wall_h), (22.0, 28.0, 18.0), GINGER_HI)
        add_prism_box(g, (mx, 162.0, bz + wall_h + 10.0), (24.0, 30.0, 5.5), ICING_TOP)

    # --- C. Two Mid-Height Flanking Soft-Serve Swirl Towers ---
    lt_x, lt_y, lt_z = -84.0, 102.0, bz + 8.0
    lt_h = 204.0
    lt_r = 30.0
    rows_lt = []
    for frac_z, rad in [(0.0, lt_r * 1.05), (0.88, lt_r * 0.94), (1.0, lt_r * 1.02)]:
        zz = lt_z + lt_h * frac_z
        col = tint(GINGER_DK, GINGER_HI, 0.35 + 0.55 * frac_z)
        row = []
        for k in range(11):
            a = tau * k / 10.0
            row.append(
                g.point(
                    (lt_x + rad * cos(a), lt_y + rad * sin(a), zz),
                    col,
                    "Root",
                    pastry(a * lt_r, zz, 26.0, holes=True),
                )
            )
        rows_lt.append(row)
    loft_open_uv(g, rows_lt, cap_start=True, cap_end=True)
    add_arched_window(g, (lt_x - 8.0, lt_y - lt_r + 2.0, lt_z + lt_h * 0.72), V((-0.3, -0.95, 0.0)), 16.0, 26.0, 8.0)
    g.ring((lt_x, lt_y, lt_z + lt_h + 2.0), lt_r * 0.96, 8.0, ICING_TOP, "Root", n=12, m=5)
    add_soft_serve_spire(
        g,
        (lt_x, lt_y, lt_z + lt_h + 2.0),
        base_r=36.0,
        height=92.0,
        turns=2.1,
        n_steps=16,
        tube_n=6,
    )
    add_swallowtail_flag(
        g,
        (lt_x, lt_y, lt_z + lt_h + 90.0),
        pole_h=64.0,
        flag_len=46.0,
        flag_h=21.0,
        dir_xy=(0.45, 0.89),
        striped_pink=True,
    )

    rt_x, rt_y, rt_z = 86.0, 110.0, bz + 8.0
    rt_h = 216.0
    rt_r = 31.0
    add_helical_striped_tube(
        g,
        [(rt_x, rt_y, rt_z), (rt_x, rt_y, rt_z + rt_h)],
        [rt_r * 1.04, rt_r * 0.95],
        stripe_period=38.0,
        v_band=0.021,
        cycles_per_u=6.0,
        twist_turns=1.0,
        col=WHITE,
        n=10,
        steps=2,
    )
    add_arched_window(
        g,
        (rt_x + 12.0, rt_y - rt_r * 0.88, rt_z + rt_h * 0.72),
        V((0.40, -0.92, 0.0)),
        17.0,
        28.0,
        depth=9.0,
        col=WINDOW_DARK,
        sill_col=ICING_TOP,
    )
    g.ring((rt_x, rt_y, rt_z + rt_h + 2.0), rt_r * 0.98, 8.5, ICING_TOP, "Root", n=12, m=5)
    add_soft_serve_spire(
        g,
        (rt_x, rt_y, rt_z + rt_h + 2.0),
        base_r=38.0,
        height=98.0,
        turns=2.2,
        n_steps=16,
        tube_n=6,
    )
    add_swallowtail_flag(
        g,
        (rt_x, rt_y, rt_z + rt_h + 96.0),
        pole_h=66.0,
        flag_len=48.0,
        flag_h=22.0,
        dir_xy=(0.45, 0.89),
        striped_pink=False,
        solid_col=FLAG_YELLOW,
        solid_dk=FLAG_YELLOW_DK,
    )

    # --- D. Grand Central Pink Tower + Hero Dual-Ribbon Soft-Serve Spire + Main Flag ---
    ct_x, ct_y = 0.0, 86.0
    ct_z0 = bz + 102.0
    ct_z1 = bz + 266.0
    ct_r = 54.0
    g.tube(
        [(ct_x, ct_y, ct_z0), (ct_x, ct_y, ct_z1)],
        [ct_r * 1.03, ct_r * 0.95],
        lambda t, a: tint(PINK_TOWER_DK, PINK_TOWER, 0.45 + 0.45 * t),
        "Root",
        n=14,
        steps=1,
    )
    for w_ang in (-pi * 0.5, -pi * 0.16, -pi * 0.84, pi * 0.5):
        wn = V((cos(w_ang), sin(w_ang), 0.0))
        add_arched_window(
            g,
            V((ct_x, ct_y, ct_z1 - 40.0)) + wn * (ct_r * 0.95),
            wn,
            19.0,
            30.0,
            depth=9.0,
            col=WINDOW_DARK,
            sill_col=ICING_TOP,
        )

    # Thick Dripping White Icing Cornice Collar around Top of Central Pink Tower
    g.ring((ct_x, ct_y, ct_z1 + 4.0), ct_r * 0.98, 12.5, ICING_TOP, "Root", n=14, m=6)
    for i, a in enumerate(angles(8)):
        dx = ct_x + ct_r * 1.02 * cos(a)
        dy = ct_y + ct_r * 1.02 * sin(a)
        dlen = 16.0 + 12.0 * (i % 2)
        g.egg((dx, dy, ct_z1 - dlen * 0.45), (8.0, 8.0, dlen * 0.65), ICING_TOP, "Root", 6, 4)

    # Hero Dual-Ribbon Helical Soft-Serve Ice-Cream Spire + Colorful Sprinkles!
    spire_z = ct_z1 + 8.0
    spire_h = 152.0
    add_soft_serve_spire(
        g,
        (ct_x, ct_y, spire_z),
        base_r=66.0,
        height=spire_h,
        turns=2.55,
        n_steps=22,
        tube_n=7,
        sprinkle_count=10,
    )

    add_swallowtail_flag(
        g,
        (ct_x, ct_y, spire_z + spire_h - 4.0),
        pole_h=76.0,
        flag_len=68.0,
        flag_h=28.0,
        dir_xy=(0.45, 0.89),
        striped_pink=True,
    )


def main():
    g = SenShowcase("sen", triangle_budget=18000)
    build_snail_body(g)
    build_waffle_shell(g)
    build_candy_castle(g)
    g.export_showcase(target_height=900, ground=True)


if __name__ == "__main__":
    main()
