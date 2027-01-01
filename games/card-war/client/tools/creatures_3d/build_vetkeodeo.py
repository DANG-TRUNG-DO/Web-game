"""Vẹt Kẹo Dẻo (vetkeodeo) — Showcase Static 3D Model v3 (1★ Thường, M_size).

Zero-decimation CandyShowcase rebuild (raw_tris <= 18,000) closely matched to vetkeodeo_x.webp:
- Fixed continuous Frenet-free upper macaw beak loft (zero normal/winding flip at hook!)
  with creamy ivory white-chocolate upper bill & tucked dark-cocoa lower bill
- Compact, plump macaw proportions: bigger expressive head nestled right onto the chest so
  the beaded scarlet gummy throat collar meets the top candied citrus row with zero bare gap
- Sleek contoured white vanilla-icing face patches with curved rainbow cheek sprinkles &
  alert golden-amber parrot eyes (add_goofy_eye, zero bleed)
- Chunkier 3-band candy-corn crest + livelier thick pink/lime/cyan wavy sour-belt crest ribbons
- Vivid, saturated overlapping candied citrus slices (grapefruit/orange -> lemon -> blue-raspberry)
  positioned high along the full front chest contour right under the beaded collar, with crisp
  thin white pith rims & radial wedges
- Thick biscuit-and-strawberry wafer sandwich flanks nestled seamlessly beside the citrus rows
  + braided pastel pink-and-white marshmallow belly belt
- Lush overlapping outstretched rainbow candy wings (gap-free fan, plumper green licorice twist,
  chunky braided marshmallow leading edge, 3 plush rows of red/orange/yellow gummy coverts +
  bold yellow wrist fan, 12 distinct candy flight feathers per wing)
- Richer streaming multi-candy tail (wide golden waffle wafer bar grounding cleanly at Z=0,
  chunky twisted red/purple/blue licorice ropes, waving longitudinal rainbow belts, fluted
  sugared churro sticks) + sturdier pretzel feet with candy-corn claws.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; +deg pitches DOWN.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from mathutils import Matrix

from candy_sculpt import (
    SIDES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    clamp,
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    BISCUIT_LT,
    BISCUIT_RIM,
    CandyShowcase,
    add_candy_corn,
    add_goofy_eye,
    add_sprinkle_pill,
    basis_from_forward,
)

# ── Palette matched to vetkeodeo_x.webp ───────────────────────────────────────
RED_HI = "ff624e"
RED_MAIN = "e53432"
RED_DEEP = "a81a20"

ORANGE_HI = "ffb64a"
ORANGE_MAIN = "f67d26"
ORANGE_DEEP = "c64e12"

YELLOW_HI = "fff27c"
YELLOW_MAIN = "ffd230"
YELLOW_DEEP = "d99612"

PINK_HI = "ffa0ba"
PINK_MAIN = "f25c80"
PINK_DEEP = "c2345a"

SOFT_PINK = "f79ec0"
SOFT_PINK_HI = "ffd0e2"

CYAN_HI = "9ceaff"
CYAN_MAIN = "46c2ea"
CYAN_DEEP = "2486b6"

BLUE_WAFER_HI = "94dff6"
BLUE_WAFER = "56b8de"
BLUE_WAFER_DK = "3282ac"

GREEN_HI = "94ea74"
GREEN_MAIN = "4ab840"
GREEN_DEEP = "287824"

PURPLE_HI = "ca8ef2"
PURPLE_MAIN = "8d4ac6"
PURPLE_DEEP = "562286"

ICING_WHITE = "fffbf5"
ICING_SHADE = "ece0d4"

BEAK_HI = "fffaf0"
BEAK_MAIN = "f4e7cb"
BEAK_SHADE = "cfb992"
BEAK_BOT_HI = "6c4332"
BEAK_BOT = "442519"
BEAK_BOT_DK = "29140d"

CLAW_HI = "b87b4b"
CLAW_MAIN = "8b522a"
CLAW_DK = "5a3016"

CHURRO_HI = "fad492"
CHURRO_MAIN = "dfa058"
CHURRO_DK = "b26e32"

WAFER_GOLD_HI = "f8d490"
WAFER_GOLD = "e6b264"
WAFER_GOLD_DK = "b27636"

MARSH_PINK = "f8a8c6"
MARSH_WHITE = "fff9f2"
MARSH_SHADE = "d894ac"

EYE_IRIS = "fab818"
EYE_RIM = "4a2010"

SPRINKLE_COLS = ["f45a7c", "4cc8e8", "ffd638", "62cf68", "ff8c38", "fff8ec"]


# ── Telemetry & Curve Sampler ─────────────────────────────────────────────────
def tri_count(g):
    return g.raw_triangles()


def report_part(g, label, before):
    now = tri_count(g)
    print(f"  [tris] {label:24s}: +{now - before:5d}  (total={now:5d})")
    return now


def make_curve_sampler(ctrl_pts, ctrl_rx, ctrl_ry, steps=3, ref_dir=None):
    """Smooth spine sampler returning (pos, tang, right, back, rx, ry) and surface evaluator."""
    pts = spline([V(p) for p in ctrl_pts], steps)
    rxs = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_rx], steps)]
    rys = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_ry], steps)]
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = cum[-1]

    tangs, rights, backs = [], [], []
    prev_back = V(ref_dir if ref_dir is not None else Z).normalized()
    for i in range(len(pts)):
        p0 = pts[max(0, i - 1)]
        p1 = pts[min(len(pts) - 1, i + 1)]
        t = (p1 - p0).normalized()
        r = X.copy()
        r = (r - t * r.dot(t)).normalized()
        b = t.cross(r).normalized()
        if b.dot(prev_back) < 0:
            b = -b
        tangs.append(t)
        rights.append(r)
        backs.append(b)
        prev_back = b

    def sample(frac):
        s = clamp(frac) * total
        idx = 0
        for i in range(len(cum) - 1):
            if cum[i + 1] >= s:
                idx = i
                break
        else:
            idx = len(cum) - 2
        seg = max(1e-5, cum[idx + 1] - cum[idx])
        u = (s - cum[idx]) / seg
        p = pts[idx].lerp(pts[idx + 1], u)
        t = tangs[idx].lerp(tangs[idx + 1], u).normalized()
        r = rights[idx].lerp(rights[idx + 1], u).normalized()
        b = backs[idx].lerp(backs[idx + 1], u).normalized()
        rx = rxs[idx] + (rxs[idx + 1] - rxs[idx]) * u
        ry = rys[idx] + (rys[idx + 1] - rys[idx]) * u
        return p, t, r, b, rx, ry

    def surf(frac, ang, out_off=0.0):
        """ang=0 -> dorsal/top (+b), +pi/2 -> left (+X), pi -> ventral/front (-b), -pi/2 -> right (-X)."""
        p, t, r, b, rx, ry = sample(frac)
        ca, sa = cos(ang), sin(ang)
        n_dir = (r * (sa / max(1e-3, rx)) + b * (ca / max(1e-3, ry))).normalized()
        pos = p + r * (rx * sa) + b * (ry * ca) + n_dir * out_off
        return pos, n_dir

    return sample, surf


# ── Custom Candy Showcase Helpers ─────────────────────────────────────────────
def add_citrus_slice(g, center, normal_dir, r, thick, pulp_col, pulp_hi, rind_col, n_wedges=6):
    """Vivid candied citrus wheel: zest rim, crisp thin white pith ring, radial spokes & rich pulp."""
    center = V(center)
    mat, _, _, _ = basis_from_forward(normal_dir)
    n = n_wedges * 3  # 1 crisp white spoke + 2 rich juicy pulp vertices per wedge
    h = thick * 0.5
    ring_specs = [
        (0.94, -h, rind_col, False),
        (1.00, h * 0.42, rind_col, False),
        (0.93, h * 0.96, WHITE, False),      # crisp thin white pith ring
        (0.84, h * 1.04, None, True),        # broad saturated outer pulp + thin spokes
        (0.32, h * 1.05, None, True),        # inner juicy pulp + thin spokes
        (0.09, h * 1.02, WHITE, False),      # compact white pith center hub
    ]
    rows = []
    for s_r, lz, fixed_col, is_pulp in ring_specs:
        row = []
        for idx in range(n):
            a = tau * idx / n
            q = V((r * s_r * cos(a), r * s_r * sin(a), lz))
            if is_pulp:
                if idx % 3 == 0:
                    col = WHITE
                else:
                    col = pulp_hi if s_r < 0.5 else pulp_col
            else:
                col = fixed_col
            row.append(g.point(center + mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_wafer_slab(g, center, rot_mat, sx, sy, th, col_face, col_edge, holes=True):
    """Crisp low-poly bevelled rectangular biscuit/wafer slab (only 64 tris vs 288 for g.box!)."""
    center = V(center)
    hx, hy, hz = sx * 0.5, sy * 0.5, th * 0.5
    # 8-vertex chamfered rectangle in XY
    cham = min(5.5, hx * 0.22, hy * 0.22)
    corners = [
        (hx - cham, hy),
        (-hx + cham, hy),
        (-hx, hy - cham),
        (-hx, -hy + cham),
        (-hx + cham, -hy),
        (hx - cham, -hy),
        (hx, -hy + cham),
        (hx, hy - cham),
    ]
    layers = [
        (0.88, -hz, col_edge, False),
        (1.00, -hz * 0.55, col_edge, False),
        (1.00, hz * 0.55, col_edge, False),
        (0.88, hz, col_face, True),
    ]
    rows = []
    for sc, lz, col, use_uv in layers:
        row = []
        for lx, ly in corners:
            q = V((lx * sc, ly * sc, lz))
            uv = pastry(lx * sc, ly * sc, 15, holes=holes) if (use_uv and holes is not None) else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ q, col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_rainbow_belt(g, ctrl_pts, widths, thick, up_normal, steps=2, stripes=None):
    """Crisp flat longitudinal rainbow sour-belt ribbon (stripes run LENGTHWISE, zero UV stretch!)."""
    if stripes is None:
        stripes = [PINK_MAIN, YELLOW_MAIN, GREEN_HI, CYAN_MAIN]
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    ws = [v.x for v in spline([V((w, 0, 0)) for w in widths], steps)] if steps > 1 else list(widths)
    m = len(pts)
    up_ref = V(up_normal).normalized()

    xs_u = [1.0, 0.72, 0.24, -0.24, -0.72, -1.0, -0.72, -0.24, 0.24, 0.72]
    ys_v = [0.0, 0.92, 1.00, 1.00, 0.92, 0.0, -0.92, -1.00, -1.00, -0.92]
    c_idx = [0, 0, 1, 2, 3, 3, 3, 2, 1, 0]

    rows = []
    for i, p in enumerate(pts):
        t = i / max(1, m - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        side = tang.cross(up_ref)
        if side.length < 1e-4:
            side = tang.cross(X if abs(tang.x) < 0.9 else Z)
        side.normalize()
        up = side.cross(tang).normalized()
        w = ws[i]
        th = thick * (0.55 if i == m - 1 else (0.85 if i == m - 2 else 1.0))
        row = []
        for u, v, ci in zip(xs_u, ys_v, c_idx):
            base_c = stripes[ci]
            if abs(u) > 0.95:
                col = tint(base_c, WHITE, 0.24)
            elif v < 0:
                col = tint(base_c, "6a3058", 0.09)
            else:
                col = tint(base_c, WHITE, 0.08 * t)
            pos = p + side * (u * w) + up * (v * th * 0.5)
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_candy_blade_feather(
    g,
    ctrl_pts,
    widths,
    thick,
    up_normal,
    col_base,
    col_hi,
    col_deep=None,
    steps=2,
    waffle=False,
    sprinkle_seed=None,
):
    """Plump rounded paddle-shaped candy flight feather (gummy, sprinkled, or waffle-grid wafer)."""
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    ws = [v.x for v in spline([V((w, 0, 0)) for w in widths], steps)] if steps > 1 else list(widths)
    m = len(pts)
    up_ref = V(up_normal).normalized()
    if col_deep is None:
        col_deep = tint(col_base, "502030", 0.28)

    sec = [
        (1.00, 0.00),
        (0.66, 0.88),
        (0.00, 1.00),
        (-0.66, 0.88),
        (-1.00, 0.00),
        (-0.66, -0.88),
        (0.00, -1.00),
        (0.66, -0.88),
    ]

    cum = [0.0]
    for i in range(1, m):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)

    frames = []
    rows = []
    for i, p in enumerate(pts):
        t = i / max(1, m - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        side = tang.cross(up_ref)
        if side.length < 1e-4:
            side = tang.cross(X if abs(tang.x) < 0.9 else Z)
        side.normalize()
        up = side.cross(tang).normalized()
        frames.append((p, tang, side, up, ws[i]))
        w = ws[i]
        th = thick * (0.50 if i == m - 1 else (0.85 if i == m - 2 else 1.0))
        row = []
        for u, v in sec:
            if waffle:
                col = tint(col_deep, col_hi, smooth(v * 0.45 + 0.58)) if abs(v) > 0.2 else col_deep
                uv = pastry(cum[i], u * w, 14, holes=False) if abs(v) > 0.5 else (0.5, 0.07)
            else:
                col = tint(col_deep, tint(col_base, col_hi, smooth(t * 0.65 + 0.25)), smooth(v * 0.45 + 0.55))
                uv = (0.5, 0.07)
            pos = p + side * (u * w) + up * (v * th * 0.5)
            row.append(g.point(pos, col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    # Punchy flush colorful sprinkles on front (4) & back (3) with compact n=4 pills!
    if sprinkle_seed is not None:
        front_spots = [
            (0.32, -0.32, 34),
            (0.48, 0.30, -28),
            (0.64, -0.26, 42),
            (0.80, 0.22, -32),
        ]
        back_spots = [
            (0.36, 0.26, -30),
            (0.56, -0.28, 36),
            (0.76, 0.18, -24),
        ]
        for face_s, spots in ((1, front_spots), (-1, back_spots)):
            for k, (frac, u_lat, ang_deg) in enumerate(spots):
                fi = min(m - 1, max(1, int(round(frac * (m - 1)))))
                p, tang, side, up, w = frames[fi]
                ang_r = radians(ang_deg)
                d_vec = (tang * cos(ang_r) + side * sin(ang_r)) * 14.5
                col = SPRINKLE_COLS[(sprinkle_seed + k + (0 if face_s > 0 else 2)) % len(SPRINKLE_COLS)]
                sp_pos = p + side * (u_lat * w * 0.80) + up * (face_s * (thick * 0.50))
                add_sprinkle_pill(g, sp_pos, d_vec, col, r=3.5, n=4)


def add_gummy_petal(g, base, tip, width, thick, up_normal, col_base, col_hi, col_deep=None, arch=6.0):
    """Plump glossy teardrop gummy covert feather (48 tris)."""
    base, tip = V(base), V(tip)
    if col_deep is None:
        col_deep = tint(col_base, "641220", 0.30)
    tang = (tip - base).normalized()
    up_ref = V(up_normal).normalized()
    side = tang.cross(up_ref)
    if side.length < 1e-4:
        side = tang.cross(X if abs(tang.x) < 0.9 else Z)
    side.normalize()
    up = side.cross(tang).normalized()

    profile = [
        (0.00, 0.58, 0.72),
        (0.28, 0.96, 1.00),
        (0.62, 1.00, 0.96),
        (0.86, 0.74, 0.72),
        (1.00, 0.26, 0.38),
    ]
    sec = [
        (1.0, 0.0),
        (0.55, 0.86),
        (-0.55, 0.86),
        (-1.0, 0.0),
        (-0.55, -0.86),
        (0.55, -0.86),
    ]
    rows = []
    for t, ws, ts in profile:
        p = base.lerp(tip, t) + up * (arch * sin(pi * t))
        row = []
        for u, v in sec:
            col = tint(col_deep, tint(col_base, col_hi, smooth(t * 0.75 + 0.15)), smooth(v * 0.45 + 0.58))
            pos = p + side * (u * width * ws) + up * (v * thick * 0.5 * ts)
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_twisted_licorice(g, ctrl_pts, r_start, r_end, col_base, col_hi, col_deep, flutes=4, turns=3.2, steps=3, n=10):
    """Crisp single-mesh fluted helical licorice / Twizzler rope."""
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    m = len(pts)
    axis = None
    rows = []
    for i, p in enumerate(pts):
        t = i / max(1, m - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = axis - tang * axis.dot(tang)
            if axis.length < 1e-4:
                axis = (X if abs(tang.x) < 0.9 else Y).cross(tang)
            axis.normalize()
        other = tang.cross(axis).normalized()
        r_mid = r_start + (r_end - r_start) * t
        twist = tau * turns * t
        row = []
        for a in angles(n):
            flute = 0.5 + 0.5 * cos(flutes * (a - twist))
            r_loc = r_mid * (0.76 + 0.30 * flute)
            col = tint(col_deep, tint(col_base, col_hi, flute), 0.25 + 0.75 * flute)
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r_loc, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_churro_stick(g, ctrl_pts, r_start, r_end, flutes=6, steps=2, n=12):
    """Fluted golden-tan sugared churro stick for the tail."""
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    m = len(pts)
    axis = None
    rows = []
    for i, p in enumerate(pts):
        t = i / max(1, m - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = axis - tang * axis.dot(tang)
            if axis.length < 1e-4:
                axis = (X if abs(tang.x) < 0.9 else Y).cross(tang)
            axis.normalize()
        other = tang.cross(axis).normalized()
        r_mid = r_start + (r_end - r_start) * t
        if i == m - 1:
            r_mid *= 0.68
        row = []
        for a in angles(n):
            flute = 0.5 + 0.5 * cos(flutes * a)
            r_loc = r_mid * (0.80 + 0.24 * flute)
            col = tint(CHURRO_DK, tint(CHURRO_MAIN, WHITE, 0.30 * flute), 0.28 + 0.72 * flute)
            row.append(g.point(p + (cos(a) * axis + sin(a) * other) * r_loc, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_wafer_tail_bar(g, ctrl_pts, width, thick, up_normal, steps=2):
    """Long bevelled golden waffle-grid wafer cookie bar for the main tail streamer."""
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    m = len(pts)
    up_ref = V(up_normal).normalized()
    cum = [0.0]
    for i in range(1, m):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)

    sec = [
        (1.00, 0.35),
        (0.86, 1.00),
        (-0.86, 1.00),
        (-1.00, 0.35),
        (-1.00, -0.35),
        (-0.86, -1.00),
        (0.86, -1.00),
        (1.00, -0.35),
    ]
    rows = []
    for i, p in enumerate(pts):
        t = i / max(1, m - 1)
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        side = tang.cross(up_ref)
        if side.length < 1e-4:
            side = tang.cross(X)
        side.normalize()
        up = side.cross(tang).normalized()
        w = width * (0.88 + 0.12 * (1.0 - t * 0.20))
        th = thick * (0.82 if i == m - 1 else 1.0)
        row = []
        for u, v in sec:
            is_face = abs(v) > 0.75
            col = tint(WAFER_GOLD, WAFER_GOLD_HI, 0.45) if is_face else WAFER_GOLD_DK
            uv = pastry(cum[i], u * w, 13, holes=False) if is_face else (0.5, 0.07)
            row.append(g.point(p + side * (u * w) + up * (v * th * 0.5), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_plush_braid(g, ctrl_pts, r_vals, colors, turns=3.2, steps=3, n=6, shade_col=MARSH_SHADE):
    """Smooth 2-strand plump twisted marshmallow rope (leading edge & belly belt)."""
    pts = spline([V(p) for p in ctrl_pts], steps) if steps > 1 else [V(p) for p in ctrl_pts]
    rads = [v.x for v in spline([V((r, 0, 0)) for r in r_vals], steps)] if steps > 1 else list(r_vals)
    m = len(pts)
    k = len(colors)
    axis = None
    frames = []
    for i, p in enumerate(pts):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(m - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = axis - tang * axis.dot(tang)
            if axis.length < 1e-4:
                axis = (X if abs(tang.x) < 0.9 else Y).cross(tang)
            axis.normalize()
        other = tang.cross(axis).normalized()
        frames.append((axis, other))

    for s_idx, base_col in enumerate(colors):
        s_pts = []
        s_rads = []
        for i in range(m):
            t = i / max(1, m - 1)
            ang = tau * (turns * t + s_idx / k)
            ax, ot = frames[i]
            rr = rads[i]
            s_pts.append(pts[i] + (cos(ang) * ax + sin(ang) * ot) * (rr * 0.44))
            s_rads.append(rr * 0.64)
        g.tube(
            s_pts,
            s_rads,
            lambda t, a, c=base_col: tint(c, shade_col, 0.14 * max(0.0, -sin(a))),
            "Root",
            n=n,
        )


# ── Part Builders ─────────────────────────────────────────────────────────────
def build_torso(g):
    """Compact plump diagonal scarlet gummy macaw torso + back feathers. Returns torso sampler."""
    ctrl_pts = [
        (0, 122, 336),  # 0.00 rump / tail root
        (0, 52, 372),   # 0.25 lower belly / thighs
        (0, -24, 424),  # 0.52 mid torso / shoulder zone
        (0, -90, 480),  # 0.80 upper chest (close to head — zero long empty neck!)
        (0, -124, 520), # 1.00 neck entering head base
    ]
    ctrl_rx = [56, 86, 100, 90, 72]
    ctrl_ry = [54, 86, 102, 92, 74]
    sample, surf = make_curve_sampler(ctrl_pts, ctrl_rx, ctrl_ry, steps=3, ref_dir=Z)

    rows = []
    n_rings = 12
    n_sec = 16
    for i in range(n_rings):
        f = i / (n_rings - 1)
        p, t, r, b, rx, ry = sample(f)
        row = []
        for a in angles(n_sec):
            ca, sa = cos(a), sin(a)
            pos = p + r * (rx * sa) + b * (ry * ca)
            col = tint(RED_DEEP, tint(RED_MAIN, RED_HI, smooth(ca * 0.55 + 0.45)), smooth(ca * 0.45 + 0.65))
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Layered scarlet gummy back mantle feathers for crisp Rear view
    for frac, cnt, w_p, l_p, col_b, col_h in [
        (0.68, 3, 32, 68, RED_MAIN, RED_HI),
        (0.46, 3, 34, 72, RED_MAIN, ORANGE_HI),
        (0.24, 3, 28, 66, RED_MAIN, RED_HI),
    ]:
        for k in range(cnt):
            ang = (k - (cnt - 1) * 0.5) * 0.48
            base, n_d = surf(frac, ang, out_off=-4.0)
            _, tang, _, _, _, _ = sample(frac)
            tip = base - tang * l_p + n_d * 10.0
            add_gummy_petal(g, base, tip, w_p, 16.0, n_d, col_b, col_h, RED_DEEP, arch=5.0)

    return sample, surf


def build_head_face_beak_crest(g):
    """Chunky scarlet gummy head, contoured white icing cheeks, golden eyes, hooked ivory beak & crest."""
    head_c = V((0, -148, 558))
    head_r = (82, 92, 84)

    # Main scarlet gummy head cranium
    g.egg(
        head_c,
        head_r,
        lambda q: tint(RED_DEEP, tint(RED_MAIN, RED_HI, smooth(q.z * 0.6 + 0.4)), smooth(q.z * 0.45 + 0.65)),
        "Root",
        n=18,
        m=12,
    )

    # Glossy scarlet gummy berry/feather beads framing forehead, brow, cheeks, & throat collar!
    brow_specs = [
        (0, -228, 606, 20, RED_MAIN),
        (-26, -220, 612, 19, RED_MAIN),
        (26, -220, 612, 19, RED_MAIN),
        (-52, -200, 608, 19, RED_MAIN),
        (52, -200, 608, 19, RED_MAIN),
        (-70, -172, 594, 19, RED_MAIN),
        (70, -172, 594, 19, RED_MAIN),
        (-76, -140, 574, 19, RED_MAIN),
        (76, -140, 574, 19, RED_MAIN),
        (-72, -118, 542, 18, ORANGE_MAIN),  # warm orange cheek accent
        (72, -118, 542, 18, ORANGE_MAIN),
        (-66, -138, 514, 17, YELLOW_MAIN),  # sunny yellow gummy berry behind white cheek
        (66, -138, 514, 17, YELLOW_MAIN),
    ]
    for bx, by, bz, br, bcol in brow_specs:
        bhi = RED_HI if bcol == RED_MAIN else (ORANGE_HI if bcol == ORANGE_MAIN else YELLOW_HI)
        g.egg(
            (bx, by, bz),
            (br, br * 1.06, br * 0.96),
            lambda q, cb=bcol, ch=bhi: tint(cb, ch, smooth(q.z * 0.6 - q.y * 0.3 + 0.3)),
            "Root",
            n=7,
            m=5,
        )

    # Lush beaded scarlet gummy throat collar wrapping snugly right into top of citrus chest!
    collar_pts = [
        (0, -196, 480),
        (-28, -188, 484),
        (28, -188, 484),
        (-54, -168, 494),
        (54, -168, 494),
        (-68, -144, 504),
        (68, -144, 504),
    ]
    for cx, cy, cz in collar_pts:
        g.egg(
            (cx, cy, cz),
            (20.0, 20.0, 18.0),
            lambda q: tint(RED_DEEP, RED_HI, smooth(q.z * 0.55 - q.y * 0.35 + 0.45)),
            "Root",
            n=7,
            m=5,
        )

    # Flush contoured white vanilla-icing face patches + golden eyes + colorful cheek sprinkles!
    for s, _ in SIDES:
        patch_c = V((s * 34, -166, 554))
        patch_rot = rotation(y=s * 5, z=s * -8)
        g.egg(
            patch_c,
            (43, 54, 44),
            lambda q: tint(ICING_SHADE, ICING_WHITE, smooth(q.z * 0.45 - q.y * 0.3 + 0.62)),
            "Root",
            n=14,
            m=9,
            rot=patch_rot,
        )

        # Bright alert golden-amber parrot eye (add_goofy_eye, zero bleed!)
        eye_c = V((s * 64, -184, 568))
        look_dir = V((s * 0.85, -0.50, 0.12)).normalized()
        add_goofy_eye(
            g,
            eye_c,
            r=22.0,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.58,
            dark_pupil=0.28,
            sclera_col="fffcf5",
            sclera_n=16,
            sclera_m=10,
        )

        # Curved rows of tiny colorful cheek sprinkles seated flush on white icing surface
        sprinkle_uvs = [
            (-16, -14, 14),
            (0, -22, 18),
            (16, -18, 26),
            (-10, -28, 12),
            (10, -28, 22),
        ]
        for k, (ly, lz, tilt_deg) in enumerate(sprinkle_uvs):
            ny_n = ly / 54.0
            nz_n = lz / 44.0
            rad2 = ny_n * ny_n + nz_n * nz_n
            nx_n = sqrt(max(0.08, 1.0 - min(0.92, rad2)))
            local_p = V((s * 43.0 * nx_n, ly, lz))
            world_p = patch_c + patch_rot @ local_p
            out_v = (patch_rot @ V((s * nx_n / 43.0, ny_n / 54.0, nz_n / 44.0))).normalized()
            sp_pos = world_p + out_v * 1.4
            tang_v = (patch_rot @ V((0, cos(radians(tilt_deg)), sin(radians(tilt_deg))))).normalized()
            tang_v = (tang_v - out_v * tang_v.dot(out_v)).normalized()
            add_sprinkle_pill(
                g, sp_pos, tang_v * 10.5, SPRINKLE_COLS[(k + (0 if s > 0 else 2)) % len(SPRINKLE_COLS)], r=2.8, n=4
            )

    # Iconic hooked ivory white-chocolate upper macaw beak!
    # Smooth continuous frame: side = +X, up = tang.cross(side) ALWAYS points outward along top/front culmen!
    beak_pts = spline(
        [
            V((0, -214, 574)),
            V((0, -258, 572)),
            V((0, -292, 550)),
            V((0, -306, 512)),
            V((0, -296, 474)),
            V((0, -274, 448)),
        ],
        2,
    )
    beak_rx = [v.x for v in spline([V((r, 0, 0)) for r in [40, 36, 29, 20, 11, 2.5]], 2)]
    beak_rz = [v.x for v in spline([V((r, 0, 0)) for r in [44, 40, 32, 22, 12, 3.0]], 2)]
    b_rows = []
    m_b = len(beak_pts)
    for i, p in enumerate(beak_pts):
        tang = (beak_pts[min(m_b - 1, i + 1)] - beak_pts[max(0, i - 1)]).normalized()
        side = X.copy()
        up = tang.cross(side).normalized()  # Continuous! (-Y x +X = +Z, -Z x +X = -Y, +Y x +X = -Z)
        rx, rz = beak_rx[i], beak_rz[i]
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            vx = ca * rx * (0.86 if sa > 0.35 else 1.0)
            vz = sa * rz * (1.08 if sa > 0 else 0.72)
            col = tint(BEAK_SHADE, tint(BEAK_MAIN, BEAK_HI, smooth(sa * 0.65 + 0.35)), smooth(sa * 0.45 + 0.62))
            row.append(g.point(p + side * vx + up * vz, col, "Root"))
        b_rows.append(row)
    g.loft(b_rows)

    # Chunky dark-cocoa lower macaw beak nestled cleanly under upper hook
    g.egg(
        (0, -242, 512),
        (29, 34, 25),
        lambda q: tint(BEAK_BOT_DK, tint(BEAK_BOT, BEAK_BOT_HI, smooth(q.z * 0.6 + 0.35)), smooth(-q.y * 0.4 + 0.55)),
        "Root",
        n=12,
        m=8,
        rot=rotation(x=18),
    )

    # 3 crisp stepped 3-band Candy Corns crowning top of head!
    add_candy_corn(g, (0, -162, 628), (0, -158, 700), r_base=22.5, n=7)
    add_candy_corn(g, (-32, -148, 620), (-50, -142, 678), r_base=18.5, n=7)
    add_candy_corn(g, (32, -148, 620), (50, -142, 678), r_base=18.5, n=7)

    # 3 playful wavy sour-belt crest ribbons arching up & back behind the candy corns!
    crest_ribbons = [
        (
            [(0, -126, 626), (0, -90, 666), (0, -52, 696), (0, -34, 724)],
            [13.0, 15.0, 14.0, 8.5],
            PINK_MAIN,
            PINK_HI,
        ),
        (
            [(12, -118, 612), (20, -76, 638), (22, -32, 654), (24, 0, 668)],
            [12.0, 14.0, 13.0, 8.0],
            GREEN_MAIN,
            GREEN_HI,
        ),
        (
            [(-12, -114, 598), (-20, -70, 614), (-24, -26, 616), (-26, 6, 608)],
            [11.0, 12.5, 11.5, 7.5],
            CYAN_MAIN,
            CYAN_HI,
        ),
    ]
    for r_pts, r_ws, cb, ch in crest_ribbons:
        add_candy_blade_feather(g, r_pts, r_ws, 8.0, Z, cb, ch, steps=2)


def build_chest_belly_feet(g, torso_sample, torso_surf):
    """Full candied citrus chest, biscuit-wafer sandwich flanks, marshmallow belt, thighs & pretzel feet."""
    # 1) Vivid overlapping candied citrus slices filling the FULL front chest right under the beaded collar!
    # Placed directly along the upper-to-lower chest surface facing forward-down so zero bare red gap!
    citrus_specs = [
        # (center_pos, normal_dir, r, pulp_col, pulp_hi, rind_col)
        # Row 1 (high right under scarlet beaded collar): ruby grapefruit & juicy orange
        ((-36, -158, 452), (-0.42, -0.84, -0.34), 35.0, ORANGE_MAIN, ORANGE_HI, ORANGE_DEEP),
        ((0, -166, 456), (0.00, -0.92, -0.38), 36.0, RED_MAIN, RED_HI, RED_DEEP),
        ((36, -158, 452), (0.42, -0.84, -0.34), 35.0, ORANGE_MAIN, ORANGE_HI, ORANGE_DEEP),
        # Row 2 (mid chest): vibrant sunny lemon yellow
        ((-34, -138, 404), (-0.36, -0.82, -0.45), 38.0, YELLOW_MAIN, YELLOW_HI, YELLOW_DEEP),
        ((34, -138, 404), (0.36, -0.82, -0.45), 38.0, YELLOW_MAIN, YELLOW_HI, YELLOW_DEEP),
        # Row 3 (lower chest above marshmallow belt): bright sky blue-raspberry
        ((-34, -108, 356), (-0.36, -0.76, -0.54), 37.0, CYAN_MAIN, CYAN_HI, CYAN_DEEP),
        ((34, -108, 356), (0.36, -0.76, -0.54), 37.0, CYAN_MAIN, CYAN_HI, CYAN_DEEP),
    ]
    for c_pos, n_d, rad, pcol, phi, rcol in citrus_specs:
        add_citrus_slice(g, c_pos, V(n_d).normalized(), rad, thick=15.0, pulp_col=pcol, pulp_hi=phi, rind_col=rcol, n_wedges=6)

    # 2) Chunky biscuit-and-strawberry wafer sandwich flanks nestled right beside the citrus chest!
    for s, _ in SIDES:
        flank_layers = [
            (0.74, 0.62, BISCUIT_LT, BISCUIT_RIM, True, 54, 48),
            (0.58, 0.62, SOFT_PINK_HI, SOFT_PINK, None, 52, 46),
            (0.42, 0.60, BISCUIT_LT, BISCUIT_RIM, True, 56, 50),
        ]
        for frac, ang_mag, c_top, c_edge, holes_flag, sx, sy in flank_layers:
            pos, n_dir = torso_surf(frac, s * (pi * ang_mag), out_off=7.0)
            _, tang, _, _, _, _ = torso_sample(frac)
            t_proj = (tang - n_dir * tang.dot(n_dir)).normalized()
            side_v = n_dir.cross(t_proj).normalized()
            rot_m = Matrix((side_v, t_proj, n_dir)).transposed()
            add_wafer_slab(g, pos, rot_m, sx, sy, 17.0, c_top, c_edge, holes=holes_flag)

    # 3) Twisted pastel marshmallow rope belt curving smoothly across lower belly
    belt_pts = []
    for k in range(7):
        u = -1.0 + 2.0 * k / 6.0
        ang = pi + u * 1.38
        frac = 0.26 + 0.05 * abs(u)
        pos, _ = torso_surf(frac, ang, out_off=12.0)
        belt_pts.append(pos)
    add_plush_braid(
        g,
        belt_pts,
        [16.0, 19.0, 21.0, 21.5, 21.0, 19.0, 16.0],
        [MARSH_PINK, MARSH_WHITE],
        turns=2.4,
        steps=2,
        n=6,
    )

    # 4) Plump scarlet gummy drumstick thighs + scalloped thigh feather lobes
    thigh_bottoms = []
    for s, _ in SIDES:
        hip_pos, _ = torso_surf(0.24, s * (pi * 0.72), out_off=-6.0)
        thigh_c = hip_pos + V((s * 8.0, -8.0, -28.0))
        g.egg(
            thigh_c,
            (35, 38, 42),
            lambda q: tint(RED_DEEP, tint(RED_MAIN, RED_HI, smooth(q.z * 0.55 + 0.45)), smooth(-q.y * 0.4 + 0.55)),
            "Root",
            n=10,
            m=7,
            rot=rotation(x=16, y=s * -8),
        )
        for la, dz in [(-0.45, -24), (0.0, -28), (0.45, -24)]:
            l_base = thigh_c + V((sin(la) * 22, -cos(la) * 22, dz + 14))
            l_tip = l_base + V((sin(la) * 8, -cos(la) * 10, -28))
            add_gummy_petal(g, l_base, l_tip, 15.0, 11.0, V((sin(la), -cos(la), 0.2)), RED_MAIN, RED_HI, RED_DEEP, arch=3.0)
        thigh_bottoms.append((s, thigh_c + V((0, -2, -32))))

    # 5) Two sturdy pretzel-brown bird feet with curled zygodactyl toes + candy-corn claws!
    for s, ankle_top in thigh_bottoms:
        ankle = ankle_top + V((s * 2.0, -14.0, -34.0))
        g.tube(
            [ankle_top + V((0, 0, 8)), ankle],
            [15.5, 13.0],
            lambda t, a: tint(CLAW_DK, CLAW_HI, smooth(sin(a) * 0.45 + 0.55)),
            "Root",
            n=8,
        )
        toe_specs = [
            (-18, -26, -12, -22, -28, -36, 8.2),
            (0, -32, -10, 0, -36, -38, 8.8),
            (18, -26, -12, 22, -28, -36, 8.2),
            (s * -4, 24, -12, s * -6, 22, -34, 7.6),
        ]
        for dx1, dy1, dz1, dx2, dy2, dz2, r0 in toe_specs:
            p0 = ankle + V((0, 0, 2))
            p1 = ankle + V((dx1, dy1, dz1))
            p2 = ankle + V((dx2, dy2, dz2))
            g.tube(
                [p0, p1, p2],
                [r0, r0 * 0.88, r0 * 0.72],
                lambda t, a: tint(CLAW_DK, CLAW_HI, smooth(cos(a) * 0.45 + 0.55)),
                "Root",
                n=6,
                steps=2,
            )
            claw_dir = (p2 - p1).normalized()
            claw_tip = p2 + (claw_dir * 0.55 + V((0, 0.35, -0.75))).normalized() * 21.0
            add_candy_corn(g, p2 - claw_dir * 2.0, claw_tip, r_base=r0 * 0.74, n=6)


def build_wings(g, torso_surf):
    """Lush overlapping rainbow candy wings (chunky braided leading edge, plump coverts, wide fan feathers)."""
    for s, _ in SIDES:
        shoulder, _ = torso_surf(0.56, s * (pi * 0.44), out_off=-14.0)

        lead_ctrl = [
            shoulder,
            V((s * 188, -12, 518)),
            V((s * 314, 18, 622)),
            V((s * 406, 44, 712)),
        ]
        lead_pts = spline(lead_ctrl, 5)

        def sample_lead(u):
            idx_f = clamp(u) * (len(lead_pts) - 1)
            i0 = int(idx_f)
            i1 = min(len(lead_pts) - 1, i0 + 1)
            return lead_pts[i0].lerp(lead_pts[i1], idx_f - i0)

        # 1) Chunky braided pink-and-white marshmallow leading edge (shoulder -> wrist)
        braid_pts = [sample_lead(u) for u in [0.00, 0.14, 0.28, 0.42, 0.56, 0.70, 0.82]]
        add_plush_braid(
            g,
            braid_pts,
            [28.5, 27.5, 26.0, 24.0, 21.5, 18.5, 15.0],
            [MARSH_PINK, MARSH_WHITE],
            turns=4.2,
            steps=2,
            n=6,
        )

        # Sky-blue gummy wrist-cap leading edge transition (like ref!)
        wrist_cap = [sample_lead(u) for u in [0.74, 0.84, 0.94, 1.00]]
        add_candy_blade_feather(g, wrist_cap, [17.0, 16.0, 12.5, 6.5], 15.0, -Y, CYAN_MAIN, CYAN_HI, CYAN_DEEP, steps=2)

        # 2) Solid continuous wing-core web behind coverts (zero daylight leaks!)
        web_rows = []
        n_front = V((-s * 0.14, -0.96, 0.24)).normalized()
        for u in [0.04, 0.22, 0.42, 0.62, 0.80, 0.94]:
            p_top = sample_lead(u)
            chord = 104.0 + 40.0 * sin(pi * u)
            p_bot = p_top + V((s * 14.0, 44.0 + 28.0 * u, -chord))
            mid = p_top.lerp(p_bot, 0.5)
            row = [
                g.point(p_top, RED_MAIN, "Root"),
                g.point(mid + n_front * 14.0, ORANGE_MAIN, "Root"),
                g.point(p_bot, YELLOW_MAIN, "Root"),
                g.point(mid - n_front * 14.0, RED_DEEP, "Root"),
            ]
            web_rows.append(row)
        g.loft(web_rows)

        # 3) Three lush overlapping rows of plump gummy covert feathers (Red -> Orange -> Yellow)
        wing_front_n = V((-s * 0.15, -0.95, 0.26)).normalized()
        covert_rows = [
            (8, 0.01, 0.78, -14, 10, 76, 29.0, 18.5, RED_MAIN, RED_HI, RED_DEEP),
            (7, 0.05, 0.82, -48, 28, 84, 30.0, 17.5, ORANGE_MAIN, ORANGE_HI, ORANGE_DEEP),
            (6, 0.10, 0.82, -84, 46, 90, 29.5, 16.5, YELLOW_MAIN, YELLOW_HI, YELLOW_DEEP),
        ]
        for r_idx, (cnt, u0, u1, dz, dy, flen, fw, fth, cb, ch, cd) in enumerate(covert_rows):
            for k in range(cnt):
                u = u0 + (u1 - u0) * (k / max(1, cnt - 1))
                root = sample_lead(u) + V((s * 4.0, dy, dz))
                ang_fan = radians(-68 + 38 * u)
                f_dir = V((s * cos(ang_fan) * 0.72, 0.44 + 0.10 * r_idx, sin(ang_fan))).normalized()
                tip = root + f_dir * flen
                add_gummy_petal(g, root, tip, fw, fth, wing_front_n, cb, ch, cd, arch=6.0)

        # Bold sunny-yellow gummy wrist/alula fan sprouting at upper wrist (matching ref!)
        for u_a, ang_deg, alen in [(0.79, 36, 94), (0.75, 20, 98), (0.70, 4, 88)]:
            aroot = sample_lead(u_a) + V((s * 4.0, 22.0, -18.0))
            ar = radians(ang_deg)
            adir = V((s * cos(ar), 0.24, sin(ar))).normalized()
            add_gummy_petal(
                g, aroot, aroot + adir * alen, 25.0, 16.5, wing_front_n, YELLOW_MAIN, YELLOW_HI, YELLOW_DEEP, arch=5.5
            )

        # 4) 12 Wide Overlapping Candy Flight Feathers fanning smoothly (zero gaps around green licorice!)
        feather_specs = [
            # (u, root_dz, root_dy, length, elev_deg, sweep_y, width, kind)
            (0.98, -6, 18, 252, 40, 56, 25.5, "rainbow"),
            (0.92, -16, 28, 268, 28, 72, 27.0, "rainbow"),
            (0.84, -26, 38, 266, 16, 88, 29.0, "pink_sprinkle"),
            (0.76, -36, 48, 252, 5, 102, 29.0, "yellow_sprinkle"),
            (0.67, -46, 56, 234, -6, 114, 28.0, "rainbow"),
            (0.58, -56, 62, 212, -17, 122, 28.5, "pink_sprinkle"),
            (0.49, -64, 66, 206, -30, 126, 30.5, "blue_wafer"),
            (0.41, -72, 68, 194, -39, 124, 18.5, "green_licorice"),
            (0.33, -78, 66, 184, -47, 118, 30.5, "pink_sprinkle"),
            (0.24, -84, 62, 168, -57, 110, 28.5, "pink_smooth"),
            (0.16, -88, 56, 154, -67, 100, 28.5, "blue_wafer"),
            (0.08, -90, 48, 140, -77, 88, 26.5, "pink_sprinkle"),
        ]

        for f_idx, (u, rdz, rdy, flen, elev_deg, sy_tip, fw, kind) in enumerate(feather_specs):
            root = sample_lead(u) + V((s * 2.0, rdy, rdz))
            elev = radians(elev_deg)
            dir_v = V((s * cos(elev), sy_tip / max(1.0, flen), sin(elev))).normalized()
            curl = V((0, -14.0 if f_idx < 3 else 0.0, 22.0 if f_idx < 4 else 6.0))
            p1 = root + dir_v * (flen * 0.48) + V((0, 0, 5.0))
            p2 = root + dir_v * flen + curl
            f_up = V((-s * 0.14, -0.95, 0.25)).normalized()

            if kind == "rainbow":
                add_rainbow_belt(
                    g,
                    [root, p1, p2],
                    [fw * 0.88, fw * 1.06, fw * 0.56],
                    thick=11.5,
                    up_normal=f_up,
                    steps=2,
                )
            elif kind == "pink_sprinkle":
                add_candy_blade_feather(
                    g,
                    [root, p1, p2],
                    [fw * 0.86, fw * 1.04, fw * 0.62],
                    thick=13.0,
                    up_normal=f_up,
                    col_base=PINK_MAIN,
                    col_hi=PINK_HI,
                    col_deep=PINK_DEEP,
                    steps=2,
                    sprinkle_seed=f_idx * 3 + (0 if s > 0 else 1),
                )
            elif kind == "yellow_sprinkle":
                add_candy_blade_feather(
                    g,
                    [root, p1, p2],
                    [fw * 0.86, fw * 1.04, fw * 0.62],
                    thick=13.0,
                    up_normal=f_up,
                    col_base=YELLOW_MAIN,
                    col_hi=YELLOW_HI,
                    col_deep=YELLOW_DEEP,
                    steps=2,
                    sprinkle_seed=f_idx * 5 + 2,
                )
            elif kind == "blue_wafer":
                add_candy_blade_feather(
                    g,
                    [root, p1, p2],
                    [fw * 0.90, fw * 1.02, fw * 0.86],
                    thick=13.5,
                    up_normal=f_up,
                    col_base=BLUE_WAFER,
                    col_hi=BLUE_WAFER_HI,
                    col_deep=BLUE_WAFER_DK,
                    steps=2,
                    waffle=True,
                )
            elif kind == "green_licorice":
                add_twisted_licorice(
                    g,
                    [root, p1, p2],
                    r_start=fw,
                    r_end=fw * 0.76,
                    col_base=GREEN_MAIN,
                    col_hi=GREEN_HI,
                    col_deep=GREEN_DEEP,
                    flutes=4,
                    turns=3.2,
                    steps=2,
                    n=10,
                )
            else:
                add_candy_blade_feather(
                    g,
                    [root, p1, p2],
                    [fw * 0.86, fw * 1.04, fw * 0.64],
                    thick=13.0,
                    up_normal=f_up,
                    col_base=PINK_MAIN,
                    col_hi=PINK_HI,
                    col_deep=PINK_DEEP,
                    steps=2,
                )


def build_tail(g, torso_sample):
    """Colorful gummy tail coverts + streaming candy tail (wide wafer bar, rainbow belts, licorice, churros)."""
    rump_pos, _, _, _, _, _ = torso_sample(0.0)
    tail_root = rump_pos + V((0, -14.0, -4.0))

    # 1) Plump multi-colored gummy tail coverts hugging the rump base
    covert_specs = [
        (-36, 18, 76, CYAN_MAIN, CYAN_HI),
        (0, 24, 82, YELLOW_MAIN, YELLOW_HI),
        (36, 18, 76, CYAN_MAIN, CYAN_HI),
        (-30, -4, 78, PURPLE_MAIN, PURPLE_HI),
        (2, -8, 82, GREEN_MAIN, GREEN_HI),
        (32, -4, 78, ORANGE_MAIN, ORANGE_HI),
        (-4, -22, 72, PINK_MAIN, PINK_HI),
    ]
    for dx, dzo, flen, cb, ch in covert_specs:
        base = rump_pos + V((dx * 0.65, -4.0, dzo))
        tip = base + V((dx * 0.45, flen * 0.82, -flen * 0.56 + dzo * 0.15))
        up_n = V((dx * 0.012, 0.45, 0.88)).normalized()
        add_gummy_petal(g, base, tip, 20.0, 14.0, up_n, cb, ch, arch=4.0)

    # 2) Long streaming candy tail ribbons, wide golden wafer bar, licorice ropes & churro sticks!
    # a) Longest Golden Waffle-Grid Wafer Bar (wide hero streamer — grounds cleanly at Z=0!)
    wafer_pts = [
        tail_root + V((6, 0, -4)),
        tail_root + V((14, 145, -135)),
        tail_root + V((22, 294, -288)),
    ]
    add_wafer_tail_bar(g, wafer_pts, width=27.0, thick=13.5, up_normal=V((0.18, 0.65, 0.74)), steps=2)

    # b) Chunky Twisted Cherry-Red Licorice Rope
    red_lic_pts = [
        tail_root + V((-16, 0, -8)),
        tail_root + V((-30, 128, -140)),
        tail_root + V((-42, 250, -282)),
    ]
    add_twisted_licorice(
        g, red_lic_pts, 14.0, 10.5, RED_MAIN, RED_HI, RED_DEEP, flutes=4, turns=4.5, steps=3, n=10
    )

    # c) Lower Longitudinal Rainbow Sour-Belt Ribbon
    low_rb_pts = [
        tail_root + V((-28, -2, -10)),
        tail_root + V((-58, 112, -132)),
        tail_root + V((-76, 214, -268)),
    ]
    add_rainbow_belt(g, low_rb_pts, [21.0, 24.0, 21.5], thick=10.0, up_normal=V((-0.35, 0.65, 0.68)), steps=2)

    # d) Outer-Left Sugared Golden Churro Stick
    left_churro_pts = [
        tail_root + V((-36, -4, -14)),
        tail_root + V((-72, 76, -100)),
        tail_root + V((-94, 150, -200)),
    ]
    add_churro_stick(g, left_churro_pts, 15.0, 12.5, flutes=6, steps=2, n=12)

    # e) Twisted Grape-Purple Licorice Rope
    purp_lic_pts = [
        tail_root + V((-4, 4, -8)),
        tail_root + V((-6, 134, -136)),
        tail_root + V((-8, 260, -270)),
    ]
    add_twisted_licorice(
        g, purp_lic_pts, 12.5, 9.5, PURPLE_MAIN, PURPLE_HI, PURPLE_DEEP, flutes=4, turns=4.2, steps=3, n=10
    )

    # f) Outer-Right Sugared Golden Churro Stick
    right_churro_pts = [
        tail_root + V((24, 4, 2)),
        tail_root + V((60, 152, -104)),
        tail_root + V((94, 288, -216)),
    ]
    add_churro_stick(g, right_churro_pts, 15.5, 12.5, flutes=6, steps=2, n=12)

    # g) Upper-Right Longitudinal Rainbow Sour-Belt Ribbon with graceful upward flick!
    up_rb_pts = [
        tail_root + V((24, 6, 10)),
        tail_root + V((66, 136, -68)),
        tail_root + V((104, 254, -140)),
        tail_root + V((120, 294, -128)),
    ]
    add_rainbow_belt(g, up_rb_pts, [19.5, 22.5, 20.5, 13.5], thick=9.5, up_normal=V((0.30, 0.55, 0.78)), steps=2)

    # h) Upper-Most Twisted Sky-Blue Licorice Rope
    blue_lic_pts = [
        tail_root + V((20, 8, 16)),
        tail_root + V((68, 124, -28)),
        tail_root + V((112, 236, -72)),
    ]
    add_twisted_licorice(
        g, blue_lic_pts, 13.5, 10.0, CYAN_MAIN, CYAN_HI, CYAN_DEEP, flutes=4, turns=4.0, steps=3, n=10
    )


def main():
    g = CandyShowcase("vetkeodeo", triangle_budget=18000)
    t0 = tri_count(g)
    torso_sample, torso_surf = build_torso(g)
    t1 = report_part(g, "torso", t0)
    build_head_face_beak_crest(g)
    t2 = report_part(g, "head_face_beak_crest", t1)
    build_chest_belly_feet(g, torso_sample, torso_surf)
    t3 = report_part(g, "chest_belly_feet", t2)
    build_wings(g, torso_surf)
    t4 = report_part(g, "wings", t3)
    build_tail(g, torso_sample)
    report_part(g, "tail", t4)

    g.export_showcase(target_height=920, ground=True)


if __name__ == "__main__":
    main()
