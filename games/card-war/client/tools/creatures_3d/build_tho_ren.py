"""Thợ Rèn Kẹo (tho_ren) — Showcase Static 3D Model v3 (1-star Common, M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/1star/M_size/tho_ren_x.png

v3 final polish over v2:
- Plumped & rounded the 3-layer sculpted beard sideburns and enlarged the 5 scalloped
  waves so the White -> Dark Chocolate -> White cake-frosting layers read crisply
- Replaced separate shoulder deltoid eggs with continuous spline-rooted shoulder-arms
  for a silky-smooth silhouette with zero extra outline crease in Side & Back views
- Shifted royal-icing head cookie trim forward into the temple contour (tucking cleanly
  into the sideburns with zero headphone-hook silhouette in Side/Back views)
- Painted soft cheek specular highlights directly in head vertex colors (zero outline dot)
  and smoothed back licorice shoulder-strap path cleanly over the shoulder crest

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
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
    Z,
    angles,
    clamp,
    rotation,
    smooth,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    add_twisted_rope,
    basis_from_forward,
)

# ── Palette closely matched to tho_ren_x.png ─────────────────────────────────
GINGER_HI = "dc8e45"       # lit warm baked gingerbread
GINGER_MID = "be6f32"      # core gingerbread cookie dough
GINGER_DK = "8f4b20"       # toasted crust & underside shade
GINGER_CREASE = "88461e"   # subtle forehead & smile-lid creases

ICING_HI = "fffbf2"        # bright royal icing / beard / cuffs
ICING_MID = "f2e6d0"       # warm cream icing midtone
ICING_SHADE = "d6c4a8"     # soft cream shadow

SLEEVE_HI = "f6ead0"       # rolled cream blacksmith shirt sleeve
SLEEVE_MID = "dfd0b2"
SLEEVE_DK = "b6a17e"

BEARD_CHOC_HI = "6e3b22"   # glossy dark-chocolate beard frosting layer
BEARD_CHOC_MID = "4f2715"
BEARD_CHOC_DK = "33160b"

WAFFLE_HI = "f4c478"       # warm golden baked waffle apron
WAFFLE_MID = "e0a455"
WAFFLE_DK = "b47632"
WAFFLE_RIM = "995d24"      # toasted waffle crust border

LICORICE_HI = "5e382a"     # dark licorice straps & belt
LICORICE_MID = "3e2219"
LICORICE_DK = "25120c"
RIVET_COL = "825e4c"
RIVET_HI = "c6a898"

CHOC_HEAD_HI = "865238"    # chocolate mallet head lit facet
CHOC_HEAD_MID = "603420"   # chocolate mallet head midtone
CHOC_HEAD_DK = "3a1c11"    # chocolate mallet head shadow

PRETZEL_HI = "d8863c"      # glossy baked pretzel handle
PRETZEL_MID = "b26122"
PRETZEL_DK = "7d3e14"
PRETZEL_CUT = "eed2a4"     # pale baked dough cut end

NOSE_HI = "f89f88"         # shiny rosy-coral gumdrop nose
NOSE_MID = "e26852"
NOSE_DK = "aa4030"
CHEEK_ROSY = "e67260"

EYE_SCLERA = "fffaf2"
EYE_IRIS = "4a2312"
EYE_RIM = "220e07"

MOUTH_IN = "4e1916"
TONGUE_COL = "e66c64"
TONGUE_HI = "fa9c94"

BLADE_CORE = "fffce2"      # incandescent white-yellow molten crystal core
BLADE_GOLD = "ffce36"      # molten golden-amber facets
BLADE_ORANGE = "ff7e1c"    # hot orange bevel edges
BLADE_TANG = "e84018"      # fiery red-orange tang inside tongs
SPARK_HI = "fff288"
SPARK_MID = "ff9824"


# ── Parametric Body, Apron & Head Geometry ───────────────────────────────────
HEAD_C = V((0.0, -4.0, 696.0))
HEAD_R = V((142.0, 120.0, 150.0))


def torso_profile(z):
    """Exact (rx, ry, y_center) of the stout broad-shouldered gingerbread torso (z in [150, 580])."""
    t = clamp((z - 150.0) / 430.0)
    # Broad sturdy barrel chest + wide rounded shoulders (z ~ 460..530) tapering smoothly into neck
    shoulder_boost = 16.0 * smooth(1.0 - ((t - 0.72) / 0.24) ** 2)
    rx = 142.0 + 36.0 * sin(pi * (t ** 0.78)) + shoulder_boost - 52.0 * smooth((t - 0.84) / 0.16)
    ry = 114.0 + 28.0 * sin(pi * (t ** 0.80)) - 38.0 * smooth((t - 0.84) / 0.16)
    yc = 8.0 - 10.0 * t
    return rx, ry, yc


def torso_surface(theta, z, push=0.0):
    """Point & outward unit normal on torso at azimuth theta (0 = front -Y, + = +X, pi = back +Y)."""
    rx, ry, yc = torso_profile(z)
    sx, cy = sin(theta), -cos(theta)
    p = V((rx * sx, yc + ry * cy, z))
    n = V((sx / rx, cy / ry, 0.0)).normalized()
    return p + n * push, n


def apron_profile(z):
    """Smooth draped waffle-apron (rx, ry, yc) hugging chest/waist and flaring gracefully over legs."""
    rx_t, ry_t, yc_t = torso_profile(max(160.0, z))
    skirt_t = smooth((310.0 - z) / 184.0)
    rx = max(rx_t + 8.0, 166.0 + 16.0 * skirt_t)
    ry = max(ry_t + 8.5, 136.0 + 14.0 * skirt_t)
    yc = yc_t - 2.0 * skirt_t
    return rx, ry, yc


def apron_surface(theta, z, push=0.0):
    """Point & outward normal on the front waffle apron at azimuth theta (0 = -Y) and height z."""
    rx, ry, yc = apron_profile(z)
    sx, cy = sin(theta), -cos(theta)
    p = V((rx * sx, yc + ry * cy, z))
    n = V((sx / rx, cy / ry, 0.0)).normalized()
    return p + n * push, n


def head_front(x, z, push=0.0):
    """Exact point & outward unit normal on the front (-Y) face of the gingerbread head."""
    nx = max(-0.94, min(0.94, (x - HEAD_C.x) / HEAD_R.x))
    nz = max(-0.94, min(0.94, (z - HEAD_C.z) / HEAD_R.z))
    rem = max(0.04, 1.0 - nx * nx - nz * nz)
    ny = -sqrt(rem)
    p = V((HEAD_C.x + nx * HEAD_R.x, HEAD_C.y + ny * HEAD_R.y, HEAD_C.z + nz * HEAD_R.z))
    n = V((nx / HEAD_R.x, ny / HEAD_R.y, nz / HEAD_R.z)).normalized()
    return p + n * push, n


def waffle_uv(arc_x, z, z_bot=126.0, cell_mm=46.0):
    """Seam-free diagonal diamond waffle UV mapping using exact mirror-symmetric V folding.
    Stays strictly inside the waffle band y in [0.195, 0.445] of pattern() with zero clamping!
    """
    u = 0.5 + arc_x / (16.0 * cell_mm)
    v_raw = (z - z_bot) / cell_mm
    phase = v_raw % 8.0
    v_fold = (-2.0 + phase) if phase <= 4.0 else (6.0 - phase)
    v = 0.32 + v_fold / 16.0
    return (u, v)


# ── Custom Showcase Builders ─────────────────────────────────────────────────
def add_gingerbread_foot(g, center_xy, yaw_deg):
    """Chunky, sturdy baked gingerbread foot grounded flat at Z=0 with plump rounded toe."""
    rot = rotation(z=yaw_deg)
    cx, cy = center_xy
    base = V((cx, cy, 0.0))

    sections = [
        (46.0, 32.0, 3.0, 56.0, GINGER_DK),
        (26.0, 48.0, 0.0, 74.0, GINGER_MID),
        (-4.0, 52.0, 0.0, 76.0, GINGER_HI),
        (-36.0, 54.0, 0.0, 70.0, GINGER_HI),
        (-62.0, 48.0, 2.0, 56.0, GINGER_HI),
        (-78.0, 32.0, 9.0, 38.0, GINGER_MID),
        (-86.0, 15.0, 17.0, 27.0, GINGER_MID),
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
            lz = zc + hz * (sa if sa >= 0 else -((-sa) ** 0.45))
            col = GINGER_DK if sa < -0.35 else tint(GINGER_DK, top_c, smooth(0.32 + 0.68 * max(0.0, sa)))
            row.append(g.point(base + rot @ V((lx, ly, lz)), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_body_and_legs(g):
    """Build sturdy grounded gingerbread feet, legs, wavy ankle cuffs, and stout barrel torso."""
    for s in (-1, 1):
        lx = s * 86.0
        add_gingerbread_foot(g, (lx, -4.0), yaw_deg=s * 14.0)

        leg_path = [
            (lx, 6.0, 52.0),
            (lx * 0.96, 8.0, 128.0),
            (lx * 0.86, 10.0, 215.0),
        ]
        g.tube(
            leg_path,
            [(48.0, 48.0), (54.0, 52.0), (62.0, 58.0)],
            lambda t, a: tint(GINGER_DK, GINGER_HI, smooth(0.38 + 0.44 * max(0.0, -sin(a)) + 0.16 * t)),
            "Root",
            n=12,
            steps=2,
        )

        # Wavy scalloped white royal-icing ankle cuff hugging the ankle
        cuff_pts = []
        n_c = 24
        for k in range(n_c):
            a = tau * k / n_c
            cuff_pts.append((lx + 53.0 * cos(a), 6.0 + 53.0 * sin(a), 84.0 + 9.0 * sin(a * 6.0)))
        g.tube(
            cuff_pts,
            8.8,
            lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.45 + 0.45 * sin(a))),
            "Root",
            n=6,
            normal=Z,
            loop=True,
        )

    # Stout broad-shouldered gingerbread blacksmith torso (z = 152..578)
    z_rings = [152.0, 188.0, 240.0, 300.0, 368.0, 434.0, 492.0, 536.0, 564.0, 578.0]
    n_t = 22
    rows = []
    for zi, z in enumerate(z_rings):
        rx, ry, yc = torso_profile(z)
        if zi == 0:
            rx *= 0.80
            ry *= 0.78
        elif zi == len(z_rings) - 1:
            rx *= 0.60
            ry *= 0.60
        row = []
        for a in angles(n_t):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.34 + 0.42 * (-sa) + 0.24 * ((z - 152.0) / 426.0))
            col = tint(GINGER_DK, GINGER_HI, 0.26 + 0.74 * lit)
            row.append(g.point((rx * ca, yc + ry * sa, z), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_waffle_apron_and_belt(g):
    """Build thick curved golden waffle blacksmith apron with crisp seam-free diagonal
    diamond grid (46mm cells), toasted rim, flush twisted dark-licorice shoulder straps, and belt."""
    cell_mm = 46.0
    z_bot = 126.0
    # Integer multiples of 46mm: 126, 172, 218, 264, 310 (bounce!), 356, 402, 448, 494 (bounce!) + 514
    z_levels = [z_bot + k * cell_mm for k in range(9)] + [514.0]

    def half_angle(z):
        if z >= 325.0:
            t = clamp((z - 325.0) / 189.0)
            return radians(64.0 - 20.0 * smooth(t ** 0.85))
        else:
            t = clamp((325.0 - z) / 199.0)
            return radians(64.0 + 7.5 * smooth(t))

    n_u = 12
    thick = 9.5
    front_grid = []
    back_grid = []

    for z in z_levels:
        ha = half_angle(z)
        rx_a, ry_a, _ = apron_profile(z)
        r_arc = 0.5 * (rx_a + ry_a)
        frow, brow = [], []
        for iu in range(n_u + 1):
            u = (iu / n_u) * 2.0 - 1.0
            th = u * ha
            p_base, n = apron_surface(th, z, push=2.0)
            arc_x = th * r_arc
            uv_f = waffle_uv(arc_x, z, z_bot=z_bot, cell_mm=cell_mm)
            lit = smooth(0.40 + 0.36 * cos(th) + 0.24 * ((z - z_bot) / 388.0))
            col_f = tint(WAFFLE_DK, WAFFLE_HI, 0.34 + 0.66 * lit)
            belt_ao = smooth(1.0 - abs(z - 314.0) / 24.0)
            col_f = tint(col_f, WAFFLE_RIM, 0.24 * belt_ao)

            frow.append(g.point(p_base + n * (thick * 0.55), col_f, "Root", uv_f))
            brow.append(g.point(p_base - n * (thick * 0.45), WAFFLE_DK, "Root"))
        front_grid.append(frow)
        back_grid.append(brow)

    nr = len(z_levels) - 1
    for ir in range(nr):
        for iu in range(n_u):
            g.faces.append((front_grid[ir][iu], front_grid[ir][iu + 1], front_grid[ir + 1][iu + 1], front_grid[ir + 1][iu]))
            g.faces.append((back_grid[ir][iu + 1], back_grid[ir][iu], back_grid[ir + 1][iu], back_grid[ir + 1][iu + 1]))
    for iu in range(n_u):
        g.faces.append((front_grid[0][iu + 1], front_grid[0][iu], back_grid[0][iu], back_grid[0][iu + 1]))
        g.faces.append((front_grid[nr][iu], front_grid[nr][iu + 1], back_grid[nr][iu + 1], back_grid[nr][iu]))
    for ir in range(nr):
        g.faces.append((front_grid[ir][0], front_grid[ir + 1][0], back_grid[ir + 1][0], back_grid[ir][0]))
        g.faces.append((front_grid[ir + 1][n_u], front_grid[ir][n_u], back_grid[ir][n_u], back_grid[ir + 1][n_u]))

    # Toasted waffle border piping around apron perimeter
    top_rim = [apron_surface(((k / 8.0) * 2.0 - 1.0) * half_angle(514.0), 514.0, push=7.0)[0] for k in range(9)]
    bot_rim = [apron_surface(((k / 10.0) * 2.0 - 1.0) * half_angle(z_bot), z_bot, push=7.2)[0] for k in range(11)]
    g.tube(top_rim, 6.2, WAFFLE_RIM, "Root", n=6)
    g.tube(bot_rim, 6.8, WAFFLE_RIM, "Root", n=6)
    for s in (-1, 1):
        side_rim = [apron_surface(s * half_angle(z), z, push=6.8)[0] for z in z_levels]
        g.tube(side_rim, 6.2, WAFFLE_RIM, "Root", n=6)

    # Dark twisted licorice shoulder straps hugging exact torso surface over shoulders & back (zero kink/gap!)
    for s in (-1, 1):
        p_bib_lo, _ = apron_surface(s * radians(35.0), 486.0, push=9.5)
        p_bib_hi, _ = apron_surface(s * radians(38.0), 518.0, push=8.0)
        p_chest, _ = torso_surface(s * radians(44.0), 542.0, push=5.5)
        p_sh_f = V((s * 96.0, -34.0, 562.0))
        p_sh_t = V((s * 92.0, 14.0, 564.0))
        p_bk_u0, _ = torso_surface(s * radians(144.0), 548.0, push=4.2)
        p_bk_u1, _ = torso_surface(s * radians(146.0), 506.0, push=4.2)
        p_bk_u2, _ = torso_surface(s * radians(149.0), 450.0, push=4.4)
        p_bk_m, _ = torso_surface(s * radians(153.0), 385.0, push=4.6)
        p_bk_lo, _ = torso_surface(s * radians(158.0), 316.0, push=5.0)
        strap_pts = [p_bib_lo, p_bib_hi, p_chest, p_sh_f, p_sh_t, p_bk_u0, p_bk_u1, p_bk_u2, p_bk_m, p_bk_lo]
        g.tube(
            strap_pts,
            [(13.0, 6.0)] * len(strap_pts),
            lambda t, a: tint(LICORICE_DK, LICORICE_HI, smooth(0.35 + 0.50 * max(0.0, sin(a)))),
            "Root",
            n=6,
            steps=1,
        )
        # Signature diagonal licorice twist ridges visible on the front bib straps!
        add_twisted_rope(
            g,
            strap_pts[:4],
            [11.0, 11.0, 10.5, 10.0],
            [LICORICE_MID, LICORICE_HI],
            turns=2.6,
            steps=2,
            n=5,
            shade_col=LICORICE_DK,
        )

        # Crisp riveted clasp tab & metallic-cocoa rivet at top corners of waffle bib
        p_riv, n_riv = apron_surface(s * radians(35.0), 492.0, push=12.0)
        mat_r, rv, uv, fv = basis_from_forward(n_riv)
        g.box(p_riv - fv * 1.5, (28.0, 32.0, 8.0), 3.0, LICORICE_MID, "Root", rot=mat_r)
        g.egg(p_riv + fv * 3.0, (7.0, 7.0, 5.0), RIVET_COL, "Root", 8, 5, rot=mat_r)
        g.egg(p_riv + fv * 6.5 - rv * 1.8 + uv * 1.8, 2.3, RIVET_HI, "Root", 5, 4)

    # Snug dark licorice waist belt wrapping continuously around front apron & back torso
    belt_pts = []
    n_b = 28
    for k in range(n_b):
        th = -pi + tau * k / n_b
        z_b = 314.0 - 8.0 * cos(th) - 6.0 * sin(th)
        if abs(th) <= radians(68.0):
            p, _ = apron_surface(th, z_b, push=10.5)
        else:
            blend = smooth((abs(th) - radians(68.0)) / radians(26.0))
            p_a, _ = apron_surface(th, z_b, push=10.5)
            p_t, _ = torso_surface(th, z_b, push=6.5)
            p = p_a.lerp(p_t, blend)
        belt_pts.append(p)
    g.tube(
        belt_pts,
        (11.0, 12.5),
        lambda t, a: tint(LICORICE_DK, LICORICE_HI, smooth(0.35 + 0.50 * max(0.0, cos(a)))),
        "Root",
        n=7,
        normal=Z,
        loop=True,
    )

    # Clean back belt buckle at +Y
    p_bk, n_bk = torso_surface(pi, 322.0, push=11.0)
    mat_bk, _, _, fv_bk = basis_from_forward(n_bk)
    g.box(p_bk, (40.0, 32.0, 11.0), 3.5, LICORICE_HI, "Root", rot=mat_bk)
    g.box(p_bk + fv_bk * 2.2, (22.0, 17.0, 9.5), 2.2, RIVET_COL, "Root", rot=mat_bk)


def add_sculpted_beard(g):
    """Unified, seamless, plush 3-layer cake-frosting beard (ZERO detached pill gaps!):
    1. One continuous sculpted white royal-icing beard cushion with soft combed frosting flutes,
       plump rounded sideburns, and a cleanly carved smile pocket beneath the mustache.
    2. One continuous bold wavy dark-chocolate fudge frosting ribbon hugging the scalloped rim.
    3. One continuous outer cream-white scalloped icing trim peeking clearly beneath the chocolate.
    """
    def beard_edge_pt(u, z_off=0.0, out_off=0.0, wave_amp=13.5):
        """Parametric scalloped lower-outer rim of beard for u in [-1, 1]."""
        ang = u * radians(76.0)
        ca, sa = cos(ang), sin(ang)
        # 5 lush, generous scalloped frosting lobes (center chin peak + 2 pairs flanking!)
        scallop = cos(u * pi * 4.0)
        rx = 152.0 + 6.0 * ca
        ry = 130.0 + 22.0 * (ca ** 1.5)
        x = rx * sa
        y = HEAD_C.y - ry * ca
        # Plump rounded shield curve dipping to z=540 at chin, smoothly rounding up into sideburns z=664
        z_base = 544.0 + 122.0 * (1.0 - ca ** 1.08) - wave_amp * scallop * (0.40 + 0.60 * ca)
        out_n = V((sa, -ca, -0.14 * ca)).normalized()
        return V((x, y, z_base + z_off)) + out_n * out_off, out_n

    def beard_top_pt(u):
        """Upper cheek/mouth-pocket border of beard for u in [-1, 1] with rounded sideburn tuck."""
        ang = u * radians(76.0)
        ca, sa = cos(ang), sin(ang)
        mouth_dip = 32.0 * smooth(1.0 - (abs(u) / 0.34) ** 2)
        # Gently round down at the extreme sideburn tips so there are no sharp pointy cheek spikes!
        side_round = 14.0 * smooth((abs(u) - 0.72) / 0.28)
        x = 134.0 * sa
        y = HEAD_C.y - (112.0 + 10.0 * ca) * ca
        z = 656.0 + 48.0 * (1.0 - ca) - mouth_dip - side_round
        return V((x, y, z))

    # 1. Unified closed plush white icing beard cushion
    nu = 28
    nv = 6
    front_grid = []
    back_grid = []

    for iv in range(nv + 1):
        v = iv / nv
        bulge = sin(pi * (v ** 0.84))
        frow, brow = [], []
        for iu in range(nu + 1):
            u = (iu / nu) * 2.0 - 1.0
            p_top = beard_top_pt(u)
            p_bot, out_n = beard_edge_pt(u, z_off=10.0, out_off=0.0, wave_amp=12.0)
            p_mid = p_top.lerp(p_bot, v)

            # Soft combed frosting flutes running vertically down the white beard
            flute = 4.6 * cos(u * pi * 8.0) * sin(pi * v) * cos(u * radians(70.0))
            side_taper = 0.52 + 0.48 * cos(u * radians(74.0))
            front_push = (26.0 * bulge + flute) * side_taper + 6.5 * (1.0 - abs(v - 0.5) * 1.35)
            back_push = -14.0 * bulge * side_taper

            pf = p_mid + out_n * front_push
            pb = p_mid + out_n * back_push

            shade = 0.44 + 0.36 * cos(u * radians(68.0)) + 0.16 * (1.0 - v) + 0.08 * cos(u * pi * 8.0)
            col_f = tint(ICING_MID, ICING_HI, smooth(shade))
            col_b = tint(ICING_SHADE, ICING_MID, 0.5)
            frow.append(g.point(pf, col_f, "Root"))
            brow.append(g.point(pb, col_b, "Root"))
        front_grid.append(frow)
        back_grid.append(brow)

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

    # 2. Continuous wavy glossy DARK CHOCOLATE fudge ribbon + 3. Prominent CREAM-WHITE scalloped bottom trim!
    n_pipe = 35
    choc_pts, choc_rads = [], []
    rim_pts, rim_rads = [], []
    for k in range(n_pipe):
        u = (k / (n_pipe - 1)) * 2.0 - 1.0
        cw = cos(u * radians(76.0))
        end_fade = 0.42 + 0.58 * smooth(1.0 - abs(u))

        pc, _ = beard_edge_pt(u, z_off=-5.0, out_off=4.5, wave_amp=14.0)
        choc_pts.append(pc)
        r_c = (10.5 + 8.0 * cw) * end_fade
        choc_rads.append((r_c * 1.05, r_c * 0.92))

        pr, _ = beard_edge_pt(u, z_off=-24.0, out_off=2.0, wave_amp=14.5)
        rim_pts.append(pr)
        r_w = (10.2 + 8.2 * cw) * end_fade
        rim_rads.append((r_w * 1.04, r_w * 0.92))

    g.tube(
        choc_pts,
        choc_rads,
        lambda t, a: tint(BEARD_CHOC_DK, BEARD_CHOC_HI, smooth(0.36 + 0.52 * max(0.0, sin(a)))),
        "Root",
        n=8,
    )
    g.tube(
        rim_pts,
        rim_rads,
        lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.42 + 0.52 * max(0.0, sin(a)))),
        "Root",
        n=7,
    )


def add_head_and_beard(g):
    """Build plump baked gingerbread head, flush royal-icing cookie rim & curl, expressive eyes,
    brows, rosy cheeks, glossy red nose, clear laughing smile, handlebar mustache, and 3-layer beard."""
    # 1. Plump round-oval baked gingerbread head with painterly rosy blush & soft highlight
    def head_col(q):
        edge = 1.0 - smooth(max(0.0, -q.y) * 1.15)
        col = tint(GINGER_HI, GINGER_DK, 0.16 + 0.62 * edge)
        col = tint(col, GINGER_HI, 0.22 * smooth(q.z * 0.85 + 0.25))
        front_w = smooth((-q.y - 0.35) / 0.45)
        cheek = smooth(1.0 - ((abs(q.x) - 0.50) / 0.25) ** 2 - ((q.z + 0.04) / 0.22) ** 2) * front_w
        col = tint(col, CHEEK_ROSY, 0.68 * cheek)
        # Painterly soft peach highlight right inside each rosy cheek (zero separate dot outline!)
        chk_hi = smooth(1.0 - ((abs(q.x) - 0.53) / 0.11) ** 2 - ((q.z + 0.01) / 0.09) ** 2) * front_w
        col = tint(col, "ffc2b2", 0.48 * chk_hi)
        return col

    g.egg(HEAD_C, tuple(HEAD_R), head_col, "Root", n=28, m=18)

    # 2. Delicate flush white royal-icing cookie edge trim hugging the forward crown & temples
    #    (tucks smoothly into the sideburns — clean silhouette in Side & Back views!)
    rim_pts = []
    rim_rads = []
    n_rim = 21
    for k in range(n_rim):
        t = k / (n_rim - 1)
        a = -radians(66.0) + radians(132.0) * t
        ny = -0.30
        rem = sqrt(max(0.05, 1.0 - ny * ny))
        nx = sin(a) * rem
        nz = cos(a) * rem
        p = V((
            HEAD_C.x + nx * HEAD_R.x,
            HEAD_C.y + ny * HEAD_R.y,
            HEAD_C.z + nz * HEAD_R.z,
        ))
        out_n = V((nx / HEAD_R.x, ny / HEAD_R.y, nz / HEAD_R.z)).normalized()
        rim_pts.append(p + out_n * 1.4)
        taper = smooth(min(t, 1.0 - t) / 0.18)
        rim_rads.append(2.8 + 3.4 * taper)
    g.tube(
        rim_pts,
        rim_rads,
        lambda t, a: tint(ICING_MID, ICING_HI, smooth(0.45 + 0.48 * sin(a))),
        "Root",
        n=6,
    )

    # 3. Cute sculpted curly white icing hair tuft on top-center forehead
    curl_specs = [
        (-34.0, 818.0, 3.8, 6.2),
        (-19.0, 830.0, 5.2, 10.8),
        (-3.0,  820.0, 5.6, 12.2),
        (15.0,  832.0, 5.6, 11.5),
        (31.0,  821.0, 4.2, 7.6),
    ]
    g.tube(
        [head_front(x, z, push=p)[0] for x, z, p, _ in curl_specs],
        [r for _, _, _, r in curl_specs],
        lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.45 + 0.50 * sin(a))),
        "Root",
        n=7,
        steps=2,
    )

    # Two subtle warm toasted forehead expression creases above the eyebrows
    for fz, span in [(792.0, 46.0), (779.0, 34.0)]:
        wpts = [head_front(((k / 4.0) * 2.0 - 1.0) * span, fz - 4.5 * (((k / 4.0) * 2.0 - 1.0) ** 2), push=1.2)[0] for k in range(5)]
        g.tube(wpts, [1.1, 1.7, 1.8, 1.7, 1.1], GINGER_CREASE, "Root", n=4)

    # 4. Warm joyful eyes (add_goofy_eye with clear white sclera + espresso iris), brows & cheeks
    for s, _suffix in SIDES:
        eye_p, _ = head_front(s * 44.0, 720.0, push=-8.2)
        look_dir = V((s * 0.12, -0.99, 0.03)).normalized()
        add_goofy_eye(
            g,
            eye_p,
            r=18.8,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.62,
            dark_pupil=0.35,
            sclera_col=EYE_SCLERA,
            sclera_n=18,
            sclera_m=10,
        )
        # Subtle warm eyelid arch & joyful smile-cheek crease
        up_lid = [head_front(s * 44.0 + u * 16.0, 735.0 - 4.0 * (u * u), push=2.5)[0] for u in (-1.0, 0.0, 1.0)]
        g.tube(up_lid, [1.4, 2.2, 1.4], GINGER_CREASE, "Root", n=4, steps=2)
        lo_lid = [head_front(s * 44.0 + u * 16.0, 700.0 + 3.2 * (1.0 - u * u), push=2.0)[0] for u in (-1.0, 0.0, 1.0)]
        g.tube(lo_lid, [1.2, 1.8, 1.2], GINGER_CREASE, "Root", n=4, steps=2)

        # Thick puffy crescent white royal-icing eyebrows
        brow_pts = [
            head_front(s * 20.0, 760.0, push=5.2)[0],
            head_front(s * 41.0, 770.0, push=6.8)[0],
            head_front(s * 63.0, 766.0, push=6.2)[0],
            head_front(s * 77.0, 752.0, push=4.2)[0],
        ]
        g.tube(
            brow_pts,
            [(8.5, 7.5), (13.2, 10.5), (12.2, 9.5), (6.5, 5.5)],
            lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.42 + 0.52 * sin(a))),
            "Root",
            n=7,
            steps=2,
        )

    # 5. Glossy rosy-coral gumdrop nose
    nose_p, _ = head_front(0.0, 692.0, push=11.0)
    g.egg(
        nose_p,
        (29.0, 22.0, 19.5),
        lambda q: tint(NOSE_DK, NOSE_HI, smooth(0.40 + 0.45 * q.z - 0.18 * q.y)),
        "Root",
        14,
        9,
    )
    g.egg(nose_p + V((-8.0, -18.5, 6.5)), (6.5, 3.0, 4.2), "ffd4c8", "Root", 6, 4)

    # 6. CLEAR JOYFUL OPEN LAUGHING SMILE & CORAL-PINK TONGUE (carved pocket above beard!)
    mouth_c, mouth_n = head_front(0.0, 646.0, push=14.0)
    mat_m, _, uv_m, fv_m = basis_from_forward(mouth_n)
    # Dark cocoa D-shaped mouth cavity pushed cleanly forward into the smile pocket
    g.egg(mouth_c, (31.0, 20.0, 11.0), MOUTH_IN, "Root", 12, 7, rot=mat_m)
    # Bright cheerful coral-pink tongue curving nicely in the lower smile!
    g.egg(
        mouth_c - uv_m * 8.5 + fv_m * 6.5,
        (22.0, 11.5, 7.5),
        lambda q: tint(TONGUE_COL, TONGUE_HI, smooth(0.45 + 0.50 * q.y)),
        "Root",
        10,
        6,
        rot=mat_m,
    )

    # 7. Fluffy sculpted white royal-icing handlebar mustache arching warmly over the smile!
    for s in (-1, 1):
        m_specs = [
            (s * 6.0,   674.0, 13.0, (16.5, 13.0)),
            (s * 34.0,  672.0, 15.5, (22.5, 16.0)),
            (s * 66.0,  660.0, 14.0, (19.0, 13.8)),
            (s * 96.0,  658.0, 10.5, (12.8, 9.8)),
            (s * 112.0, 670.0, 7.5,  (6.2, 5.2)),
        ]
        g.tube(
            [head_front(x, z, push=p)[0] for x, z, p, _ in m_specs],
            [r for _, _, _, r in m_specs],
            lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.42 + 0.52 * sin(a))),
            "Root",
            n=8,
            steps=2,
        )
        # Subtle sculpted front wing ridge for extra fluff
        sub_specs = [
            (s * 22.0, 663.0, 17.5, 10.0),
            (s * 54.0, 653.0, 16.5, 11.0),
            (s * 84.0, 652.0, 13.0, 7.8),
        ]
        g.tube(
            [head_front(x, z, push=p)[0] for x, z, p, _ in sub_specs],
            [r for _, _, _, r in sub_specs],
            ICING_HI,
            "Root",
            n=6,
            steps=2,
        )

    # 8. Unified 3-layer scalloped cake-frosting beard (white cushion + chocolate wave + white rim!)
    add_sculpted_beard(g)


def add_wavy_wrist_cuff(g, center, axis_dir, radius, tube_r=7.0, waves=6):
    """Wavy scalloped royal-icing cuff wrapping snugly around a gingerbread wrist."""
    mat, rv, uv, fv = basis_from_forward(axis_dir)
    pts = []
    n_c = 22
    for k in range(n_c):
        a = tau * k / n_c
        p = V(center) + (rv * cos(a) + uv * sin(a)) * radius + fv * (7.5 * sin(a * waves))
        pts.append(p)
    g.tube(
        pts,
        tube_r,
        lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.45 + 0.45 * sin(a))),
        "Root",
        n=6,
        normal=fv,
        loop=True,
    )


def add_rolled_sleeve(g, center, axis_dir, radius):
    """Thick cozy folded/rolled cream blacksmith shirt sleeve cuff wrapping around upper arm."""
    mat, _, _, fv = basis_from_forward(axis_dir)
    g.ring(
        V(center) - fv * 11.0,
        radius * 1.02,
        14.8,
        lambda q: tint(SLEEVE_DK, SLEEVE_HI, smooth(0.40 + 0.45 * q.z + 0.20 * (-q.y))),
        "Root",
        rot=mat,
        n=14,
        m=7,
    )
    g.ring(
        V(center) + fv * 10.0,
        radius * 1.08,
        16.2,
        lambda q: tint(SLEEVE_DK, SLEEVE_HI, smooth(0.44 + 0.45 * q.z + 0.20 * (-q.y))),
        "Root",
        rot=mat,
        n=14,
        m=7,
    )


def add_arms_and_tools(g):
    """Build seamlessly rooted gingerbread arms, rolled cream sleeves, wavy wrist cuffs,
    pretzel-handle chocolate mallet (-X), candy-cane tongs & glowing molten crystal blade (+X)."""

    # ── 1. RIGHT ARM (-X, viewer's left) — Raised holding Chocolate Mallet ───
    # Smoothly rooted deep inside the rounded upper torso for zero shoulder-cap seam!
    r_arm = [
        V((-96.0, 4.0, 502.0)),
        V((-156.0, -2.0, 482.0)),
        V((-196.0, -18.0, 422.0)),
        V((-238.0, -48.0, 404.0)),
        V((-270.0, -68.0, 438.0)),
    ]
    g.tube(
        r_arm,
        [(52.0, 50.0), (52.0, 49.0), (47.0, 45.0), (41.0, 40.0), (36.0, 36.0)],
        lambda t, a: tint(GINGER_DK, GINGER_HI, smooth(0.38 + 0.45 * max(0.0, cos(a)) + 0.16 * (1.0 - t))),
        "Root",
        n=12,
        steps=2,
    )
    r_sl_dir = (r_arm[3] - r_arm[1]).normalized()
    add_rolled_sleeve(g, r_arm[2] - r_sl_dir * 4.0, r_sl_dir, radius=47.0)

    r_wr_dir = (r_arm[4] - r_arm[3]).normalized()
    add_wavy_wrist_cuff(g, r_arm[3] + r_wr_dir * 16.0, r_wr_dir, radius=41.0, tube_r=6.8, waves=6)

    # Plump right gingerbread fist gripping the pretzel handle (+ curved thumb)
    r_fist = V((-282.0, -76.0, 446.0))
    g.egg(
        r_fist,
        (42.0, 40.0, 45.0),
        lambda q: tint(GINGER_DK, GINGER_HI, smooth(0.40 + 0.45 * q.z - 0.18 * q.y)),
        "Root",
        12,
        9,
        rot=rotation(y=-18, z=16),
    )
    g.egg(
        r_fist + V((31.0, -18.0, 16.0)),
        (19.0, 18.0, 26.0),
        lambda q: tint(GINGER_MID, GINGER_HI, smooth(0.45 + 0.45 * q.z)),
        "Root",
        9,
        6,
        rot=rotation(y=26, x=-18),
    )

    # ── 2. HERO PROP 1: PRETZEL-HANDLE CHOCOLATE BLACKSMITH MALLET ───────────
    mallet_rot = rotation(y=-17.0, z=14.0, x=-4.0)
    mallet_axis = mallet_rot @ Z
    grip_c = r_fist + V((6.0, -6.0, 0.0))

    h_bot = grip_c - mallet_axis * 122.0
    h_head_c = grip_c + mallet_axis * 172.0
    h_top = h_head_c + mallet_axis * 66.0

    g.tube(
        [h_bot, grip_c, h_head_c, h_top],
        [15.5, 16.5, 17.2, 15.5],
        lambda t, a: tint(PRETZEL_DK, PRETZEL_HI, smooth(0.36 + 0.50 * max(0.0, -sin(a)) + 0.14 * t)),
        "Root",
        n=10,
    )
    g.disc(h_bot + mallet_axis * 1.0, 13.5, 13.5, 3.5, PRETZEL_CUT, "Root", rot=mallet_rot, n=9)
    g.disc(h_top - mallet_axis * 1.0, 13.2, 13.2, 3.5, PRETZEL_CUT, "Root", rot=mallet_rot, n=9)

    # Coarse white sea-salt crystals perched cleanly on pretzel handle
    for dz_s, ang_s, rad_s in [
        (-84.0, -0.4, 16.2),
        (-52.0, 0.9,  16.5),
        (-96.0, 2.3,  16.0),
        (68.0,  -0.7, 17.0),
        (96.0,  0.6,  17.2),
        (114.0, 2.1,  17.0),
    ]:
        q_local = V((cos(ang_s) * rad_s, sin(ang_s) * rad_s, dz_s))
        g.box(
            grip_c + mallet_rot @ q_local,
            (6.4, 5.2, 6.0),
            1.4,
            ICING_HI,
            "Root",
            rot=mallet_rot @ rotation(x=35 * ang_s, z=40 * ang_s),
        )

    # Heavy sculpted beveled dark-chocolate blacksmith mallet head
    x_prof = [
        (-86.0, 0.80, 0.82, CHOC_HEAD_DK),
        (-80.0, 0.95, 0.96, CHOC_HEAD_MID),
        (-64.0, 1.02, 1.02, CHOC_HEAD_MID),
        (0.0,   1.00, 1.00, CHOC_HEAD_HI),
        (64.0,  1.02, 1.02, CHOC_HEAD_MID),
        (80.0,  0.95, 0.96, CHOC_HEAD_MID),
        (86.0,  0.80, 0.82, CHOC_HEAD_DK),
    ]
    hy0, hz0 = 50.0, 52.0
    m_rows = []
    for lx, sy, sz, c_base in x_prof:
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            ly = hy0 * sy * (1.0 if ca >= 0 else -1.0) * (abs(ca) ** 0.50)
            lz = hz0 * sz * (1.0 if sa >= 0 else -1.0) * (abs(sa) ** 0.50)
            lit = smooth(0.32 + 0.44 * max(0.0, sa) + 0.30 * max(0.0, -ca) + 0.14 * (lx / 86.0))
            col = tint(CHOC_HEAD_DK, CHOC_HEAD_HI, lit * 0.94)
            col = tint(col, c_base, 0.22)
            row.append(g.point(h_head_c + mallet_rot @ V((lx, ly, lz)), col, "Root"))
        m_rows.append(row)
    g.loft(m_rows)

    # ── 3. LEFT ARM (+X, viewer's right) — Holding Candy-Cane Tongs ──────────
    l_arm = [
        V((98.0, 4.0, 504.0)),
        V((164.0, 0.0, 486.0)),
        V((222.0, -14.0, 420.0)),
        V((230.0, -74.0, 344.0)),
        V((152.0, -152.0, 288.0)),
    ]
    g.tube(
        l_arm,
        [(54.0, 52.0), (54.0, 51.0), (49.0, 47.0), (45.0, 43.0), (38.0, 37.0)],
        lambda t, a: tint(GINGER_DK, GINGER_HI, smooth(0.38 + 0.45 * max(0.0, -cos(a)) + 0.16 * (1.0 - t))),
        "Root",
        n=12,
        steps=2,
    )
    l_sl_dir = (l_arm[3] - l_arm[1]).normalized()
    add_rolled_sleeve(g, l_arm[2] + l_sl_dir * 4.0, l_sl_dir, radius=50.0)

    l_wr_dir = (l_arm[4] - l_arm[3]).normalized()
    add_wavy_wrist_cuff(g, l_arm[4] - l_wr_dir * 20.0, l_wr_dir, radius=42.0, tube_r=7.0, waves=6)

    # Plump gingerbread left hand gripping the candy-cane tong handles
    l_hand = V((134.0, -162.0, 278.0))
    g.egg(
        l_hand,
        (46.0, 38.0, 40.0),
        lambda q: tint(GINGER_DK, GINGER_HI, smooth(0.42 + 0.44 * q.z - 0.18 * q.y)),
        "Root",
        12,
        9,
        rot=rotation(z=-22, y=12),
    )
    g.egg(
        l_hand + V((-24.0, -16.0, 18.0)),
        (22.0, 15.0, 14.0),
        GINGER_HI,
        "Root",
        9,
        6,
        rot=rotation(z=-18, y=-14),
    )

    # ── 4. HERO PROP 2: CANDY-CANE BLACKSMITH TONGS & MOLTEN CRYSTAL BLADE ──
    pivot = V((22.0, -196.0, 266.0))

    tong_a = [
        V((256.0, -124.0, 322.0)),
        V((148.0, -164.0, 292.0)),
        V((72.0,  -188.0, 282.0)),
        pivot + V((0.0, -5.0, 0.0)),
        V((-4.0,  -202.0, 238.0)),
        V((-38.0, -206.0, 230.0)),
        V((-64.0, -208.0, 250.0)),
    ]
    tong_b = [
        V((260.0, -128.0, 282.0)),
        V((144.0, -168.0, 262.0)),
        V((68.0,  -190.0, 252.0)),
        pivot + V((0.0, 5.0, 0.0)),
        V((-4.0,  -200.0, 292.0)),
        V((-38.0, -204.0, 294.0)),
        V((-64.0, -208.0, 270.0)),
    ]
    g.tube(tong_a, 9.6, WHITE, "Root", n=8, steps=2, stripe=22.0)
    g.tube(tong_b, 9.6, WHITE, "Root", n=8, steps=2, stripe=22.0)
    g.egg(tong_a[0], 9.4, "e83e4f", "Root", 7, 4)
    g.egg(tong_b[0], 9.4, WHITE, "Root", 7, 4)

    # Metallic pivot pin & boss clamping the two tong arms
    g.disc(pivot + V((0.0, -11.0, 0.0)), 11.5, 11.5, 8.0, "d6cec6", "Root", rot=rotation(x=90), n=10)
    g.disc(pivot + V((0.0, 11.0, 0.0)), 10.5, 10.5, 6.0, "a69e98", "Root", rot=rotation(x=90), n=9)
    g.egg(pivot + V((0.0, -15.5, 0.0)), (5.2, 3.0, 5.2), "ffffff", "Root", 6, 4)

    # ── 5. FACETED GLOWING MOLTEN SUGAR CRYSTAL DAGGER BLADE ─────────────────
    blade_tang = V((-46.0, -208.0, 260.0))
    blade_tip = V((-266.0, -230.0, 208.0))
    b_dir = (blade_tip - blade_tang).normalized()
    b_up = (Z - b_dir * Z.dot(b_dir)).normalized()
    b_fwd = b_dir.cross(b_up).normalized()
    if b_fwd.y > 0:
        b_fwd = -b_fwd

    blade_stations = [
        (0.00, 9.5,  8.0,  BLADE_TANG,   BLADE_TANG),
        (0.14, 13.5, 8.8,  BLADE_ORANGE, BLADE_TANG),
        (0.24, 30.5, 13.8, BLADE_GOLD,   BLADE_ORANGE),
        (0.54, 28.5, 12.8, BLADE_CORE,   BLADE_GOLD),
        (0.82, 20.5, 9.5,  BLADE_CORE,   BLADE_GOLD),
        (0.99, 2.2,  1.8,  BLADE_CORE,   BLADE_CORE),
    ]
    b_rows = []
    for frac, hh, ht, c_core, c_edge in blade_stations:
        c = blade_tang.lerp(blade_tip, frac)
        b_rows.append([
            g.point(c + b_up * hh, c_edge, "Root"),
            g.point(c + b_fwd * ht, c_core, "Root"),
            g.point(c - b_up * hh, c_edge, "Root"),
            g.point(c - b_fwd * ht, c_core, "Root"),
        ])
    g.loft(b_rows)

    # Crisp radiant molten forge sparks flying around the glowing blade tip
    for sp_base, sp_vec, sp_r, sp_col in [
        (V((-242.0, -232.0, 262.0)), V((-14.0, -2.0, 22.0)), 4.0, SPARK_HI),
        (V((-280.0, -236.0, 238.0)), V((-22.0, -3.0, 12.0)), 3.6, SPARK_MID),
        (V((-288.0, -236.0, 204.0)), V((-20.0, -2.0, -6.0)), 3.8, SPARK_HI),
        (V((-254.0, -234.0, 174.0)), V((-16.0, -2.0, -16.0)), 3.5, SPARK_MID),
        (V((-204.0, -228.0, 276.0)), V((-12.0, -1.0, 20.0)), 3.4, SPARK_MID),
        (V((-176.0, -226.0, 178.0)), V((-10.0, -1.0, -16.0)), 3.3, SPARK_HI),
    ]:
        g.tube(
            [sp_base, sp_base + sp_vec * 0.45, sp_base + sp_vec],
            [sp_r * 0.35, sp_r, sp_r * 0.25],
            sp_col,
            "Root",
            n=4,
        )


def build():
    g = CandyShowcase("tho_ren", unit=0.001, triangle_budget=18000)
    add_body_and_legs(g)
    add_waffle_apron_and_belt(g)
    add_head_and_beard(g)
    add_arms_and_tools(g)
    g.export_showcase(target_height=880, ground=True)


if __name__ == "__main__":
    build()
