"""Tê Giác Kẹo (rhino) — 2★ Hiếm Showcase Static 3D Model v2 (zero decimation).

Matches approved CandyShowcase standard (raw_tris <= 18,000, ZERO decimation):
- Heavily armored chocolate-bar barrel rhinoceros with broad frosted shoulder hump
- Seamless curved golden waffle-cone main horn (balanced 1:1 diamond UV, zero seam)
  w/ snug peppermint ring collar + plump high-contrast 3-band candy-corn rear horn
- Crisp candy-cane cheek curls clear of horn collar, determined V-arch white icing brows,
  larger expressive brown lens-cap eyes
- Pink-frosted cup ears with base collars & scalloped inner-edge rims
- Prominent forehead waffle plate, tight peppermint neck collar, quilted chocolate-bar armor
- Shoulder shield waffle plates w/ flush icing rim + sprinkle-dusted cookie domes w/ slim
  tangent-aligned rainbow sprinkles & scalloped icing drip hem
- Mid-flank gumdrop chocolate strip, square waffle + sugared biscuit plates over dripping icing
- Smoothly blended rear cookie haunch dome w/ flush icing arch, candy buttons & gumdrops
- 4 sturdy pillar legs: tall bold waffle thigh plates, round chocolate-chip cookie kneecaps,
  icing ankle frills, beveled chocolate-bar shin cuffs, candy-studded feet & chubby biscuit toes
- 3-strand twisted dark-chocolate braided tail with berry-pink tie ring & brush tuft

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) tilts front (-Y) UP.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

from mathutils import Matrix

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
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_candy_corn,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sprinkle_pill,
    add_twisted_rope,
)

# ── Palette matched closely to rhino_x.png ────────────────────────────────────
CHOCO_BODY_DK = "462112"
CHOCO_BODY = "68371f"
CHOCO_BODY_LT = "864d2d"
CHOCO_MUZZLE = "8c5434"
CHOCO_MUZZLE_DK = "5a2e19"
CHOCO_TRENCH = "3f1d10"
CHOCO_CHIP = "34160b"

WAFER_TOP = "f4c977"
WAFER_MID = "dea350"
WAFER_EDGE = "a8682f"
WAFER_DEEP = "7b471f"

SUGAR_LT = "f9e0a2"
SUGAR_RIM = "b67d3b"

COOKIE_LT = "e8a860"
COOKIE_MID = "c88040"
COOKIE_DK = "8a4e24"
TOE_LT = "f2c27e"
TOE_DK = "b47439"

ICING = "fff8f0"
ICING_SH = "e1cfc0"
EAR_PINK = "f298b2"
EAR_PINK_HI = "ffc4d6"
TAIL_TIE = "cf4c6c"

GUMDROP_PALETTE = [
    ("ef445c", "ffb0be"),  # red / berry
    ("ffc824", "fff2ae"),  # yellow
    ("ff7820", "ffd09e"),  # orange
    ("9860e2", "dcc0ff"),  # purple
    ("4cc466", "b8f4c4"),  # green
    ("42a4f0", "b4e2ff"),  # blue
    ("f2689e", "ffc8de"),  # pink
]

DOT_COLORS = ["ef445c", "ffc824", "46c466", "42a0ee", "f2689e", "ff7c22", "9860e2"]
SPRINKLE_COLORS = ["f05678", "4ec8ec", "ffd23c", "52d078", "ff8838", "b07cf0", "fff4df"]


def ellip_pt_norm(center, radii, u, v, shape=1.0):
    """Point and approximate outward normal on a superellipsoid."""
    cx, cy, cz = center
    rx, ry, rz = radii
    cu, su = cos(u), sin(u)
    cv, sv = cos(v), sin(v)
    d = V((cu * cv, su * cv, sv))

    def spow(val, p):
        return (1.0 if val >= 0 else -1.0) * (abs(val) ** p)

    pos = V((cx + spow(d.x, shape) * rx, cy + spow(d.y, shape) * ry, cz + spow(d.z, shape) * rz))
    nrm = V((d.x / max(1.0, rx), d.y / max(1.0, ry), d.z / max(1.0, rz))).normalized()
    return pos, nrm


def frame_on_normal(nrm, up_hint=Z):
    """Orthonormal basis with local +Z = nrm, local +Y ~ up_hint."""
    f = V(nrm).normalized()
    hint = V(up_hint)
    if abs(f.dot(hint)) > 0.92:
        hint = Y if abs(f.y) < 0.9 else X
    r = hint.cross(f).normalized()
    u = f.cross(r).normalized()
    return Matrix((r, u, f)).transposed(), r, u, f


def add_sleek_gumdrop(g, pos, rot_mat, r_xy, h, col_base, col_hi):
    """Low-poly plump glossy jelly gumdrop with painted specular crest (zero extra dot mesh!)."""
    pos = V(pos)
    rm = rot_mat if rot_mat is not None else rotation()
    g.egg(
        pos,
        (r_xy, r_xy, h),
        lambda q, cb=col_base, ch=col_hi: tint(
            tint(cb, ch, smooth(q.z * 0.9 + 0.25)),
            "ffffff",
            0.55 * max(0.0, 1.0 - ((q.x - 0.30) ** 2 + (q.y + 0.34) ** 2 + (q.z - 0.56) ** 2) * 3.8),
        ),
        "Root",
        n=7,
        m=4,
        rot=rm,
        shape=0.86,
    )


def add_sleek_button(g, pos, nrm, r=12.5, col="ef445c", thick=9.0):
    """Glossy M&M / Smarties candy button seated flat on normal (painted highlight, zero extra mesh!)."""
    rm, _, _, fwd_v = frame_on_normal(nrm)
    p = V(pos) + fwd_v * (thick * 0.20)
    g.egg(
        p,
        (r, r, thick * 0.62),
        lambda q, c=col: tint(
            c,
            "ffffff",
            0.62 * max(0.0, 1.0 - ((q.x + 0.25) ** 2 + (q.y - 0.28) ** 2 + (q.z - 0.72) ** 2) * 4.5),
        ),
        "Root",
        n=7,
        m=4,
        rot=rm,
    )


def add_curved_waffle_plate(
    g,
    center,
    rot_mat,
    sx,
    sy,
    thick,
    curve_x=0.0,
    curve_y=0.0,
    nx=3,
    ny=3,
    uv_step=24.0,
    top_col=WAFER_TOP,
    edge_col=WAFER_EDGE,
    shield_taper=0.0,
    holes=False,
    sugar_specks=False,
):
    """Curved beveled armor plate wrapping gently onto parent surface (+Z outward)."""
    center = V(center)
    hx, hy = sx * 0.5, sy * 0.5

    def warp(lx, ly, lz):
        tx = lx / max(1.0, hx)
        ty = ly / max(1.0, hy)
        taper = 1.0 - shield_taper * (0.16 * (1.0 - ty) * 0.5 + 0.16 * max(0.0, ty) ** 2)
        wx = lx * taper
        wy = ly + (shield_taper * 14.0 * (1.0 - tx * tx) if ty > 0 else 0.0)
        wz = lz - curve_x * (tx * tx) - curve_y * (ty * ty)
        return V((wx, wy, wz))

    top_verts = []
    for iy in range(ny + 1):
        ty = -1.0 + 2.0 * iy / ny
        row = []
        for ix in range(nx + 1):
            tx = -1.0 + 2.0 * ix / nx
            lx, ly = tx * hx, ty * hy
            edge_dist = max(abs(tx), abs(ty))
            lz = thick * (0.95 if edge_dist < 0.99 else 0.55)
            uv = pastry(lx, ly, uv_step, holes=holes) if uv_step else (0.5, 0.07)
            if sugar_specks and ((ix + iy * 3) % 2 == 0):
                col = tint(SUGAR_LT, WHITE, 0.38)
            elif edge_dist >= 0.99:
                col = edge_col
            else:
                col = tint(WAFER_MID if not holes else COOKIE_MID, top_col, smooth(0.5 + 0.35 * ty))
            row.append(g.point(center + rot_mat @ warp(lx, ly, lz), col, "Root", uv))
        top_verts.append(row)

    for iy in range(ny):
        for ix in range(nx):
            g.faces.append((top_verts[iy][ix], top_verts[iy][ix + 1], top_verts[iy + 1][ix + 1], top_verts[iy + 1][ix]))

    perim_coords = []
    for ix in range(nx + 1):
        perim_coords.append((-1.0 + 2.0 * ix / nx, -1.0))
    for iy in range(1, ny + 1):
        perim_coords.append((1.0, -1.0 + 2.0 * iy / ny))
    for ix in range(nx - 1, -1, -1):
        perim_coords.append((-1.0 + 2.0 * ix / nx, 1.0))
    for iy in range(ny - 1, 0, -1):
        perim_coords.append((-1.0, -1.0 + 2.0 * iy / ny))

    outer_top = []
    outer_bot = []
    for tx, ty in perim_coords:
        lx, ly = tx * hx, ty * hy
        p_top = center + rot_mat @ warp(lx, ly, thick * 0.55)
        p_bot = center + rot_mat @ warp(lx * 1.03, ly * 1.03, -thick * 0.65)
        outer_top.append(g.point(p_top, edge_col, "Root"))
        outer_bot.append(g.point(p_bot, WAFER_DEEP if not holes else COOKIE_DK, "Root"))

    m = len(perim_coords)
    for i in range(m):
        j = (i + 1) % m
        g.faces.append((outer_top[i], outer_bot[i], outer_bot[j], outer_top[j]))

    return warp


def add_cookie_disc(g, center, nrm, r=36.0, thick=22.0):
    """Round golden chocolate-chip cookie kneecap with crisp embedded dark chips."""
    rm, _, _, _ = frame_on_normal(nrm)
    c = V(center)
    rows = []
    for s_r, lz, col in [
        (0.92, -thick * 0.34, COOKIE_DK),
        (1.02, thick * 0.16, COOKIE_DK),
        (0.98, thick * 0.66, COOKIE_MID),
        (0.76, thick * 0.88, COOKIE_LT),
    ]:
        row = []
        for a in angles(12):
            sc = 1.0 + 0.03 * cos(6 * a)
            lx = r * s_r * sc * cos(a)
            ly = r * s_r * sc * sin(a)
            uv = pastry(lx, ly, 20, holes=True) if lz > thick * 0.4 else (0.5, 0.07)
            row.append(g.point(c + rm @ V((lx, ly, lz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    for fx, fy, fr in [
        (0.18, 0.28, 0.15),
        (-0.36, 0.28, 0.14),
        (-0.22, -0.38, 0.16),
        (0.40, -0.22, 0.13),
        (0.04, -0.02, 0.12),
        (0.02, 0.56, 0.11),
    ]:
        cp = c + rm @ V((fx * r, fy * r, thick * 0.86))
        g.egg(cp, (r * fr, r * fr, thick * 0.22), CHOCO_CHIP, "Root", 5, 3, rot=rm)


def add_icing_blob_cap(
    g,
    center,
    radii,
    n=16,
    m=6,
    drip_freq=7,
    drip_amp=0.14,
    rot=None,
    edge_lat=-0.04,
):
    """Smooth creamy white frosting cap hugging parent dome with scalloped drip rim."""
    center = V(center)
    rx, ry, rz = radii
    rm = rot if rot is not None else rotation()
    rows = []
    for j in range(m):
        frac = j / (m - 1)
        row = []
        for a in angles(n):
            drip = drip_amp * sin(drip_freq * a + 0.5) + 0.05 * cos((drip_freq - 2) * a)
            lat_lo = edge_lat + drip
            lat = lat_lo + (pi * 0.46 - lat_lo) * frac
            lip = 1.055 if j == 0 else (1.075 if j == 1 else 1.0)
            q = V((rx * lip * cos(a) * cos(lat), ry * lip * sin(a) * cos(lat), rz * sin(lat)))
            col = tint(ICING_SH, ICING, smooth(frac * 1.35))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_waffle_cone_horn(g, n_seg=14):
    """Massive curved golden waffle-cone front horn with seamless 1:1 diamond crosshatch UV."""
    ctrl = [
        V((0, -408, 336)),
        V((0, -448, 392)),
        V((0, -482, 470)),
        V((0, -498, 560)),
        V((0, -494, 650)),
        V((0, -478, 728)),
    ]
    rads = [66, 57, 45, 32, 18, 4.5]
    pts = spline(ctrl, 2)
    rs = [v.x for v in spline([V((r, 0, 0)) for r in rads], 2)]

    # Build open seam-duplicated grid so UV wraps smoothly (6 exact tiles around, 5.1 tiles tall!)
    grid = []
    arc = 0.0
    prev_p = pts[0]
    for i, (p, r) in enumerate(zip(pts, rs)):
        if i > 0:
            arc += (p - prev_p).length
        prev_p = p
        p_prev = pts[max(0, i - 1)]
        p_next = pts[min(len(pts) - 1, i + 1)]
        tang = (p_next - p_prev).normalized()
        side = X
        fwd = tang.cross(side).normalized()
        t = i / max(1, len(pts) - 1)
        col = WAFER_EDGE if i == 0 else tint(WAFER_MID, WAFER_TOP, smooth(t * 1.25 + 0.12))
        v_coord = min(0.475, max(0.165, 0.165 + 0.31 * (arc / 418.0)))
        row = []
        for k in range(n_seg + 1):
            frac_u = k / n_seg
            a = tau * frac_u
            # Exactly 6.0 pattern cells around circumference (6 / 16 = 0.375) -> seamless 1:1 diamonds!
            u_coord = 0.5 + frac_u * (6.0 / 16.0)
            pos = p + (cos(a) * side + sin(a) * fwd) * r
            row.append(g.point(pos, col, "Root", (u_coord, v_coord)))
        grid.append(row)

    for i in range(len(grid) - 1):
        for k in range(n_seg):
            g.faces.append((grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]))
    # Cap tip cleanly
    tip_c = g.point(pts[-1] + V((0, 1, 2)), WAFER_TOP, "Root", (0.5, 0.32))
    for k in range(n_seg):
        g.faces.append((grid[-1][k], grid[-1][k + 1], tip_c))


def build():
    g = CandyShowcase("rhino", triangle_budget=18000)

    # ── 1. Massive Barrel Torso, Broad Shoulder Hump & Blended Rump ───────────
    torso_c = (0, 32, 312)
    torso_r = (170, 272, 166)
    g.egg(
        torso_c,
        torso_r,
        lambda q: tint(CHOCO_BODY_DK, CHOCO_BODY_LT, smooth(0.42 + 0.45 * q.z - 0.12 * q.y)),
        "Root",
        n=18,
        m=10,
        shape=0.90,
    )

    # Broad deep chest bridge connecting torso into neck
    g.egg(
        (0, -148, 294),
        (146, 124, 130),
        lambda q: tint(CHOCO_BODY_DK, CHOCO_BODY, smooth(0.5 + 0.4 * q.z)),
        "Root",
        n=12,
        m=7,
    )

    # Broad shoulder hump (gingerbread dome smoothly bridged into neck & back)
    hump_c = V((0, -88, 418))
    hump_r = (144, 134, 84)
    hump_rot = rotation(x=10)  # gentle forward tilt
    g.egg(
        hump_c,
        hump_r,
        lambda q: tint(COOKIE_DK, COOKIE_MID, smooth(0.4 + 0.5 * q.z)),
        "Root",
        n=14,
        m=8,
        rot=hump_rot,
        uv=lambda q: pastry(q.x, q.y, 26, holes=True),
    )
    # Tight-hugging scalloped white icing cap over the top of the shoulder hump
    add_icing_blob_cap(
        g,
        hump_c + V((0, 0, 10)),
        (145, 132, 76),
        n=16,
        m=6,
        drip_freq=7,
        drip_amp=0.14,
        rot=hump_rot,
        edge_lat=-0.06,
    )

    # Colorful jelly gumdrops seated deeply onto the frosted shoulder hump
    hump_drop_angles = [
        (0.0, 1.38),
        (-0.58, 0.94),
        (0.58, 0.94),
        (-1.45, 0.80),
        (1.45, 0.80),
        (-2.35, 0.86),
        (2.35, 0.86),
        (3.14, 0.92),
        (0.0, 0.68),
    ]
    for idx, (u_a, v_a) in enumerate(hump_drop_angles):
        p_loc, n_loc = ellip_pt_norm((0, 0, 10), (144, 131, 75), u_a, v_a)
        p_s = hump_c + hump_rot @ p_loc
        n_s = (hump_rot @ n_loc).normalized()
        rm, _, _, _ = frame_on_normal(n_s)
        cb, ch = GUMDROP_PALETTE[idx % len(GUMDROP_PALETTE)]
        add_sleek_gumdrop(g, p_s + n_s * 1.5, rm, 16.5, 15.0, cb, ch)

    # ── 2. Back Chocolate-Bar Armor Grid (3x4 + rear spine ridge gumdrops) ────
    back_y = [22, 78, 134, 188]
    for iy, by in enumerate(back_y):
        for ix in (-1, 0, 1):
            x_est = ix * 66
            z_est = torso_c[2] + torso_r[2] * sqrt(
                max(0.15, 1.0 - (x_est / torso_r[0]) ** 2 - ((by - torso_c[1]) / torso_r[1]) ** 2)
            )
            p_s = V((x_est, by, z_est - 2))
            n_s = V(
                (x_est / torso_r[0] ** 2, (by - torso_c[1]) / torso_r[1] ** 2, (z_est - torso_c[2]) / torso_r[2] ** 2)
            ).normalized()
            rm, _, _, _ = frame_on_normal(n_s, up_hint=Y)
            add_chocolate_tablet(g, p_s - n_s * 6.0, rm, 58, 54, depth=18, normal_axis="z", normal_sign=1)
            if ix == 0 and iy < 3:
                cb, ch = GUMDROP_PALETTE[iy % len(GUMDROP_PALETTE)]
                add_sleek_gumdrop(g, p_s + n_s * 15.5, rm, 14.5, 13.5, cb, ch)

    # ── 3. Blended Rear Rump Cookie Dome + Flush Icing Arch + Gumdrops ────────
    rump_c = V((0, 214, 344))
    rump_r = (146, 114, 112)
    g.egg(
        rump_c,
        rump_r,
        lambda q: tint(COOKIE_DK, COOKIE_MID, smooth(0.45 + 0.5 * q.z)),
        "Root",
        n=12,
        m=8,
        uv=lambda q: pastry(q.x, q.y, 26, holes=True),
    )
    # Flush scalloped icing arch projected EXACTLY onto the front-upper rump ellipsoid surface
    rump_trim = []
    rump_trim_r = []
    for k in range(11):
        ang = radians(-76 + k * 15.2)
        lx = 136 * sin(ang)
        lz = 104 * cos(ang)
        ly = -sqrt(max(0.06, 1.0 - (lx / rump_r[0]) ** 2 - (lz / rump_r[2]) ** 2)) * rump_r[1] * 0.56 - 10
        rump_trim.append(rump_c + V((lx, ly, lz)))
        rump_trim_r.append(11.5 if k % 2 == 0 else 8.0)
    g.tube(rump_trim, rump_trim_r, ICING, "Root", n=6, steps=1)

    # Colorful gumdrops & rear candy studs so the back view pops!
    rump_drop_uvs = [
        (1.57, 1.05),   # top center
        (1.05, 0.85),   # top left
        (2.09, 0.85),   # top right
        (0.65, 0.52),   # rear-left upper
        (2.49, 0.52),   # rear-right upper
        (1.57, 0.45),   # rear center above tail
        (1.18, 0.12),   # rear-left lower flank
        (1.96, 0.12),   # rear-right lower flank
    ]
    for idx, (u_a, v_a) in enumerate(rump_drop_uvs):
        p_s, n_s = ellip_pt_norm(rump_c, rump_r, u_a, v_a)
        rm, _, _, _ = frame_on_normal(n_s)
        cb, ch = GUMDROP_PALETTE[(idx + 2) % len(GUMDROP_PALETTE)]
        add_sleek_gumdrop(g, p_s + n_s * 1.0, rm, 14.0, 12.5, cb, ch)

    # ── 4. Armored Neck Ruff (chocolate-bar collar wrapping behind head) ──────
    neck_c = V((0, -210, 342))
    g.egg(neck_c, (134, 82, 122), CHOCO_BODY_DK, "Root", n=10, m=6)
    for ring_y, rx_n, rz_n, count_n in [(-186, 144, 122, 10), (-230, 130, 112, 9)]:
        for k in range(count_n):
            ang = radians(-135 + k * (270.0 / (count_n - 1)))
            x_t = rx_n * sin(ang)
            z_t = 342 + rz_n * cos(ang)
            p_t = V((x_t, ring_y, z_t))
            n_t = V((x_t / rx_n, -0.18, (z_t - 342) / rz_n)).normalized()
            rm, _, _, _ = frame_on_normal(n_t, up_hint=Y)
            add_chocolate_tablet(g, p_t - n_t * 8.0, rm, 54, 52, depth=16, normal_axis="z", normal_sign=1)

    # ── 5. Flank Armor Zones (Both Sides: L = +X, R = -X) ─────────────────────
    for s, _ in SIDES:
        # ZONE 1a: Big shield-shaped shoulder waffle plate w/ FLUSH white frosting border
        sh_pos = V((s * 158, -104, 342))
        sh_nrm = V((s * 0.94, -0.22, 0.22)).normalized()
        sh_rm, _, _, _ = frame_on_normal(sh_nrm, up_hint=Z)
        sh_warp = add_curved_waffle_plate(
            g,
            sh_pos,
            sh_rm,
            132,
            138,
            thick=17,
            curve_x=18,
            curve_y=16,
            nx=3,
            ny=3,
            uv_step=26.0,
            shield_taper=0.75,
        )
        # Frosting rim computed directly via sh_warp so it hugs the waffle edge with ZERO gap!
        sh_rim_local = [
            (-s * 60, -18, 12),
            (-s * 62, 26, 13),
            (-s * 44, 62, 13),
            (s * 0, 68, 12),
        ]
        if s < 0:
            sh_rim_local.reverse()
        sh_rim_pts = [sh_pos + sh_rm @ sh_warp(lx, ly, lz) for lx, ly, lz in sh_rim_local]
        g.tube(sh_rim_pts, [10.5, 12.5, 11.5, 9.5], ICING, "Root", n=6, steps=2)

        # ZONE 1b: Lower shoulder rounded gingerbread dome + slim tangent sprinkles + drip hem
        dom_c = V((s * 150, -110, 264))
        dom_r = (58, 92, 66)
        g.egg(
            dom_c,
            dom_r,
            lambda q: tint(COOKIE_DK, COOKIE_MID, smooth(0.4 + 0.5 * q.z)),
            "Root",
            n=12,
            m=7,
            uv=lambda q: pastry(q.y, q.z, 26, holes=True),
        )
        drip_pts = []
        drip_rads = []
        for k in range(9):
            ang = radians(-70 + k * 17.5)
            dy = 82 * sin(ang)
            dz = -26 - 8 * abs(cos(ang)) + (4.5 if k % 2 == 0 else -3.5)
            dx = s * (42 * cos(ang) + 8)
            drip_pts.append(dom_c + V((dx, dy, dz)))
            drip_rads.append(10.5 if k % 2 == 0 else 7.8)
        g.tube(drip_pts, drip_rads, ICING, "Root", n=6, steps=1)

        # Slim rainbow jimmies tangent to the curved dome surface!
        spr_offsets = [
            (-54, 24, 28), (-32, 32, -36), (-10, 24, 22), (14, 34, -28),
            (36, 26, 38), (54, 12, -24), (-44, 4, -42), (-20, 8, 25),
            (6, 10, -30), (30, 4, 34), (48, -6, -26), (-30, -10, 38),
            (-4, -10, -24), (20, -12, 32),
        ]
        for idx, (dy, dz, tilt_deg) in enumerate(spr_offsets):
            vy = dy / dom_r[1]
            vz = dz / dom_r[2]
            vx = s * sqrt(max(0.08, 1.0 - vy * vy - vz * vz))
            sp_pos = dom_c + V((vx * dom_r[0], dy, dz))
            sp_nrm = V((vx / dom_r[0], vy / dom_r[1], vz / dom_r[2])).normalized()
            _, r_v, u_v, _ = frame_on_normal(sp_nrm, up_hint=Z)
            dir_v = (r_v * cos(radians(tilt_deg)) + u_v * sin(radians(tilt_deg))) * 12.0
            add_sprinkle_pill(
                g,
                sp_pos + sp_nrm * 2.2,
                dir_v,
                SPRINKLE_COLORS[(idx + (0 if s > 0 else 3)) % len(SPRINKLE_COLORS)],
                r=3.3,
                n=4,
            )

        # ZONE 2a: Upper mid-flank chocolate-bar strip tucked tight into torso + 3 gumdrops
        for j, sy_pos in enumerate([18, 76, 134]):
            p_st = V((s * 156, sy_pos, 376))
            n_st = V((s * 0.88, 0.0, 0.47)).normalized()
            rm_st, _, _, _ = frame_on_normal(n_st, up_hint=Z)
            add_chocolate_tablet(g, p_st - n_st * 8.0, rm_st, 56, 48, depth=16, normal_axis="z", normal_sign=1)
            cb, ch = GUMDROP_PALETTE[(j * 2 + (0 if s > 0 else 1)) % len(GUMDROP_PALETTE)]
            add_sleek_gumdrop(g, p_st + n_st * 13.0, rm_st, 13.5, 12.5, cb, ch)

        # ZONE 2b: Mid-flank square waffle plate + narrow sugared biscuit plate + icing drip
        mw_pos = V((s * 168, 44, 294))
        mw_nrm = V((s * 0.98, 0.02, -0.06)).normalized()
        mw_rm, _, _, _ = frame_on_normal(mw_nrm, up_hint=Z)
        add_curved_waffle_plate(
            g, mw_pos, mw_rm, 98, 110, thick=15, curve_x=10, curve_y=12, nx=3, ny=3, uv_step=24.0
        )
        sb_pos = V((s * 166, 132, 294))
        sb_nrm = V((s * 0.96, 0.16, -0.06)).normalized()
        sb_rm, _, _, _ = frame_on_normal(sb_nrm, up_hint=Z)
        add_curved_waffle_plate(
            g,
            sb_pos,
            sb_rm,
            64,
            108,
            thick=14,
            curve_x=8,
            curve_y=12,
            nx=2,
            ny=3,
            uv_step=28.0,
            top_col=SUGAR_LT,
            edge_col=SUGAR_RIM,
            holes=True,
            sugar_specks=True,
        )
        mid_drip = [
            V((s * 166, -4, 243)),
            V((s * 170, 30, 229)),
            V((s * 169, 62, 241)),
            V((s * 169, 98, 225)),
            V((s * 167, 136, 239)),
            V((s * 162, 166, 235)),
        ]
        g.tube(mid_drip, [9.5, 14.0, 10.5, 15.0, 10.5, 9.5], ICING, "Root", n=6, steps=2)

        # ZONE 3: Vertical rear gingerbread haunch slab w/ colorful candy buttons
        hq_pos = V((s * 154, 210, 286))
        hq_nrm = V((s * 0.89, 0.44, -0.06)).normalized()
        hq_rm, _, _, _ = frame_on_normal(hq_nrm, up_hint=Z)
        add_curved_waffle_plate(
            g,
            hq_pos,
            hq_rm,
            82,
            148,
            thick=16,
            curve_x=10,
            curve_y=16,
            nx=2,
            ny=3,
            uv_step=28.0,
            top_col=COOKIE_MID,
            edge_col=COOKIE_DK,
            holes=True,
        )
        for j, (bx, bz) in enumerate([(-14, 48), (16, 26), (-10, 0), (14, -26), (-6, -50)]):
            bp = hq_pos + hq_rm @ V((bx, bz, 15))
            add_sleek_button(g, bp, hq_nrm, r=12.0, col=DOT_COLORS[(j + (0 if s > 0 else 2)) % len(DOT_COLORS)])

    # ── 6. Heavy Armored Rhino Head, Snout & Prominent Forehead Waffle Plate ──
    head_c = V((0, -298, 354))
    head_rot = rotation(x=12)
    g.egg(
        head_c,
        (124, 152, 118),
        lambda q: tint(CHOCO_BODY_DK, CHOCO_BODY_LT, smooth(0.42 + 0.50 * q.z)),
        "Root",
        n=16,
        m=9,
        rot=head_rot,
        shape=0.92,
    )

    snout_c = V((0, -424, 294))
    g.egg(
        snout_c,
        (82, 74, 62),
        lambda q: tint(CHOCO_MUZZLE_DK, CHOCO_MUZZLE, smooth(0.42 + 0.45 * q.z)),
        "Root",
        n=14,
        m=8,
        shape=0.92,
    )
    g.egg((0, -408, 250), (68, 62, 34), CHOCO_MUZZLE_DK, "Root", n=10, m=6)
    for s, _ in SIDES:
        lip_pts = [V((s * 12, -490, 272)), V((s * 42, -478, 266)), V((s * 68, -448, 274))]
        g.tube(lip_pts, [4.5, 5.5, 4.0], CHOCO_TRENCH, "Root", n=5, steps=2)
        nos_p = V((s * 44, -478, 306))
        nos_n = V((s * 0.55, -0.82, 0.16)).normalized()
        nos_rm, _, _, _ = frame_on_normal(nos_n)
        g.egg(nos_p, (18, 12, 11), CHOCO_TRENCH, "Root", 8, 5, rot=nos_rm)
        g.egg(nos_p + nos_n * 3.0 + V((0, 0, 10)), (20, 9, 8), CHOCO_MUZZLE, "Root", 7, 4, rot=nos_rm)

    # Nose bridge chocolate-bar tiles
    for by, bz, pitch in [(-374, 384, -36), (-398, 354, -46)]:
        add_chocolate_tablet(g, (0, by, bz), rotation(x=pitch), 66, 44, depth=13, normal_axis="z", normal_sign=1)

    for s, _ in SIDES:
        cheek_specs = [
            (V((s * 102, -310, 294)), V((s * 0.90, -0.34, -0.26)).normalized(), 60, 52),
            (V((s * 86, -364, 298)), V((s * 0.80, -0.58, -0.14)).normalized(), 54, 46),
            (V((s * 112, -264, 336)), V((s * 0.95, -0.24, 0.18)).normalized(), 58, 56),
            (V((s * 96, -268, 274)), V((s * 0.90, -0.28, -0.34)).normalized(), 54, 48),
            (V((s * 76, -304, 412)), V((s * 0.72, -0.38, 0.58)).normalized(), 50, 48),
        ]
        for cp, cn, sy, sz in cheek_specs:
            rm_ck, _, _, _ = frame_on_normal(cn, up_hint=Z)
            add_chocolate_tablet(g, cp - cn * 10.0, rm_ck, sy, sz, depth=15, normal_axis="z", normal_sign=1)

    # Prominent forehead waffle plate tilted cleanly forward between ears
    fh_pos = V((0, -306, 464))
    fh_rm = rotation(x=30)
    add_curved_waffle_plate(
        g, fh_pos, fh_rm, 102, 96, thick=17, curve_x=10, curve_y=8, nx=3, ny=3, uv_step=22.0
    )

    # ── 7. Iconic Horns: Seamless Waffle-Cone + Plump 3-Band Candy Corn ───────
    add_waffle_cone_horn(g, n_seg=14)

    # Analytically seated peppermint ring wrapping CLEANLY around the horn base above snout!
    # Matches exact spline tangent frame at p0=(0, -430, 366) with r_horn≈60 so ZERO clipping!
    horn_ring_c = V((0, -436, 368))
    horn_tang = V((0, -40, 56)).normalized()
    horn_side = X
    horn_fwd = horn_tang.cross(horn_side).normalized()
    r_collar = 64.0
    hc_pts = [
        horn_ring_c + (cos(tau * k / 12.0) * horn_side + sin(tau * k / 12.0) * horn_fwd) * r_collar
        for k in range(12)
    ]
    g.tube(hc_pts, [15.5] * 12, WHITE, "Root", n=9, steps=2, stripe=24, loop=True)

    # Plumper, taller, crisp 3-band candy-corn rear horn on white icing puddle!
    cc_base = V((0, -356, 408))
    cc_tip = V((0, -384, 548))
    g.egg(cc_base + V((0, 0, 4)), (54, 48, 22), ICING, "Root", n=12, m=6, rot=rotation(x=18))
    add_candy_corn(g, cc_base, cc_tip, r_base=41, n=12)

    # ── 8. Determined Eyes, Bold V-Arch Icing Brows & Clear Cheek Candy Canes ─
    for s, _ in SIDES:
        eye_c = V((s * 96, -346, 368))
        look_dir = V((s * 0.72, -0.68, 0.08)).normalized()
        add_goofy_eye(
            g,
            eye_c,
            r=26.0,
            iris_col="8c3e1c",
            iris_rim="3c180b",
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.50,
            dark_pupil=0.22,
            sclera_n=16,
            sclera_m=10,
        )
        lid_pts = [
            eye_c + V((s * 2, -28, 17)),
            eye_c + V((s * 14, -24, 24)),
            eye_c + V((s * 28, -6, 20)),
        ]
        g.tube(lid_pts, [5.5, 6.5, 5.0], CHOCO_TRENCH, "Root", n=5, steps=2)

        # Bold determined V-arch fluffy white icing eyebrow!
        brow_pts = [
            V((s * 66, -386, 392)),
            V((s * 88, -372, 412)),
            V((s * 108, -350, 412)),
            V((s * 118, -326, 398)),
        ]
        g.tube(brow_pts, [12.5, 16.5, 15.0, 11.5], ICING, "Root", n=7, steps=2)

        # Clean candy-cane cheek curl seated behind the horn collar (zero tangle!)
        cane_pts = [
            V((s * 76, -396, 326)),
            V((s * 102, -376, 326)),
            V((s * 120, -350, 338)),
            V((s * 124, -324, 360)),
            V((s * 114, -304, 380)),
            V((s * 100, -300, 386)),
        ]
        g.tube(cane_pts, [10.0, 11.5, 11.5, 10.5, 9.0, 7.5], WHITE, "Root", n=7, steps=2, stripe=20)
        g.egg(cane_pts[-1], 7.8, "e04252", "Root", 6, 4)

    # ── 9. Pointed Cup Ears with Pink Frosting Collars & Welded Scalloped Rims ─
    for s, _ in SIDES:
        ear_base = V((s * 82, -238, 446))
        ear_tip = V((s * 144, -220, 562))
        g.ring(
            ear_base + V((s * 6, 0, 8)),
            major_r=28,
            minor_r=10.5,
            c=EAR_PINK,
            rot=rotation(x=18, y=s * 34),
            n=10,
            m=5,
        )
        ear_dir = (ear_tip - ear_base).normalized()
        ear_rm, _, _, _ = frame_on_normal(ear_dir, up_hint=-Y)
        rows = []
        for frac, rx_e, ry_e, col in [
            (0.0, 26, 20, CHOCO_BODY),
            (0.32, 36, 24, CHOCO_BODY_LT),
            (0.68, 28, 18, CHOCO_BODY_LT),
            (0.95, 10, 8, EAR_PINK_HI),
        ]:
            c_e = ear_base.lerp(ear_tip, frac)
            row = []
            for a in angles(10):
                lx = rx_e * cos(a)
                ly = ry_e * sin(a)
                if ly < 0:
                    ly *= 0.48
                p_e = c_e + ear_rm @ V((lx, ly, 0))
                is_rim = frac > 0.25 and abs(sin(a)) < 0.28
                row.append(g.point(p_e, EAR_PINK_HI if is_rim else col, "Root"))
            rows.append(row)
        g.loft(rows)
        # Welded pink frosting rim computed EXACTLY along the outer lip (a=pi -> 0 -> pi) of ear loft!
        ear_trim = [
            ear_base.lerp(ear_tip, 0.14) + ear_rm @ V((-s * 29, 0, 0)),
            ear_base.lerp(ear_tip, 0.42) + ear_rm @ V((-s * 35, 0, 0)),
            ear_base.lerp(ear_tip, 0.72) + ear_rm @ V((-s * 26, 0, 0)),
            ear_base.lerp(ear_tip, 0.96) + ear_rm @ V((0, 0, 0)),
            ear_base.lerp(ear_tip, 0.72) + ear_rm @ V((s * 26, 0, 0)),
            ear_base.lerp(ear_tip, 0.42) + ear_rm @ V((s * 35, 0, 0)),
            ear_base.lerp(ear_tip, 0.14) + ear_rm @ V((s * 29, 0, 0)),
        ]
        g.tube(ear_trim, [6.2, 7.5, 6.8, 6.5, 6.8, 7.5, 6.2], EAR_PINK_HI, "Root", n=6, steps=1)
        g.egg(ear_base.lerp(ear_tip, 0.42) + ear_rm @ V((0, -10, 0)), (18, 8, 30), CHOCO_TRENCH, "Root", 7, 4, rot=ear_rm)

    # ── 10. Tight Diagonal Peppermint Candy-Cane Neck Collar ──────────────────
    collar_pts = [
        V((-124, -206, 434)),
        V((-146, -222, 340)),
        V((-108, -246, 236)),
        V((0, -258, 204)),
        V((108, -246, 236)),
        V((146, -222, 340)),
        V((124, -206, 434)),
    ]
    g.tube(collar_pts, [15.5] * 7, WHITE, "Root", n=8, steps=2, stripe=26)

    # ── 11. Four Sturdy Pillar Legs (Bold Waffle + Cookie Knee + Choco Shin) ──
    leg_specs = [
        (-1, True, -122, -132, -126, -142),
        (1, True, 122, -132, 126, -142),
        (-1, False, -118, 186, -122, 192),
        (1, False, 118, 186, 122, 192),
    ]
    for s, is_front, hx, hy, fx, fy in leg_specs:
        mid_y = hy + (0 if is_front else 24)
        leg_path = [
            V((hx, hy, 258)),
            V((hx + s * 4, mid_y, 178)),
            V((fx, fy + (0 if is_front else 8), 96)),
            V((fx, fy, 42)),
        ]
        g.tube(leg_path, [62, 56, 52, 58], CHOCO_BODY, "Root", n=10, steps=2)

        # Tall bold upper leg waffle armor plates (front + outer side)
        up_p = V((fx + s * 2, fy - 48, 202)) if is_front else V((fx + s * 2, mid_y - 46, 206))
        up_n = V((s * 0.24, -0.96, 0.08)).normalized()
        up_rm, _, _, _ = frame_on_normal(up_n, up_hint=Z)
        add_curved_waffle_plate(
            g, up_p, up_rm, 72, 84, thick=14, curve_x=10, curve_y=6, nx=2, ny=2, uv_step=20.0
        )
        side_p = V((fx + s * 54, mid_y - 6, 204))
        side_n = V((s * 0.96, -0.18, 0.08)).normalized()
        side_rm, _, _, _ = frame_on_normal(side_n, up_hint=Z)
        add_curved_waffle_plate(
            g, side_p, side_rm, 60, 82, thick=13, curve_x=8, curve_y=6, nx=2, ny=2, uv_step=20.0
        )

        # Prominent round chocolate-chip cookie kneecap!
        knee_y = fy - 54 if is_front else mid_y - 48
        knee_c = V((fx + s * 10, knee_y, 134))
        knee_n = V((s * 0.28, -0.95, 0.08)).normalized()
        add_cookie_disc(g, knee_c, knee_n, r=37, thick=22)

        # Scalloped white icing ankle frill right beneath kneecap
        frill_pts = []
        for k in range(10):
            ang = tau * k / 10.0
            r_f = 54 + (4.5 if k % 2 == 0 else -2)
            frill_pts.append(V((fx + r_f * cos(ang), fy + r_f * sin(ang) * 0.95, 102)))
        g.tube(frill_pts, [9.2] * 10, ICING, "Root", n=5, steps=1, loop=True)

        # Chocolate-bar ankle/shin cuff wrapping around the leg!
        for k in range(6):
            ang = tau * (k / 6.0) - pi * 0.5
            x_c = fx + 48 * cos(ang)
            y_c = fy + 48 * sin(ang)
            n_c = V((cos(ang), sin(ang), 0.08)).normalized()
            rm_c, _, _, _ = frame_on_normal(n_c, up_hint=Z)
            add_chocolate_tablet(g, V((x_c, y_c, 74)), rm_c, 42, 38, depth=13, normal_axis="z", normal_sign=1)

        # Flared sturdy gingerbread foot grounded solidly at Z = 0
        foot_c = V((fx, fy - 4, 32))
        g.egg(
            foot_c,
            (66, 68, 34),
            lambda q: tint(COOKIE_DK, COOKIE_MID, smooth(0.3 + 0.6 * q.z)),
            "Root",
            n=12,
            m=6,
            uv=lambda q: pastry(q.x, q.y, 22, holes=True),
        )
        g.disc((fx, fy - 4, 4), 60, 62, 8, COOKIE_DK, "Root", n=12)

        # 3 chubby light biscuit toes (hooves) peeking cleanly forward/sideways, grounded at Z = 0
        for j, (dx, dy, tr) in enumerate([(-36, -50, 22), (0, -64, 25), (36, -50, 22)]):
            toe_p = V((fx + dx, fy + dy, 20))
            g.egg(
                toe_p,
                (tr, tr * 1.12, 20),
                lambda q: tint(TOE_DK, TOE_LT, smooth(0.4 + 0.55 * q.z)),
                "Root",
                n=8,
                m=5,
                uv=lambda q: pastry(q.x, q.y, 18, holes=True),
            )
            btn_p = V((fx + dx * 0.85, fy + dy * 0.72, 46))
            btn_n = V((dx * 0.012, -0.58, 0.80)).normalized()
            add_sleek_button(
                g,
                btn_p,
                btn_n,
                r=10.5,
                col=DOT_COLORS[(j + (0 if s > 0 else 2) + (0 if is_front else 1)) % len(DOT_COLORS)],
                thick=7.5,
            )

        # Slim sprinkles on outer upper leg just above kneecap
        for j, (dy_s, dz_s) in enumerate([(-18, 158), (8, 154)]):
            add_sprinkle_pill(
                g,
                V((fx + s * 56, fy + dy_s, dz_s)),
                V((0, 10, 8 if j % 2 == 0 else -8)),
                SPRINKLE_COLORS[(j + (1 if is_front else 4)) % len(SPRINKLE_COLORS)],
                r=3.2,
                n=4,
            )

    # ── 12. Braided Dark-Chocolate Tail + Berry-Pink Tie Ring + Tuft ──────────
    tail_pts = [
        V((0, 286, 336)),
        V((0, 344, 308)),
        V((8, 376, 244)),
        V((14, 386, 174)),
    ]
    add_twisted_rope(
        g,
        tail_pts,
        [20, 17, 15, 13],
        [CHOCO_BODY_DK, CHOCO_BODY, CHOCO_BODY_LT],
        turns=2.8,
        steps=3,
        n=5,
        shade_col=CHOCO_TRENCH,
    )
    tip = tail_pts[-1]
    g.ring(tip + V((0, 2, 10)), 14.5, 5.5, TAIL_TIE, n=10, m=5)
    tuft_pts = [
        tip + V((0, 2, 6)),
        tip + V((3, 8, -22)),
        tip + V((6, 16, -54)),
    ]
    g.tube(
        tuft_pts,
        [16, 22, 4.5],
        lambda t, a: tint(CHOCO_BODY_DK, CHOCO_BODY_LT, 1.0 - t * 0.4),
        "Root",
        n=8,
        steps=2,
    )

    g.export_showcase(target_height=820, ground=True)


if __name__ == "__main__":
    build()
