"""Cá Mập Kem (camapkem) — Showcase Static 3D Model v2 (2-star Rare M_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/2star/M_size/camapkem_x.webp

Key v2 refinements from v1 visual review:
1. Dorsal fin reshaped into a bold, wide swept shark triangle with thick glossy
   white vanilla icing draped generously over BOTH upper faces (no skinny front
   caterpillar tube!), clean rounded side drips, bright sprinkles, and short sturdy
   anchor peg seated into the front shoulder tablet.
2. Smooth golden-biscuit snout tip + dark nostril dimples fully revealed underneath
   cleanly sculpted chocolate glaze drips (removed protruding mustache lip).
3. Bigger, bolder, hilariously bulging goofy eyes (`add_goofy_eye`) framed proudly
   by the shifted-forward pastel pink frosting crown.
4. Enlarged (+35%) chunky alternating 3-band candy-corn & sharp white shark teeth
   prominently visible in front/3-4/side views, plus wider, plumper grooved pink
   tongue lolling playfully out over the LEFT (+X) lip and cleaner seamless pink
   chin frosting.
5. Larger, crisper scalloped digestive biscuit flank patches, slightly wider wafer
   saddle band hugging the torso seamlessly, and tighter rear chocolate-to-collar
   transition.
6. Shorter, chunkier, thicker chocolate-filled wafer pectoral fins mounted closer on
   sturdier cream pegs (grounded solidly at Z=0 without skinny A-frame stance).
7. Tighter, sleeker braided marshmallow wraps hugging the upper & lower forked
   waffle tail lobes (eliminating vertical puff bulge in Rear view) + slightly
   wider asymmetric crescent shark tail silhouette.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, sin, sqrt, tau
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
    add_candy_corn,
    add_chocolate_tablet,
    add_goofy_eye,
    add_scalloped_biscuit_patch,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_twisted_rope,
)

# ── Palette closely matched to camapkem_x.webp ────────────────────────────────
DOUGH_HI = "f6d298"
DOUGH_MID = "e5b26e"
DOUGH_SHADE = "be8142"

CHOCO_GLAZE_HI = "864b2c"
CHOCO_GLAZE = "62331d"
CHOCO_GLAZE_DK = "421d0f"

PINK_ICING_HI = "ffcae0"
PINK_ICING = "f78db8"
PINK_ICING_DK = "d15789"

WHITE_ICING_HI = "fffef9"
WHITE_ICING = "fff5e4"
WHITE_ICING_DK = "e5d3ba"

WAFFLE_HI = "f7ce80"
WAFFLE_MID = "e8ad5c"
WAFFLE_RIM = "c9823c"
WAFFLE_FILLING = "4f2616"

GUM_PINK = "f49cb9"
GUM_PINK_DK = "c76586"
MOUTH_DARK = "40121e"
MOUTH_MID = "742838"
TONGUE_HI = "ffa3be"
TONGUE_MID = "ee6890"
TONGUE_DK = "b43359"

PEG_CREAM = "f6ebd9"
PEG_END = "dfd0ba"
HOLE_DARK = "29110a"

MARSH_COLORS = ("f9b4cd", "fff8f0", "ffe0eb")

# Isotropic 1:1 square diamond waffle UV calibration (band y in [0.155, 0.485])
WAFFLE_U_HALF = 0.46
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)


def waffle_uv(x, y, span=150.0):
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def biscuit_uv(x, y, span=90.0):
    u = 0.5 + 0.44 * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.65 + 0.125 * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def ellipsoid_point(center, radii, direction, embed=0.0):
    """Exact point & outward unit normal on an ellipsoid surface along direction."""
    rx, ry, rz = radii
    d = V(direction).normalized()
    denom = sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    pt_rel = d / denom
    nrm = V((pt_rel.x / (rx * rx), pt_rel.y / (ry * ry), pt_rel.z / (rz * rz))).normalized()
    return V(center) + pt_rel - nrm * embed, nrm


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


class CaMapKem(CandyShowcase):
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

            # Warm golden digestive biscuit pinholes in band y in [0.505, 0.795]
            bu = x_norm * 14.0
            bv = (y_norm - 0.65) * 14.0
            bdot = ((bu % 1.0) - 0.5) ** 2 + ((bv % 1.0) - 0.5) ** 2
            cookie = np.clip(
                0.96
                - 0.54 * np.exp(-bdot / 0.011)
                + 0.08 * np.exp(-(((np.sqrt(bdot) - 0.145) / 0.045) ** 2)),
                0.38,
                1.0,
            )
            b_zone = (y_norm > 0.505) & (y_norm < 0.795)
            pixels[b_zone, 0] = cookie[b_zone] ** 0.72
            pixels[b_zone, 1] = cookie[b_zone] ** 1.16
            pixels[b_zone, 2] = cookie[b_zone] ** 1.52

            # Clean red-and-white diagonal candy-cane stripes in y > 0.82
            s_zone = y_norm > 0.82
            s_phase = (x_norm * 8.0) % 1.0
            pixels[s_zone, :3] = [1.0, 0.98, 0.95]
            red_mask = s_zone & (s_phase < 0.45)
            pixels[red_mask, :3] = [0.92, 0.24, 0.30]
            dark_edge = s_zone & (s_phase < 0.06)
            pixels[dark_edge, :3] = [0.70, 0.14, 0.20]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


# ── Shared tapered shark torso spine (shoulder -> peduncle) ──────────────────
BODY_SPINE = [
    V((0, -108, 286)),
    V((0, -32, 288)),
    V((0, 62, 282)),
    V((0, 158, 272)),
    V((0, 250, 266)),
    V((0, 336, 272)),
]
BODY_RADII = [
    (150, 140),
    (160, 148),
    (146, 136),
    (120, 112),
    (86, 82),
    (56, 56),
]
_BODY_PTS = spline(BODY_SPINE, 3)
_BODY_RADS = spline([V((w, h, 0)) for w, h in BODY_RADII], 3)


def body_frame(idx):
    p = _BODY_PTS[idx]
    prev = _BODY_PTS[max(0, idx - 1)]
    nxt = _BODY_PTS[min(len(_BODY_PTS) - 1, idx + 1)]
    tang = (nxt - prev).normalized()
    right = X
    up = right.cross(tang).normalized()
    if up.z < 0:
        up = -up
    rw, rh = _BODY_RADS[idx].x, _BODY_RADS[idx].y
    return p, tang, right, up, rw, rh


def body_surface(idx, theta, embed=0.0):
    """Point and outward unit normal on the shark torso shell at ring idx, angle theta."""
    p, tang, right, up, rw, rh = body_frame(idx)
    ca, sa = cos(theta), sin(theta)
    z_mod = 0.96 if sa > 0 else 0.98
    sh_x = ca * (1.0 + 0.05 * (abs(ca) ** 2))
    sh_z = sa * z_mod
    rel = right * (rw * sh_x) + up * (rh * sh_z)
    nrm = (right * (ca / rw) + up * (sa / (rh * z_mod))).normalized()
    return p + rel - nrm * embed, nrm, tang


def add_shark_torso_core(g):
    n = 20
    rows = []
    arc_len = 0.0
    for i in range(len(_BODY_PTS)):
        p, tang, right, up, rw, rh = body_frame(i)
        if i > 0:
            arc_len += (p - _BODY_PTS[i - 1]).length
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            z_mod = 0.96 if sa > 0 else 0.98
            sh_x = ca * (1.0 + 0.05 * (abs(ca) ** 2))
            wp = p + right * (rw * sh_x) + up * (rh * sa * z_mod)
            if sa < -0.42:
                col = tint(WAFFLE_RIM, WAFFLE_HI, smooth(-sa - 0.3))
                uv = waffle_uv(arc_len - 200.0, ca * 110.0, span=185.0)
            else:
                col = tint(CHOCO_TRENCH, CHOCO_BASE, smooth(0.45 + 0.35 * (1.0 - abs(sa))))
                uv = (0.5, 0.07)
            row.append(g.point(wp, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True, loop=False)


def place_surface_tablet(g, idx, theta, sy, sz, depth=22, embed=7.0):
    pos, nrm, tang = body_surface(idx, theta, embed=embed)
    y_ax = (tang - nrm * tang.dot(nrm)).normalized()
    z_ax = nrm.cross(y_ax).normalized()
    rm = Matrix((nrm, y_ax, z_ax)).transposed()
    add_chocolate_tablet(
        g,
        pos,
        rm,
        sy=sy,
        sz=sz,
        depth=depth,
        normal_axis="x",
        normal_sign=1,
        trench_col=CHOCO_TRENCH,
        base_col=CHOCO_BASE,
        mid_col=CHOCO_MID,
        top_col=CHOCO_TOP,
    )


def place_surface_wafer_band(g, idx, thetas, width_y, thick=15, embed=6.5, span_uv=120.0):
    """Wrap a scalloped golden waffle band cleanly over the back and sides at ring idx."""
    n_arc = len(thetas)
    rows = []
    for y_off_s, h_off, col_top, uv_flag in [
        (-0.50, -4.0, WAFFLE_RIM, False),
        (-0.46, thick, WAFFLE_MID, True),
        (0.0, thick + 3.5, WAFFLE_HI, True),
        (0.46, thick, WAFFLE_MID, True),
        (0.50, -4.0, WAFFLE_RIM, False),
    ]:
        row = []
        for k, th in enumerate(thetas):
            pos, nrm, tang = body_surface(idx, th, embed=embed)
            scallop = 1.0 + 0.08 * sin(k * pi * 2.0)
            wp = pos + tang * (y_off_s * width_y * scallop) + nrm * h_off
            if uv_flag:
                uv = waffle_uv(k * 42.0 - n_arc * 21.0, y_off_s * width_y, span=span_uv)
            else:
                uv = (0.5, 0.07)
            row.append(g.point(wp, col_top, "Root", uv))
        rows.append(row)
    for r_i in range(len(rows) - 1):
        a, b = rows[r_i], rows[r_i + 1]
        for k in range(n_arc - 1):
            g.faces.append((a[k], a[k + 1], b[k + 1], b[k]))
    a0, a1 = rows[0], rows[-1]
    for k in range(n_arc - 1):
        g.faces.append((a1[k], a1[k + 1], a0[k + 1], a0[k]))
    for end_k, flip in [(0, False), (n_arc - 1, True)]:
        ring_e = [rows[r_i][end_k] for r_i in range(len(rows))]
        g.faces.append(tuple(ring_e[::-1] if flip else ring_e))


def add_triangle_waffle_fin(
    g,
    base_pts,
    heights,
    thicknesses,
    side_normal=X,
    bite_notches=None,
    uv_span=155.0,
    edge_col=WAFFLE_RIM,
    face_hi=WAFFLE_HI,
    face_mid=WAFFLE_MID,
):
    """Sculpted triangular airfoil waffle fin with optional bitten trailing notches."""
    sn = V(side_normal).normalized()
    rows = []
    for i in range(len(base_pts)):
        p_lead, p_trail = V(base_pts[i][0]), V(base_pts[i][1])
        if bite_notches and i in bite_notches:
            p_trail = p_trail.lerp(p_lead, bite_notches[i])
        mid = p_lead.lerp(p_trail, 0.5)
        chord = p_trail - p_lead
        hw = max(4.0, chord.length * 0.5)
        c_dir = chord.normalized() if chord.length > 1e-3 else Y
        ht = thicknesses[i]
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            ln = (abs(sa) ** 0.50) * (1.0 if sa >= 0 else -1.0) * ht
            lc = ca * hw
            wp = mid + c_dir * lc + sn * ln
            is_face = abs(sa) > 0.28
            if is_face:
                col = tint(face_mid, face_hi, 0.55 + 0.45 * (1.0 - abs(ca) * 0.5))
                uv = waffle_uv(lc * 1.15, heights[i] - 55.0, span=uv_span)
            else:
                col = edge_col
                uv = (0.5, 0.07)
            row.append(g.point(wp, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True, loop=False)


def add_dorsal_fin_with_icing(g):
    """Bold wide swept-back bitten waffle shark dorsal fin + broad draped white icing cap + peg."""
    base_pts = [
        (V((0, -88, 372)), V((0, 118, 362))),
        (V((0, -54, 428)), V((0, 108, 418))),
        (V((0, -18, 480)), V((0, 74, 474))),   # iconic bite notch right here!
        (V((0, 18, 530)), V((0, 108, 522))),
        (V((0, 56, 574)), V((0, 134, 568))),
        (V((0, 90, 610)), V((0, 140, 604))),
        (V((0, 112, 626)), V((0, 132, 622))),
    ]
    heights = [0, 54, 106, 156, 200, 236, 252]
    thicknesses = [26, 23, 20, 18, 15, 12, 8]
    add_triangle_waffle_fin(
        g,
        base_pts,
        heights,
        thicknesses,
        side_normal=X,
        bite_notches={2: 0.34},
        uv_span=152.0,
    )

    # Thick glossy white vanilla icing cap draping broadly over BOTH faces of the upper-leading fin!
    icing_stations = [
        (V((0, -48, 438)), V((0, 56, 460)), 26.5),
        (V((0, -18, 484)), V((0, 78, 498)), 24.5),
        (V((0, 14, 532)), V((0, 106, 536)), 22.0),
        (V((0, 52, 576)), V((0, 134, 572)), 19.5),
        (V((0, 88, 612)), V((0, 142, 608)), 16.0),
        (V((0, 112, 632)), V((0, 136, 628)), 11.5),
    ]
    icing_rows = []
    for i, (p0, p1, ht) in enumerate(icing_stations):
        t = i / max(1, len(icing_stations) - 1)
        mid = p0.lerp(p1, 0.5)
        chord = p1 - p0
        hw = max(5.0, chord.length * 0.5)
        c_dir = chord.normalized()
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            drip_shift = 9.0 * sin(t * pi * 3.5 + 0.3) if ca > 0.15 else 0.0
            lc = ca * hw + drip_shift
            ln = (abs(sa) ** 0.50) * (1.0 if sa >= 0 else -1.0) * ht
            wp = mid + c_dir * lc + X * ln
            col = tint(WHITE_ICING_DK, WHITE_ICING_HI, smooth(0.55 + 0.45 * t - 0.14 * ca))
            row.append(g.point(wp, col, "Root"))
        icing_rows.append(row)
    add_solid_loft(g, icing_rows, cap=True, loop=False)

    # Soft rounded scalloped white icing drip lobes melting down BOTH sides of the fin!
    for s, _ in SIDES:
        for dy, dz, rx, ry, rz in [
            (-16, 444, 14, 19, 24),
            (18, 476, 13, 18, 22),
            (54, 514, 12, 17, 20),
            (88, 550, 11, 16, 18),
        ]:
            g.egg((s * 14, dy, dz), (rx, ry, rz), WHITE_ICING, "Root", 9, 5)

        d_sprinkles = [
            (22.0, -4, 474, (0, 14, 8)),
            (22.0, 32, 490, (0, 12, -10)),
            (21.0, 20, 520, (0, 14, -6)),
            (20.0, 62, 534, (0, 10, 12)),
            (19.0, 58, 562, (0, 13, 8)),
            (18.0, 96, 578, (0, 12, -8)),
            (16.0, 104, 602, (0, 11, 7)),
            (19.0, 80, 558, (0, -11, 10)),
        ]
        for j, (sx, sy, sz, dv) in enumerate(d_sprinkles):
            add_sprinkle_pill(
                g,
                (s * (sx + 2.5), sy, sz),
                dv,
                SPRINKLES[(j + (2 if s < 0 else 0)) % len(SPRINKLES)],
                r=3.9,
                n=5,
            )

    # Short sturdy cream skewer pegs anchoring dorsal fin cleanly into the front shoulder tablets
    for s, _ in SIDES:
        p_in, nrm, _ = body_surface(3, pi * 0.5 - s * 0.46, embed=14.0)
        p_top = V((s * 24, -14, 418))
        g.egg(p_in + nrm * 5.0, (14, 14, 14), HOLE_DARK, "Root", 8, 5)
        g.tube([p_in, p_top], [10.0, 9.2], PEG_CREAM, "Root", n=7, steps=1)


def add_layered_pectoral_fin(g, side_sign=1):
    """Shorter, chunkier chocolate-cream layered wafer pectoral fin on sturdy peg, grounded at Z=0!"""
    mount, nrm, _ = body_surface(3, (0.04 if side_sign > 0 else pi - 0.04), embed=10.0)
    mount = V((mount.x * 0.90, mount.y - 4, mount.z - 52))
    g.egg(mount + nrm * 7.0, (19, 20, 19), HOLE_DARK, "Root", 8, 5)

    # Closer sturdy peg so fin hugs the body dynamically without wide A-frame stilts!
    fin_root = mount + V((side_sign * 26, 8, -26))
    g.tube([mount, fin_root], [11.5, 10.5], PEG_CREAM, "Root", n=8, steps=1)
    g.egg(fin_root + V((side_sign * 2, 0, 2)), (12.5, 12.5, 10.0), PEG_END, "Root", 7, 4)

    # Sweep gracefully outward (±X), backward (+Y), and downward (-Z) to ground at Z=0!
    span_dir = V((side_sign * 0.50, 0.46, -0.734)).normalized()
    chord_ref = V((0, -1, 0))
    chord_dir = (chord_ref - span_dir * chord_ref.dot(span_dir)).normalized()
    face_n = span_dir.cross(chord_dir).normalized()
    if face_n.x * side_sign < 0:
        face_n = -face_n

    stations = [
        (0.00, 60.0, 0.0),
        (0.18, 72.0, 0.0),
        (0.38, 76.0, 0.24),   # crisp bite notch on leading edge!
        (0.56, 74.0, 0.0),
        (0.76, 68.0, 0.09),
        (0.92, 56.0, 0.0),
        (1.00, 38.0, 0.0),
    ]
    length = 248.0

    def make_slab(offset_n, half_t, is_wafer=True, edge_col=WAFFLE_RIM, c_hi=WAFFLE_HI, c_mid=WAFFLE_MID):
        rows = []
        for t, hw, bite in stations:
            c = fin_root + span_dir * (t * length) + face_n * offset_n
            lead_hw = hw * (1.0 - bite * 1.15)
            trail_hw = hw * (1.0 + 0.04 * sin(t * pi * 3.0))
            row = []
            for a in angles(12):
                ca, sa = cos(a), sin(a)
                lc = ca * (lead_hw if ca > 0 else trail_hw)
                ln = (abs(sa) ** 0.45) * (1.0 if sa >= 0 else -1.0) * half_t
                wp = c + chord_dir * lc + face_n * ln
                if is_wafer and abs(sa) > 0.30:
                    col = tint(c_mid, c_hi, 0.52 + 0.45 * (1.0 - t * 0.35))
                    uv = waffle_uv(t * length - length * 0.5, lc, span=145.0)
                else:
                    col = edge_col if not is_wafer else WAFFLE_RIM
                    uv = (0.5, 0.07)
                row.append(g.point(wp, col, "Root", uv))
            rows.append(row)
        add_solid_loft(g, rows, cap=True, loop=False)

    # Chunkier thicker ice-cream wafer sandwich layers!
    make_slab(0.0, 9.0, is_wafer=False, edge_col=WAFFLE_FILLING)
    make_slab(12.2, 8.2, is_wafer=True)
    make_slab(-12.2, 8.2, is_wafer=True)

    hole_outer = fin_root + span_dir * 26.0 + face_n * 20.0
    g.egg(hole_outer, (14, 14, 4.2), PEG_END, "Root", 8, 4)


def add_forked_waffle_tail(g):
    """Braided pastel marshmallow tail collar + wider crescent forked waffle shark caudal fin."""
    collar_c = V((0, 336, 272))
    g.egg(collar_c, (58, 44, 58), WHITE_ICING, "Root", 12, 7)

    # Braided closed loop hugging tightly around the tail wrist!
    loop_pts = []
    loop_rads = []
    for k in range(10):
        a = tau * k / 10.0
        loop_pts.append(collar_c + V((58 * cos(a), 3.0 * sin(a * 2.0), 61 * sin(a))))
        loop_rads.append(21.5)
    add_twisted_rope(
        g,
        loop_pts,
        loop_rads,
        MARSH_COLORS,
        turns=2.5,
        steps=2,
        n=6,
        loop=True,
        shade_col="d8a7b8",
    )

    # Wider crescent upper caudal lobe sweeping proudly up & back
    up_base = [
        (V((0, 344, 282)), V((0, 422, 274))),
        (V((0, 382, 342)), V((0, 466, 326))),
        (V((0, 424, 404)), V((0, 502, 386))),
        (V((0, 466, 462)), V((0, 526, 444))),
        (V((0, 502, 506)), V((0, 538, 494))),
        (V((0, 520, 528)), V((0, 538, 518))),
    ]
    add_triangle_waffle_fin(
        g,
        up_base,
        [0, 60, 122, 180, 224, 246],
        [20, 17, 15, 13, 10, 7],
        side_normal=X,
        bite_notches={2: 0.25},
        uv_span=156.0,
    )

    # Wider lower bitten caudal lobe
    lo_base = [
        (V((0, 344, 260)), V((0, 422, 274))),
        (V((0, 374, 214)), V((0, 452, 224))),
        (V((0, 406, 168)), V((0, 476, 178))),
        (V((0, 440, 132)), V((0, 488, 142))),
        (V((0, 466, 114)), V((0, 492, 122))),
    ]
    add_triangle_waffle_fin(
        g,
        lo_base,
        [0, 46, 92, 128, 146],
        [19, 16, 14, 11, 7],
        side_normal=X,
        bite_notches={1: 0.22, 3: 0.20},
        uv_span=148.0,
    )

    # Sleek, form-fitting pastel marshmallow wraps hugging ONLY the leading edge of each lobe (zero rear bulge!)
    for wrap_c, rx, rz, tilt_x, r_rope in [
        (V((0, 412, 366)), 20.5, 42.0, -40, 11.2),
        (V((0, 406, 178)), 19.5, 34.0, 38, 10.5),
    ]:
        rm = rotation(x=tilt_x)
        w_pts = [wrap_c + rm @ V((rx * cos(a), 0, rz * sin(a))) for a in angles(8)]
        add_twisted_rope(
            g,
            w_pts,
            [r_rope] * len(w_pts),
            MARSH_COLORS,
            turns=2.0,
            steps=2,
            n=5,
            loop=True,
            shade_col="d8a7b8",
        )


def build():
    g = CaMapKem("camapkem", triangle_budget=18000)
    B = "Root"

    # ── 1. SOLID WATERTIGHT TAPERED SHARK TORSO CORE ──
    add_shark_torso_core(g)

    # ── 2. BEVELED CHOCOLATE-BAR ARMOR + WAFER SADDLES + BISCUIT PATCHES ──
    tablet_cols = [
        (1, [0.10, 0.62, 1.18, pi - 1.18, pi - 0.62, pi - 0.10], 78, 86, 26),
        (4, [0.12, 0.66, 1.22, pi - 1.22, pi - 0.66, pi - 0.12], 74, 82, 24),
        (8, [0.16, 0.72, 1.28, pi - 1.28, pi - 0.72, pi - 0.16], 70, 74, 22),
        (11, [0.22, 0.86, pi * 0.5, pi - 0.86, pi - 0.22], 62, 62, 20),
        (13, [0.28, 0.96, pi * 0.5, pi - 0.96, pi - 0.28], 56, 50, 18),
    ]
    for c_idx, thetas, sy, sz, depth in tablet_cols:
        for th in thetas:
            place_surface_tablet(g, c_idx, th, sy=sy, sz=sz, depth=depth, embed=6.5)

    # Main scalloped golden wafer saddle band wrapped smoothly down into the mid-side biscuit patch
    main_thetas = [0.26 + (pi - 0.52) * i / 10.0 for i in range(11)]
    place_surface_wafer_band(g, 6, main_thetas, width_y=70.0, thick=17.0, embed=6.5, span_uv=155.0)

    # Secondary smaller wafer saddle patch on upper rear back
    rear_thetas = [0.76 + (pi - 1.52) * i / 6.0 for i in range(7)]
    place_surface_wafer_band(g, 9, rear_thetas, width_y=52.0, thick=15.0, embed=6.0, span_uv=122.0)

    # Larger crisp scalloped digestive biscuit flank patches seated squarely under the saddle band!
    for s, _ in SIDES:
        th = -0.02 if s > 0 else (pi + 0.02)
        bp, bn, bt = body_surface(6, th, embed=7.0)
        by_ax = (bt - bn * bt.dot(bn)).normalized()
        bz_ax = bn.cross(by_ax).normalized()
        bm = Matrix((bn, by_ax, bz_ax)).transposed()
        add_scalloped_biscuit_patch(
            g, bp, bm, rx=46.0, rz=48.0, thick=18.0, lobes=10, out_sign=1, n=16
        )

    # Front dark-chocolate torso rim collar hugging the back of the biscuit head seamlessly
    g.egg((0, -104, 286), (156, 52, 146), CHOCO_TRENCH, B, 18, 8)

    # ── 3. EXPRESSIVE SMOOTH GOLDEN-BISCUIT HEAD, SNOUT & WIDE-OPEN JAWS ──
    head_c = V((0, -162, 306))
    head_r = (146, 128, 126)
    g.egg(
        head_c,
        head_r,
        lambda q: tint(DOUGH_SHADE, DOUGH_HI, smooth(q.z * 0.55 + 0.45 - q.y * 0.18)),
        B,
        20,
        12,
    )

    # Sculpted overhanging golden-biscuit shark snout clearly visible below chocolate glaze!
    snout_c = V((0, -264, 302))
    snout_r = (118, 126, 74)
    g.egg(
        snout_c,
        snout_r,
        lambda q: tint(DOUGH_SHADE, DOUGH_HI, smooth(q.z * 0.62 + 0.46 - q.y * 0.25)),
        B,
        18,
        10,
        rot=rotation(x=-6),
    )

    # Cute dark nostril dimples cleanly exposed on front sides of snout!
    for s, _ in SIDES:
        np_pt, nn = ellipsoid_point(snout_c, snout_r, (s * 0.52, -0.82, 0.06), embed=1.0)
        g.egg(np_pt + nn * 2.0, (10.0, 9.0, 7.0), HOLE_DARK, B, 7, 4)

    # Deep dark burgundy mouth interior cavity recessed safely behind teeth
    g.egg(
        (0, -206, 224),
        (106, 108, 72),
        lambda q: tint(MOUTH_DARK, MOUTH_MID, smooth(-q.y * 0.5 + 0.4)),
        B,
        16,
        9,
    )

    # Chunky curved lower biscuit jaw angled boldly downward
    g.egg(
        (0, -228, 166),
        (106, 124, 46),
        lambda q: tint(DOUGH_SHADE, DOUGH_MID, smooth(-q.z * 0.4 + 0.6)),
        B,
        18,
        9,
        rot=rotation(x=24),
    )
    # Seamless pink icing chin underside collar blending into lower throat (no floating side blob!)
    g.egg((0, -144, 186), (110, 72, 44), tint(PINK_ICING_DK, PINK_ICING, 0.55), B, 14, 7)

    # ── 4. SMOOTH CHOCOLATE GLAZE + FORWARD-FRAMED PINK FROSTING CAP + SPRINKLES ──
    # Glossy dark-chocolate glaze draped smoothly over top of snout (pulled slightly higher/back!)
    choco_cap_c = V((0, -252, 338))
    choco_cap_r = (118, 124, 54)
    g.egg(
        choco_cap_c,
        choco_cap_r,
        lambda q: tint(CHOCO_GLAZE_DK, CHOCO_GLAZE_HI, smooth(q.z * 0.65 + 0.45)),
        B,
        20,
        10,
        rot=rotation(x=-6),
    )
    # Delicate scalloped chocolate glaze drip edge hugging the upper snout curve (no protruding mustache!)
    choco_rim_pts = []
    choco_rim_rads = []
    for k in range(15):
        u = (k / 14.0) * 2.0 - 1.0
        ang = u * 0.72 * pi
        x = sin(ang) * 124.0
        y = -182.0 - cos(ang) * 188.0 + abs(u) * 26.0
        drip = 11.0 * sin(k * 2.2 + 0.4)
        z = 344.0 - 16.0 * (abs(u) ** 1.3) + drip * 0.75
        choco_rim_pts.append(V((x, y, z)))
        choco_rim_rads.append(13.5 + 6.0 * max(0.0, -sin(k * 2.2 + 0.4)))
    g.tube(
        choco_rim_pts,
        choco_rim_rads,
        lambda t, a: tint(CHOCO_GLAZE_DK, CHOCO_GLAZE, smooth(sin(a) * 0.5 + 0.55)),
        B,
        n=8,
        steps=2,
    )

    # Secondary darker glaze blanket bridging forehead into pink cap cleanly
    g.egg((0, -178, 358), (144, 118, 84), tint(CHOCO_GLAZE_DK, CHOCO_GLAZE, 0.55), B, 18, 9)

    # Lush pastel PINK strawberry frosting cap shifted slightly forward to frame the HUGE bulging eyes!
    pink_cap_c = V((0, -182, 380))
    pink_cap_r = (142, 116, 74)
    g.egg(
        pink_cap_c,
        pink_cap_r,
        lambda q: tint(PINK_ICING_DK, PINK_ICING_HI, smooth(q.z * 0.65 + 0.44)),
        B,
        20,
        10,
    )
    pink_drip_pts = []
    pink_drip_rads = []
    for k in range(13):
        u = (k / 12.0) * 2.0 - 1.0
        ang = u * 0.70 * pi
        x = sin(ang) * 140.0
        y = -164.0 - cos(ang) * 114.0
        drip = 12.0 * sin(k * 2.4 + 0.6)
        z = 374.0 - 20.0 * abs(u) + drip * 0.7
        pink_drip_pts.append(V((x, y, z)))
        pink_drip_rads.append(16.0 + 6.0 * max(0.0, -sin(k * 2.4 + 0.6)))
    g.tube(
        pink_drip_pts,
        pink_drip_rads,
        lambda t, a: tint(PINK_ICING_DK, PINK_ICING_HI, smooth(sin(a) * 0.5 + 0.55)),
        B,
        n=8,
        steps=2,
    )

    # Surface-seated rainbow sprinkles on BOTH the dark-chocolate snout AND pink crown cap!
    choco_sprinkle_dirs = [
        (-0.34, -0.78, 0.52, (0.8, 0.2, 0.2)),
        (0.28, -0.82, 0.48, (-0.7, 0.3, 0.2)),
        (-0.62, -0.58, 0.52, (0.3, 0.8, 0.1)),
        (0.64, -0.56, 0.50, (-0.4, 0.8, 0.1)),
        (0.0, -0.68, 0.72, (0.9, -0.2, 0.2)),
        (-0.48, -0.34, 0.80, (0.5, 0.6, 0.1)),
        (0.50, -0.32, 0.80, (-0.6, 0.5, 0.1)),
    ]
    for i, (dx, dy, dz, sv) in enumerate(choco_sprinkle_dirs):
        sp, sn = ellipsoid_point(choco_cap_c, choco_cap_r, (dx, dy, dz), embed=0.2)
        tang = (V(sv) - sn * V(sv).dot(sn)).normalized() * 19.0
        add_sprinkle_pill(g, sp + sn * 4.2, tang, SPRINKLES[i % len(SPRINKLES)], r=4.6, n=5)

    pink_sprinkle_dirs = [
        (-0.22, -0.45, 0.86, (0.8, 0.2, 0.1)),
        (0.26, -0.42, 0.86, (-0.7, 0.4, 0.1)),
        (-0.56, -0.20, 0.80, (0.3, 0.8, 0.2)),
        (0.58, -0.18, 0.80, (-0.3, 0.8, 0.2)),
        (-0.44, 0.38, 0.81, (0.7, 0.4, 0.1)),
        (0.42, 0.36, 0.81, (-0.8, 0.3, 0.1)),
        (0.02, 0.08, 0.99, (0.9, -0.3, 0.0)),
        (-0.82, 0.12, 0.56, (0.2, 0.9, -0.2)),
        (0.82, 0.10, 0.56, (-0.2, 0.9, -0.2)),
    ]
    for i, (dx, dy, dz, sv) in enumerate(pink_sprinkle_dirs):
        sp, sn = ellipsoid_point(pink_cap_c, pink_cap_r, (dx, dy, dz), embed=0.4)
        tang = (V(sv) - sn * V(sv).dot(sn)).normalized() * 19.0
        add_sprinkle_pill(g, sp + sn * 2.8, tang, SPRINKLES[(i + 2) % len(SPRINKLES)], r=4.6, n=5)

    # ── 5. HUGE GOOFY BULGING MISMATCHED EYES (add_goofy_eye) ──
    # LEFT eye (+X, hero side facing viewer in 3/4 view): BIG bulging white orb!
    le_pos = V((108, -206, 368))
    le_look = V((0.64, -0.76, 0.04)).normalized()
    g.egg(le_pos - le_look * 15.0, (57, 57, 57), PINK_ICING_DK, B, 14, 8)
    add_goofy_eye(
        g,
        le_pos,
        r=54.0,
        iris_col="5c3a22",
        iris_rim="2b1812",
        look_dir=le_look,
        side_sign=1,
        iris_scale=0.31,
        dark_pupil=0.14,
        sclera_col="fffaff",
        sclera_n=22,
        sclera_m=12,
    )
    # RIGHT eye (-X, peeking goofily over far snout ridge)
    re_pos = V((-102, -214, 376))
    re_look = V((-0.54, -0.80, 0.24)).normalized()
    g.egg(re_pos - re_look * 13.0, (48, 48, 48), CHOCO_GLAZE_DK, B, 14, 8)
    add_goofy_eye(
        g,
        re_pos,
        r=45.0,
        iris_col="5c3a22",
        iris_rim="2b1812",
        look_dir=re_look,
        side_sign=-1,
        iris_scale=0.34,
        dark_pupil=0.15,
        sclera_col="fffaff",
        sclera_n=20,
        sclera_m=12,
    )

    # ── 6. PINK ICING GUMS, CHUNKY CANDY-CORN & SHARP TEETH, PLUMP TONGUE ──
    upper_gum_pts = [
        V((-104, -172, 260)),
        V((-90, -242, 262)),
        V((-50, -304, 266)),
        V((0, -328, 270)),
        V((50, -304, 266)),
        V((90, -242, 262)),
        V((104, -172, 260)),
    ]
    g.tube(
        upper_gum_pts,
        [15, 16, 15, 15, 15, 16, 15],
        lambda t, a: tint(GUM_PINK_DK, GUM_PINK, smooth(sin(a) * 0.5 + 0.5)),
        B,
        n=8,
        steps=2,
    )

    lower_gum_pts = [
        V((-94, -178, 222)),
        V((-82, -238, 190)),
        V((-46, -288, 174)),
        V((0, -306, 168)),
        V((46, -288, 174)),
        V((82, -238, 190)),
        V((94, -178, 222)),
    ]
    g.tube(
        lower_gum_pts,
        [14, 15, 14, 14, 14, 15, 14],
        lambda t, a: tint(GUM_PINK_DK, GUM_PINK, smooth(sin(a) * 0.5 + 0.5)),
        B,
        n=8,
        steps=2,
    )

    # BIG unmistakable alternating Candy-Corn & Sharp White Shark Teeth!
    upper_dense = spline(upper_gum_pts, 2)
    for idx_i, u_idx in enumerate([1, 2, 3, 4, 6, 8, 9, 10, 11]):
        base = upper_dense[u_idx] + V((0, -4, -5))
        extra_drop = 6.0 if 3 <= u_idx <= 9 else 0.0
        tip = base + V((base.x * -0.05, -8.0, -(50.0 if idx_i % 2 == 0 else 56.0) - extra_drop))
        if idx_i % 2 == 1:
            add_candy_corn(g, base, tip, r_base=15.0, n=7)
        else:
            add_sharp_tooth(g, base, tip, r_base=13.6, n=7)

    lower_dense = spline(lower_gum_pts, 2)
    for idx_i, l_idx in enumerate([1, 2, 3, 4, 6, 7, 10, 11]):
        base = lower_dense[l_idx] + V((0, -4, 4))
        tip = base + V((base.x * -0.05, -8.0, 44.0 if idx_i % 2 == 0 else 50.0))
        if idx_i % 2 == 0:
            add_candy_corn(g, base, tip, r_base=14.0, n=7)
        else:
            add_sharp_tooth(g, base, tip, r_base=12.8, n=7)

    # Plump, wider grooved pink tongue lolling playfully out over LEFT (+X) lower lip!
    t_spine = [
        V((-4, -196, 206)),
        V((26, -242, 204)),
        V((58, -288, 186)),
        V((88, -320, 152)),
        V((108, -330, 118)),
    ]
    t_pts = spline(t_spine, 2)
    t_rads = spline([V((38, 18, 0)), V((43, 19, 0)), V((42, 18, 0)), V((35, 15, 0)), V((22, 10, 0))], 2)
    t_rows = []
    for i, p in enumerate(t_pts):
        t = i / max(1, len(t_pts) - 1)
        prev = t_pts[max(0, i - 1)]
        nxt = t_pts[min(len(t_pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        right = (X - tang * X.dot(tang)).normalized()
        up = tang.cross(right).normalized()
        if up.z < 0 and t < 0.7:
            up = -up
        rw, rh = t_rads[i].x, t_rads[i].y
        row = []
        for a in angles(10):
            ca, sa = cos(a), sin(a)
            groove = -0.26 * (1.0 / (1.0 + (ca * 3.2) ** 2)) if sa > 0.15 else 0.0
            wp = p + right * (ca * rw) + up * ((sa + groove) * rh)
            is_groove = sa > 0.40 and abs(ca) < 0.25 and 0.15 < t < 0.85
            col = TONGUE_DK if is_groove else tint(TONGUE_MID, TONGUE_HI, smooth(sa * 0.5 + 0.45))
            row.append(g.point(wp, col, B))
        t_rows.append(row)
    add_solid_loft(g, t_rows, cap=True, loop=False)

    # ── 7. THREE CURVED RED-AND-WHITE CANDY-CANE GILL SLITS PER CHEEK ──
    for s, _ in SIDES:
        for j in range(3):
            gy = -168.0 + j * 23.0
            gx_mid = 146.0 - j * 4.0
            gill_pts = [
                V((s * (gx_mid - 14.0), gy - 2.0, 336.0 - j * 3.0)),
                V((s * gx_mid, gy - 8.0, 282.0 - j * 2.0)),
                V((s * (gx_mid - 10.0), gy - 10.0, 228.0)),
            ]
            g.tube(
                [p + V((-s * 3.5, 4.5, 0.0)) for p in gill_pts],
                [5.5, 5.5, 4.8],
                HOLE_DARK,
                B,
                n=5,
                steps=1,
            )
            g.tube(
                gill_pts,
                [6.8, 7.0, 6.0],
                WHITE,
                B,
                n=7,
                steps=2,
                stripe=19.0,
            )

    # ── 8. DORSAL, REAR DORSAL, PELVIC & ANAL WAFFLE FINS ──
    add_dorsal_fin_with_icing(g)

    add_triangle_waffle_fin(
        g,
        [
            (V((0, 212, 342)), V((0, 286, 326))),
            (V((0, 244, 386)), V((0, 290, 378))),
            (V((0, 268, 408)), V((0, 288, 402))),
        ],
        [0, 44, 66],
        [13, 10, 6],
        side_normal=X,
        uv_span=90.0,
    )

    add_triangle_waffle_fin(
        g,
        [
            (V((0, 224, 200)), V((0, 294, 212))),
            (V((0, 256, 168)), V((0, 296, 174))),
            (V((0, 276, 152)), V((0, 294, 156))),
        ],
        [0, 32, 48],
        [11, 8, 5],
        side_normal=X,
        uv_span=85.0,
    )

    for s, _ in SIDES:
        p_base = V((s * 72, 134, 182))
        add_triangle_waffle_fin(
            g,
            [
                (p_base + V((0, -34, 12)), p_base + V((0, 42, 6))),
                (p_base + V((s * 34, -4, -18)), p_base + V((s * 34, 46, -20))),
                (p_base + V((s * 52, 18, -32)), p_base + V((s * 50, 44, -32))),
            ],
            [0, 38, 58],
            [11, 8, 5],
            side_normal=V((0.25 * s, 0, 1.0)).normalized(),
            uv_span=92.0,
        )

    # ── 9. CHUNKY LAYERED WAFER PECTORAL FINS (GROUNDED AT Z=0) ──
    for s, _ in SIDES:
        add_layered_pectoral_fin(g, side_sign=s)

    # ── 10. BRAIDED MARSHMALLOW COLLAR & FORKED WAFFLE TAIL FIN ──
    add_forked_waffle_tail(g)

    g.export_showcase(target_height=760, ground=True)


if __name__ == "__main__":
    build()
