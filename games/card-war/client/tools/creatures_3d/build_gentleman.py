"""Quý Ông Kẹo (gentleman) — Showcase Static 3D Model v3 (1-star Common, M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/1star/M_size/gentleman_x.png

v3 final polish over v2:
- Replaced stepped shirt-bib boxes with a single smooth curved V-shaped white icing shirt
  front + crisp pointed collar flaps tucked cleanly behind the chocolate Windsor tie.
- Seated eyes 2.5mm deeper into the cookie face contour for even cleaner 3/4 & side reads.
- Blended the gingerbread pelvis seamlessly forward into the upper thighs inside the coat
  cutaway arch for an uninterrupted baked-cookie leg silhouette.
- Added a subtle golden wrist cuff accent along the left arm tuck matching the reference.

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
    CandyShowcase,
    add_goofy_eye,
    basis_from_forward,
)

# ── Palette matched to gentleman_x.png ───────────────────────────────────────
GINGER_HI = "ebb264"      # lit warm baked gingerbread
GINGER_MID = "d68d40"     # main cookie dough
GINGER_EDGE = "ad5f24"    # toasted cookie crust / shade
GINGER_CREASE = "a8602a"  # subtle warm forehead creases & smile dimple

NOSE_HI = "f09968"
NOSE_MID = "d67242"
NOSE_DK = "a54b24"

COAT_HI = "7b4228"        # lit glossy chocolate coat
COAT_MID = "5b2e1b"       # rich Victorian cocoa tailcoat
COAT_DK = "3e1d10"        # coat shadow / fold
COAT_LINING = "2a120a"    # dark inner coat lining

GOLD_HI = "fce37e"        # bright gold icing highlight
GOLD_MID = "e2b242"       # rich gold piping / monocle / buttons
GOLD_DK = "ad781e"        # gold underside / bezel

WAFER_HI = "f6cf84"       # golden diamond waffle lapel
WAFER_MID = "dfb060"
WAFER_RIM = "854b20"

ICING_HI = "fffcf6"       # bright royal icing
ICING_MID = "f2e7d6"      # warm shaded icing
ICING_SHADE = "d4c3aa"    # underside of mustache/brows

SHOE_HI = "7a442a"
SHOE_MID = "4a2415"
SHOE_SOLE = "2a130b"

CANE_HI = "7a4228"
CANE_MID = "4f2515"
CANE_DK = "30140b"

PINK_BTN = "eb7696"
PINK_HI = "ffb8cc"
GREEN_GEM = "48b878"
GREEN_HI = "96ebba"

MEDAL_BLUE = "4daae0"
MEDAL_BLUE_HI = "9ad8fc"
MEDAL_ORANGE = "eb6a38"
MEDAL_ORANGE_HI = "fca47a"
RIBBON_RED = "e04248"
RIBBON_GREEN = "4fa64a"
RIBBON_GOLD = "f0c648"

EYE_IRIS = "361a10"
EYE_RIM = "1e0d08"
EYE_SCLERA = "fff5e4"


# ── Parametric Body & Head Reference Geometry ────────────────────────────────
HEAD_C = V((0.0, -4.0, 660.0))
HEAD_R = V((150.0, 114.0, 134.0))


def head_surface_dir(d, push=0.0):
    """Exact point & outward unit normal on the gingerbread head ellipsoid along direction d."""
    dv = V(d).normalized()
    inv = sqrt((dv.x / HEAD_R.x) ** 2 + (dv.y / HEAD_R.y) ** 2 + (dv.z / HEAD_R.z) ** 2)
    q = dv / inv
    n = V((q.x / (HEAD_R.x ** 2), q.y / (HEAD_R.y ** 2), q.z / (HEAD_R.z ** 2))).normalized()
    return HEAD_C + q + n * push, n


def head_front(x, z, push=0.0):
    """Exact point & outward unit normal on the front (-Y) face of the head at (x, z)."""
    nx = max(-0.94, min(0.94, (x - HEAD_C.x) / HEAD_R.x))
    nz = max(-0.94, min(0.94, (z - HEAD_C.z) / HEAD_R.z))
    rem = max(0.04, 1.0 - nx * nx - nz * nz)
    ny = -sqrt(rem)
    p = V((HEAD_C.x + nx * HEAD_R.x, HEAD_C.y + ny * HEAD_R.y, HEAD_C.z + nz * HEAD_R.z))
    n = V((nx / HEAD_R.x, ny / HEAD_R.y, nz / HEAD_R.z)).normalized()
    return p + n * push, n


def coat_profile(z):
    """Return (rx, ry, y_center) of the tailored coat outer shell at height z in [145, 535]."""
    if z >= 304.0:
        t = max(0.0, min(1.0, (z - 304.0) / 226.0))
        rx = 132.0 - 10.0 * smooth(t) + 9.0 * sin(pi * t) - 18.0 * smooth((t - 0.72) / 0.28)
        ry = 102.0 - 11.0 * smooth(t) + 7.0 * sin(pi * t) - 16.0 * smooth((t - 0.74) / 0.26)
        yc = 2.0 - 2.0 * t
        return rx, ry, yc
    else:
        u = max(0.0, min(1.0, (304.0 - z) / 160.0))
        flare = smooth(u)
        rx = 132.0 + 40.0 * flare
        ry = 102.0 + 34.0 * flare
        yc = 2.0 + 18.0 * flare
        return rx, ry, yc


def coat_front(x, z, push=0.0):
    """Exact point & outward unit normal on the front (-Y) coat surface at (x, z)."""
    rx, ry, yc = coat_profile(z)
    nx = max(-0.92, min(0.92, x / rx))
    ny = -sqrt(max(0.08, 1.0 - nx * nx))
    p = V((nx * rx, yc + ny * ry, z))
    n = V((nx / rx, ny / ry, 0.0)).normalized()
    return p + n * push, n


def coat_hem_z(theta):
    """Bottom hem height z of the tailcoat around azimuth theta (0 = front -Y, pi = back +Y).
    Sweeps smoothly down from the front cutaway apex (z = 278) around sides (z = 192)
    to the low Victorian swallowtail back (z = 148) with a gentle rear center vent notch.
    """
    a = abs(theta)
    t = max(0.0, min(1.0, a / pi))
    base_z = 278.0 - 130.0 * smooth(t ** 0.72)
    if a > radians(152.0):
        notch = smooth((a - radians(152.0)) / radians(28.0))
        base_z += 20.0 * notch
    return base_z


# ── Custom Showcase Builders ─────────────────────────────────────────────────
def add_peppermint_orb(g, center, radius, n=24, m=14):
    """Seamless UV-mapped spherical peppermint swirl orb with 8 crisp pinwheel arms."""
    center = V(center)
    rows = []
    for j in range(m + 1):
        v_frac = j / m
        lat = -0.492 * pi + v_frac * (0.984 * pi)
        cl = cos(lat)
        sl = sin(lat)
        twist = 0.25 * cl
        row = []
        for k in range(n + 1):
            u_frac = k / n
            ang = u_frac * tau
            px = cl * cos(ang)
            pz = cl * sin(ang)
            py = sl
            q = V((px, py, pz))
            col = tint("efe6e0", WHITE, smooth(0.55 + 0.35 * pz - 0.15 * py))
            u_uv = u_frac + twist * (1.0 if py <= 0 else -1.0)
            row.append(g.point(center + q * radius, col, "Root", (u_uv, 0.91)))
        rows.append(row)

    for j in range(m):
        a, b = rows[j], rows[j + 1]
        for k in range(n):
            g.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    front_pole = g.point(center + V((0, -radius, 0)), WHITE, "Root", (0.5, 0.07))
    back_pole = g.point(center + V((0, radius, 0)), WHITE, "Root", (0.5, 0.07))
    for k in range(n):
        g.faces.append((front_pole, rows[0][k + 1], rows[0][k]))
        g.faces.append((back_pole, rows[-1][k], rows[-1][k + 1]))


def add_striped_hatband(g, base, rot_mat, r_bot, r_top, z0, z1, n=22):
    """Seamless UV-mapped diagonal red/white peppermint hatband cylinder."""
    base = V(base)
    rows = []
    for j, (zr, r) in enumerate([(z0, r_bot), (z1, r_top)]):
        row = []
        for k in range(n + 1):
            u_frac = k / n
            ang = u_frac * tau
            q = V((cos(ang) * r, sin(ang) * r, zr))
            col = tint("f0e6de", WHITE, 0.65 + 0.25 * j)
            uv = (u_frac * 1.0 + j * 0.14, 0.91)
            row.append(g.point(base + rot_mat @ q, col, "Root", uv))
        rows.append(row)
    for k in range(n):
        g.faces.append((rows[0][k], rows[0][k + 1], rows[1][k + 1], rows[1][k]))


def add_dress_shoe(g, center_xy, yaw_deg):
    """Sculpted glossy chocolate leather dress shoe with distinct sole, heel, and toe dome."""
    rot = rotation(z=yaw_deg)
    cx, cy = center_xy
    sections = [
        (45.0, 22.0, 2.0, 32.0, SHOE_MID),
        (28.0, 31.0, 0.0, 50.0, SHOE_MID),
        (6.0, 30.0, 4.0, 52.0, SHOE_MID),
        (-18.0, 33.0, 0.0, 48.0, SHOE_HI),
        (-44.0, 31.0, 1.0, 40.0, SHOE_HI),
        (-60.0, 21.0, 5.0, 28.0, SHOE_HI),
        (-67.0, 10.0, 10.0, 20.0, SHOE_MID),
    ]
    n = 10
    rows = []
    for ly, wx, zb, zt, top_col in sections:
        zc = 0.5 * (zb + zt)
        hz = 0.5 * (zt - zb)
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            lx = wx * ca
            lz = zc + hz * (sa if sa >= 0 else -((-sa) ** 0.55))
            if sa < -0.35:
                col = SHOE_SOLE
            else:
                col = tint(SHOE_MID, top_col, smooth(0.35 + 0.65 * max(0.0, sa)))
            p = V((cx, cy, 0.0)) + rot @ V((lx, ly, lz))
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)
    g.ring(
        V((cx, cy, 0.0)) + rot @ V((0.0, 10.0, 50.0)),
        27.0,
        5.0,
        SHOE_SOLE,
        "Root",
        rot=rot,
        n=12,
        m=5,
    )


def add_tailcoat_body(g):
    """Build upper tailored torso + seamless sweeping cutaway Victorian tailcoat skirt + gold piping."""
    # 1. Upper tailored coat torso (z = 282..532), gently tucked at bottom center so skirt takes over
    z_levels = [284.0, 314.0, 360.0, 412.0, 466.0, 508.0, 532.0]
    n_ring = 22
    rows = []
    for zi, z in enumerate(z_levels):
        rx, ry, yc = coat_profile(z)
        if zi == len(z_levels) - 1:
            rx *= 0.62
            ry *= 0.58
        elif zi == 0:
            # Taper bottom ring inward slightly so it never pokes below the smooth cutaway arch
            rx *= 0.94
            ry *= 0.94
        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            x = rx * ca
            y = yc + ry * sa
            lit = smooth(0.35 + 0.45 * (-sa) + 0.25 * ((z - 284.0) / 248.0))
            col = tint(COAT_DK, COAT_HI, lit * 0.78)
            row.append(g.point((x, y, z), col, "Root"))
        rows.append(row)
    g.loft(rows)

    # 2. Thick flared Victorian tailcoat skirt sweeping smoothly from the front cutaway apex!
    # Every azimuth theta around [-pi, +pi] runs from z_top = 312 down to coat_hem_z(theta),
    # with zero sharp W-kink! Front center (theta = 0) ends smoothly at z = 278 and sweeps down
    # around hips (z ~ 195) to the back swallowtail (z ~ 148)!
    n_u = 24
    n_v = 4
    thick = 11.0

    outer_grid = []
    inner_grid = []
    for iv in range(n_v + 1):
        v_frac = iv / n_v
        outer_row = []
        inner_row = []
        for iu in range(n_u + 1):
            u_frac = iu / n_u
            # Azimuth theta sweeps around full coat from front-center cutaway (+6 deg) around back to (354 deg)
            theta_open = radians(6.0 + 42.0 * (v_frac ** 1.15))
            theta = theta_open + u_frac * (tau - 2.0 * theta_open)
            signed_th = theta if theta <= pi else theta - tau

            z_top = 314.0
            z_bot = coat_hem_z(signed_th)
            z = z_top + (z_bot - z_top) * v_frac

            rx, ry, yc = coat_profile(z)
            # Graceful Victorian flare along lower skirt (stronger toward sides & back)
            side_weight = smooth(abs(signed_th) / radians(65.0))
            hem_flare = 1.0 + (0.04 + 0.06 * side_weight) * (v_frac ** 1.4)
            sx = sin(theta)
            cy = -cos(theta)

            ox = sx * rx * hem_flare
            oy = yc + cy * ry * hem_flare

            loc_th = thick * (0.45 + 0.55 * smooth(v_frac * 2.2))
            ix = ox - sx * loc_th
            iy = oy - cy * loc_th

            out_lit = smooth(0.35 + 0.40 * (-cy) + 0.25 * (1.0 - v_frac))
            col_out = tint(COAT_DK, COAT_HI, out_lit * 0.72)
            col_in = tint(COAT_LINING, COAT_DK, 0.25 * (1.0 - v_frac))

            outer_row.append(g.point((ox, oy, z), col_out, "Root"))
            inner_row.append(g.point((ix, iy, z), col_in, "Root"))
        outer_grid.append(outer_row)
        inner_grid.append(inner_row)

    for iv in range(n_v):
        for iu in range(n_u):
            g.faces.append((
                outer_grid[iv][iu],
                outer_grid[iv][iu + 1],
                outer_grid[iv + 1][iu + 1],
                outer_grid[iv + 1][iu],
            ))
            g.faces.append((
                inner_grid[iv][iu],
                inner_grid[iv + 1][iu],
                inner_grid[iv + 1][iu + 1],
                inner_grid[iv][iu + 1],
            ))
    for iu in range(n_u):
        g.faces.append((
            outer_grid[n_v][iu],
            outer_grid[n_v][iu + 1],
            inner_grid[n_v][iu + 1],
            inner_grid[n_v][iu],
        ))
        g.faces.append((
            outer_grid[0][iu + 1],
            outer_grid[0][iu],
            inner_grid[0][iu],
            inner_grid[0][iu + 1],
        ))
    for iv in range(n_v):
        g.faces.append((
            outer_grid[iv][0],
            outer_grid[iv + 1][0],
            inner_grid[iv + 1][0],
            inner_grid[iv][0],
        ))
        g.faces.append((
            outer_grid[iv + 1][n_u],
            outer_grid[iv][n_u],
            inner_grid[iv][n_u],
            inner_grid[iv + 1][n_u],
        ))

    # 3. Continuous golden icing piping along the ENTIRE smooth cutaway arch + sweeping tailcoat hem!
    # Build one smooth continuous curve from front apex -> +X cutaway -> back hem -> -X cutaway -> front apex
    def hem_pt(signed_th, extra_out=2.8):
        z = coat_hem_z(signed_th)
        rx, ry, yc = coat_profile(z)
        side_w = smooth(abs(signed_th) / radians(65.0))
        fl = 1.0 + (0.04 + 0.06 * side_w)
        sx = sin(signed_th)
        cy = -cos(signed_th)
        return V((sx * rx * fl, yc + cy * ry * fl, z)) + V((sx, cy, -0.25)) * extra_out

    # Sample smoothly all the way around from -180 deg -> 0 deg (front apex z=278) -> +180 deg!
    hem_pts = []
    n_pipe = 36
    for k in range(n_pipe):
        th = -pi + (k / n_pipe) * tau
        hem_pts.append(hem_pt(th))
    g.tube(hem_pts, 5.8, GOLD_MID, "Root", n=6, steps=1, loop=True)

    # Vertical overlapping front gold placket seam: runs cleanly from lapel V down to the cutaway apex!
    placket_pts = []
    for z in (402.0, 372.0, 340.0, 308.0, 280.0):
        # Curves gently to x = -14 on chest, meeting front cutaway smoothly at z=280
        x = -14.0 * sin(pi * max(0.0, min(1.0, (402.0 - z) / 145.0)))
        p, _ = coat_front(x, z, push=3.5)
        placket_pts.append(p)
    g.tube(placket_pts, 5.2, GOLD_MID, "Root", n=5, steps=2)

    # Back-view detail: 2 classic gold waist buttons at small of back (+Y)
    rx_b, ry_b, yc_b = coat_profile(336.0)
    for s in (-1, 1):
        g.egg((s * 28.0, yc_b + ry_b + 1.5, 336.0), (10.0, 6.0, 10.0), GOLD_MID, "Root", 8, 5)
        g.drop((s * 28.0, yc_b + ry_b + 7.0, 339.0), 3.0, GOLD_HI, "Root")


def add_notched_waffle_lapel(g, side_sign):
    """Sculpted notched diamond-waffle lapel hugging the upper chest coat curvature."""
    s = side_sign
    stations = [
        # (z, x_inner, x_outer, push_extra)
        (398.0, 5.0, 22.0, 4.5),
        (436.0, 14.0, 72.0, 6.5),
        (468.0, 28.0, 99.0, 7.5),   # Wide lower lapel peak
        (484.0, 36.0, 70.0, 6.8),   # Crisp inward notch
        (500.0, 42.0, 91.0, 7.2),   # Upper collar lapel wing
        (528.0, 46.0, 82.0, 6.5),   # Top collar edge meeting shoulder
    ]
    th = 8.8
    front_grid = []
    back_grid = []
    for z, xi, xo, push in stations:
        frow = []
        brow = []
        for iu in range(4):
            u = iu / 3.0
            xm = xi + (xo - xi) * u
            p, n = coat_front(s * xm, z, push=push)
            pf = p + n * (th * 0.55)
            pb = p - n * (th * 0.55)
            uv_f = pastry(xm * s, z - 462.0, 18.0, holes=False)
            col_f = tint(WAFER_MID, WAFER_HI, smooth(0.35 + 0.45 * (z - 398.0) / 130.0))
            frow.append(g.point(pf, col_f, "Root", uv_f))
            brow.append(g.point(pb, WAFER_RIM, "Root"))
        front_grid.append(frow)
        back_grid.append(brow)

    nr = len(stations) - 1
    nc = 3
    for ir in range(nr):
        for ic in range(nc):
            if s > 0:
                g.faces.append((front_grid[ir][ic], front_grid[ir][ic + 1], front_grid[ir + 1][ic + 1], front_grid[ir + 1][ic]))
                g.faces.append((back_grid[ir][ic + 1], back_grid[ir][ic], back_grid[ir + 1][ic], back_grid[ir + 1][ic + 1]))
            else:
                g.faces.append((front_grid[ir][ic + 1], front_grid[ir][ic], front_grid[ir + 1][ic], front_grid[ir + 1][ic + 1]))
                g.faces.append((back_grid[ir][ic], back_grid[ir][ic + 1], back_grid[ir + 1][ic + 1], back_grid[ir + 1][ic]))
    for ir in range(nr):
        g.faces.append((front_grid[ir][0], front_grid[ir + 1][0], back_grid[ir + 1][0], back_grid[ir][0]))
        g.faces.append((front_grid[ir + 1][nc], front_grid[ir][nc], back_grid[ir][nc], back_grid[ir + 1][nc]))
    for ic in range(nc):
        g.faces.append((front_grid[0][ic + 1], front_grid[0][ic], back_grid[0][ic], back_grid[0][ic + 1]))
        g.faces.append((front_grid[nr][ic], front_grid[nr][ic + 1], back_grid[nr][ic + 1], back_grid[nr][ic]))

    edge_pts = [coat_front(s * xo, z, push=push + 2.5)[0] for z, _xi, xo, push in stations]
    g.tube(edge_pts, 3.4, WAFER_RIM, "Root", n=5, steps=1)


def add_chest_medal(g, x_center, z_top, rib_colors, medal_col, medal_hi):
    """Striped military ribbon + gold pin bar + glossy round candy disc medal on chest."""
    p_top, n_top = coat_front(x_center, z_top, push=5.0)
    mat, right_v, up_v, fwd_v = basis_from_forward(n_top)

    g.box(p_top + up_v * 2.0, (24.0, 5.2, 6.0), 1.5, GOLD_MID, "Root", rot=mat)
    for idx, rc in enumerate(rib_colors):
        off_r = (idx - 1) * 7.2
        rc_pos = p_top + right_v * off_r - up_v * 14.5 - fwd_v * 1.0
        g.box(rc_pos, (7.4, 27.0, 5.2), 0.9, rc, "Root", rot=mat)

    disc_c = p_top - up_v * 37.0 + fwd_v * 2.0
    g.disc(disc_c - fwd_v * 1.4, 13.5, 13.5, 5.2, GOLD_MID, "Root", rot=mat, n=12)
    g.disc(disc_c + fwd_v * 1.2, 11.5, 11.5, 6.2, medal_col, "Root", rot=mat, n=12)
    g.egg(disc_c + fwd_v * 4.4 - right_v * 3.6 + up_v * 3.6, 2.8, medal_hi, "Root", 6, 4)


def add_pocket_flap(g, side_sign):
    """Curved dark-chocolate pocket flap with crisp golden icing trim cleanly above hem piping."""
    s = side_sign
    pts_top = []
    pts_bot = []
    for k in range(5):
        u = k / 4.0
        x = s * (78.0 + 46.0 * u)
        z_t = 324.0 + 9.0 * u
        z_b = 304.0 - 7.0 * sin(pi * u) + 7.0 * u
        pt, _ = coat_front(x, z_t, push=5.2)
        pb, _ = coat_front(x, z_b, push=6.2)
        pts_top.append(pt)
        pts_bot.append(pb)
    for k in range(4):
        mid = 0.25 * (pts_top[k] + pts_top[k + 1] + pts_bot[k] + pts_bot[k + 1])
        _, n = coat_front(mid.x, mid.z, push=0.0)
        mat, _, _, _ = basis_from_forward(n)
        w = (pts_top[k + 1] - pts_top[k]).length + 2.5
        h = (pts_top[k] - pts_bot[k]).length
        g.box(mid, (w, h, 8.0), 2.0, COAT_DK, "Root", rot=mat)
    trim_path = [pts_top[0]] + pts_bot + [pts_top[-1]]
    g.tube(trim_path, 3.4, GOLD_MID, "Root", n=5, steps=1)


def build():
    g = CandyShowcase("gentleman", unit=0.001, triangle_budget=18000)

    # ── 1. Dress Shoes (Grounded solidly at Z=0) ─────────────────────────────
    add_dress_shoe(g, (-64.0, -10.0), yaw_deg=-22.0)
    add_dress_shoe(g, (64.0, -14.0), yaw_deg=22.0)

    # ── 2. Gingerbread Cookie Legs & Seamlessly Blended Pelvis ───────────────
    # Smooth baked-cookie lower torso/pelvis aligned cleanly with the upper thighs inside cutaway
    g.egg(
        (0.0, -2.0, 244.0),
        (98.0, 72.0, 58.0),
        lambda q: tint(GINGER_EDGE, GINGER_HI, smooth(0.45 + 0.44 * (-q.y) + 0.14 * q.z)),
        "Root",
        16,
        10,
    )
    for s in (-1, 1):
        # Gently A-angled gingerbread cookie legs blending organically from hips down to shoes!
        leg_path = [
            (s * 42.0, -3.0, 252.0),
            (s * 54.0, -5.0, 154.0),
            (s * 62.0, -8.0, 56.0),
        ]
        g.tube(
            leg_path,
            [(48.0, 44.0), (42.0, 39.0), (35.0, 34.0)],
            lambda t, a: tint(GINGER_EDGE, GINGER_HI, smooth(0.40 + 0.45 * max(0.0, -sin(a)) + 0.15 * (1.0 - t))),
            "Root",
            n=12,
            steps=2,
        )
        # Soft baked biscuit trouser hem roll right above shoe collar
        g.ring(
            (s * 62.0, -8.0, 60.0),
            33.5,
            5.8,
            GINGER_MID,
            "Root",
            n=12,
            m=5,
        )

    # ── 3. Tailored Chocolate Tailcoat + Sweeping Skirt + Gold Piping ────────
    add_tailcoat_body(g)

    # ── 4. Tailored White Icing Collar, Bold Chocolate Necktie & Waffle Lapels
    # Smooth curved V-shaped white icing shirt front hugging the chest cleanly behind the tie
    shirt_stations = [
        (406.0, 6.0),
        (442.0, 24.0),
        (482.0, 46.0),
        (524.0, 54.0),
    ]
    sf_rows = []
    sb_rows = []
    for z_s, hw in shirt_stations:
        frow, brow = [], []
        for iu in range(5):
            u = (iu / 4.0) * 2.0 - 1.0
            p, n = coat_front(u * hw, z_s, push=4.2)
            col_s = tint(ICING_MID, ICING_HI, smooth(0.55 + 0.40 * (1.0 - abs(u))))
            frow.append(g.point(p + n * 2.6, col_s, "Root"))
            brow.append(g.point(p - n * 3.5, ICING_MID, "Root"))
        sf_rows.append(frow)
        sb_rows.append(brow)
    for ir in range(len(shirt_stations) - 1):
        for ic in range(4):
            g.faces.append((sf_rows[ir][ic], sf_rows[ir][ic + 1], sf_rows[ir + 1][ic + 1], sf_rows[ir + 1][ic]))
            g.faces.append((sb_rows[ir][ic + 1], sb_rows[ir][ic], sb_rows[ir + 1][ic], sb_rows[ir + 1][ic + 1]))
    for ir in range(len(shirt_stations) - 1):
        g.faces.append((sf_rows[ir][0], sf_rows[ir + 1][0], sb_rows[ir + 1][0], sb_rows[ir][0]))
        g.faces.append((sf_rows[ir + 1][4], sf_rows[ir][4], sb_rows[ir][4], sb_rows[ir + 1][4]))
    for ic in range(4):
        g.faces.append((sf_rows[0][ic + 1], sf_rows[0][ic], sb_rows[0][ic], sb_rows[0][ic + 1]))
        g.faces.append((sf_rows[-1][ic], sf_rows[-1][ic + 1], sb_rows[-1][ic + 1], sb_rows[-1][ic]))

    # Two crisp pointed white shirt collar wing flaps framing the tie knot
    for s in (-1, 1):
        p_col, n_col = coat_front(s * 28.0, 514.0, push=7.0)
        mat_c, _, _, _ = basis_from_forward(n_col)
        g.box(
            p_col,
            (35.0, 22.0, 6.8),
            2.2,
            ICING_HI,
            "Root",
            rot=mat_c @ rotation(z=s * -24),
        )

    # Bold plump chocolate Windsor tie knot + wide tapered blade + gleaming gold tie stud!
    p_knot, _ = coat_front(0.0, 494.0, push=12.5)
    g.egg(p_knot, (21.5, 13.5, 18.0), COAT_MID, "Root", 12, 8)
    p_tie_hi, _ = coat_front(0.0, 466.0, push=12.0)
    p_tie_mid, _ = coat_front(0.0, 434.0, push=11.0)
    p_tie_bot, _ = coat_front(0.0, 404.0, push=9.0)
    g.tube(
        [p_knot - V((0, 0, 10)), p_tie_hi, p_tie_mid, p_tie_bot],
        [(14.5, 7.5), (22.0, 8.5), (25.0, 8.0), (14.0, 6.5)],
        lambda t, a: tint(COAT_DK, COAT_HI, 0.35 + 0.42 * (1.0 - t)),
        "Root",
        n=10,
        steps=2,
    )
    # Gleaming gold tie pin stud
    g.egg(p_tie_hi + V((0, -8.5, 4.0)), (5.6, 4.5, 5.6), GOLD_HI, "Root", 8, 5)

    # Wide notched diamond-waffle lapels (both sides)
    for s in (-1, 1):
        add_notched_waffle_lapel(g, s)

    # Snug golden shoulder epaulettes molded cleanly to shoulder slope
    for s in (-1, 1):
        ep_c = V((s * 108.0, 2.0, 520.0))
        ep_rot = rotation(y=s * -22)
        g.egg(ep_c - V((0, 0, 3.5)), (44.0, 26.0, 11.0), GOLD_DK, "Root", 12, 6, rot=ep_rot)
        g.egg(ep_c + V((0, 0, 3.0)), (41.0, 23.0, 11.5), GOLD_MID, "Root", 12, 6, rot=ep_rot)
        g.egg(ep_c + ep_rot @ V((-s * 24.0, -4.0, 11.0)), 5.8, GOLD_HI, "Root", 8, 5)

    # ── 5. Buttons, Pocket Flaps & Candy Medals ──────────────────────────────
    # 4 Golden double-breasted buttons
    for bx in (-46.0, 8.0):
        for bz in (368.0, 324.0):
            pb, nb = coat_front(bx, bz, push=4.5)
            mat_b, rv, uv, fv = basis_from_forward(nb)
            g.egg(pb, (10.5, 10.5, 7.0), GOLD_MID, "Root", 9, 5, rot=mat_b)
            g.egg(pb + fv * 5.2 - rv * 2.5 + uv * 2.5, 3.0, GOLD_HI, "Root", 6, 4)

    # 2 Rose-pink candy buttons on left chest (+X)
    for bz in (366.0, 324.0):
        pb, nb = coat_front(52.0, bz, push=4.5)
        mat_b, rv, uv, fv = basis_from_forward(nb)
        g.egg(pb, (10.0, 10.0, 7.0), PINK_BTN, "Root", 9, 5, rot=mat_b)
        g.egg(pb + fv * 5.2 - rv * 2.5 + uv * 2.5, 2.8, PINK_HI, "Root", 6, 4)

    # 2 Striped military candy medals on upper left chest (+X)
    add_chest_medal(g, 82.0, 444.0, [RIBBON_RED, WHITE, RIBBON_RED], MEDAL_BLUE, MEDAL_BLUE_HI)
    add_chest_medal(g, 114.0, 442.0, [RIBBON_GREEN, RIBBON_GOLD, RIBBON_GREEN], MEDAL_ORANGE, MEDAL_ORANGE_HI)

    # 2 Gold-trimmed hip pocket flaps (cleanly separated above hem!)
    for s in (-1, 1):
        add_pocket_flap(g, s)

    # ── 6. Right Arm (-X), Snug Cuffs, Hand & Hero Peppermint Walking Cane ───
    knob_c = V((-214.0, -66.0, 306.0))
    r_arm_pts = [
        V((-104.0, 2.0, 490.0)),
        V((-154.0, -18.0, 424.0)),
        V((-188.0, -48.0, 368.0)),
    ]
    g.tube(
        r_arm_pts,
        [(36.0, 34.0), (32.0, 30.0), (33.0, 31.0)],
        lambda t, a: tint(COAT_DK, COAT_HI, smooth(0.35 + 0.45 * max(0.0, cos(a)) + 0.2 * (1.0 - t))),
        "Root",
        n=12,
        steps=2,
    )
    # Snug tailored turned-back cuff on right wrist
    wrist_dir = (r_arm_pts[-1] - r_arm_pts[-2]).normalized()
    mat_w, rw, uw, fw = basis_from_forward(wrist_dir)
    cuff_c = r_arm_pts[-1] - fw * 10.0
    g.tube(
        [cuff_c - fw * 18.0, cuff_c + fw * 16.0],
        [(34.0, 32.0), (36.5, 34.5)],
        COAT_MID,
        "Root",
        n=12,
    )
    # Gold icing cuff bands hugging cuff tightly
    g.ring(cuff_c - fw * 16.0, 33.5, 4.2, GOLD_MID, "Root", rot=mat_w, n=14, m=5)
    g.ring(cuff_c + fw * 15.0, 35.8, 4.0, GOLD_MID, "Root", rot=mat_w, n=14, m=5)
    # Mint-green oval candy gem button on upper wrist cuff + tiny gold cuff button
    gem_pos = cuff_c + V((2.0, -21.0, 25.0))
    g.egg(gem_pos, (10.5, 8.0, 7.2), GREEN_GEM, "Root", 8, 5, rot=rotation(y=34, x=-24))
    g.drop(gem_pos + V((-2.0, -4.5, 4.5)), 2.8, GREEN_HI, "Root")
    g.drop(cuff_c + V((13.0, -30.0, -9.0)), 5.4, GOLD_HI, "Root")

    # Plump gingerbread right hand resting warmly over peppermint cane knob
    hand_c = knob_c + V((3.0, 0.0, 44.0))
    g.egg(
        hand_c,
        (37.0, 31.0, 24.0),
        lambda q: tint(GINGER_EDGE, GINGER_HI, smooth(0.45 + 0.45 * q.z - 0.15 * q.y)),
        "Root",
        12,
        8,
        rot=rotation(y=-18, z=10),
    )
    g.egg(hand_c + V((25.0, -14.0, -10.0)), (14.0, 11.0, 12.0), GINGER_MID, "Root", 8, 5)

    # Hero Peppermint Walking Cane (slightly bolder 39mm swirl orb, gold collar, grounded at Z=0!)
    add_peppermint_orb(g, knob_c, radius=39.0, n=24, m=14)
    cane_top = knob_c + V((0.0, 0.0, -36.5))
    cane_bot = V((-184.0, -66.0, 0.0))
    cane_dir = (cane_bot - cane_top).normalized()
    mat_cane, _, _, _ = basis_from_forward(cane_dir)

    g.ring(cane_top + V((0, 0, 2.0)), 16.0, 5.2, GOLD_MID, "Root", rot=mat_cane, n=12, m=5)
    ferrule_top = cane_bot - cane_dir * 34.0
    g.tube(
        [cane_top, ferrule_top],
        [11.8, 9.5],
        lambda t, a: tint(CANE_DK, CANE_HI, 0.35 + 0.45 * max(0.0, -sin(a))),
        "Root",
        n=10,
    )
    g.tube(
        [ferrule_top + cane_dir * (-2.0), cane_bot + V((0, 0, 4.0))],
        [11.0, 9.5],
        GOLD_MID,
        "Root",
        n=10,
    )
    g.egg(cane_bot + V((0, 0, 5.5)), (9.5, 9.5, 5.5), GOLD_DK, "Root", 8, 4)

    # ── 7. Left Arm (+X) Tucked Jauntily Behind Back ─────────────────────────
    l_arm_pts = [
        V((104.0, 4.0, 490.0)),
        V((176.0, 24.0, 404.0)),
        V((152.0, 82.0, 352.0)),
        V((102.0, 108.0, 334.0)),
    ]
    g.tube(
        l_arm_pts,
        [(36.0, 34.0), (33.0, 31.0), (30.0, 28.0), (29.0, 27.0)],
        lambda t, a: tint(COAT_DK, COAT_HI, smooth(0.35 + 0.4 * max(0.0, -cos(a)) + 0.2 * (1.0 - t))),
        "Root",
        n=12,
        steps=2,
    )
    l_wdir = (l_arm_pts[-1] - l_arm_pts[-2]).normalized()
    mat_lw, _, _, _ = basis_from_forward(l_wdir)
    g.ring(l_arm_pts[-1] - l_wdir * 10.0, 31.0, 4.5, GOLD_MID, "Root", rot=mat_lw, n=12, m=5)
    # Second gold cuff edge peeking cleanly near the bent left wrist/hip silhouette
    l_fdir = (l_arm_pts[-2] - l_arm_pts[-3]).normalized()
    mat_lf, _, _, _ = basis_from_forward(l_fdir)
    g.ring(l_arm_pts[-2] - l_fdir * 4.0, 31.5, 4.0, GOLD_MID, "Root", rot=mat_lf, n=12, m=5)
    g.drop(l_arm_pts[-2] + V((-16.0, -14.0, -18.0)), 6.0, PINK_BTN, "Root")
    g.egg(
        l_arm_pts[-1] + l_wdir * 18.0,
        (28.0, 24.0, 22.0),
        GINGER_MID,
        "Root",
        10,
        6,
        rot=mat_lw,
    )

    # ── 8. Plump Baked Gingerbread Cookie Head ───────────────────────────────
    def head_col(q):
        edge = 1.0 - smooth(max(0.0, -q.y) * 1.15)
        col = tint(GINGER_HI, GINGER_EDGE, 0.20 + 0.60 * edge)
        col = tint(col, GINGER_HI, 0.22 * smooth(q.z * 0.9 + 0.2))
        cheek = smooth(1.0 - ((abs(q.x) - 0.52) / 0.28) ** 2 - ((q.z + 0.12) / 0.28) ** 2) * max(0.0, -q.y)
        col = tint(col, NOSE_MID, 0.24 * cheek)
        return col

    g.egg(HEAD_C, tuple(HEAD_R), head_col, "Root", n=28, m=18)

    # Two delicate, warm toasted forehead expression arcs
    for fz, span in [(744.0, 42.0), (757.0, 28.0)]:
        wpts = []
        for k in range(5):
            u = (k / 4.0) * 2.0 - 1.0
            wx = u * span
            wz = fz - 5.0 * (u * u)
            wp, _ = head_front(wx, wz, push=1.0)
            wpts.append(wp)
        g.tube(wpts, [1.2, 1.6, 1.7, 1.6, 1.2], GINGER_CREASE, "Root", n=4)

    # ── 9. Warm Expressive Eyes (add_goofy_eye), Eyebrows, Nose & Mustache ──
    for s, _suffix in SIDES:
        eye_p, _ = head_front(s * 50.0, 668.0, push=-8.6)
        look_dir = V((s * 0.12, -0.99, 0.02)).normalized()
        add_goofy_eye(
            g,
            eye_p,
            r=17.4,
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
        # Soft warm lower-lid smile crease underneath each eye
        lid_pts = []
        for u in (-1.0, 0.0, 1.0):
            lp, _ = head_front(s * 50.0 + u * 16.0, 648.0 - 3.2 * (1.0 - u * u), push=1.6)
            lid_pts.append(lp)
        g.tube(lid_pts, [1.4, 2.1, 1.4], GINGER_CREASE, "Root", n=4, steps=2)

        # Bushy arched white royal-icing eyebrows
        brow_pts = [
            head_front(s * 22.0, 706.0, push=5.5)[0],
            head_front(s * 44.0, 718.0, push=7.0)[0],
            head_front(s * 68.0, 716.0, push=6.5)[0],
            head_front(s * 88.0, 702.0, push=4.5)[0],
        ]
        g.tube(
            brow_pts,
            [(9.5, 8.5), (14.5, 11.5), (13.5, 10.5), (7.5, 6.5)],
            lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.45 + 0.50 * sin(a))),
            "Root",
            n=8,
            steps=2,
        )

    # Plump rosy baked cookie nose
    nose_p, _ = head_front(0.0, 640.0, push=10.0)
    g.egg(
        nose_p,
        (27.5, 20.5, 18.0),
        lambda q: tint(NOSE_DK, NOSE_HI, smooth(0.45 + 0.45 * q.z - 0.15 * q.y)),
        "Root",
        14,
        9,
    )

    # Magnificent full curled white royal-icing handlebar mustache!
    for s in (-1, 1):
        m_specs = [
            (s * 4.0, 617.0, 10.5, (16.5, 13.5)),
            (s * 32.0, 618.0, 12.0, (23.0, 16.0)),
            (s * 64.0, 606.0, 11.0, (19.5, 14.0)),
            (s * 92.0, 602.0, 8.5, (13.5, 10.5)),
            (s * 109.0, 614.0, 6.5, (8.2, 6.8)),
            (s * 104.0, 629.0, 5.5, (4.2, 4.0)),
        ]
        m_pts = [head_front(x, z, push=p)[0] for x, z, p, _ in m_specs]
        m_rads = [r for _, _, _, r in m_specs]
        g.tube(
            m_pts,
            m_rads,
            lambda t, a: tint(ICING_SHADE, ICING_HI, smooth(0.42 + 0.50 * sin(a))),
            "Root",
            n=9,
            steps=2,
        )
        sub_specs = [
            (s * 16.0, 608.0, 14.0, 10.5),
            (s * 48.0, 598.0, 14.0, 12.0),
            (s * 78.0, 596.0, 11.0, 8.5),
        ]
        sub_pts = [head_front(x, z, push=p)[0] for x, z, p, _ in sub_specs]
        sub_rads = [r for _, _, _, r in sub_specs]
        g.tube(sub_pts, sub_rads, ICING_HI, "Root", n=7, steps=2)

    # Cozy warm smile tucked beneath mustache
    smile_pts = [
        head_front(sx, sz, push=2.6)[0]
        for sx, sz in [(-23.0, 590.0), (-11.0, 584.0), (0.0, 582.0), (11.0, 584.0), (23.0, 590.0)]
    ]
    g.tube(smile_pts, [2.6, 3.8, 4.0, 3.8, 2.6], "5c2a16", "Root", n=5, steps=2)

    # ── 10. Golden Monocle & Snug Draped Chain (Left Eye, +X) ────────────────
    mono_c, mono_n = head_front(52.0, 668.0, push=11.0)
    mat_mono, rm, um, fm = basis_from_forward(mono_n)
    g.ring(mono_c, 35.0, 4.5, GOLD_MID, "Root", rot=mat_mono, n=22, m=7)
    g.ring(mono_c + fm * 1.4, 31.6, 2.0, GOLD_HI, "Root", rot=mat_mono, n=20, m=5)
    lug_p = mono_c + rm * 38.5
    g.egg(lug_p, 5.5, GOLD_HI, "Root", 8, 5)

    # Delicate gold chain hugging cheek contour neatly into the upper lapel/collar!
    chain_specs = [
        lug_p,
        head_front(92.0, 636.0, push=7.0)[0],
        head_front(94.0, 596.0, push=7.0)[0],
        head_front(88.0, 558.0, push=6.5)[0],
        coat_front(82.0, 530.0, push=7.0)[0],
        coat_front(89.0, 518.0, push=6.5)[0],
        coat_front(95.0, 524.0, push=5.5)[0],
    ]
    g.tube(chain_specs, 2.9, GOLD_MID, "Root", n=5, steps=2)

    # ── 11. Jaunty Chocolate Top Hat with Peppermint Band (+X Crown) ─────────
    hat_base, _ = head_surface_dir((0.40, -0.02, 0.91), push=-10.0)
    hat_rot = rotation(y=21.0, x=-4.0)

    # Sculpted curved chocolate brim (slightly bolder ~1.07x scale!)
    brim_profile = [
        (38.0, -5.5, COAT_DK),
        (60.0, -7.0, COAT_DK),
        (84.0, -2.0, COAT_MID),
        (90.0, 6.0, COAT_HI),
        (83.0, 9.5, COAT_HI),
        (60.0, 5.5, COAT_MID),
        (45.0, 6.0, COAT_DK),
    ]
    brim_rows = []
    for r_b, z_b, col_b in brim_profile:
        row = []
        for a in angles(22):
            ca, sa = cos(a), sin(a)
            side_curl = 5.5 * (ca * ca) * max(0.0, (r_b - 52.0) / 38.0)
            q = V((r_b * ca, r_b * 0.95 * sa, z_b + side_curl))
            row.append(g.point(hat_base + hat_rot @ q, col_b, "Root"))
        brim_rows.append(row)
    g.loft(brim_rows)

    # Flared Victorian stovepipe chocolate crown
    crown_sections = [
        (4.0, 49.0, COAT_DK),
        (28.0, 50.5, COAT_MID),
        (72.0, 56.0, COAT_MID),
        (108.0, 62.0, COAT_HI),
        (116.0, 58.5, COAT_HI),
        (118.0, 47.0, COAT_MID),
    ]
    crown_rows = []
    for zc, rc, col_c in crown_sections:
        row = []
        for a in angles(22):
            ca, sa = cos(a), sin(a)
            lit = smooth(0.35 + 0.45 * (-sa) + 0.25 * (zc / 118.0))
            col = tint(COAT_DK, col_c, 0.35 + 0.65 * lit)
            q = V((rc * ca, rc * 0.95 * sa, zc))
            row.append(g.point(hat_base + hat_rot @ q, col, "Root"))
        crown_rows.append(row)
    g.loft(crown_rows)

    # Crisp diagonal red-and-white peppermint candy-cane striped hatband
    add_striped_hatband(g, hat_base, hat_rot, r_bot=51.0, r_top=52.2, z0=7.0, z1=30.0, n=22)
    g.ring(hat_base + hat_rot @ V((0, 0, 30.0)), 52.0, 2.2, COAT_DK, "Root", rot=hat_rot, n=20, m=5)

    g.export_showcase(target_height=940, ground=True)


if __name__ == "__main__":
    build()
