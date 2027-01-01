"""Tiểu Quỷ Kẹo (demon) — Showcase Static 3D Model v3 (1★ Thường, M_size).

Zero-decimation CandyShowcase rebuild closely matched to demon_x.png:
- Plump fluffy bubblegum-pink imp torso & oversized round head with crown & cheek fur tufts
- Vibrant scattered rainbow candy sprinkles embedded flush on belly, back, forehead, arms & shins
- Big wide goofy cartoon eyes (add_goofy_eye, zero bleed) harmoniously seated into face with
  thin comic socket rim, rosy oval button nose + nostrils, blush pads, wide crescent fang grin
  and playful curved sticking-out pink tongue
- Pointed concave pink/rose imp ears + twin thick S-curved curly rainbow-banded candy horns
- Continuous double-sided thick milk-chocolate vampire cape with warm caramel-lined flared
  pointed bat-collar lapels, bold cyan/coral/yellow zig-zag chevron trim, scalloped bat hem
  clearing the tail & floor cleanly, and crimson neck ribbon + bow tie
- Expansive 3-bay rainbow bat wings (bold pink arm/finger bones, ivory wrist thumb claws,
  slight 3D sweepback, and 100% manifold non-degenerate crisp-striped scalloped membranes)
- Right hand (-X) with natural elbow pose gripping a large hero 5-strand coiled rainbow swirl
  lollipop on a white stick; left hand (+X) open with 4 cute spread fingers; plump short legs
  & grounded 3-toed imp feet resting flat at Z=0
- Long curving S-scroll rainbow-ringed pink tail sweeping cleanly below/behind the cape to +X
  with a chubby glossy golden 5-pointed star tip.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; +deg pitches DOWN.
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
    basis_from_forward,
)

# ── Palette matched to demon_x.png ────────────────────────────────────────────
PINK_HI = "fcb6d0"
PINK_MAIN = "f687b0"
PINK_MID = "eb6e9b"
PINK_DEEP = "d45382"
EAR_INNER = "c94970"
EAR_DEEP = "9c2e50"

NOSE_HI = "ff8aa6"
NOSE_MAIN = "e84c70"
NOSE_DARK = "7d2038"
BLUSH_COL = "f2667f"
MOUTH_DARK = "4a1423"
LIP_DARK = "b53b5e"
TONGUE_HI = "ffa2b8"
TONGUE_MAIN = "f36c88"
TONGUE_LINE = "c94965"

EYE_RIM = "140910"
EYE_IRIS = "201019"
SOCKET_RIM = "351824"

CAPE_COLLAR_IN = "b2643a"
CAPE_COLLAR_HI = "c7784b"
CAPE_IN = "8c4826"
CAPE_IN_DK = "632f18"
CAPE_OUT = "763a1f"
CAPE_DEEP = "522412"

BOW_HI = "cc4137"
BOW_MAIN = "a02c26"
BOW_DK = "6e1a18"

CLAW_WHITE = "fffcf5"
CLAW_BASE = "e8d4d8"
STICK_WHITE = "fbf8f4"
STICK_SHADE = "e0d8d4"

STAR_HI = "ffeb7a"
STAR_MAIN = "ffc230"
STAR_RIM = "e5921c"

# Vivid rainbow candy colors (horns, wings, cape trim, lollipop, tail, sprinkles)
RB_VIOLET = "905ce8"
RB_CYAN = "46c4ee"
RB_MINT = "5cd88c"
RB_GREEN = "62d468"
RB_YELLOW = "ffe246"
RB_ORANGE = "ff8a28"
RB_CORAL = "f4565e"
RB_PINK = "f68eb6"

HORN_BANDS = [
    RB_VIOLET,
    RB_CYAN,
    RB_GREEN,
    RB_YELLOW,
    RB_ORANGE,
    RB_CORAL,
    RB_CYAN,
    RB_MINT,
    RB_YELLOW,
    RB_ORANGE,
    RB_CORAL,
    RB_VIOLET,
    RB_CYAN,
    RB_YELLOW,
]

SPRINKLE_COLS = [RB_CYAN, RB_YELLOW, RB_CORAL, RB_GREEN, RB_ORANGE, "5688f2", RB_VIOLET]


# ── Geometry Helpers ──────────────────────────────────────────────────────────
def tri_count(g):
    return g.raw_triangles()


def report_part(g, label, before):
    now = tri_count(g)
    print(f"  [tris] {label:24s}: +{now - before:5d}  (total={now:5d})")
    return now


def ellip_surface(center, rads, nx, ny, nz, inset=0.0):
    """Point and outward unit normal on an ellipsoid, shifted inward by `inset`."""
    d = V((nx, ny, nz)).normalized()
    p = V((center.x + d.x * rads.x, center.y + d.y * rads.y, center.z + d.z * rads.z))
    n = V((d.x / rads.x, d.y / rads.y, d.z / rads.z)).normalized()
    return p - n * inset, n


def add_fur_tuft(g, base, tip, r_base, col_base=PINK_MAIN, col_tip=PINK_HI, n=6):
    """Soft sculpted rounded cartoon fur spike."""
    base, tip = V(base), V(tip)
    mid = base.lerp(tip, 0.55)
    g.tube(
        [base, mid, tip],
        [r_base, r_base * 0.62, max(2.2, r_base * 0.14)],
        lambda t, a: tint(col_base, col_tip, t * 0.7),
        "Root",
        n=n,
        steps=1,
    )


def add_manifold_sheet(g, grid_pts, grid_cols, thick_grid, front_dir_fn=None):
    """Build a closed double-sided manifold 3D cloth/membrane slab from an M x N grid.

    grid_pts[i][j] = center position (i in 0..M-1, j in 0..N-1)
    grid_cols[i][j] = hex color or (col_front, col_back) where front faces +n (aligned to front_dir_fn)
    thick_grid[i][j] = local slab thickness (mm)
    front_dir_fn(p) -> preferred +front direction vector (guarantees consistent outward winding!).
    """
    M = len(grid_pts)
    N = len(grid_pts[0])

    # Compute smooth per-vertex normals and measure global winding alignment
    normals = [[V((0, -1, 0)) for _ in range(N)] for _ in range(M)]
    align_sum = 0.0
    for i in range(M):
        for j in range(N):
            i0, i1 = max(0, i - 1), min(M - 1, i + 1)
            j0, j1 = max(0, j - 1), min(N - 1, j + 1)
            du = grid_pts[i1][j] - grid_pts[i0][j]
            dv = grid_pts[i][j1] - grid_pts[i][j0]
            n = du.cross(dv)
            pref = front_dir_fn(grid_pts[i][j]) if front_dir_fn is not None else V((0, -1, 0))
            if n.length < 1e-5:
                n = pref.normalized()
            else:
                n.normalize()
                align_sum += n.dot(pref)
                if n.dot(pref) < 0.0:
                    n = -n
            normals[i][j] = n

    flip = align_sum < 0.0

    front_idx = [[0] * N for _ in range(M)]
    back_idx = [[0] * N for _ in range(M)]
    for i in range(M):
        for j in range(N):
            p = grid_pts[i][j]
            n = normals[i][j]
            h = thick_grid[i][j] * 0.5
            c_spec = grid_cols[i][j]
            cf, cb = c_spec if isinstance(c_spec, tuple) else (c_spec, c_spec)
            front_idx[i][j] = g.point(p + n * h, cf, "Root")
            back_idx[i][j] = g.point(p - n * h, cb, "Root")

    def add_quad(a, b, c, d):
        g.faces.append((a, d, c, b) if flip else (a, b, c, d))

    # Front faces (+n outward) & back faces (-n outward)
    for i in range(M - 1):
        for j in range(N - 1):
            add_quad(front_idx[i][j], front_idx[i + 1][j], front_idx[i + 1][j + 1], front_idx[i][j + 1])
            add_quad(back_idx[i][j], back_idx[i][j + 1], back_idx[i + 1][j + 1], back_idx[i + 1][j])

    # Stitch all 4 perimeter edges closed with matching outward winding
    for j in range(N - 1):
        add_quad(front_idx[0][j], front_idx[0][j + 1], back_idx[0][j + 1], back_idx[0][j])
        add_quad(front_idx[M - 1][j], back_idx[M - 1][j], back_idx[M - 1][j + 1], front_idx[M - 1][j + 1])
    for i in range(M - 1):
        add_quad(front_idx[i][0], back_idx[i][0], back_idx[i + 1][0], front_idx[i + 1][0])
        add_quad(front_idx[i][N - 1], front_idx[i + 1][N - 1], back_idx[i + 1][N - 1], back_idx[i][N - 1])


# ── Body & Head ───────────────────────────────────────────────────────────────
TORSO_C = V((0.0, 2.0, 266.0))
TORSO_R = V((124.0, 106.0, 140.0))

HEAD_C = V((0.0, -10.0, 514.0))
HEAD_R = V((132.0, 118.0, 118.0))


def torso_surface(theta, z_frac, inset=0.0):
    """Exact point & outward normal on the pear-shaped torso for angle theta (0 = -Y front)."""
    lat = z_frac * (pi * 0.5)
    c_lat = cos(lat)
    pear = 1.0 + 0.08 * sin((0.25 - z_frac) * pi) * c_lat
    z = TORSO_C.z + TORSO_R.z * sin(lat)
    rx = TORSO_R.x * c_lat * pear
    ry = TORSO_R.y * c_lat * pear
    px = sin(theta) * rx
    py = TORSO_C.y - cos(theta) * ry
    n = V((sin(theta) * c_lat, -cos(theta) * c_lat, sin(lat) * 0.85)).normalized()
    return V((px, py, z)) - n * inset, n


def build_torso_and_head(g):
    # 1. Plump pear-shaped pink torso (custom smooth loft for faithful pear silhouette)
    n_ang = 24
    n_z = 13
    rows = []
    for k in range(1, n_z):
        z_frac = -1.0 + 2.0 * (k / n_z)
        lat = z_frac * (pi * 0.5)
        c_lat = cos(lat)
        pear = 1.0 + 0.08 * sin((0.25 - z_frac) * pi) * c_lat
        z = TORSO_C.z + TORSO_R.z * sin(lat)
        rx = TORSO_R.x * c_lat * pear
        ry = TORSO_R.y * c_lat * pear
        row = []
        for a in angles(n_ang):
            ca, sa = cos(a), sin(a)
            p = V((ca * rx, TORSO_C.y + sa * ry, z))
            hi = smooth(0.54 + 0.34 * sin(lat) - 0.16 * sa)
            col = tint(PINK_MID, PINK_HI, hi * 0.74)
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    bot_pole = g.point(V((0, TORSO_C.y, TORSO_C.z - TORSO_R.z)), PINK_DEEP, "Root")
    top_pole = g.point(V((0, TORSO_C.y, TORSO_C.z + TORSO_R.z)), PINK_MAIN, "Root")
    for a_r, b_r in zip(rows, rows[1:]):
        for i in range(n_ang):
            g.faces.append((a_r[i - 1], a_r[i], b_r[i], b_r[i - 1]))
    for i in range(n_ang):
        g.faces.append((bot_pole, rows[0][i], rows[0][i - 1]))
        g.faces.append((top_pole, rows[-1][i - 1], rows[-1][i]))

    # Smooth neck bridge under bow
    g.egg((0, -4, 404), (84, 78, 34), PINK_MAIN, "Root", 16, 8)

    # 2. Oversized round fluffy pink head
    def head_col(q):
        t = smooth(0.46 + 0.36 * q.z - 0.14 * q.y)
        return tint(PINK_MID, PINK_HI, t * 0.78)

    g.egg(HEAD_C, tuple(HEAD_R), head_col, "Root", 24, 14, shape=0.96)

    # 3. Crown messy fur tuft (4 curved spikes between horns)
    tuft_specs = [
        ((-25, -14, 624), (-40, -22, 666), 14.5),
        ((-6, -16, 628), (10, -24, 680), 17.0),
        ((15, -12, 626), (34, -18, 668), 14.5),
        ((2, 8, 624), (10, 14, 660), 13.0),
    ]
    for b, t_pt, rb in tuft_specs:
        add_fur_tuft(g, b, t_pt, rb, PINK_MAIN, PINK_HI, n=6)

    # 4. Fluffy cheek & lower-torso contour fur tufts
    for s in (-1, 1):
        for (dz, dx_out, dz_tip, rb) in [
            (-16, 22, -6, 12.5),
            (-42, 18, -20, 11.0),
        ]:
            p_b, _ = ellip_surface(HEAD_C, HEAD_R, s * 0.96, -0.08, dz / HEAD_R.z, inset=10.0)
            add_fur_tuft(g, p_b, p_b + V((s * dx_out, -4, dz_tip)), rb, PINK_MAIN, PINK_HI, n=5)
        for zf, dx_o, dz_t in [(-0.26, 16, -10), (-0.50, 14, -14)]:
            p_b, _ = torso_surface(s * radians(92), zf, inset=8.0)
            add_fur_tuft(g, p_b, p_b + V((s * dx_o, -4, dz_t)), 10.5, PINK_MID, PINK_MAIN, n=5)


def build_ears(g):
    """Pointed cupped imp ears with rose-magenta concave inner hollows."""
    for s in (-1, 1):
        ear_root, _ = ellip_surface(HEAD_C, HEAD_R, s * 0.88, -0.04, 0.36, inset=14.0)
        p0 = ear_root
        p1 = ear_root + V((s * 35, 4, 24))
        p2 = ear_root + V((s * 68, 10, 48))
        p3 = ear_root + V((s * 98, 16, 74))

        spine = [p0, p1, p2, p3]
        widths = [35.0, 33.0, 20.0, 4.5]
        depths = [14.5, 13.5, 9.0, 3.5]
        rows = []
        for idx, (pt, w, d) in enumerate(zip(spine, widths, depths)):
            t = idx / (len(spine) - 1)
            tang = (p3 - p0).normalized()
            fwd = V((0, -1, 0))
            side_up = tang.cross(fwd).normalized()
            if side_up.z < 0:
                side_up = -side_up
            fwd = side_up.cross(tang).normalized()
            if fwd.y > 0:
                fwd = -fwd
            row = []
            for a in angles(10):
                ca, sa = cos(a), sin(a)
                cup = -0.35 * d * max(0.0, sa) * (1.0 - t * 0.6)
                off = side_up * (ca * w) + fwd * (sa * d + cup)
                is_inner = sa > 0.35 and 0.15 < t < 0.88
                col = tint(EAR_DEEP, EAR_INNER, 0.4 + 0.6 * t) if is_inner else tint(PINK_MAIN, PINK_HI, t * 0.5)
                row.append(g.point(pt + off, col, "Root"))
            rows.append(row)
        g.loft(rows)

        # Crisp rose inner-ear pad nestled inside cup
        in_base = ear_root + V((s * 16, -6, 10))
        in_tip = ear_root + V((s * 74, 2, 54))
        g.tube(
            [in_base, in_base.lerp(in_tip, 0.55), in_tip],
            [(14.5, 6.0), (12.0, 5.5), (3.0, 2.5)],
            lambda t, a: tint(EAR_DEEP, EAR_INNER, t),
            "Root",
            n=8,
            normal=V((0, -1, 0)),
        )
        add_fur_tuft(g, p1 + V((s * 8, 2, -24)), p1 + V((s * 24, 2, -32)), 8.0, PINK_MAIN, PINK_HI, n=5)


def build_face(g):
    """Big goofy wide eyes (harmoniously seated), oval button nose, cheek blush, fang grin & tongue."""
    # 1. Huge wide round white eyes — inset cleanly so they dome gracefully without frog-goggle bulge!
    for s, _ in SIDES:
        eye_surf, _ = ellip_surface(HEAD_C, HEAD_R, s * 0.40, -0.89, 0.22, inset=21.5)
        look_dir = V((s * 0.13, -1.0, 0.03)).normalized()
        eye_r = 35.5

        # Thin dark comic socket collar seated right at face-surface contact (strictly behind front dome)
        mat, _, _, fwd_v = basis_from_forward(look_dir)
        g.ring(eye_surf + fwd_v * 14.5, eye_r * 0.92, 3.0, SOCKET_RIM, "Root", rot=mat, n=18, m=5)

        add_goofy_eye(
            g,
            eye_surf,
            eye_r,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.44,
            dark_pupil=0.28,
            sclera_col="ffffff",
            sclera_n=18,
            sclera_m=10,
        )

        # Flush rosy cheek blush patch below outer eye corner
        blush_p, blush_n = ellip_surface(HEAD_C, HEAD_R, s * 0.67, -0.72, -0.17, inset=2.5)
        b_mat, _, _, _ = basis_from_forward(blush_n)
        g.disc(blush_p, 22.0, 13.5, 6.0, BLUSH_COL, "Root", rot=b_mat, n=14)

    # 2. Cute oval coral-pink button nose + twin tiny dark nostrils
    nose_p, nose_n = ellip_surface(HEAD_C, HEAD_R, 0.0, -0.99, -0.09, inset=2.0)
    g.egg(
        nose_p + nose_n * 5.0,
        (17.5, 11.5, 11.0),
        lambda q: tint(NOSE_MAIN, NOSE_HI, smooth(q.z * 0.9 + 0.3)),
        "Root",
        14,
        8,
    )
    g.egg(nose_p + V((-4.5, -13.0, 5.2)), (4.5, 2.2, 2.8), "ffd6e0", "Root", 7, 5)
    for s in (-1, 1):
        g.egg(nose_p + V((s * 6.2, -12.5, -2.5)), (3.2, 2.2, 2.4), NOSE_DARK, "Root", 6, 4)

    # 3. Wide happy crescent open grin conformed snugly to lower face
    m_cols = 9
    m_rows = 4
    m_grid, m_cols_c, m_thick = [], [], []
    for r_i in range(m_rows):
        v = r_i / (m_rows - 1)
        row_p, row_c, row_t = [], [], []
        for c_i in range(m_cols):
            u = -1.0 + 2.0 * (c_i / (m_cols - 1))
            z_top = 487.0 + 13.0 * (u * u)
            z_bot = 431.0 + 69.0 * (u * u)
            z = z_top * (1.0 - v) + z_bot * v
            ang_x = u * radians(34.5)
            nz_dir = (z - HEAD_C.z) / HEAD_R.z
            rem = max(0.15, sqrt(max(0.02, 1.0 - nz_dir * nz_dir)))
            nx_dir = sin(ang_x) * rem
            ny_dir = -cos(ang_x) * rem
            p_s, _ = ellip_surface(HEAD_C, HEAD_R, nx_dir, ny_dir, nz_dir, inset=-1.0)
            row_p.append(p_s)
            is_edge = r_i == 0 or r_i == m_rows - 1 or c_i == 0 or c_i == m_cols - 1
            row_c.append(LIP_DARK if is_edge else MOUTH_DARK)
            row_t.append(7.0 if is_edge else 8.5)
        m_grid.append(row_p)
        m_cols_c.append(row_c)
        m_thick.append(row_t)
    add_manifold_sheet(g, m_grid, m_cols_c, m_thick, front_dir_fn=lambda p: V((0, -1, 0)))

    # Crisp curved smile-corner upper lip arch
    upper_lip_pts = []
    for c_i in range(9):
        u = -1.0 + 2.0 * (c_i / 8.0)
        z = 489.0 + 13.5 * (u * u)
        ang_x = u * radians(36.0)
        nz_dir = (z - HEAD_C.z) / HEAD_R.z
        rem = sqrt(max(0.04, 1.0 - nz_dir * nz_dir))
        p_s, _ = ellip_surface(HEAD_C, HEAD_R, sin(ang_x) * rem, -cos(ang_x) * rem, nz_dir, inset=-3.5)
        upper_lip_pts.append(p_s)
    g.tube(upper_lip_pts, [3.0, 3.8, 4.2, 4.3, 4.3, 4.3, 4.2, 3.8, 3.0], LIP_DARK, "Root", n=6)

    # 4. Twin crisp white vampire fangs positioned cleanly under upper smile arch
    for s in (-1, 1):
        fang_base, _ = ellip_surface(HEAD_C, HEAD_R, s * 0.28, -0.93, -0.24, inset=-4.5)
        fang_tip = fang_base + V((-s * 2.5, -3.5, -24.5))
        add_sharp_tooth(g, fang_base, fang_tip, 9.6, n=7, col=WHITE, base_col="f4e8e8")

    # 5. Cute plump sticking-out pink tongue curving naturally downward over lower lip
    t_base, _ = ellip_surface(HEAD_C, HEAD_R, 0.04, -0.94, -0.49, inset=-3.0)
    t_mid = t_base + V((8.0, -10.5, -13.0))
    t_tip = t_base + V((17.0, -14.5, -33.0))
    g.tube(
        [t_base, t_mid, t_tip],
        [(18.5, 9.0), (20.5, 9.0), (12.5, 6.0)],
        lambda t, a: tint(TONGUE_MAIN, TONGUE_HI, smooth(0.35 + 0.55 * t)),
        "Root",
        n=9,
        steps=2,
        normal=V((0, -0.85, 0.52)),
    )
    g.egg(t_tip, (12.5, 6.5, 9.5), TONGUE_HI, "Root", 9, 6, rot=rotation(x=18, z=-16))
    g.tube(
        [t_base + V((2.0, -6.5, -2.0)), t_mid + V((2.5, -7.5, -1.0)), t_tip + V((-1.5, -5.5, 6.0))],
        [2.2, 2.5, 1.6],
        TONGUE_LINE,
        "Root",
        n=5,
    )


def build_horns(g):
    """Twin thick S-curved curly rainbow-banded candy horns with razor-sharp transverse rings."""
    for s in (-1, 1):
        root, _ = ellip_surface(HEAD_C, HEAD_R, s * 0.50, -0.14, 0.84, inset=14.0)

        def horn_eval(u):
            if u < 0.45:
                t = u / 0.45
                # Graceful S-rise matching demon_x.png: bows subtly out then slightly inward before spiral
                hx = root.x + s * (26.0 * sin(t * pi * 0.94) + 12.0 * t)
                hy = root.y - 3.0 * sin(t * pi)
                hz = root.z + 150.0 * t
            else:
                t = (u - 0.45) / 0.55
                # Full plush outward candy snail spiral
                ang = pi - t * (tau * 0.95)
                rad = 44.0 * (1.0 - 0.60 * (t ** 1.12))
                cx = root.x + s * (12.0 + 44.0)
                cz = root.z + 150.0 + 16.0
                hx = cx + s * cos(ang) * rad
                hy = root.y - 5.0 * t
                hz = cz + sin(ang) * rad
            r = 28.5 * (1.0 - 0.80 * (u ** 0.90))
            return V((hx, hy, hz)), max(5.2, r)

        n_bands = len(HORN_BANDS)
        n_ring = 9
        rows = []
        axis = None
        sample_list = []
        for b_idx, col in enumerate(HORN_BANDS):
            u0 = b_idx / n_bands
            u1 = (b_idx + 1) / n_bands
            u_mid = 0.5 * (u0 + u1)
            eps = 0.008 / n_bands * 6.0
            sample_list.append((u0 + eps * 0.2, col, 0.93))
            sample_list.append((u_mid, col, 1.03))
            sample_list.append((u1 - eps * 0.2, col, 0.93))

        pts = [horn_eval(u)[0] for (u, _, _) in sample_list]
        rads = [horn_eval(u)[1] * sc for (u, _, sc) in sample_list]

        for i, (p, r) in enumerate(zip(pts, rads)):
            col = sample_list[i][1]
            prev = pts[max(0, i - 1)]
            nxt = pts[min(len(pts) - 1, i + 1)]
            tang = (nxt - prev).normalized()
            if axis is None:
                axis = V((0, 1, 0)).cross(tang).normalized()
            else:
                axis = (axis - tang * axis.dot(tang)).normalized()
            other = tang.cross(axis)
            row = []
            for a in angles(n_ring):
                ca, sa = cos(a), sin(a)
                c_v = tint(col, WHITE, 0.14 * max(0.0, -other.y * sa - axis.y * ca))
                row.append(g.point(p + (ca * axis + sa * other) * r, c_v, "Root"))
            rows.append(row)
        g.loft(rows)

        tip_p, tip_r = horn_eval(1.0)
        g.egg(tip_p, tip_r * 0.95, HORN_BANDS[-1], "Root", 8, 5)


def build_cape_and_bow(g):
    """Continuous double-sided chocolate vampire cape, warm flared collar, zig-zag trim & crimson bow."""
    # Helper: for cape & collar wrapping around back (+Y), front/inner normal points INWARD toward torso axis (0, -40, z)
    def cape_inner_dir(p):
        return V((-p.x, -40.0 - p.y, 0.0)).normalized()

    # 1. Main cape cloak body — wide flared bat-wing silhouette with crisp cyan/coral/yellow zig-zag chevron
    n_col = 31
    # Tail passes cleanly BELOW the lower-right cape hem (scalloped higher on lower-right rear!)
    z_specs = [
        (398.0, 102.0, 92.0, 4.0, 0.0, CAPE_OUT, CAPE_IN, 12.0),
        (354.0, 138.0, 104.0, 14.0, 0.0, CAPE_OUT, CAPE_IN, 13.0),
        (286.0, 184.0, 120.0, 26.0, 0.0, CAPE_OUT, CAPE_IN, 14.0),
        (216.0, 232.0, 136.0, 38.0, 0.0, CAPE_OUT, CAPE_IN, 14.0),
        # Crisp zig-zag chevron band (chocolate -> cyan -> coral -> yellow -> chocolate)
        (184.0, 254.0, 146.0, 44.0, 22.0, CAPE_DEEP, CAPE_IN_DK, 14.5),
        (181.0, 256.0, 147.0, 44.5, 22.0, RB_CYAN, RB_CYAN, 15.0),
        (165.0, 266.0, 151.0, 46.5, 22.0, RB_CYAN, RB_CYAN, 15.0),
        (162.0, 268.0, 152.0, 47.0, 22.0, RB_CORAL, RB_CORAL, 15.0),
        (147.0, 278.0, 156.0, 49.0, 22.0, RB_CORAL, RB_CORAL, 15.0),
        (144.0, 280.0, 157.0, 49.5, 22.0, RB_YELLOW, RB_YELLOW, 15.0),
        (129.0, 290.0, 161.0, 51.5, 22.0, RB_YELLOW, RB_YELLOW, 15.0),
        (126.0, 292.0, 162.0, 52.0, 22.0, CAPE_OUT, CAPE_IN_DK, 14.5),
        # Scalloped bat-wing bottom hem (well above Z=0 AND cleanly clearing the tail!)
        (100.0, 306.0, 168.0, 56.0, 0.0, CAPE_DEEP, CAPE_IN_DK, 12.0),
    ]

    grid_pts, grid_cols, grid_thick = [], [], []
    for r_idx, (zb, rx, ry, ysh, zamp, c_out, c_in, th) in enumerate(z_specs):
        row_p, row_c, row_t = [], [], []
        is_bottom = r_idx == len(z_specs) - 1
        frac_down = r_idx / (len(z_specs) - 1)
        for c_idx in range(n_col):
            u = -1.0 + 2.0 * (c_idx / (n_col - 1))  # -1..+1
            theta = u * radians(104.0)
            # Billowing radial cloak folds
            fold = 1.0 + 0.055 * cos(u * pi * 5.0) * frac_down
            px = sin(theta) * rx * fold
            py = ysh + cos(theta) * ry * fold
            phase = c_idx % 4
            tri_wave = {0: -1.0, 1: 0.0, 2: 1.0, 3: 0.0}[phase]
            scallop = 0.0
            if is_bottom:
                scallop = 22.0 * abs(sin(u * pi * 3.0)) - 10.0 * (u * u)
            # Graceful lift along lower-right flank (u > 0.25) so the rainbow tail sweeps cleanly underneath with zero grazing!
            tail_clear = 26.0 * smooth((u - 0.18) / 0.55) * smooth((frac_down - 0.35) / 0.65)
            pz = zb + zamp * tri_wave + scallop + tail_clear
            row_p.append(V((px, py, pz)))
            # front = inner lining (facing torso & front viewer), back = outer back
            row_c.append((c_in, c_out))
            row_t.append(th)
        grid_pts.append(row_p)
        grid_cols.append(row_c)
        grid_thick.append(row_t)

    add_manifold_sheet(g, grid_pts, grid_cols, grid_thick, front_dir_fn=cape_inner_dir)

    # 2. High Flared Pointed Vampire Collar — sharp triangular bat lapels tapering cleanly into front bow!
    col_n = 21
    col_rows = 4
    c_grid, c_cols, c_th = [], [], []
    for r_i in range(col_rows):
        v = r_i / (col_rows - 1)
        rp, rc, rt = [], [], []
        for c_i in range(col_n):
            u = -1.0 + 2.0 * (c_i / (col_n - 1))
            au = abs(u)
            theta = u * radians(112.0)
            # Crisp vampire lapel peak at |u| = 0.78, tapering smoothly down toward front bow at |u| = 1.0!
            peak = smooth(1.0 - abs(au - 0.78) / 0.46)
            front_taper = smooth((1.0 - au) / 0.24)
            z = 396.0 + v * ((46.0 + 54.0 * peak) * (0.28 + 0.72 * front_taper))
            rx = 104.0 + v * ((30.0 + 58.0 * peak) * (0.25 + 0.75 * front_taper))
            ry = 94.0 + v * (26.0 - 6.0 * peak) * (0.35 + 0.65 * front_taper)
            px = sin(theta) * rx
            py = 6.0 + cos(theta) * ry
            rp.append(V((px, py, z)))
            col_inner = tint(CAPE_COLLAR_IN, CAPE_COLLAR_HI, v * 0.75)
            col_outer = tint(CAPE_DEEP, CAPE_OUT, v * 0.55)
            rc.append((col_inner, col_outer))
            rt.append(11.5 - 3.5 * v)
        c_grid.append(rp)
        c_cols.append(rc)
        c_th.append(rt)
    add_manifold_sheet(g, c_grid, c_cols, c_th, front_dir_fn=cape_inner_dir)

    # 3. Crimson Neck Ribbon & Cute Front Bow Tie
    g.ring((0, -2, 398), 96.0, 9.5, BOW_MAIN, "Root", rot=rotation(x=6), n=22, m=6)
    knot_p = V((0.0, -101.0, 394.0))
    g.egg(knot_p, (14.5, 12.0, 13.0), BOW_HI, "Root", 10, 6)
    for s in (-1, 1):
        loop_pts = [
            knot_p + V((s * 4, -2, 2)),
            knot_p + V((s * 25, -10, 11)),
            knot_p + V((s * 32, -8, -4)),
            knot_p + V((s * 19, -8, -11)),
            knot_p + V((s * 4, -2, -2)),
        ]
        g.tube(loop_pts, [6.5, 9.0, 9.5, 8.0, 6.0], BOW_MAIN, "Root", n=7, steps=1)
        t0 = knot_p + V((s * 5, -3, -8))
        t1 = knot_p + V((s * 14, -10, -28))
        t2 = knot_p + V((s * 19, -12, -50))
        g.tube([t0, t1, t2], [(6.5, 4.0), (7.5, 4.0), (5.5, 3.0)], BOW_DK, "Root", n=6)


def add_wing_bay(g, edge_a, edge_b, bands, scallop_depth=0.22, thickness=10.5):
    """Build one 100% manifold double-sided crisp-striped scalloped bat-wing membrane bay.

    edge_a, edge_b: lists of M points (non-degenerate at index 0!) radiating from wrist to tips.
    bands: list of (u0, u1, col_hex) from edge_a (u=0) to edge_b (u=1).
    """
    M = len(edge_a)
    u_stations = []
    for idx, (u0, u1, col) in enumerate(bands):
        eps = 0.008
        ua = u0 if idx == 0 else u0 + eps
        ub = u1 if idx == len(bands) - 1 else u1 - eps
        u_mid = 0.5 * (ua + ub)
        u_stations.append((ua, col))
        if (ub - ua) > 0.16:
            u_stations.append((u_mid, col))
        u_stations.append((ub, col))

    grid_pts, grid_cols, grid_thick = [], [], []
    wrist = edge_a[0].lerp(edge_b[0], 0.5)
    for r_i in range(M):
        t = r_i / (M - 1)
        pa = edge_a[r_i]
        pb = edge_b[r_i]
        row_p, row_c, row_t = [], [], []
        for (u, col) in u_stations:
            p = pa.lerp(pb, u)
            arch = sin(pi * u)
            pull = (t ** 1.65) * scallop_depth * arch
            p = p.lerp(wrist, pull)
            p = p + V((0.0, 10.0 * arch * sin(pi * t), 0.0))
            row_p.append(p)
            c_hi = tint(col, WHITE, 0.08 * arch)
            row_c.append((c_hi, c_hi))
            row_t.append(thickness * (1.0 - 0.38 * t))
        grid_pts.append(row_p)
        grid_cols.append(row_c)
        grid_thick.append(row_t)

    # Always orient +front strictly forward (-Y) so BOTH left & right wings have identical bright normals!
    add_manifold_sheet(g, grid_pts, grid_cols, grid_thick, front_dir_fn=lambda p: V((0, -1, 0)))


def build_wings(g):
    """Expansive 3-bay rainbow bat wings with pink bones, ivory thumb claws & crisp stripes."""
    for s in (-1, 1):
        # Natural graceful sweepback in +Y so side & 3/4 views look lush and 3D!
        p_sh = V((s * 88.0, 62.0, 466.0))
        p_el = V((s * 206.0, 92.0, 526.0))
        p_wr = V((s * 268.0, 82.0, 676.0))
        p_le1 = V((s * 452.0, 74.0, 754.0))
        p_t0 = V((s * 676.0, 48.0, 686.0))

        # Two crisp finger ribs radiating from wrist
        p_f1m = V((s * 438.0, 78.0, 592.0))
        p_t1 = V((s * 580.0, 56.0, 476.0))

        p_f2m = V((s * 324.0, 88.0, 514.0))
        p_t2 = V((s * 368.0, 80.0, 350.0))

        p_flank = V((s * 110.0, 74.0, 412.0))

        # 1. Bold pink wing arm & leading-edge bone
        g.tube(
            [p_sh, p_el, p_wr],
            [21.0, 17.5, 18.5],
            lambda t, a: tint(PINK_MAIN, PINK_HI, 0.4 * t),
            "Root",
            n=9,
            steps=2,
        )
        g.tube(
            [p_wr, p_le1, p_t0],
            [17.0, 13.5, 6.0],
            lambda t, a: tint(PINK_HI, PINK_MAIN, 0.45 * t),
            "Root",
            n=9,
            steps=2,
        )
        g.egg(p_wr, 20.0, PINK_HI, "Root", 10, 6)
        g.egg(p_le1, 15.0, PINK_HI, "Root", 8, 5)

        # Sharp ivory thumb claw on wrist apex
        claw_base = p_wr + V((-s * 4.0, -4.0, 12.0))
        claw_mid = p_wr + V((-s * 12.0, -10.0, 38.0))
        claw_tip = p_wr + V((-s * 6.0, -12.0, 62.0))
        g.tube(
            [claw_base, claw_mid, claw_tip],
            [9.8, 6.4, 1.6],
            lambda t, a: tint(CLAW_BASE, CLAW_WHITE, t),
            "Root",
            n=7,
        )

        # Bold pink Finger 1 & Finger 2 ribs (proud of membrane on both front & back)
        g.tube([p_wr, p_f1m, p_t1], [12.5, 9.8, 5.2], PINK_MAIN, "Root", n=7, steps=2)
        g.tube([p_wr, p_f2m, p_t2], [12.0, 9.2, 5.0], PINK_MAIN, "Root", n=7, steps=2)

        # Sample smooth rib curves, starting slightly past p_wr (inside wrist egg!) so ZERO degenerate triangles!
        le_raw = spline([p_wr, p_le1, p_t0], 4)  # 9 pts: 0..8
        f1_raw = spline([p_wr, p_f1m, p_t1], 4)
        f2_raw = spline([p_wr, p_f2m, p_t2], 4)
        in_raw = spline([p_wr, p_el, p_flank], 4)

        # Start at index 1 (t=0.125, cleanly tucked inside the 20mm wrist sphere!) -> indices (1, 2, 4, 6, 7, 8)
        idxs = (1, 2, 4, 6, 7, 8)
        le_pts = [le_raw[i] for i in idxs]
        f1_pts = [f1_raw[i] for i in idxs]
        f2_pts = [f2_raw[i] for i in idxs]
        in_pts = [in_raw[i] for i in idxs]

        # Bay A (Leading edge -> Finger 1): Pink | Yellow | Cyan | Pink
        add_wing_bay(
            g,
            le_pts,
            f1_pts,
            [
                (0.00, 0.27, RB_PINK),
                (0.27, 0.56, RB_YELLOW),
                (0.56, 0.84, RB_CYAN),
                (0.84, 1.00, RB_PINK),
            ],
            scallop_depth=0.22,
            thickness=10.0,
        )

        # Bay B (Finger 1 -> Finger 2): Pink | Coral-Red | Cyan | Pink
        add_wing_bay(
            g,
            f1_pts,
            f2_pts,
            [
                (0.00, 0.25, RB_PINK),
                (0.25, 0.58, RB_CORAL),
                (0.58, 0.86, RB_CYAN),
                (0.86, 1.00, RB_PINK),
            ],
            scallop_depth=0.24,
            thickness=10.0,
        )

        # Bay C (Finger 2 -> Inner arm/flank): Yellow | Mint-Green | Sky-Cyan
        add_wing_bay(
            g,
            f2_pts,
            in_pts,
            [
                (0.00, 0.34, RB_YELLOW),
                (0.34, 0.68, RB_MINT),
                (0.68, 1.00, RB_CYAN),
            ],
            scallop_depth=0.20,
            thickness=10.0,
        )


def build_arms_and_lollipop(g):
    """Right arm (-X) with natural elbow pose gripping larger hero rainbow swirl lollipop; left arm (+X) open."""
    # 1. Right arm (-X, viewer left) — soft natural elbow bend reaching out to hold lollipop!
    r_sh, _ = torso_surface(radians(-82), 0.70, inset=14.0)
    r_elb = V((-154.0, -28.0, 328.0))
    r_wrist = V((-198.0, -64.0, 346.0))
    g.tube(
        [r_sh, r_elb, r_wrist],
        [21.0, 17.0, 15.0],
        lambda t, a: tint(PINK_MAIN, PINK_HI, 0.3 * t),
        "Root",
        n=9,
        steps=2,
    )

    fist_c = r_wrist + V((-10.0, -6.0, 2.0))
    g.egg(fist_c, (17.5, 17.0, 18.0), PINK_MAIN, "Root", 10, 7)

    # Lollipop stick axis tilted ~15 deg outward to viewer's left (-X)
    stick_dir = V((-0.25, -0.02, 0.968)).normalized()
    stick_bot = fist_c - stick_dir * 108.0
    stick_top = fist_c + stick_dir * 86.0
    lolli_r = 83.0
    lolli_center = stick_top + stick_dir * (lolli_r - 9.0)

    for dz in (-9.5, 0.0, 9.5):
        fp = fist_c + V((-7.0, -14.5, dz))
        g.egg(fp, (9.8, 6.8, 5.4), PINK_HI, "Root", 8, 5, rot=rotation(y=14))
    g.egg(fist_c + V((5.0, -13.5, 10.5)), (7.8, 6.2, 9.2), PINK_HI, "Root", 8, 5, rot=rotation(y=-25))

    # White candy stick
    g.tube(
        [stick_bot, fist_c, stick_top + stick_dir * 14.0],
        [7.2, 7.2, 7.2],
        lambda t, a: tint(STICK_SHADE, STICK_WHITE, 0.6 + 0.4 * max(0.0, -sin(a))),
        "Root",
        n=8,
    )
    g.egg(stick_bot, 7.2, STICK_SHADE, "Root", 7, 5)

    # 2. Larger Hero 5-Strand Coiled Rainbow Swirl Lollipop Disc!
    lolli_fwd = V((-0.08, -1.0, 0.04)).normalized()
    l_mat, _, _, l_n = basis_from_forward(lolli_fwd)

    g.disc(lolli_center, 12.0, 12.0, 27.0, RB_YELLOW, "Root", rot=l_mat, n=12)

    strand_cols = [RB_CORAL, RB_ORANGE, RB_YELLOW, RB_MINT, RB_CYAN]
    k_strands = len(strand_cols)
    turns = 1.62
    pitch = (lolli_r - 10.0) / turns
    n_steps = 24
    for k, scol in enumerate(strand_cols):
        phi0 = k * tau / k_strands
        pts, rads = [], []
        for i in range(n_steps + 1):
            t = i / n_steps
            ang = phi0 + t * turns * tau
            rad = min(lolli_r - 5.2, 6.5 + pitch * (t * turns))
            p_local = V((cos(ang) * rad, sin(ang) * rad, 0.0))
            pts.append(lolli_center + l_mat @ p_local)
            r_inplane = 6.0 if t > 0.06 else 4.6
            r_depth = 14.0 * (1.0 - 0.14 * (t ** 3))
            rads.append((r_inplane, r_depth))
        g.tube(
            pts,
            rads,
            lambda t, a, c=scol: tint(c, WHITE, 0.12 * max(0.0, sin(a))),
            "Root",
            n=6,
            normal=l_n,
        )

    # 3. Left arm (+X, viewer right) hanging gracefully out with 4 cute spread fingers
    l_sh, _ = torso_surface(radians(82), 0.70, inset=14.0)
    l_elb = V((154.0, -16.0, 314.0))
    l_wrist = V((174.0, -24.0, 258.0))
    g.tube(
        [l_sh, l_elb, l_wrist],
        [21.0, 16.5, 14.0],
        lambda t, a: tint(PINK_MAIN, PINK_HI, 0.3 * t),
        "Root",
        n=9,
        steps=2,
    )
    palm_c = l_wrist + V((4.0, -2.0, -10.0))
    g.egg(palm_c, (15.0, 12.0, 15.5), PINK_MAIN, "Root", 10, 6)
    finger_dirs = [
        V((-16.5, -6.0, -12.0)),
        V((-4.0, -6.0, -22.5)),
        V((8.5, -4.0, -23.5)),
        V((18.5, -1.0, -18.0)),
    ]
    for fdir in finger_dirs:
        g.tube([palm_c + fdir * 0.25, palm_c + fdir], [5.8, 3.2], PINK_HI, "Root", n=6)


def build_legs_and_feet(g):
    """Plump cute pink legs and grounded 3-toed imp feet touching Z=0 cleanly."""
    for s in (-1, 1):
        hip, _ = torso_surface(s * radians(28), -0.82, inset=12.0)
        knee = V((s * 55.0, -6.0, 88.0))
        ankle = V((s * 55.0, -4.0, 26.0))
        g.tube(
            [hip, knee, ankle],
            [23.5, 18.0, 15.0],
            lambda t, a: tint(PINK_MAIN, PINK_HI, 0.25 * (1.0 - t)),
            "Root",
            n=9,
            steps=2,
        )

        # Grounded foot pad resting cleanly at Z=0
        foot_c = V((s * 59.0, -16.0, 12.5))
        g.egg(foot_c, (23.0, 27.0, 12.5), PINK_MAIN, "Root", 12, 7, rot=rotation(z=s * 14))

        # 3 distinct spread toes resting flat at Z=0
        for td in (-26.0, 2.0, 28.0):
            ang = radians(s * 14.0 + td)
            toe_base = V((s * 59.0 + sin(ang) * 14.0, -16.0 - cos(ang) * 14.0, 10.0))
            toe_tip = V((s * 59.0 + sin(ang) * 45.0, -16.0 - cos(ang) * 45.0, 7.0))
            g.tube([toe_base, toe_tip], [8.8, 5.0], PINK_HI, "Root", n=7)
            g.egg(toe_tip, (5.5, 5.5, 6.5), PINK_MAIN, "Root", 7, 5)


def build_tail_and_star(g):
    """Long curvy S-scroll rainbow-ringed pink tail sweeping cleanly below cape to +X with golden star."""
    # Route tail cleanly underneath the lifted lower-right cape hem (zero cape clipping!)
    t_root, _ = torso_surface(radians(122), -0.52, inset=12.0)
    ctrl_pts = [
        t_root,
        V((148.0, 96.0, 112.0)),   # dips cleanly below the lifted right cape back hem
        V((248.0, 92.0, 62.0)),    # graceful low U-dip well clear of both floor (Z=0) and cape hem (Z>120)
        V((344.0, 64.0, 108.0)),   # sweeps cleanly outward past the right cape wing
        V((388.0, 34.0, 206.0)),
        V((412.0, 16.0, 270.0)),
        V((452.0, 8.0, 276.0)),
    ]
    ctrl_r = [17.5, 15.5, 14.0, 12.8, 11.8, 10.5, 8.5]

    pts_s = spline(ctrl_pts, 5)
    rads_s = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_r], 5)]

    ring_palette = [RB_CYAN, RB_YELLOW, RB_CORAL, RB_CYAN, RB_ORANGE, RB_VIOLET, RB_CYAN, RB_YELLOW]
    n_seg = len(pts_s)
    n_circ = 9
    rows = []
    axis = None
    for i, (p, r) in enumerate(zip(pts_s, rads_s)):
        prev = pts_s[max(0, i - 1)]
        nxt = pts_s[min(n_seg - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = V((0, 0, 1)).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        col = ring_palette[(i // 4) % len(ring_palette)] if (i >= 2 and i % 4 == 2) else PINK_MAIN
        row = []
        for a in angles(n_circ):
            ca, sa = cos(a), sin(a)
            c_v = tint(col, WHITE, 0.14 * max(0.0, sa))
            row.append(g.point(p + (ca * axis + sa * other) * r, c_v, "Root"))
        rows.append(row)
    g.loft(rows)

    # Chubby glossy golden 5-pointed candy star mounted cleanly onto tail tip
    star_c = ctrl_pts[-1] + V((22.0, -4.0, -4.0))
    star_rot = rotation(x=6, y=-16, z=-10)
    star_r = 44.0
    star_layers = [
        (0.28, -14.5, STAR_HI),
        (0.86, -8.5, STAR_MAIN),
        (1.00, 0.0, STAR_RIM),
        (0.86, 8.5, STAR_MAIN),
        (0.28, 14.5, STAR_HI),
    ]
    s_rows = []
    for scale_r, y_off, col in star_layers:
        row = []
        for i, a in enumerate(angles(10)):
            rad = star_r * scale_r * (1.0 if i % 2 == 0 else 0.50)
            q = V((sin(a) * rad, y_off, cos(a) * rad))
            row.append(g.point(star_c + star_rot @ q, col, "Root"))
        s_rows.append(row)
    g.loft(s_rows)


def build_sprinkles(g):
    """Embed bold vibrant rainbow candy sprinkles cleanly onto torso, forehead, arms & shins."""
    torso_sprinkles = [
        (-54, 0.56, 25), (-26, 0.62, -35), (6, 0.58, 40), (36, 0.54, -20), (62, 0.46, 55),
        (-70, 0.30, -45), (-38, 0.36, 65), (-10, 0.28, -15), (20, 0.34, 30), (52, 0.26, -55),
        (-76, 0.04, 15), (-46, 0.08, -60), (-18, 0.00, 50), (12, 0.06, -30), (44, -0.02, 40),
        (74, 0.04, -25), (-64, -0.22, 70), (-32, -0.20, -20), (0, -0.26, 35), (30, -0.22, -50),
        (60, -0.24, 20), (-44, -0.46, -40), (-14, -0.50, 55), (16, -0.46, -15), (46, -0.44, 45),
        (-26, -0.66, 25), (12, -0.64, -35), (-52, -0.08, 45), (28, 0.14, -65), (-4, 0.44, 18),
        (56, -0.10, -40), (-32, 0.18, -22),
        # Back view sprinkles
        (148, 0.22, 35), (-150, 0.18, -40), (168, -0.14, 20), (-165, -0.20, 50),
    ]
    for idx, (ang_deg, zf, tilt_deg) in enumerate(torso_sprinkles):
        p, n = torso_surface(radians(ang_deg), zf, inset=1.5)
        t1 = Z.cross(n)
        if t1.length < 1e-4:
            t1 = X
        t1.normalize()
        t2 = n.cross(t1).normalized()
        ta = radians(tilt_deg)
        d_vec = (t1 * cos(ta) + t2 * sin(ta)) * 20.5
        add_sprinkle_pill(g, p, d_vec, SPRINKLE_COLS[idx % len(SPRINKLE_COLS)], r=4.6, n=5)

    head_sprinkles = [
        (-0.34, -0.78, 0.56, 30), (-0.12, -0.82, 0.58, -40), (0.14, -0.80, 0.58, 25),
        (0.36, -0.76, 0.54, -30), (-0.02, -0.66, 0.75, 15), (-0.28, -0.62, 0.72, -55),
        (0.28, -0.62, 0.72, 48), (-0.64, -0.66, 0.36, -20), (0.64, -0.66, 0.36, 25),
        (0.0, -0.74, 0.66, -15), (-0.48, -0.72, 0.48, 42), (0.48, -0.72, 0.48, -42),
    ]
    for idx, (nx, ny, nz, tilt_deg) in enumerate(head_sprinkles):
        p, n = ellip_surface(HEAD_C, HEAD_R, nx, ny, nz, inset=1.3)
        t1 = Z.cross(n).normalized()
        t2 = n.cross(t1).normalized()
        ta = radians(tilt_deg)
        d_vec = (t1 * cos(ta) + t2 * sin(ta)) * 16.5
        add_sprinkle_pill(g, p, d_vec, SPRINKLE_COLS[(idx + 2) % len(SPRINKLE_COLS)], r=3.8, n=5)

    limb_sprinkles = [
        ((-152, -42, 336), (12, -2, 6), RB_YELLOW),
        ((-178, -58, 344), (10, -2, -8), RB_CYAN),
        ((156, -30, 308), (8, -2, -10), RB_CORAL),
        ((168, -32, 276), (-6, -2, -10), RB_GREEN),
        ((-55, -23, 82), (4, 0, 13), RB_CYAN),
        ((57, -21, 74), (-4, 0, 13), RB_YELLOW),
    ]
    for pos, dv, col in limb_sprinkles:
        add_sprinkle_pill(g, pos, dv, col, r=3.6, n=5)


def build():
    g = CandyShowcase("demon", unit=0.001, triangle_budget=18000)
    t = 0

    build_torso_and_head(g)
    t = report_part(g, "torso+head+tufts", t)

    build_ears(g)
    t = report_part(g, "ears", t)

    build_face(g)
    t = report_part(g, "face", t)

    build_horns(g)
    t = report_part(g, "rainbow_horns", t)

    build_cape_and_bow(g)
    t = report_part(g, "cape+collar+bow", t)

    build_wings(g)
    t = report_part(g, "rainbow_wings", t)

    build_arms_and_lollipop(g)
    t = report_part(g, "arms+lollipop", t)

    build_legs_and_feet(g)
    t = report_part(g, "legs+feet", t)

    build_tail_and_star(g)
    t = report_part(g, "tail+star", t)

    build_sprinkles(g)
    t = report_part(g, "sprinkles", t)

    g.export_showcase(target_height=880, ground=True)


if __name__ == "__main__":
    build()
