"""Cá Lồng Đèn (calongden) — Showcase Static 3D Model v3 (1-star Common M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/1star/M_size/calongden_x.webp

Key v3 refinements from v2 visual review across all 5 views:
1. Raised candy-cane lure arch & glowing golden lollipop orb (+34mm Z) so Front view
   shows crisp breathing room between the glowing orb and the frosted forehead brow.
2. Slightly lifted front-center chocolate ganache brow arch (`0.48` rad) so the rolled
   golden donut upper lip gleams even more clearly above the upper candy-corn fangs.
3. Pulled the 3 small caramel chin drips flush onto the front curve of the chin so zero
   pegs poke past the smooth rounded bottom chin silhouette.
4. Flared pectoral waffle fins slightly further outward (`z = s * -34`) with cleaner
   outward-mounted pink candy pins so both the diamond waffle faces & pins pop clearly
   in Front, 3/4, Side, and Back views without clipping Band 1 chocolate edges.
5. Lifted rear anal fin and tail fin slightly while extending sturdy twin pelvic fins
   cleanly as the sole grounded Z=0 contact points (verified mathematically at export).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import numpy as np
from mathutils import Matrix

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
    CHOCO_BASE,
    CHOCO_MID,
    CHOCO_TOP,
    CHOCO_TRENCH,
    CandyShowcase,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sprinkle_pill,
    basis_from_forward,
)

# ── Palette closely matched to calongden_x.webp ───────────────────────────────
DONUT_HI = "ecc080"
DONUT_MID = "d2934e"
DONUT_SHADE = "9e5e2b"
DONUT_FRY_LINE = "f4d69e"

CARAMEL_DRIP = "b97236"
CARAMEL_HI = "d89858"

CHOCO_ICING_HI = "80492e"
CHOCO_ICING = "5a2e1c"
CHOCO_ICING_DK = "3c1c10"

LICORICE_HI = "7f462c"
LICORICE_MID = "582b18"
LICORICE_DK = "3a1a0e"

MOUTH_DEEP = "2a0b14"
MOUTH_MID = "642333"
GUM_PINK = "d46d80"
GUM_PINK_HI = "eb8b9d"

TONGUE_HI = "ffacc2"
TONGUE_MID = "ee7897"
TONGUE_DK = "c04b6b"

COOKIE_HI = "f3ca8a"
COOKIE_MID = "e2b46e"
COOKIE_RIM = "b67b3d"

WAFER_HI = "fad890"
WAFER_MID = "e9b566"
WAFER_RIM = "bd7c39"

PIN_PINK_HI = "ffb8c8"
PIN_PINK = "f0809a"

LURE_GOLD_HI = "fffbc6"
LURE_GOLD_MID = "ffe454"
LURE_GOLD_DK = "efa618"
LURE_RIM_HI = "fff49e"
LURE_RIM_DK = "dc8e12"

# Isotropic 1:1 square diamond waffle UV calibration (band y in [0.155, 0.485])
WAFFLE_U_HALF = 0.46
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)


def waffle_uv(x, y, span=140.0):
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def biscuit_uv(x, y, span=120.0):
    u = 0.5 + 0.44 * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.65 + 0.125 * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def exp_bell(x, sigma):
    return pow(2.718281828, -((x / sigma) ** 2))


class CaLongDen(CandyShowcase):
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

            # Crisp 1:1 square diamond waffle pockets in band y in [0.155, 0.485]
            u = x_norm * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            edge = np.minimum(np.abs((u + v) % 1.0 - 0.5), np.abs((u - v) % 1.0 - 0.5))
            ridge = 1.0 - np.exp(-((edge / 0.125) ** 3.2))
            bevel = np.exp(-(((edge - 0.155) / 0.055) ** 2.0))
            wafer_val = np.clip(0.98 - 0.30 * ridge + 0.09 * bevel, 0.52, 1.0)
            w_zone = (y_norm > 0.155) & (y_norm < 0.485)
            pixels[w_zone, 0] = wafer_val[w_zone] ** 0.56
            pixels[w_zone, 1] = wafer_val[w_zone] ** 1.04
            pixels[w_zone, 2] = wafer_val[w_zone] ** 1.50

            # Warm golden sugar-cookie texture in band y in [0.505, 0.795]
            bu = x_norm * 14.0
            bv = (y_norm - 0.65) * 14.0
            bdot = ((bu % 1.0) - 0.5) ** 2 + ((bv % 1.0) - 0.5) ** 2
            cookie = np.clip(
                0.97
                - 0.38 * np.exp(-bdot / 0.012)
                + 0.06 * np.exp(-(((np.sqrt(bdot) - 0.14) / 0.045) ** 2)),
                0.50,
                1.0,
            )
            b_zone = (y_norm > 0.505) & (y_norm < 0.795)
            pixels[b_zone, 0] = cookie[b_zone] ** 0.72
            pixels[b_zone, 1] = cookie[b_zone] ** 1.06
            pixels[b_zone, 2] = cookie[b_zone] ** 1.48

            # Crisp peppermint red/white candy-cane stripes in band y > 0.82
            c_zone = y_norm > 0.82
            phase = (x_norm * 8.0) % 1.0
            pixels[c_zone, :3] = [1.0, 0.98, 0.96]
            stripe = c_zone & (phase < 0.44)
            pixels[stripe, :3] = [0.95, 0.28, 0.36]
            stripe_edge = c_zone & (phase < 0.08)
            pixels[stripe_edge, :3] = [0.78, 0.18, 0.28]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


def add_solid_loft(g, rows, cap=True, loop=False):
    """Loft vertex-index rows with mathematically guaranteed OUTWARD normals."""
    all_pts = [g.pts[idx] for row in rows for idx in row]
    center = sum(all_pts, V((0, 0, 0))) / len(all_pts)
    n_seg = len(rows[0])
    pairs = list(zip(rows, rows[1:] + ([rows[0]] if loop else [])))
    dot_sum = 0.0
    for a, b in pairs:
        for i in range(n_seg):
            p0, p1, p2 = g.pts[a[i - 1]], g.pts[a[i]], g.pts[b[i]]
            nrm = (p1 - p0).cross(p2 - p0)
            tri_c = (p0 + p1 + p2) / 3.0
            dot_sum += nrm.dot(tri_c - center)
    flip = dot_sum < 0.0
    for a, b in pairs:
        for i in range(n_seg):
            if flip:
                g.faces.append((a[i - 1], b[i - 1], b[i], a[i]))
            else:
                g.faces.append((a[i - 1], a[i], b[i], b[i - 1]))
    if cap and not loop:
        if flip:
            g.faces.append(tuple(rows[0]))
            g.faces.append(tuple(rows[-1][::-1]))
        else:
            g.faces.append(tuple(rows[0][::-1]))
            g.faces.append(tuple(rows[-1]))


def add_angler_candy_corn_tooth(g, base, tip, r_base, curve_vec=None, n=7):
    """Crisp stepped 3-band curved candy-corn fang matching calongden_x.webp:
    vibrant orange base (at gum) -> sunny yellow mid -> crisp white tip.
    """
    base, tip = V(base), V(tip)
    cv = V(curve_vec) if curve_vec is not None else V((0, 0, 0))
    fracs = [0.0, 0.34, 0.38, 0.68, 0.72, 0.94, 1.0]
    cols = ["f46b18", "f6761e", "ffd428", "ffde3c", WHITE, WHITE, WHITE]
    pts = [base.lerp(tip, f) + cv * sin(f * pi) for f in fracs]
    axis = None
    rows = []
    for i, (f, col, p) in enumerate(zip(fracs, cols, pts)):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        r = max(1.2, r_base * (1.0 - 0.87 * (f ** 1.06)))
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    add_solid_loft(g, rows, cap=True)


# ── Parametric Head Surface (Single Source of Truth for Head, Mouth, Frosting, Eyes) ──
# Slightly larger, plumper, rounder donut head matching calongden_x.webp!
HEAD_CENTER = V((0.0, -82.0, 354.0))
HEAD_RADII = V((220.0, 224.0, 214.0))


def head_outer_point(phi, lat, radial_offset=0.0):
    """Exact point & outward unit normal on the bulbous glazed donut head.
    phi=0 is front (-Y), phi=+pi/2 is Left (+X), phi=pi is back (+Y).
    lat in [-pi/2, +pi/2] is elevation angle.
    """
    cp, sp = cos(phi), sin(phi)
    cl, sl = cos(lat), sin(lat)
    dx = sp * cl
    dy = -cp * cl
    dz = sl

    rx, ry, rz = HEAD_RADII.x, HEAD_RADII.y, HEAD_RADII.z
    front_w = smooth(cp)
    chin_w = smooth(-sl - 0.05) * front_w
    forehead_w = smooth(sl - 0.18) * front_w

    ry_eff = ry + 34.0 * chin_w - 8.0 * forehead_w
    rx_eff = rx + 10.0 * smooth(1.0 - abs(sl) * 1.4) * (1.0 - 0.35 * smooth(-cp))
    rz_eff = rz + 12.0 * chin_w

    p = HEAD_CENTER + V((dx * rx_eff, dy * ry_eff, dz * rz_eff))
    nrm = V((dx / rx_eff, dy / ry_eff, dz / rz_eff)).normalized()
    return p + nrm * radial_offset, nrm


def mouth_ring_point(theta, depth_t, inflate=0.0):
    """Parametric point along the wide, tall gaping anglerfish mouth opening.
    theta=0 is Left (+X) corner, theta=+pi/2 is top-center upper lip,
    theta=-pi/2 is bottom-center lower lip.
    """
    ct, st = cos(theta), sin(theta)
    upper = max(0.0, st)
    lower = max(0.0, -st)

    # Taller, wider gaping mouth so BOTH upper & lower candy-corn fangs shine!
    rx = 160.0 * depth_t + inflate
    rz_up = 118.0 * depth_t + inflate
    rz_dn = 108.0 * depth_t + inflate

    x = ct * rx
    corner_pinch = 1.0 - 0.06 * (1.0 - abs(st)) ** 3
    x *= corner_pinch

    zc = 318.0 - 10.0 * (1.0 - depth_t)
    z = zc + (upper * rz_up - lower * rz_dn)

    # Classic anglerfish underbite: lower jaw protrudes further forward (-Y) than upper jaw
    y_lip = -268.0 - 44.0 * (lower ** 1.12) - 24.0 * (upper ** 1.15) + 52.0 * (ct * ct)
    y_throat = -104.0
    y = y_throat + (y_lip - y_throat) * (depth_t ** 0.72)

    return V((x, y, z))


def build_hollow_donut_head(g):
    """Continuous watertight hollow-mouth glazed donut head with pale donut fry-line band."""
    n_seg = 30
    thetas = [tau * i / n_seg for i in range(n_seg)]
    rows = []

    # 1) Concave dark maroon mouth cavern
    inner_specs = [
        (0.05, 0.0, MOUTH_DEEP),
        (0.32, 0.0, MOUTH_DEEP),
        (0.62, 0.0, tint(MOUTH_DEEP, MOUTH_MID, 0.55)),
        (0.84, 0.0, MOUTH_MID),
        (0.95, 0.0, tint(MOUTH_MID, GUM_PINK, 0.35)),
    ]
    for dt, inf, col in inner_specs:
        row = []
        for th in thetas:
            p = mouth_ring_point(th, dt, inf)
            if 0.25 < dt < 0.75:
                p = p + V((0.0, -3.5 * sin(th * 8.0), 0.0))
            row.append(g.point(p, col, "Root"))
        rows.append(row)

    # 2) Pink inner gums -> thick, bright golden rolled donut upper & lower lips
    lip_specs = [
        (0.98, 2.0, -4.0, GUM_PINK),
        (1.01, 10.0, -14.0, GUM_PINK_HI),
        (1.02, 23.0, -18.0, DONUT_HI),
        (1.00, 34.0, -8.0, DONUT_MID),
        (0.98, 38.0, 12.0, DONUT_MID),
    ]
    for dt, rout, ypush, col in lip_specs:
        row = []
        for th in thetas:
            ct, st = cos(th), sin(th)
            base = mouth_ring_point(th, dt, 0.0)
            out_dir = V((ct * 0.92, 0.0, st * 0.92)).normalized()
            extra_chin = 16.0 * max(0.0, -st) ** 1.35
            p = base + out_dir * (rout + extra_chin * (rout / 38.0)) + V((0.0, ypush - extra_chin * 0.32, 0.0))
            c_use = col
            if col == DONUT_MID:
                c_use = tint(DONUT_SHADE, DONUT_HI, 0.56 + 0.30 * st)
            row.append(g.point(p, c_use, "Root"))
        rows.append(row)

    # 3) Bulbous outer donut head shell sweeping smoothly into Band 1 torso
    outer_alphas = [1.00, 1.20, 1.42, 1.64, 1.86, 2.08, 2.30, 2.54, 2.80]
    for a_idx, alpha in enumerate(outer_alphas):
        sa, ca = sin(alpha), cos(alpha)
        row = []
        for th in thetas:
            ct, st = cos(th), sin(th)
            dx = sa * ct
            dy = -ca
            dz = sa * st
            lat = atan2(dz, sqrt(dx * dx + dy * dy))
            phi = atan2(dx, -dy)
            p, _ = head_outer_point(phi, lat, radial_offset=0.0)

            if a_idx == 0:
                p_lip = mouth_ring_point(th, 0.98, 0.0) + V((ct * 40.0, 22.0, st * 40.0))
                p = p.lerp(p_lip, 0.35)

            # Smooth seamless tuck into Band 1 torso behind y ~ +70
            if alpha > 2.22:
                back_t = smooth((alpha - 2.22) / 0.58)
                p = V((p.x * (1.0 - 0.24 * back_t), p.y, 326.0 + (p.z - 326.0) * (1.0 - 0.24 * back_t)))

            # Classic pale golden donut fry-line ring wrapping the rear rim of the donut head!
            fry_w = smooth(1.0 - abs(alpha - 2.02) / 0.26)
            base_c = tint(DONUT_SHADE, DONUT_HI, 0.48 + 0.38 * st)
            col = tint(base_c, DONUT_FRY_LINE, 0.78 * fry_w)
            row.append(g.point(p, col, "Root"))
        rows.append(row)

    add_solid_loft(g, rows, cap=True)


def icing_hem_lat(phi):
    """Wavy scalloped lower hem elevation (radians) of the dark chocolate ganache cap.
    Keeps front golden upper donut lip cleanly uncovered while dripping generously
    down the side cheeks and temples (matching calongden_x.webp!).
    """
    ap = abs(phi)
    # High clean brow arch over front upper lip (ap < 0.75), dipping smoothly down the cheeks (ap ~ 1.0..1.85)
    cheek_dip = 0.59 * smooth((ap - 0.62) / 0.55) * (1.0 - 0.42 * smooth((ap - 1.85) / 0.70))
    base = 0.48 - cheek_dip
    # Organic scalloped drips along cheeks and temples (minimal dip right at front center!)
    cheek_wave_mask = smooth((ap - 0.45) / 0.45)
    wave = (
        0.11 * sin(phi * 5.0 + 0.3)
        + 0.07 * cos(phi * 8.0 - 0.5)
    ) * cheek_wave_mask
    return base - abs(wave) * 0.62


def build_head_frosting_and_sprinkles(g):
    """Thick glossy dark chocolate ganache cap with scalloped cheek drips, caramel chin rim,
    and 3D rainbow sprinkles derived directly from head_outer_point.
    """
    n_phi = 36
    phis = [tau * i / n_phi - pi for i in range(n_phi)]

    rows = []
    cap_profile = [
        (0.06, 10.0, 0.86),
        (0.24, 11.2, 0.80),
        (0.46, 12.0, 0.68),
        (0.68, 12.6, 0.52),
        (0.86, 13.2, 0.36),
        (0.96, 14.4, 0.22),
        (1.00, 10.2, 0.12),
        (0.99, 2.0, 0.02),
    ]
    for f_pole, thick, sh_t in cap_profile:
        row = []
        for phi in phis:
            hem = icing_hem_lat(phi)
            lat = (pi * 0.5) * (1.0 - f_pole) + hem * f_pole
            p, _ = head_outer_point(phi, lat, radial_offset=thick)
            front_hi = 0.28 * smooth(cos(phi)) * smooth(sin(lat))
            col = tint(CHOCO_ICING_DK, CHOCO_ICING_HI, clamp(sh_t * 0.72 + front_hi))
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    add_solid_loft(g, rows, cap=True)

    # Plump scalloped cheek/temple chocolate drips strictly on the side cheeks (clear of front upper lip!)
    drip_phis = [-1.72, -1.32, -0.96, 0.96, 1.32, 1.72, 2.18, -2.18]
    for idx, dphi in enumerate(drip_phis):
        hem = icing_hem_lat(dphi)
        p_top, _ = head_outer_point(dphi, hem + 0.06, radial_offset=8.5)
        drop_len = 0.16 + 0.05 * (idx % 2)
        p_mid, _ = head_outer_point(dphi, hem - drop_len * 0.5, radial_offset=10.0)
        p_bot, _ = head_outer_point(dphi, hem - drop_len, radial_offset=8.5)
        g.tube([p_top, p_mid, p_bot], [14.5, 11.2, 13.0], CHOCO_ICING, "Root", n=8, steps=2)
        g.egg(p_bot - V((0, 0, 2.5)), 13.0, tint(CHOCO_ICING, CHOCO_ICING_HI, 0.30), "Root", 8, 6)

    # Caramel/tan glaze rim & flush small chin drips hugging the front curve of the lower donut lip
    caramel_pts = []
    caramel_rads = []
    for i in range(13):
        t = i / 12.0
        th = radians(-144.0 + t * 108.0)
        ct, st = cos(th), sin(th)
        p_lip = mouth_ring_point(th, 1.0, 0.0)
        out_dir = V((ct * 0.85, -0.35, st * 0.92)).normalized()
        p = p_lip + out_dir * (29.0 + 8.0 * max(0.0, -st)) + V((0.0, -6.0, 2.0))
        caramel_pts.append(p)
        caramel_rads.append(9.2 + 2.8 * sin(t * pi))
    g.tube(caramel_pts, caramel_rads, CARAMEL_DRIP, "Root", n=8, steps=2)
    # Small rounded caramel wave-drips sitting FLUSH against front chin surface (zero downward pegs!)
    for idx in (3, 6, 9):
        p0 = caramel_pts[idx]
        p1 = p0 + V((0.0, 14.0, -13.0 - (idx % 2) * 3.0))
        g.tube([p0, p1], [8.5, 7.6], CARAMEL_DRIP, "Root", n=7)
        g.egg(p1, 7.8, CARAMEL_HI, "Root", 7, 5)

    # Colorful 3D Sprinkles scattered across the chocolate frosting cap
    sprinkle_coords = [
        # Forehead & brow around stalk
        (-0.22, 0.88, 0.4), (0.24, 0.90, -0.5), (0.04, 0.72, 0.9),
        (-0.16, 0.62, -0.7), (0.16, 0.62, 0.6), (-0.42, 0.88, 0.8),
        (0.46, 0.86, -0.9), (0.02, 1.24, 0.3), (-0.45, 1.18, -0.4),
        (0.48, 1.16, 0.7),
        # Left (+X) temple & cheek (prominent in 3/4 Left view!)
        (0.96, 0.56, 0.5), (1.08, 0.32, -0.6), (1.18, 0.10, 0.9),
        (1.02, 0.08, -0.4), (1.32, 0.40, 0.3), (1.42, 0.16, -0.8),
        (0.82, 0.84, 0.2), (1.20, 0.72, -0.5), (1.52, 0.54, 0.7),
        (1.68, 0.22, -0.3), (1.90, 0.44, 0.6),
        # Right (-X) temple & cheek
        (-0.98, 0.56, -0.5), (-1.12, 0.32, 0.7), (-1.26, 0.14, -0.6),
        (-1.38, 0.44, 0.4), (-0.86, 0.84, -0.3), (-1.26, 0.74, 0.8),
        (-1.58, 0.50, -0.5), (-1.82, 0.34, 0.4),
        # Back-crown frosting
        (2.26, 0.66, 0.5), (-2.26, 0.64, -0.6), (2.78, 0.76, 0.2), (-2.76, 0.78, -0.4),
    ]
    for i, (sphi, slat, twist) in enumerate(sprinkle_coords):
        p, nrm = head_outer_point(sphi, slat, radial_offset=14.2)
        t1 = V((cos(sphi), sin(sphi), 0.0)).normalized()
        t2 = nrm.cross(t1).normalized()
        dvec = (t1 * cos(twist) + t2 * sin(twist)) * 25.0
        add_sprinkle_pill(g, p, dvec, SPRINKLES[i % len(SPRINKLES)], r=5.2, n=6)


def build_asymmetric_eyes(g):
    """Build bulging goofy eyes nestled harmoniously into dark-chocolate brow collars:
    - Left (+X, near in 3/4 Left): LARGE eye with bright SKY-BLUE iris
    - Right (-X, far in 3/4 Left): SMALLER eye (~72%) with GOLDEN-YELLOW iris
    """
    # Left (+X) Big Sky-Blue Eye — nestled deeper & cleaner on the upper frosted brow
    p_l, n_l = head_outer_point(phi=0.56, lat=0.50, radial_offset=-12.0)
    look_l = V((0.40, -0.90, 0.12)).normalized()
    mat_l, _, _, _ = basis_from_forward(look_l)
    # Tight dark chocolate eyelid socket rim hugging head curvature
    g.ring(p_l - look_l * 4.0, 68.0, 14.0, CHOCO_ICING_DK, "Root", rot=mat_l, n=20, m=8)
    add_goofy_eye(
        g,
        center=p_l + look_l * 10.0,
        r=70.0,
        iris_col="42b4ea",
        iris_rim="1c5b86",
        look_dir=look_l,
        side_sign=1,
        iris_scale=0.43,
        dark_pupil=0.16,
        sclera_col="fffdf9",
        sclera_n=24,
        sclera_m=14,
    )

    # Right (-X) Smaller Golden-Yellow Eye
    p_r, n_r = head_outer_point(phi=-0.60, lat=0.48, radial_offset=-10.0)
    look_r = V((-0.34, -0.93, 0.10)).normalized()
    mat_r, _, _, _ = basis_from_forward(look_r)
    g.ring(p_r - look_r * 3.0, 50.0, 12.5, CHOCO_ICING_DK, "Root", rot=mat_r, n=18, m=8)
    add_goofy_eye(
        g,
        center=p_r + look_r * 9.0,
        r=51.0,
        iris_col="f6bc1e",
        iris_rim="9a5c0c",
        look_dir=look_r,
        side_sign=-1,
        iris_scale=0.45,
        dark_pupil=0.17,
        sclera_col="fffdf9",
        sclera_n=22,
        sclera_m=12,
    )


def build_teeth_and_tongue(g):
    """Bold curved 3-band candy-corn fangs rooted in pink gums + plump grooved pink tongue
    draping gracefully over the Left (+X) lower lip and hugging the curved donut chin.
    """
    # Upper jaw candy-corn fangs — bolder, slightly more forward-angled so they gleam in all views!
    upper_teeth_spec = [
        # (deg, length, r_base, forward_curve)
        (152, 52, 13.0, 7.0),
        (134, 68, 16.5, 9.0),
        (114, 86, 20.0, 11.0),
        (92, 78, 19.0, 11.0),
        (68, 90, 21.0, 12.0),
        (46, 68, 16.5, 9.0),
        (26, 50, 13.0, 7.0),
    ]
    for deg, length, r_b, curv in upper_teeth_spec:
        th = radians(deg)
        ct, st = cos(th), sin(th)
        gum_p = mouth_ring_point(th, 0.99, 0.0)
        base = gum_p + V((ct * 4.0, -10.0, st * 6.0))
        tip = base + V((-ct * 10.0, 4.0, -length))
        add_angler_candy_corn_tooth(g, base, tip, r_b, curve_vec=(0.0, -curv, 0.0), n=7)

    # Lower jaw candy-corn fangs — leave clean opening at deg = -58..-24 for lolling tongue!
    lower_teeth_spec = [
        (-152, 48, 12.5, 6.0),
        (-136, 66, 16.0, 9.0),
        (-116, 82, 19.0, 11.0),
        (-95, 72, 17.5, 10.0),
        (-74, 86, 20.0, 11.0),
        # Tongue drapes over -56..-24
        (-16, 48, 12.0, 6.0),
    ]
    for deg, length, r_b, curv in lower_teeth_spec:
        th = radians(deg)
        ct, st = cos(th), sin(th)
        gum_p = mouth_ring_point(th, 0.99, 0.0)
        base = gum_p + V((ct * 4.0, -10.0, st * 5.0))
        tip = base + V((-ct * 9.0, 10.0, length))
        add_angler_candy_corn_tooth(g, base, tip, r_b, curve_vec=(0.0, -curv, 0.0), n=7)

    # Plump rosy pink inner tongue cushion filling the mouth floor
    g.egg(
        (0.0, -218.0, 246.0),
        (114.0, 94.0, 36.0),
        lambda q: tint(TONGUE_DK, TONGUE_HI, smooth(q.z * 0.7 + 0.38)),
        "Root",
        16,
        10,
        rot=rotation(x=10),
    )

    # Sculpted grooved lolling tongue hugging tightly over Left (+X) lower lip & curving back along chin!
    lip_exit = mouth_ring_point(radians(-44.0), 1.0, 0.0)
    tongue_ctrl = [
        V((14.0, -206.0, 254.0)),
        V((54.0, -246.0, 246.0)),
        lip_exit + V((22.0, -24.0, 10.0)),
        lip_exit + V((38.0, -34.0, -24.0)),
        lip_exit + V((42.0, -22.0, -58.0)),
        lip_exit + V((38.0, -4.0, -78.0)),
    ]
    tongue_pts = spline(tongue_ctrl, 3)
    n_t = len(tongue_pts)
    n_ring = 14
    t_rows = []
    for i, p in enumerate(tongue_pts):
        t = i / max(1, n_t - 1)
        prev = tongue_pts[max(0, i - 1)]
        nxt = tongue_pts[min(n_t - 1, i + 1)]
        tang = (nxt - prev).normalized()
        ref_up = V((0.35, -0.58, 0.74)).normalized()
        side = tang.cross(ref_up)
        if side.length < 0.05:
            side = X
        side.normalize()
        up = side.cross(tang).normalized()

        # Plump rounded spoon-shaped tongue (broader rounded tip, zero skinny ribbon!)
        tip_env = sin(clamp(t) * pi * 0.86 + 0.14 * pi)
        w = 50.0 * (0.62 + 0.44 * tip_env) * (1.0 - 0.38 * (t ** 3.6))
        h = 22.0 * (0.70 + 0.32 * tip_env) * (1.0 - 0.32 * (t ** 3.4))

        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            groove = -0.34 * max(0.0, sa) * exp_bell(ca, 0.38) * (1.0 - 0.45 * t)
            q_pt = p + side * (ca * w) + up * ((sa + groove) * h)
            col = tint(TONGUE_DK, TONGUE_HI, clamp(0.45 + 0.46 * sa - 0.24 * max(0.0, -groove * 2.0)))
            row.append(g.point(q_pt, col, "Root"))
        t_rows.append(row)
    add_solid_loft(g, t_rows, cap=True)


def build_angler_lure(g):
    """Peppermint candy-cane angler stalk + snugly coiled dark chocolate licorice vine
    + luminous golden Chupa-Chups round lollipop orb positioned cleanly above the brow.
    """
    base_pt, base_nrm = head_outer_point(phi=0.0, lat=1.08, radial_offset=8.0)
    mat_base, _, _, _ = basis_from_forward(base_nrm)
    g.ring(base_pt + base_nrm * 2.0, 27.0, 11.5, CHOCO_ICING_DK, "Root", rot=mat_base, n=14, m=7)

    # Taller graceful sweeping candy-cane arch so orb clears eyes & brow cleanly in Front view!
    stalk_ctrl = [
        base_pt - base_nrm * 10.0,
        V((0.0, -172.0, 682.0)),
        V((0.0, -250.0, 814.0)),
        V((0.0, -360.0, 876.0)),
        V((0.0, -448.0, 838.0)),
        V((0.0, -488.0, 760.0)),
        V((0.0, -494.0, 706.0)),
    ]
    stalk_rads = [22.0, 19.5, 17.5, 16.0, 14.5, 12.6, 11.0]
    g.tube(stalk_ctrl, stalk_rads, WHITE, "Root", n=12, steps=3, stripe=54)

    sp_pts = spline(stalk_ctrl, 6)
    sp_rads = spline([V((r, 0, 0)) for r in stalk_rads], 6)

    # Snugly coiled dark chocolate licorice vine hugging the front arch & descending tip!
    vine_pts = []
    vine_rads = []
    n_vine = 36
    start_idx = int(len(sp_pts) * 0.40)
    end_idx = len(sp_pts) - 1
    for i in range(n_vine):
        t = i / (n_vine - 1)
        f_idx = start_idx + t * (end_idx - start_idx)
        i0 = min(len(sp_pts) - 2, int(f_idx))
        u = f_idx - i0
        c_p = sp_pts[i0].lerp(sp_pts[i0 + 1], u)
        c_r = sp_rads[i0].lerp(sp_rads[i0 + 1], u).x
        tang = (sp_pts[min(len(sp_pts) - 1, i0 + 1)] - sp_pts[max(0, i0 - 1)]).normalized()
        side = X
        normal = tang.cross(side).normalized()

        # Tighter, sleeker organic 2.65-turn spiral hugging the candy-cane stalk
        ang = t * tau * 2.65 + 0.4
        # Little playful tendril curl at the very top apex (t < 0.12), snug wrap down the front!
        lift = 4.2 + 10.0 * exp_bell(t, 0.08) + 2.8 * sin(t * pi)
        orbit_r = c_r + lift
        p_vine = c_p + (side * cos(ang) + normal * sin(ang)) * orbit_r
        vine_pts.append(p_vine)
        vine_rads.append(5.8 + 3.6 * smooth(t / 0.22) - 1.0 * smooth((t - 0.85) / 0.15))

    g.tube(
        vine_pts,
        vine_rads,
        lambda t, a: tint(LICORICE_DK, LICORICE_HI, 0.45 + 0.42 * cos(a)),
        "Root",
        n=7,
        steps=1,
    )
    tip_pt = stalk_ctrl[-1]
    g.ring(tip_pt + V((0.0, 0.0, 4.0)), 16.5, 7.5, LICORICE_MID, "Root", n=14, m=7)

    # White lollipop stick & plump glowing golden Chupa-Chups lollipop orb (clearly above brow!)
    orb_center = V((0.0, -494.0, 594.0))
    orb_r = 74.0
    g.tube(
        [tip_pt + V((0.0, 0.0, 8.0)), orb_center + V((0.0, 0.0, orb_r * 0.72))],
        [6.8, 6.4],
        WHITE,
        "Root",
        n=8,
    )
    g.egg(
        orb_center,
        (orb_r, orb_r, orb_r * 0.96),
        lambda q: tint(LURE_GOLD_DK, LURE_GOLD_HI, smooth(q.z * 0.65 + 0.48)),
        "Eye.L",
        22,
        14,
    )
    g.ring(
        orb_center,
        orb_r * 0.98,
        12.5,
        lambda q: tint(LURE_RIM_DK, LURE_RIM_HI, smooth(q.z * 0.65 + 0.52)),
        "Eye.L",
        n=24,
        m=9,
    )
    g.egg(orb_center + V((28.0, -52.0, 34.0)), (17.0, 8.5, 13.0), "ffffff", "Eye.L", 10, 6, rot=rotation(x=24, z=28))
    g.egg(orb_center + V((-24.0, -58.0, 28.0)), (11.0, 6.5, 8.5), "fffbe0", "Eye.L", 8, 5, rot=rotation(x=20, z=-22))


# ── Torso Spine (Sleek Pear-Tapered Anglerfish Body Behind Bulbous Donut Head) ──
TORSO_STATIONS = [
    # (y, zc, rx, rz) — tapers smoothly into a compact peduncle at tail!
    (56.0, 332.0, 198.0, 188.0),
    (128.0, 316.0, 180.0, 168.0),
    (194.0, 304.0, 154.0, 144.0),
    (246.0, 294.0, 130.0, 122.0),
    (294.0, 286.0, 102.0, 96.0),
    (338.0, 280.0, 72.0, 74.0),
    (378.0, 276.0, 44.0, 56.0),
]
_TORSO_SP = spline([V((s[0], s[1], s[2])) for s in TORSO_STATIONS], 6)
_TORSO_RZ = spline([V((s[3], 0.0, 0.0)) for s in TORSO_STATIONS], 6)


def sample_torso(y_query):
    y0, y1 = TORSO_STATIONS[0][0], TORSO_STATIONS[-1][0]
    t = clamp((y_query - y0) / (y1 - y0))
    n = len(_TORSO_SP) - 1
    f = t * n
    i = min(n - 1, int(f))
    u = f - i
    a = _TORSO_SP[i].lerp(_TORSO_SP[i + 1], u)
    rz = _TORSO_RZ[i].lerp(_TORSO_RZ[i + 1], u).x
    return a.y, a.z, rz


def torso_surface_point(y_query, theta, radial_offset=0.0):
    zc, rx, rz = sample_torso(y_query)
    ct, st = cos(theta), sin(theta)
    p = V((ct * rx, y_query, zc + st * rz))
    nrm = V((ct / rx, 0.0, st / rz)).normalized()
    return p + nrm * radial_offset, nrm


def add_curved_cookie_band(g, y_start, y_end, th_start, th_end, thick=15.0, n_th=10):
    """Flush curved golden sugar-cookie saddle wrapping top/bottom of Band 1."""
    rows = []
    y_profile = [
        (y_start, 0.22),
        (y_start + 8.0, 0.95),
        (0.5 * (y_start + y_end), 1.0),
        (y_end - 8.0, 0.95),
        (y_end, 0.22),
    ]
    arc_pts = [th_start + (j / n_th) * (th_end - th_start) for j in range(n_th + 1)]
    cross_spec = []
    for j, th in enumerate(arc_pts):
        edge_bevel = 0.40 if (j == 0 or j == n_th) else (0.86 if (j == 1 or j == n_th - 1) else 1.0)
        cross_spec.append((th, thick * edge_bevel, True))
    for th in reversed(arc_pts):
        cross_spec.append((th, -6.0, False))

    for yq, h_scale in y_profile:
        row = []
        for th, rad_off, is_outer in cross_spec:
            p, _ = torso_surface_point(yq, th, radial_offset=rad_off * h_scale if is_outer else -6.0)
            uv = biscuit_uv(th * 140.0, yq - y_start, span=120.0) if is_outer else (0.5, 0.07)
            col = tint(COOKIE_RIM, COOKIE_HI, 0.72 if (is_outer and h_scale > 0.8) else 0.16)
            row.append(g.point(p, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True)


def build_segmented_torso(g):
    """3-band confectionary fish torso tapering smoothly into the waffle tail:
    - Band 1 (y=68..194): Curved beveled milk-chocolate bar flanks + flush top/bottom cookie caps
    - Band 2 (y=196..294): Plump golden sprinkle-cookie ring with lateral seam
    - Band 3 (y=296..374): Sleek tapered rear chocolate-bar tail peduncle
    """
    core_ys = [52.0, 86.0, 134.0, 188.0, 200.0, 246.0, 288.0, 300.0, 338.0, 376.0]
    core_rows = []
    n_c = 22
    for yq in core_ys:
        pinch = 0.0
        if abs(yq - 194.0) < 12.0 or abs(yq - 294.0) < 12.0:
            pinch = -14.0
        row = []
        for a in angles(n_c):
            p, _ = torso_surface_point(yq, a, radial_offset=-8.0 + pinch)
            row.append(g.point(p, CHOCO_TRENCH, "Root"))
        core_rows.append(row)
    add_solid_loft(g, core_rows, cap=True)

    # ── BAND 1: Taper-Aligned Beveled Milk-Chocolate Bar Tablets on Both Flanks ──
    y_b1 = 134.0
    sy_b1 = 114.0
    tablet_angles_deg = [-44.0, -15.0, 15.0, 44.0]
    for s, _ in SIDES:
        for deg in tablet_angles_deg:
            th = radians(deg) if s > 0 else pi - radians(deg)
            p_f, _ = torso_surface_point(y_b1 - 36.0, th, radial_offset=-4.0)
            p_b, _ = torso_surface_point(y_b1 + 36.0, th, radial_offset=-4.0)
            p_surf, nrm = torso_surface_point(y_b1, th, radial_offset=-4.0)
            # Align local Y along true tapered flank slope so tablets hug body seamlessly!
            ny = (p_b - p_f).normalized()
            nz = nrm.cross(ny).normalized()
            nrm_adj = ny.cross(nz).normalized()
            rot_m = Matrix((nrm_adj, ny, nz)).transposed()
            _, rx_c, rz_c = sample_torso(y_b1)
            arc_h = 0.49 * (0.5 * (rx_c + rz_c))
            add_chocolate_tablet(
                g,
                center=p_surf,
                rot_mat=rot_m,
                sy=sy_b1,
                sz=arc_h,
                depth=22.0,
                normal_axis="x",
                normal_sign=1,
                trench_col=CHOCO_TRENCH,
                base_col=CHOCO_BASE,
                mid_col=CHOCO_MID,
                top_col=CHOCO_TOP,
            )

    # Flush Band 1 Top & Bottom Sprinkled Cookie Cap Plates
    add_curved_cookie_band(g, 76.0, 190.0, radians(57.0), radians(123.0), thick=16.0, n_th=10)
    add_curved_cookie_band(g, 78.0, 188.0, radians(-123.0), radians(-57.0), thick=15.0, n_th=10)
    for i, deg in enumerate([68, 82, 98, 112, 74, 106]):
        yq = 108.0 + (i % 3) * 32.0
        p, _ = torso_surface_point(yq, radians(deg), radial_offset=16.5)
        t_arc = V((-sin(radians(deg)), 0.0, cos(radians(deg)))).normalized()
        dvec = (t_arc * cos(i * 1.1) + Y * sin(i * 1.1)) * 21.0
        add_sprinkle_pill(g, p, dvec, SPRINKLES[(i + 2) % len(SPRINKLES)], r=4.5, n=6)
    for i, deg in enumerate([-70, -88, -106, -114]):
        yq = 114.0 + (i % 2) * 34.0
        p, _ = torso_surface_point(yq, radians(deg), radial_offset=15.5)
        dvec = (X * cos(i * 0.9) + Y * sin(i * 0.9)) * 20.0
        add_sprinkle_pill(g, p, dvec, SPRINKLES[(i + 4) % len(SPRINKLES)], r=4.3, n=6)

    # ── BAND 2: Plump Golden Sprinkle-Cookie Ring (y = 196..292) ──
    b2_profile = [
        (194.0, -6.0, COOKIE_RIM),
        (204.0, 13.0, COOKIE_MID),
        (226.0, 17.0, COOKIE_HI),
        (262.0, 17.0, COOKIE_HI),
        (282.0, 13.0, COOKIE_MID),
        (294.0, -6.0, COOKIE_RIM),
    ]
    b2_rows = []
    n_b2 = 26
    for yq, roff, base_c in b2_profile:
        row = []
        for a in angles(n_b2):
            side_notch = -6.0 * (abs(cos(a)) ** 10) if roff > 0 else 0.0
            p, _ = torso_surface_point(yq, a, radial_offset=roff + side_notch)
            uv = biscuit_uv(a * 120.0, yq - 244.0, span=115.0)
            col = tint(COOKIE_RIM, base_c, 0.55 + 0.40 * sin(a)) if roff > 0 else COOKIE_RIM
            row.append(g.point(p, col, "Root", uv))
        b2_rows.append(row)
    add_solid_loft(g, b2_rows, cap=True)

    for i in range(22):
        ang = tau * i / 22.0 + 0.14
        if abs(abs(sin(ang)) - 1.0) < 0.03:
            ang += 0.18
        yq = 216.0 + ((i * 37) % 56)
        p, _ = torso_surface_point(yq, ang, radial_offset=17.5)
        t_arc = V((-sin(ang), 0.0, cos(ang))).normalized()
        tw = (i * 1.37) % tau
        dvec = (t_arc * cos(tw) + Y * sin(tw)) * 20.0
        add_sprinkle_pill(g, p, dvec, SPRINKLES[i % len(SPRINKLES)], r=4.5, n=6)

    # ── BAND 3: Sleek Tapered Rear Chocolate-Bar Tail Peduncle (y = 296..372) ──
    y_b3 = 334.0
    sy_b3 = 70.0
    for s, _ in SIDES:
        for deg in (-32.0, 32.0):
            th = radians(deg) if s > 0 else pi - radians(deg)
            p_f, _ = torso_surface_point(y_b3 - 26.0, th, radial_offset=-4.0)
            p_b, _ = torso_surface_point(y_b3 + 26.0, th, radial_offset=-4.0)
            p_surf, nrm = torso_surface_point(y_b3, th, radial_offset=-4.0)
            ny = (p_b - p_f).normalized()
            nz = nrm.cross(ny).normalized()
            nrm_adj = ny.cross(nz).normalized()
            rot_m = Matrix((nrm_adj, ny, nz)).transposed()
            add_chocolate_tablet(
                g,
                center=p_surf,
                rot_mat=rot_m,
                sy=sy_b3,
                sz=56.0,
                depth=17.0,
                normal_axis="x",
                normal_sign=1,
                trench_col=CHOCO_TRENCH,
                base_col=CHOCO_BASE,
                mid_col=CHOCO_MID,
                top_col=CHOCO_TOP,
            )
    for deg in (90.0, -90.0):
        th = radians(deg)
        p_f, _ = torso_surface_point(y_b3 - 26.0, th, radial_offset=-4.0)
        p_b, _ = torso_surface_point(y_b3 + 26.0, th, radial_offset=-4.0)
        p_surf, nrm = torso_surface_point(y_b3, th, radial_offset=-4.0)
        ny = (p_b - p_f).normalized()
        nz = nrm.cross(ny).normalized()
        nrm_adj = ny.cross(nz).normalized()
        rot_m = Matrix((nrm_adj, ny, nz)).transposed()
        add_chocolate_tablet(
            g,
            center=p_surf,
            rot_mat=rot_m,
            sy=sy_b3,
            sz=50.0,
            depth=15.0,
            normal_axis="x",
            normal_sign=1,
            trench_col=CHOCO_TRENCH,
            base_col=CHOCO_BASE,
            mid_col=CHOCO_MID,
            top_col=CHOCO_TOP,
        )


def add_sculpted_wafer_fin(g, origin, rot_mat, outline_2d, half_thick=11.0, uv_span=130.0):
    """Crisp 3D contoured, beveled waffle fin from a closed 2D polygon [(u, v), ...]."""
    origin = V(origin)
    n_p = len(outline_2d)
    cu = sum(p[0] for p in outline_2d) / n_p
    cv = sum(p[1] for p in outline_2d) / n_p

    layers = [
        (0.10, -half_thick, True, WAFER_HI),
        (0.86, -half_thick, True, WAFER_MID),
        (1.00, -half_thick * 0.48, False, WAFER_RIM),
        (1.00, half_thick * 0.48, False, WAFER_RIM),
        (0.86, half_thick, True, WAFER_MID),
        (0.10, half_thick, True, WAFER_HI),
    ]
    rows = []
    for s_uv, x_off, is_face, col in layers:
        row = []
        for u, v in outline_2d:
            lu = cu + (u - cu) * s_uv
            lv = cv + (v - cv) * s_uv
            p = origin + rot_mat @ V((x_off, lu, lv))
            uv = waffle_uv(lu, lv, span=uv_span) if is_face else (0.5, 0.07)
            row.append(g.point(p, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True)


def make_fan_fin_outline(root_w, tip_w, length, scallops=3, scallop_depth=13.0, sweep_v=0.0):
    pts = []
    pts.append((0.0, -root_w * 0.5))
    pts.append((length * 0.5, -0.5 * (root_w * 0.5 + tip_w * 0.5) + sweep_v * 0.45))
    n_edge = scallops * 4
    for i in range(n_edge + 1):
        t = i / n_edge
        v = -tip_w * 0.5 + t * tip_w + sweep_v
        phase = (t * scallops) % 1.0
        dip = -scallop_depth * sin(phase * pi)
        arch = 11.0 * sin(t * pi)
        pts.append((length + dip + arch, v))
    pts.append((length * 0.5, 0.5 * (root_w * 0.5 + tip_w * 0.5) + sweep_v * 0.45))
    pts.append((0.0, root_w * 0.5))
    return pts


def build_waffle_fins(g):
    """Build all 7 contoured scalloped waffle fins + candy-cane spines & pink Pocky pins."""
    # ── 1. MAIN FRONT DORSAL WAFFLE FIN (Larger, swept boldly over Band 1) + 4 Striped Spines ──
    dorsal_origin = V((0.0, 114.0, 464.0))
    dorsal_outline = [
        (-66.0, -6.0),   # front root tucked right behind frosting crown
        (-34.0, 92.0),   # sweeping leading edge
        (18.0, 174.0),   # tall top-front spine tip 1
        (42.0, 144.0),   # scallop dip 1
        (82.0, 152.0),   # spine tip 2
        (94.0, 114.0),   # scallop dip 2
        (128.0, 108.0),  # spine tip 3
        (120.0, 68.0),   # scallop dip 3
        (146.0, 52.0),   # rear spine tip 4
        (110.0, 10.0),   # rear base
        (44.0, -10.0),   # mid base
    ]
    add_sculpted_wafer_fin(g, dorsal_origin, rotation(), dorsal_outline, half_thick=11.5, uv_span=155.0)

    spine_paths = [
        [(-64.0, -10.0), (-32.0, 92.0), (20.0, 180.0)],
        [(-18.0, -8.0), (32.0, 76.0), (86.0, 158.0)],
        [(26.0, -8.0), (80.0, 54.0), (132.0, 112.0)],
        [(64.0, -8.0), (108.0, 24.0), (150.0, 54.0)],
    ]
    for idx, sp in enumerate(spine_paths):
        world_sp = [dorsal_origin + V((0.0, u, v)) for (u, v) in sp]
        r0 = 10.0 if idx == 0 else 7.6
        r1 = 5.4 if idx == 0 else 4.4
        g.tube(world_sp, [r0, 0.5 * (r0 + r1), r1], "ffe4ec", "Root", n=7, steps=2, stripe=36)

    # ── 2. SMALL REAR DORSAL WAFFLE FIN (Top of Band 2) ──
    p_rd, _ = torso_surface_point(248.0, pi * 0.5, radial_offset=-4.0)
    rd_outline = make_fan_fin_outline(root_w=54.0, tip_w=92.0, length=88.0, scallops=3, scallop_depth=10.0)
    add_sculpted_wafer_fin(g, p_rd, rotation(x=54), rd_outline, half_thick=9.0, uv_span=92.0)

    # ── 3. SMALL REAR VENTRAL / ANAL WAFFLE FIN (Bottom of Band 2, cleanly lifted above ground) ──
    p_rv, _ = torso_surface_point(250.0, -pi * 0.5, radial_offset=-6.0)
    rv_outline = make_fan_fin_outline(root_w=48.0, tip_w=82.0, length=74.0, scallops=3, scallop_depth=9.0)
    add_sculpted_wafer_fin(g, p_rv, rotation(x=-48), rv_outline, half_thick=9.0, uv_span=88.0)

    # ── 4. LEFT (+X) & RIGHT (-X) PECTORAL WAFFLE FINS + PROMINENT PINK CANDY PINS ──
    # Upright-canted triangular fan waffle crackers flared cleanly outward from Band 1!
    pec_outline = make_fan_fin_outline(root_w=54.0, tip_w=150.0, length=138.0, scallops=3, scallop_depth=11.0)
    for s, _ in SIDES:
        th = radians(-4.0) if s > 0 else pi + radians(4.0)
        p_root, _ = torso_surface_point(124.0, th, radial_offset=20.0)
        # Flared cleanly outward (+34°) so fin clears Band 1 & pink pin reads vividly on outer face!
        rot_pec = rotation(x=-4, y=s * 14, z=s * -34)
        add_sculpted_wafer_fin(g, p_root + V((s * 14.0, 2.0, 4.0)), rot_pec, pec_outline, half_thick=10.5, uv_span=118.0)
        # Signature pink candy stick pin emerging clearly from Band 1 chocolate bar across fin front-outer face!
        pin_in = p_root + V((-s * 16.0, -10.0, 5.0))
        pin_out = p_root + V((s * 58.0, 26.0, 5.0))
        g.tube([pin_in, pin_out], [8.2, 7.4], PIN_PINK, "Root", n=8)
        g.egg(pin_out, 7.8, PIN_PINK_HI, "Root", 7, 5)

    # ── 5. LEFT (+X) & RIGHT (-X) PELVIC / GROUND-SUPPORT WAFFLE FINS ──
    # Sturdy angled twin waffle fins reaching cleanly to the lowest Z (sole Z=0 grounding points!)
    pelv_outline = make_fan_fin_outline(root_w=66.0, tip_w=118.0, length=172.0, scallops=3, scallop_depth=7.0)
    for s, _ in SIDES:
        th = radians(-54.0) if s > 0 else radians(-126.0)
        p_root, _ = torso_surface_point(104.0, th, radial_offset=4.0)
        rot_pelv = rotation(x=-58, y=s * 34, z=s * -26)
        add_sculpted_wafer_fin(g, p_root + V((s * 8.0, 4.0, 2.0)), rot_pelv, pelv_outline, half_thick=11.0, uv_span=118.0)
        pin_in = p_root + V((-s * 12.0, -8.0, 14.0))
        pin_out = p_root + V((s * 40.0, 20.0, -34.0))
        g.tube([pin_in, pin_out], [7.6, 6.8], PIN_PINK, "Root", n=7)
        g.egg(pin_out, 7.2, PIN_PINK_HI, "Root", 7, 5)

    # ── 6. LARGE FLARED SCALLOPED BUTTERFLY WAFFLE TAIL FIN (Caudal Fin at +Y, gently lifted) ──
    p_tail = V((0.0, 352.0, 286.0))
    tail_outline = [
        (0.0, -50.0),     # lower root deeply embedded in Band 3 peduncle
        (64.0, -98.0),    # bold lower flare
        (164.0, -148.0),  # bottom lobe corner (clearly lifted above Z=0!)
        (178.0, -110.0),  # lower scallop lobe
        (158.0, -72.0),   # lower scallop dip
        (170.0, -36.0),   # mid-lower lobe
        (148.0, 0.0),     # central butterfly notch
        (170.0, 36.0),    # mid-upper lobe
        (158.0, 72.0),    # upper scallop dip
        (178.0, 114.0),   # upper scallop lobe
        (164.0, 158.0),   # top lobe corner
        (64.0, 104.0),    # bold upper flare
        (0.0, 52.0),      # upper root deeply embedded in Band 3 peduncle
    ]
    add_sculpted_wafer_fin(g, p_tail, rotation(), tail_outline, half_thick=12.5, uv_span=165.0)


def build():
    g = CaLongDen("calongden", unit=0.001, triangle_budget=18000)

    build_hollow_donut_head(g)
    build_head_frosting_and_sprinkles(g)
    build_asymmetric_eyes(g)
    build_teeth_and_tongue(g)
    build_angler_lure(g)
    build_segmented_torso(g)
    build_waffle_fins(g)

    g.export_showcase(target_height=840, ground=True)


if __name__ == "__main__":
    build()
