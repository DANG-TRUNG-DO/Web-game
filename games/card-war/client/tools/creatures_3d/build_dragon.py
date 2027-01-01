"""Hỏa Long Kẹo (dragon) — Showcase Static 3D Model v2 (2★ Hiếm, M_size).

Zero-decimation CandyShowcase rebuild closely matched to dragon_x.png:
- Adorable sitting baby pastry dragon with upright S-curved neck & oversized chibi head
- Wide continuous overlapping vanilla-cream belly scutes (8 plates) from chin down tail underside
- Smooth poured dark chocolate glaze mantle (nape -> back -> shoulders -> flanks) with integrated
  organic wavy drip lobes, rainbow sprinkles, whipped-cream dorsal tufts & fresh strawberries
- Big glossy warm chocolate-brown storybook eyes (add_goofy_eye, zero bleed) nestled naturally in
  the face, soft cream eyebrow puffs, flush rosy cheek blush, layered cheek tufts, cupped ears
- Plush wide whipped-cream crown rosette with big juicy strawberries + zero-staircase helical-mesh
  hollow striped wafer-roll (pirouette) horns
- Continuous double-sided scalloped golden pastry wings with bold chocolate + white icing leading
  edge ribbon, rainbow sprinkles, wrist thumb nubs, and slender pastry ribs
- Softly curved rounded 6-flute star-tip churro front legs (zero flat caps) + plump dimpled cookie
  hind thighs with wavy chocolate drip caps
- 4 grounded paws with prominent pink/yellow/pink pastel macaron sandwich toes & cream claws
- Curled tail sweeping cleanly clear of the left wing (+X, viewer's right) with twist-free frame
  keeping glaze/sprinkles/tufts on TOP/INNER ridge and cream belly plates on BOTTOM/OUTER curve,
  ending in a plush fluted cream swirl crowned directly with a glossy red cherry & curved stem.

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
    add_sprinkle_pill,
    basis_from_forward,
)

# ── Palette matched to dragon_x.png ────────────────────────────────────────────
PASTRY_HI = "fbe3a4"
PASTRY_LT = "f2be70"
PASTRY_MAIN = "e09948"
PASTRY_DEEP = "b86b2b"
PASTRY_DIMPLE = "9e531f"

BELLY_HI = "fff9ec"
BELLY_MAIN = "fcebc9"
BELLY_SEAM = "d9b27a"

CHOCO_HI = "85472d"
CHOCO_MAIN = "5c2d1c"
CHOCO_DEEP = "3b170e"

CREAM_HI = "fffdf7"
CREAM_MAIN = "f7ead0"
CREAM_SHADOW = "ddc49e"

STRAW_HI = "f9555e"
STRAW_MAIN = "dd2c3d"
STRAW_DEEP = "961423"
STRAW_SEED = "ffe070"

CHERRY_HI = "fa344d"
CHERRY_MAIN = "cc142c"
CHERRY_DEEP = "7d0918"

EYE_IRIS = "6e3622"
EYE_RIM = "2b120c"
BLUSH = "f49188"
MOUTH_DARK = "591a26"
TONGUE_HI = "ffa4b5"
TONGUE_MAIN = "ea6a82"

MEMBRANE_HI = "fff1cd"
MEMBRANE_MID = "f5cd87"
MEMBRANE_EDGE = "cf843d"

WAFER_LT = "f4c984"
WAFER_HI = "fce4ad"
WAFER_DK = "884a28"
WAFER_DK_HI = "a45e36"
WAFER_IN = "381910"

MAC_PINK = "f28aa0"
MAC_PINK_HI = "fcc3d1"
MAC_YEL = "f7d463"
MAC_YEL_HI = "ffeda8"
MAC_FILL = "fff8ea"

CLAW_TIP = "fff9ec"
CLAW_BASE = "e6cba1"

SPRINKLE_COLS = ["f56d8c", "52cbc4", "ffda47", "fff7e8", "a27de8", "62cc7e"]


# ── Geometry Helpers ──────────────────────────────────────────────────────────
def tri_count(g):
    return g.raw_triangles()


def report_part(g, label, before):
    now = tri_count(g)
    print(f"  [tris] {label:24s}: +{now - before:5d}  (total={now:5d})")
    return now


def make_curve_sampler(ctrl_pts, ctrl_rx, ctrl_ry, steps=3, ref_dir=None, ref_fn=None):
    """Build a smooth spline sampler with explicit twist-free orientation."""
    pts = spline([V(p) for p in ctrl_pts], steps)
    rxs = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_rx], steps)]
    rys = [v.x for v in spline([V((r, 0, 0)) for r in ctrl_ry], steps)]
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = cum[-1]

    tangs, rights, backs = [], [], []
    prev_back = V(ref_dir if ref_dir is not None else Y).normalized()
    for i in range(len(pts)):
        f = i / max(1, len(pts) - 1)
        p0 = pts[max(0, i - 1)]
        p1 = pts[min(len(pts) - 1, i + 1)]
        t = (p1 - p0).normalized()
        if ref_fn is not None:
            want_b = V(ref_fn(f, t)).normalized()
            b = want_b - t * want_b.dot(t)
            if b.length < 1e-4:
                b = prev_back - t * prev_back.dot(t)
            b.normalize()
            r = b.cross(t).normalized()
        elif ref_dir is None:
            r = X.copy()
            r = (r - t * r.dot(t)).normalized()
            b = t.cross(r).normalized()
            if b.dot(prev_back) < 0:
                b = -b
        else:
            b = prev_back - t * prev_back.dot(t)
            if b.length < 1e-4:
                b = prev_back
            b.normalize()
            r = b.cross(t).normalized()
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
        """ang=0 -> back/top (+b), pi/2 -> left (+r), pi -> front/bottom (-b), -pi/2 -> right (-r)."""
        p, t, r, b, rx, ry = sample(frac)
        ca, sa = cos(ang), sin(ang)
        n_dir = (r * (sa / max(1e-3, rx)) + b * (ca / max(1e-3, ry))).normalized()
        pos = p + r * (rx * sa) + b * (ry * ca) + n_dir * out_off
        return pos, n_dir

    return sample, surf


def add_whipped_swirl(g, base_pos, axis_dir, base_r, height, curls=2.2, flutes=7,
                      bend_dir=None, bend_amt=0.0, rings=10, n=14, cream_tip=CREAM_HI):
    """Sculpted plush fluted soft-serve whipped-cream swirl. Returns exact peak world pos."""
    base_pos = V(base_pos)
    _, r_v, u_v, f_v = basis_from_forward(axis_dir)
    bd = V(bend_dir).normalized() if bend_dir is not None else r_v
    rows = []
    peak_pos = base_pos + f_v * height + bd * bend_amt
    for i in range(rings):
        t = i / (rings - 1)
        # Wide plush rosette mound tapering to playful curled peak
        if t < 0.22:
            env = 0.72 + 0.34 * sin((t / 0.22) * (pi * 0.5))
        else:
            env = max(0.05, ((1.0 - (t - 0.22) / 0.78) ** 0.76) * 1.06)
        tier = 1.0 + 0.11 * sin(t * tau * curls)
        rad = max(2.2, base_r * env * tier)
        c_pos = base_pos + f_v * (height * t) + bd * (bend_amt * (t ** 2.0))
        twist = t * tau * (curls * 0.55)
        row = []
        for a in angles(n):
            flute = 0.5 + 0.5 * cos(flutes * (a - twist))
            r_loc = rad * (0.80 + 0.28 * flute)
            col = tint(CREAM_SHADOW, tint(CREAM_MAIN, cream_tip, t * 0.65 + 0.35), 0.26 + 0.74 * flute)
            q = r_v * (cos(a) * r_loc) + u_v * (sin(a) * r_loc)
            row.append(g.point(c_pos + q, col, "Root"))
        rows.append(row)
    g.loft(rows)
    return peak_pos, f_v


def add_cream_tuft(g, base_pos, tip_dir, side_dir, base_r, length, n=8):
    """Plump teardrop whipped-cream dorsal puff slightly curved back."""
    base_pos = V(base_pos)
    td = V(tip_dir).normalized()
    sd = V(side_dir).normalized()
    up = sd.cross(td)
    if up.length < 1e-4:
        up = Z.copy()
    up.normalize()
    sd = td.cross(up).normalized()
    rows = []
    for i in range(6):
        t = i / 5
        env = max(0.08, sin(pi * (0.12 + 0.88 * t)) * (1.0 - 0.52 * t))
        c = base_pos + td * (length * t) + up * (length * 0.16 * t * t)
        row = []
        for a in angles(n):
            flute = 0.5 + 0.5 * cos(5 * a - t * 2.0)
            rr = base_r * env * (0.85 + 0.24 * flute)
            col = tint(CREAM_SHADOW, CREAM_HI, 0.30 + 0.55 * flute + 0.15 * t)
            row.append(g.point(c + sd * (cos(a) * rr) + up * (sin(a) * rr), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_strawberry(g, base_pos, axis_dir, scale=1.0, n=9, rings=6, seed_count=5):
    """Conical fresh glossy red strawberry with flush golden seeds."""
    base_pos = V(base_pos)
    _, r_v, u_v, f_v = basis_from_forward(axis_dir)
    h = 54.0 * scale
    max_r = 25.5 * scale
    rows = []
    for i in range(rings):
        t = i / (rings - 1)
        if t < 0.28:
            env = 0.45 + 0.55 * sin((t / 0.28) * (pi * 0.5))
        else:
            env = max(0.09, (1.0 - (t - 0.28) / 0.72) ** 0.76)
        rr = max_r * env
        c = base_pos + f_v * (h * t)
        row = []
        for a in angles(n):
            col = tint(STRAW_DEEP, STRAW_HI, smooth(0.22 + 0.68 * t + 0.18 * cos(a)))
            if t < 0.14:
                col = tint(STRAW_DEEP, STRAW_MAIN, t / 0.14)
            row.append(g.point(c + r_v * (cos(a) * rr) + u_v * (sin(a) * rr), col, "Root"))
        rows.append(row)
    g.loft(rows)

    for k in range(seed_count):
        t = 0.26 + 0.54 * ((k + 0.5) / seed_count)
        ang = k * 2.39996
        if t < 0.28:
            env = 0.45 + 0.55 * sin((t / 0.28) * (pi * 0.5))
        else:
            env = (1.0 - (t - 0.28) / 0.72) ** 0.76
        rr = max_r * env
        p = base_pos + f_v * (h * t) + r_v * (cos(ang) * rr) + u_v * (sin(ang) * rr)
        nrm = (r_v * cos(ang) + u_v * sin(ang) + f_v * 0.2).normalized()
        smat = basis_from_forward(nrm)[0]
        g.egg(p + nrm * (0.4 * scale), (2.5 * scale, 1.8 * scale, 3.2 * scale), STRAW_SEED, "Root", n=5, m=3, rot=smat)


def add_wafer_horn(g, base_pos, tip_pos, r_base=23.0, r_tip=19.8, rings=9, turns=2.3, stripes=2):
    """Hollow helical-mesh wafer-roll (pirouette) horn with ZERO staircase jaggies!

    Each ring twists physically along the helix so quad edges follow diagonal chocolate
    and golden wafer stripes with razor-sharp precision at modest triangle count.
    """
    base_pos, tip_pos = V(base_pos), V(tip_pos)
    _, r_v, u_v, f_v = basis_from_forward(tip_pos - base_pos)
    length = (tip_pos - base_pos).length
    # Alternate golden wafer and dark cocoa bands seamlessly around circumference
    # Use 3 verts per stripe? Even cleaner: sharp doubled band edges or 16 segs for 2 stripes:
    # For each stripe (of `stripes`), emit [dk_start, dk_end, lt_start, lt_end] = 4 quads/stripe * 2 = 8 quads,
    # so 12 segs (3 dark, 3 light x2) gives super smooth cylinder & zero diagonal stepping!
    pattern = []
    for _ in range(stripes):
        pattern.extend([
            (0.00, 0.96, WAFER_DK),
            (0.14, 0.95, WAFER_DK_HI),
            (0.32, 0.96, WAFER_DK),
            (0.38, 1.02, WAFER_LT),
            (0.66, 1.03, WAFER_HI),
            (0.92, 1.02, WAFER_LT),
        ])
    n = len(pattern)
    rows = []
    for i in range(rings):
        t = i / (rings - 1)
        rad = r_base + (r_tip - r_base) * t
        c = base_pos + f_v * (length * t)
        twist = -t * tau * (turns / stripes)
        row = []
        for k, (sub_f, r_mul, col) in enumerate(pattern):
            s_idx = k // 6
            ang = ((s_idx + sub_f) / stripes) * tau + twist
            rr = rad * r_mul
            c_shaded = tint(col, WAFER_DK, 0.14 * (1.0 - t)) if col in (WAFER_DK, WAFER_DK_HI) else col
            row.append(g.point(c + r_v * (cos(ang) * rr) + u_v * (sin(ang) * rr), c_shaded, "Root"))
        rows.append(row)
    # Rounded rim lip folding deep into dark recessed hollow tube opening!
    end_twist = -tau * (turns / stripes)
    for f_len, f_rad, col in [
        (1.015, 0.93, WAFER_LT),
        (1.015, 0.76, "754325"),
        (0.950, 0.66, WAFER_IN),
        (0.760, 0.58, "220d08"),
    ]:
        c = base_pos + f_v * (length * f_len)
        rr = r_tip * f_rad
        row = []
        for k, (sub_f, _, _) in enumerate(pattern):
            s_idx = k // 6
            ang = ((s_idx + sub_f) / stripes) * tau + end_twist
            row.append(g.point(c + r_v * (cos(ang) * rr) + u_v * (sin(ang) * rr), col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_mini_macaron(g, center, rot_mat, r=17.5, h=15.5, shell_col=MAC_PINK, shell_hi=MAC_PINK_HI, n=8):
    """Cute pastel macaron sandwich (domed top shell + cream band + flat bottom shell)."""
    center = V(center)
    profile = [
        (0.74, -h * 0.48, shell_col),
        (0.98, -h * 0.24, shell_col),
        (0.91, -h * 0.08, MAC_FILL),
        (0.95, h * 0.08, MAC_FILL),
        (1.03, h * 0.22, shell_col),
        (0.93, h * 0.44, shell_hi),
        (0.56, h * 0.55, shell_hi),
    ]
    rows = []
    for sr, lz, col in profile:
        row = []
        for a in angles(n):
            q = V((r * sr * cos(a), r * sr * sin(a), lz))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_claw(g, base_pos, forward_dir, base_r=6.8, length=23.0, n=5):
    """Cute curved sharp cream claw pointing forward and gently down onto floor."""
    base_pos = V(base_pos)
    _, r_v, u_v, f_v = basis_from_forward(forward_dir)
    rows = []
    for t, sr, dz in [(0.0, 1.0, 0.0), (0.35, 0.85, 0.5), (0.72, 0.50, -1.5), (1.0, 0.14, -4.5)]:
        c = base_pos + f_v * (length * t) + Z * dz
        rr = max(1.0, base_r * sr)
        col = tint(CLAW_BASE, CLAW_TIP, t)
        rows.append([g.point(c + r_v * (cos(a) * rr) + u_v * (sin(a) * rr * 0.90), col, "Root") for a in angles(n)])
    g.loft(rows)


def add_pastry_ear(g, head_surf_fn, side_sign):
    """Cupped curved flame/leaf dragon ear anchored cleanly on upper-side skull."""
    s = side_sign
    dir_v = V((s * 0.84, 0.18, 0.50)).normalized()
    root, _ = head_surf_fn(dir_v, -12.0)

    spine = [
        root,
        root + V((s * 28, 12, 22)),
        root + V((s * 62, 22, 48)),
        root + V((s * 88, 28, 72)),
        root + V((s * 102, 26, 94)),
    ]
    widths = [24.0, 35.0, 31.0, 18.0, 4.5]
    thicks = [16.0, 11.5, 8.5, 5.5, 2.5]
    n = 12
    rows = []
    for idx, p in enumerate(spine):
        t = idx / (len(spine) - 1)
        tang = (spine[min(len(spine) - 1, idx + 1)] - spine[max(0, idx - 1)]).normalized()
        front_n = V((0.0, -0.96, 0.28)).normalized()
        lat = tang.cross(front_n).normalized()
        fn = lat.cross(tang).normalized()
        w, th = widths[idx], thicks[idx]
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            cup = -th * 0.55 * (1.0 - ca * ca) if sa > 0 else 0.0
            local = lat * (w * ca) + fn * (th * sa + cup)
            if sa > 0.20 and 0.05 < t < 0.88:
                col = tint(PASTRY_MAIN, BELLY_MAIN, smooth(sa * 0.95) * (1.0 - abs(ca) * 0.55))
            else:
                col = tint(PASTRY_MAIN, PASTRY_DEEP, 0.35 + 0.45 * (1.0 - t * 0.4) if sa < -0.2 else 0.2)
            row.append(g.point(p + local, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_wing_panel(g, wrist, spine_a, spine_b, thick_base=9.5, thick_tip=5.0,
                   n_u=6, n_v=5, curve_bulge=12.0):
    """True double-sided continuous scalloped wing membrane web between two radiating ribs."""
    wrist = V(wrist)
    mid_tip = (spine_a + spine_b) * 0.5
    scallop_in = wrist + (mid_tip - wrist) * 0.72
    front_dir = (spine_a - wrist).cross(spine_b - wrist).normalized()
    if front_dir.y > 0:
        front_dir = -front_dir

    def grid_pt(u, v, side_sign):
        trail = (1 - u) * (1 - u) * spine_a + 2 * (1 - u) * u * scallop_in + u * u * spine_b
        p = wrist.lerp(trail, v)
        bulge = curve_bulge * sin(pi * u) * sin(pi * v)
        th = (thick_base * (1.0 - v) + thick_tip * v) * (0.68 + 0.32 * abs(u * 2.0 - 1.0))
        pos = p + front_dir * (bulge + side_sign * th * 0.5)
        edge_f = max(abs(u * 2.0 - 1.0) ** 1.4, (v ** 2.2) * 0.85, (1.0 - v) * 0.45)
        col = tint(MEMBRANE_HI, MEMBRANE_EDGE, clamp(edge_f * 0.88))
        return g.point(pos, col, "Root")

    front_grid = [[grid_pt(i / (n_u - 1), j / (n_v - 1), +1.0) for j in range(n_v)] for i in range(n_u)]
    back_grid = [[grid_pt(i / (n_u - 1), j / (n_v - 1), -1.0) for j in range(n_v)] for i in range(n_u)]

    for i in range(n_u - 1):
        for j in range(n_v - 1):
            g.faces.append((front_grid[i][j], front_grid[i + 1][j], front_grid[i + 1][j + 1], front_grid[i][j + 1]))
            g.faces.append((back_grid[i][j], back_grid[i][j + 1], back_grid[i + 1][j + 1], back_grid[i + 1][j]))
    for i in range(n_u - 1):
        g.faces.append((front_grid[i][n_v - 1], front_grid[i + 1][n_v - 1], back_grid[i + 1][n_v - 1], back_grid[i][n_v - 1]))
    for j in range(n_v - 1):
        g.faces.append((front_grid[0][j], back_grid[0][j], back_grid[0][j + 1], front_grid[0][j + 1]))
        g.faces.append((front_grid[n_u - 1][j], front_grid[n_u - 1][j + 1], back_grid[n_u - 1][j + 1], back_grid[n_u - 1][j]))


# ── Main Builder ──────────────────────────────────────────────────────────────
def build():
    g = CandyShowcase("dragon", unit=0.001, triangle_budget=18000)
    t0 = 0

    # ── 1. Sitting Pear-Shaped Torso + Upright Neck (Continuous Loft) ─────────
    torso_pts = [
        (0, 48, 72),
        (0, 46, 134),
        (0, 34, 212),
        (0, 8, 294),
        (0, -24, 368),
        (0, -46, 430),
        (0, -56, 492),
    ]
    torso_rx = [110, 138, 132, 106, 84, 72, 68]
    torso_ry = [116, 146, 138, 114, 86, 74, 68]
    t_sample, t_surf = make_curve_sampler(torso_pts, torso_rx, torso_ry, steps=3)

    t_rows = []
    for i in range(15):
        f = i / 14.0
        row = []
        for a in angles(22):
            pos, _ = t_surf(f, a, 0.0)
            col = tint(PASTRY_DEEP, PASTRY_LT, smooth(0.32 + 0.50 * f - 0.25 * cos(a)))
            if cos(a) < -0.5:
                col = tint(col, PASTRY_HI, 0.30)
            row.append(g.point(pos, col, "Root"))
        t_rows.append(row)
    g.loft(t_rows)
    t0 = report_part(g, "torso_neck", t0)

    # Subtle baked biscuit dimple spots on flanks
    for s, _ in SIDES:
        for f, ang_deg, r_d in [
            (0.28, 112, 7.5), (0.38, 104, 6.2), (0.48, 116, 5.8), (0.58, 106, 6.0),
        ]:
            pos, nrm = t_surf(f, s * radians(ang_deg), 1.0)
            g.egg(pos, (r_d, r_d * 0.85, 2.5), PASTRY_DIMPLE, "Root", n=5, m=3, rot=basis_from_forward(nrm)[0])

    # ── 2. Wide Continuous Overlapping Vanilla-Cream Belly Plates (8 scutes) ──
    for i in range(8):
        f = 0.13 + 0.106 * i  # continuous overlapping stack from bottom tuck right up to chin
        p, _, right_v, back_v, rx, ry = t_sample(f)
        front_n = -back_v
        w = rx * (0.82 if i < 3 else (0.76 - (i - 3) * 0.015))
        h = 38.0 - i * 1.2
        center = p + front_n * (ry * 0.83)
        mat = basis_from_forward(front_n)[0]
        g.egg(
            center,
            (w, h, 26.0),
            lambda q: tint(BELLY_SEAM, tint(BELLY_MAIN, BELLY_HI, 0.65), smooth(0.32 + 0.68 * q.z + 0.22 * q.y)),
            "Root",
            n=12,
            m=6,
            rot=mat,
        )
    t0 = report_part(g, "belly_plates", t0)

    # ── 3. Smooth Poured Dark Chocolate Glaze Mantle + Integrated Wavy Drips ──
    gl_rows = []
    n_gl_u = 13
    n_gl_v = 22
    for i in range(n_gl_u):
        fv = i / (n_gl_u - 1)
        f = 0.96 - 0.84 * fv  # right up to nape of head -> lower spine
        # Drapes forward over upper shoulders cleanly, narrows gently near lower back
        half_span = radians(108.0 + 18.0 * sin(pi * (fv ** 0.75)) - 14.0 * (fv ** 1.6))
        row = []
        for j in range(n_gl_v):
            u = (j / (n_gl_v - 1)) * 2.0 - 1.0  # -1..+1 across back
            # Lush organic wavy drip lobes built directly into the glaze mesh (zero floating boxes!)
            wave_side = 0.20 * sin(fv * tau * 3.2 + (0.4 if u > 0 else 2.5)) + 0.08 * cos(fv * tau * 6.0)
            wave_bot = 0.08 * cos(u * tau * 2.5) * smooth((fv - 0.65) / 0.35)
            ang = u * (half_span + wave_side * smooth(abs(u)))
            f_mod = clamp(f - wave_bot)
            edge_dist = 1.0 - max(abs(u), max(0.0, (fv - 0.87) / 0.13))
            if edge_dist < 0.09:
                out_off = -2.2
                col = CHOCO_DEEP
            elif edge_dist < 0.24:
                out_off = 8.8
                col = CHOCO_MAIN
            else:
                out_off = 9.8 + 1.4 * sin(fv * 11.0 + u * 5.0)
                col = tint(CHOCO_MAIN, CHOCO_HI, smooth(0.32 + 0.58 * (1.0 - abs(u)) * (1.0 - fv * 0.35)))
            pos, _ = t_surf(f_mod, ang, out_off)
            row.append(g.point(pos, col, "Root"))
        gl_rows.append(row)
    for i in range(n_gl_u - 1):
        for j in range(n_gl_v - 1):
            g.faces.append((gl_rows[i][j], gl_rows[i][j + 1], gl_rows[i + 1][j + 1], gl_rows[i + 1][j]))

    # Sprinkles scattered across chocolate mantle surface (including upper front shoulders!)
    mantle_sprinkles = [
        (0.84, -56, 32), (0.82, 54, -24), (0.72, -88, 28), (0.70, 86, -38),
        (0.62, -46, -26), (0.60, 48, 22), (0.50, -96, 48), (0.48, 94, -18),
        (0.40, -52, 16), (0.38, 52, 42), (0.28, -32, -38), (0.26, 32, 26),
        (0.52, 16, 62), (0.74, -18, -50),
    ]
    for idx, (f, ang_deg, tilt_deg) in enumerate(mantle_sprinkles):
        pos, nrm = t_surf(f, radians(ang_deg), 11.0)
        _, r_v, u_v, _ = basis_from_forward(nrm)
        dv = (r_v * cos(radians(tilt_deg)) + u_v * sin(radians(tilt_deg))) * 18.0
        add_sprinkle_pill(g, pos, dv, SPRINKLE_COLS[idx % len(SPRINKLE_COLS)], r=4.6, n=5)
    t0 = report_part(g, "glaze_and_sprinkles", t0)

    # ── 4. Dorsal Whipped-Cream Puffs & Spine Strawberries ────────────────────
    for f, sz in [(0.80, 1.0), (0.64, 1.05), (0.44, 1.0), (0.26, 0.92)]:
        pos, nrm = t_surf(f, 0.0, 5.5)
        add_cream_tuft(g, pos, (nrm + Z * 0.55).normalized(), X, 21.0 * sz, 42.0 * sz, n=8)
    for f, sc in [(0.54, 0.74), (0.18, 0.80)]:
        pos, nrm = t_surf(f, 0.0, 6.0)
        add_strawberry(g, pos - nrm * 4.0, (nrm + Z * 0.65).normalized(), scale=sc, n=9, rings=6, seed_count=5)
    t0 = report_part(g, "dorsal_accents", t0)

    # ── 5. Oversized Adorable Baby Dragon Head + Parametric Surface ───────────
    head_c = V((0, -68, 560))
    HR = V((134.0, 120.0, 110.0))

    def head_surf(dir_vec, out_off=0.0):
        d = V(dir_vec).normalized()
        cheek = 1.0 + 0.095 * smooth(max(0.0, -d.z + 0.15)) * (d.x * d.x)
        local = V((d.x * HR.x * cheek, d.y * HR.y, d.z * HR.z))
        nrm = V((d.x / HR.x, d.y / HR.y, d.z / HR.z)).normalized()
        return head_c + local + nrm * out_off, nrm

    h_rows = []
    n_h_lon, n_h_lat = 22, 12
    for j in range(1, n_h_lat):
        lat = pi * j / n_h_lat - pi * 0.5
        cl, sl = cos(lat), sin(lat)
        row = []
        for a in angles(n_h_lon):
            d = V((cos(a) * cl, sin(a) * cl, sl))
            pos, _ = head_surf(d, 0.0)
            col = tint(PASTRY_DEEP, PASTRY_HI, smooth(0.45 + 0.36 * sl - 0.30 * sin(a) * cl))
            row.append(g.point(pos, col, "Root"))
        h_rows.append(row)
    for a_i, b_i in zip(h_rows, h_rows[1:]):
        for i in range(n_h_lon):
            g.faces.append((a_i[i - 1], a_i[i], b_i[i], b_i[i - 1]))
    bp = g.point(head_surf(-Z)[0], PASTRY_MAIN, "Root")
    tp = g.point(head_surf(Z)[0], PASTRY_LT, "Root")
    for i in range(n_h_lon):
        g.faces.append((bp, h_rows[0][i], h_rows[0][i - 1]))
        g.faces.append((tp, h_rows[-1][i - 1], h_rows[-1][i]))

    # Short rounded smiling snout + nostrils
    snout_c = head_c + V((0, -100, -19))
    g.egg(
        snout_c,
        (72, 52, 39),
        lambda q: tint(PASTRY_MAIN, PASTRY_HI, smooth(0.45 + 0.48 * q.z - 0.18 * q.y)),
        "Root",
        n=15,
        m=8,
        rot=rotation(x=10),
    )
    g.egg(
        head_c + V((0, -96, -66)),
        (60, 42, 23),
        lambda q: tint(PASTRY_LT, BELLY_MAIN, smooth(0.25 - 0.5 * q.z)),
        "Root",
        n=11,
        m=6,
    )
    for s, _ in SIDES:
        np_p = snout_c + V((s * 21, -46, 12))
        nrm = V((s * 0.25, -0.92, 0.30)).normalized()
        rm = basis_from_forward(nrm)[0]
        g.egg(np_p, (7.5, 4.0, 5.2), PASTRY_DEEP, "Root", n=7, m=4, rot=rm @ rotation(z=s * 22))

    # Happy open smiling mouth cavity + pink curved tongue + subtle smile creases
    mouth_c = head_c + V((0, -114, -49))
    g.egg(mouth_c, (47, 22, 22), MOUTH_DARK, "Root", n=12, m=6, rot=rotation(x=-12))
    g.egg(
        head_c + V((0, -120, -58)),
        (32, 20, 12),
        lambda q: tint(TONGUE_MAIN, TONGUE_HI, smooth(0.5 + 0.5 * q.z - 0.3 * q.y)),
        "Root",
        n=10,
        m=5,
        rot=rotation(x=-18),
    )
    for s, _ in SIDES:
        g.tube(
            [
                head_c + V((s * 26, -135, -42)),
                head_c + V((s * 50, -122, -37)),
                head_c + V((s * 68, -104, -24)),
            ],
            [3.6, 3.4, 2.0],
            PASTRY_DEEP,
            "Root",
            n=5,
            steps=2,
        )
    t0 = report_part(g, "head_snout_mouth", t0)

    # ── 6. Nestled Storybook Brown Eyes + Eyebrows + Blush + Tufts + Ears ────
    for s, _ in SIDES:
        e_dir = V((s * 0.45, -0.87, 0.14)).normalized()
        # Embedded 10mm deeper than v1 so side profile reads super sweet & natural!
        e_pos, e_nrm = head_surf(e_dir, -22.0)
        look_dir = (e_nrm * 0.76 + V((s * 0.06, -0.97, 0.07)).normalized() * 0.24).normalized()
        add_goofy_eye(
            g,
            e_pos,
            r=36.0,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look_dir,
            side_sign=s,
            iris_scale=0.61,
            dark_pupil=0.31,
            sclera_col="fffcf7",
            sclera_n=18,
            sclera_m=10,
        )
        # Tightly hugging upper-eyelid lash arc (zero silhouette poke!)
        _, rv_e, uv_e, fv_e = basis_from_forward(look_dir)
        lid_pts = [
            e_pos + fv_e * 17.5 + rv_e * (s * (-20.0 + 16.5 * k)) + uv_e * (31.5 - 10.0 * (k - 1.0) ** 2)
            for k in (0.0, 0.6, 1.2, 1.85, 2.25)
        ]
        g.tube(lid_pts, [2.2, 3.8, 4.0, 3.4, 2.0], EYE_RIM, "Root", n=5)

        # Soft arched whipped-cream eyebrow puff right above eye
        b_dir = V((s * 0.44, -0.80, 0.41)).normalized()
        b_pos, b_nrm = head_surf(b_dir, 2.5)
        rm_b = basis_from_forward(b_nrm)[0] @ rotation(z=-s * 18)
        g.egg(b_pos, (25, 11, 8.5), CREAM_HI, "Root", n=9, m=5, rot=rm_b)

        # Ultra-flush rosy coral cheek blush hugging the chubby cheek
        c_dir = V((s * 0.68, -0.71, -0.15)).normalized()
        c_pos, c_nrm = head_surf(c_dir, 1.2)
        rm_c = basis_from_forward(c_nrm)[0]
        g.egg(c_pos, (27, 15, 2.4), BLUSH, "Root", n=8, m=4, rot=rm_c)

        # Layered fluffy cheek cream tufts fanning backward-outward
        for k, (z_off, y_off, ln, br) in enumerate([
            (-6, -24, 34, 15),
            (-26, -18, 42, 17),
            (-48, -10, 30, 14),
        ]):
            d_t = V((s * 0.90, (y_off - 4) / 100.0, z_off / 110.0)).normalized()
            t_pos, _ = head_surf(d_t, -5.0)
            t_dir = V((s * 0.88, 0.36, 0.22 - k * 0.24)).normalized()
            add_cream_tuft(g, t_pos, t_dir, Y, br, ln, n=6)

        # Pointed cupped dragon ears
        add_pastry_ear(g, head_surf, s)
    t0 = report_part(g, "eyes_face_ears", t0)

    # ── 7. Plush Whipped-Cream Crown Rosette + Strawberries + Helical Horns ───
    crown_p, _ = head_surf(V((0.0, -0.22, 0.97)), -12.0)
    add_whipped_swirl(
        g, crown_p, V((0.0, -0.14, 0.99)), base_r=56.0, height=96.0,
        curls=2.1, flutes=7, bend_dir=V((0.35, 0.15, 0.0)), bend_amt=20.0, rings=10, n=14
    )
    # Prominent juicy red strawberries nestled right inside the crown frosting!
    s_l_p, _ = head_surf(V((-0.30, -0.35, 0.89)), -9.0)
    add_strawberry(g, s_l_p, V((-0.26, -0.38, 0.89)), scale=1.08, n=9, rings=6, seed_count=5)
    s_r_p, _ = head_surf(V((0.32, -0.14, 0.93)), -9.0)
    add_strawberry(g, s_r_p, V((0.34, -0.04, 0.94)), scale=0.98, n=9, rings=6, seed_count=5)
    # Small peekaboo strawberry behind the left ear (+X side)
    s_ear_p, _ = head_surf(V((0.72, 0.26, 0.64)), -6.0)
    add_strawberry(g, s_ear_p, V((0.68, 0.30, 0.66)), scale=0.66, n=8, rings=5, seed_count=4)

    # Two hollow helical-mesh striped wafer-roll horns (zero staircase jaggies!)
    for s, _ in SIDES:
        hb, _ = head_surf(V((s * 0.49, 0.04, 0.87)), -14.0)
        ht = hb + V((s * 56.0, 24.0, 128.0))
        add_wafer_horn(g, hb, ht, r_base=23.0, r_tip=19.8, rings=9, turns=2.3, stripes=2)
    t0 = report_part(g, "crown_berries_horns", t0)

    # ── 8. Spread Articulated Pastry Wings + Choco/Icing Edge + Sprinkles ─────
    for s, _ in SIDES:
        shoulder, _ = t_surf(0.64, s * radians(68.0), -10.0)
        elbow = V((s * 144.0, 102.0, 404.0))
        wrist = V((s * 246.0, 100.0, 520.0))
        tip0 = V((s * 408.0, 62.0, 606.0))
        tip1 = V((s * 366.0, 96.0, 472.0))
        tip2 = V((s * 296.0, 118.0, 396.0))
        tip3 = V((s * 214.0, 120.0, 350.0))
        body_anchor, _ = t_surf(0.34, s * radians(96.0), -8.0)

        arm = [shoulder, elbow, wrist, tip0]
        g.tube(arm, [22.0, 18.0, 16.0, 10.5], lambda t, a: tint(PASTRY_DEEP, PASTRY_LT, 0.35 + 0.55 * sin(a)), "Root", n=10, steps=2)
        g.cone(wrist + V((0, -4, 8)), wrist + V((s * 8, -14, 34)), 9.5, 3.5, PASTRY_MAIN, "Root", n=7)

        # Bold chocolate glaze + wavy white icing ribbon along top front leading edge
        arm_hi = spline(arm[1:], 3)
        choco_pts = [p + V((0.0, -5.0, 11.0)) for p in arm_hi]
        g.tube(choco_pts, [13.5 - 4.8 * (i / (len(choco_pts) - 1)) for i in range(len(choco_pts))], CHOCO_MAIN, "Root", n=8)
        icing_pts = [
            p + V((0.0, -9.5 + 3.0 * sin(i * 1.4), 17.5 + 2.4 * cos(i * 1.8)))
            for i, p in enumerate(arm_hi)
        ]
        g.tube(icing_pts, [9.2 - 3.0 * (i / (len(icing_pts) - 1)) for i in range(len(icing_pts))], CREAM_HI, "Root", n=7)

        for k, idx_p in enumerate([1, 2, 4, 5]):
            sp_p = icing_pts[idx_p] + V((0.0, -5.2, 5.5))
            sp_d = (icing_pts[min(len(icing_pts) - 1, idx_p + 1)] - icing_pts[max(0, idx_p - 1)]).normalized()
            add_sprinkle_pill(g, sp_p, sp_d * 14.0, SPRINKLE_COLS[(k + (0 if s < 0 else 2)) % len(SPRINKLE_COLS)], r=4.0, n=5)

        for tip_p in (tip1, tip2, tip3):
            g.tube([wrist, tip_p], [10.5, 4.8], PASTRY_DEEP, "Root", n=7)

        add_wing_panel(g, wrist, tip0, tip1, thick_base=9.5, thick_tip=5.0, n_u=6, n_v=5, curve_bulge=12.0)
        add_wing_panel(g, wrist, tip1, tip2, thick_base=9.5, thick_tip=5.0, n_u=6, n_v=5, curve_bulge=11.0)
        add_wing_panel(g, wrist, tip2, tip3, thick_base=9.5, thick_tip=5.0, n_u=6, n_v=5, curve_bulge=10.0)
        add_wing_panel(g, wrist, tip3, body_anchor, thick_base=9.5, thick_tip=5.5, n_u=5, n_v=4, curve_bulge=8.0)
    t0 = report_part(g, "wings", t0)

    # ── 9. Rounded Curved Churro Front Legs + Cookie Hind Thighs + Macaron Paws
    for s, _ in SIDES:
        # Smooth curved 6-flute churro leg framed perpendicular to tangent (zero flat caps!)
        f_leg_pts = spline([
            V((s * 82.0, -18.0, 294.0)),
            V((s * 102.0, -48.0, 204.0)),
            V((s * 104.0, -70.0, 118.0)),
            V((s * 102.0, -86.0, 38.0)),
        ], 2)
        n_l = len(f_leg_pts)
        ch_rows = []
        n_ch = 18
        for i, p in enumerate(f_leg_pts):
            t = i / (n_l - 1)
            tang = (f_leg_pts[min(n_l - 1, i + 1)] - f_leg_pts[max(0, i - 1)]).normalized()
            lat = tang.cross(Y).normalized()
            fwd = lat.cross(tang).normalized()
            # Rounded plush shoulder taper into plump forearm into snug paw wrist
            if t < 0.22:
                rr_base = 24.0 + 18.0 * sin((t / 0.22) * (pi * 0.5))
            else:
                rr_base = 42.0 - 7.0 * ((t - 0.22) / 0.78) + 3.0 * ((t - 0.6) ** 2)
            flute_amp = 0.24 * smooth(t / 0.18) * smooth((1.0 - t) / 0.12)
            row = []
            for a in angles(n_ch):
                flute = 0.5 + 0.5 * cos(6.0 * a)
                rr = rr_base * (1.0 - flute_amp * 0.68 + flute_amp * flute)
                col = tint(PASTRY_DEEP, PASTRY_HI, 0.20 + 0.72 * flute)
                row.append(g.point(p + lat * (cos(a) * rr) + fwd * (sin(a) * rr), col, "Root"))
            ch_rows.append(row)
        g.loft(ch_rows)

        # Front paw grounded flush at Z=0 + prominent pink/yellow/pink macaron toes + claws
        paw_c = V((s * 102.0, -108.0, 28.0))
        g.egg(paw_c, (50, 52, 28), PASTRY_MAIN, "Root", n=10, m=6)
        for j, (dx, dy, yaw_d) in enumerate([(-27, -36, -16), (0, -45, 0), (27, -36, 16)]):
            is_mid = (j == 1)
            mac_p = paw_c + V((dx, dy, 8.0))
            add_mini_macaron(
                g, mac_p, rotation(x=18, z=yaw_d), r=17.5, h=15.5,
                shell_col=(MAC_YEL if is_mid else MAC_PINK),
                shell_hi=(MAC_YEL_HI if is_mid else MAC_PINK_HI),
                n=8,
            )
            claw_b = mac_p + V((0, -11.0, -14.0))
            claw_d = V((sin(radians(yaw_d)) * 0.35, -0.93, -0.20)).normalized()
            add_claw(g, claw_b, claw_d, base_r=6.8, length=23.0, n=5)

        # Plump cookie hind thigh + wavy chocolate glaze cap + dimples!
        th_c = V((s * 124.0, 34.0, 128.0))
        TH_R = (70.0, 84.0, 78.0)
        g.egg(
            th_c,
            TH_R,
            lambda q: tint(PASTRY_DEEP, PASTRY_LT, smooth(0.42 + 0.45 * q.z - 0.15 * q.y)),
            "Root",
            n=14,
            m=8,
        )
        tc_rows = []
        for j in range(6):
            fv = j / 5.0
            lat = radians(88.0 - 82.0 * fv)
            row = []
            for a in angles(12):
                drip = 0.22 * sin(a * 4.0 + 0.8 * s) * (fv ** 1.3)
                sl_d = max(-0.22, sin(lat - drip))
                cl_d = sqrt(max(0.02, 1.0 - sl_d * sl_d))
                d = V((cos(a) * cl_d, sin(a) * cl_d, sl_d))
                off = 2.0 if j == 5 else 6.8
                nrm = V((d.x / TH_R[0], d.y / TH_R[1], d.z / TH_R[2])).normalized()
                pos = th_c + V((d.x * TH_R[0], d.y * TH_R[1], d.z * TH_R[2])) + nrm * off
                col = CHOCO_DEEP if j == 5 else tint(CHOCO_MAIN, CHOCO_HI, smooth(sl_d * 0.8 + 0.2))
                row.append(g.point(pos, col, "Root"))
            tc_rows.append(row)
        g.loft(tc_rows)

        for d_ang, d_lat, rd in [(-0.2, -0.25, 8.0), (0.35, -0.35, 6.8), (-0.65, -0.10, 6.5), (0.05, -0.58, 7.2)]:
            da = radians(90.0 * s + d_ang * 65.0)
            cl, sl = cos(d_lat), sin(d_lat)
            dv = V((cos(da) * cl, sin(da) * cl, sl))
            nrm = V((dv.x / TH_R[0], dv.y / TH_R[1], dv.z / TH_R[2])).normalized()
            pos = th_c + V((dv.x * TH_R[0], dv.y * TH_R[1], dv.z * TH_R[2])) + nrm * 1.2
            g.egg(pos, (rd, rd * 0.9, 2.5), PASTRY_DIMPLE, "Root", n=5, m=3, rot=basis_from_forward(nrm)[0])

        # Hind paw grounded flush at Z=0 + prominent pink/yellow/pink macaron toes + claws
        hp_c = V((s * 134.0, -24.0, 28.0))
        g.egg(hp_c, (50, 54, 28), PASTRY_MAIN, "Root", n=10, m=6)
        for j, (dx, dy, yaw_d) in enumerate([(-27, -36, -16), (0, -45, 0), (27, -36, 16)]):
            is_mid = (j == 1)
            mac_p = hp_c + V((dx, dy, 8.0))
            add_mini_macaron(
                g, mac_p, rotation(x=18, z=yaw_d), r=17.5, h=15.5,
                shell_col=(MAC_YEL if is_mid else MAC_PINK),
                shell_hi=(MAC_YEL_HI if is_mid else MAC_PINK_HI),
                n=8,
            )
            claw_b = mac_p + V((0, -11.0, -14.0))
            claw_d = V((sin(radians(yaw_d)) * 0.35, -0.93, -0.20)).normalized()
            add_claw(g, claw_b, claw_d, base_r=6.8, length=23.0, n=5)
    t0 = report_part(g, "legs_thighs_paws", t0)

    # ── 10. Curled Croissant Tail (Twist-Free!) Clear of Wing + Cream + Cherry
    tail_ctrl = [
        (0, 118, 116),
        (92, 198, 92),
        (214, 212, 102),
        (308, 174, 152),
        (338, 134, 224),
        (336, 108, 278),
    ]
    tail_rx = [58, 50, 44, 38, 32, 28]
    tail_ry = [58, 50, 44, 38, 32, 28]
    # Keep +b (ang=0: glaze, sprinkles, cream tufts) ALWAYS on TOP/INNER ridge toward the dragon's back!
    tl_sample, tl_surf = make_curve_sampler(
        tail_ctrl,
        tail_rx,
        tail_ry,
        steps=3,
        ref_fn=lambda f, t: V((-0.72 * f, -0.15 * f, 1.0 - 0.35 * f)).normalized(),
    )

    tl_rows = []
    for i in range(14):
        f = i / 13.0
        row = []
        for a in angles(14):
            pos, _ = tl_surf(f, a, 0.0)
            col = tint(PASTRY_DEEP, PASTRY_LT, smooth(0.35 + 0.55 * (-cos(a)) * 0.5 + 0.25 * f))
            row.append(g.point(pos, col, "Root"))
        tl_rows.append(row)
    g.loft(tl_rows)

    # Segmented cream underbelly plates wrapping cleanly along the BOTTOM/OUTER convex underside (ang=pi)!
    for i in range(6):
        f = 0.14 + 0.148 * i
        pos, nrm = tl_surf(f, pi, -2.5)
        _, _, _, _, rx, _ = tl_sample(f)
        rm = basis_from_forward(nrm)[0]
        g.egg(pos, (rx * 0.80, 26.0 - i * 1.4, 16.0), BELLY_MAIN, "Root", n=10, m=5, rot=rm)

    # Wavy dark chocolate glaze hugging the TOP/INNER ridge (ang=0)!
    tg_rows = []
    for i in range(10):
        fv = i / 9.0
        f = 0.04 + 0.92 * fv
        row = []
        for j in range(9):
            u = (j / 8.0) * 2.0 - 1.0
            drip = 0.24 * sin(fv * tau * 3.0 + u * 1.4)
            ang = u * (radians(92.0) + drip * smooth(abs(u)))
            off = -2.2 if abs(u) > 0.94 else 7.2
            pos, _ = tl_surf(f, ang, off)
            col = CHOCO_DEEP if abs(u) > 0.94 else tint(CHOCO_MAIN, CHOCO_HI, 0.4 + 0.5 * (1.0 - abs(u)))
            row.append(g.point(pos, col, "Root"))
        tg_rows.append(row)
    for i in range(9):
        for j in range(8):
            g.faces.append((tg_rows[i][j], tg_rows[i][j + 1], tg_rows[i + 1][j + 1], tg_rows[i + 1][j]))

    # Rainbow sprinkles nestled along the top chocolate glaze
    for idx, (f, ad) in enumerate([(0.22, -26), (0.40, 30), (0.56, -22), (0.72, 26), (0.86, -24)]):
        pos, nrm = tl_surf(f, radians(ad), 8.2)
        _, rv, uv, _ = basis_from_forward(nrm)
        dv = (rv * cos(idx * 0.9) + uv * sin(idx * 0.9)) * 14.5
        add_sprinkle_pill(g, pos, dv, SPRINKLE_COLS[idx % len(SPRINKLE_COLS)], r=3.9, n=5)

    # Dorsal whipped-cream tufts along the INNER/TOP ridge curving neatly toward tip!
    for f, sz in [(0.16, 0.80), (0.34, 0.72), (0.52, 0.64), (0.70, 0.56)]:
        pos, nrm = tl_surf(f, 0.0, 5.5)
        add_cream_tuft(g, pos, (nrm + Z * 0.45).normalized(), Y, 15.5 * sz, 29.0 * sz, n=8)

    # Tall fluted whipped-cream swirl crowning tail tip + cherry seated DIRECTLY on peak!
    tip_p, tip_t, _, _, _, _ = tl_sample(0.99)
    swirl_axis = (tip_t * 0.25 + Z * 0.95).normalized()
    peak_p, peak_axis = add_whipped_swirl(
        g, tip_p - swirl_axis * 12.0, swirl_axis, base_r=46.0, height=106.0,
        curls=2.3, flutes=7, bend_dir=V((0.65, -0.25, 0.0)), bend_amt=22.0, rings=10, n=14
    )
    # Seat glossy cherry snug directly into the cream swirl tip (zero float!)
    cherry_c = peak_p - V((4.0, 0.0, 4.0)) + peak_axis * 10.0
    g.egg(
        cherry_c,
        (24.0, 24.0, 22.0),
        lambda q: tint(CHERRY_DEEP, CHERRY_HI, smooth(0.32 + 0.52 * q.z - 0.25 * q.y)),
        "Root",
        n=14,
        m=9,
    )
    g.egg(cherry_c + V((-8.5, -17.5, 8.5)), (6.8, 3.6, 5.8), "ffffff", "Root", n=7, m=5, rot=rotation(x=24, z=-22))
    g.egg(cherry_c + V((-13.0, -14.0, 2.0)), (3.0, 2.0, 2.8), "ffe6ea", "Root", n=5, m=3)
    stem_pts = [
        cherry_c + V((0.0, 0.0, 17.0)),
        cherry_c + V((6.0, -4.0, 42.0)),
        cherry_c + V((24.0, -8.0, 62.0)),
    ]
    g.tube(stem_pts, [3.2, 2.6, 4.2], CHOCO_DEEP, "Root", n=5, steps=2)
    t0 = report_part(g, "tail_swirl_cherry", t0)

    g.export_showcase(target_height=820, ground=True)


if __name__ == "__main__":
    build()
