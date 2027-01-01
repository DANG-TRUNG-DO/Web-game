"""Thủy Quái Kẹo / Candy Hydra (hydra) — Showcase Static 3D Model v3 (3-star XL_size).

Refinement pass v3 polishing every detail spotted in hydra_v2.png:
1. True-normal round plush marshmallow ropes: fixed `add_closed_plush_rope` to sweep each
   strand's cross-section perpendicular to its OWN helical tangent (zero pinched/flattened
   ribbon shearing!), lowered turns slightly (3 on body coils, 4 on chunky collar) for fat,
   pillowy, appetizing pink & cream marshmallow twists matching hydra_x.png.
2. Proud chocolate-dipped eclair legs: shifted all 4 legs outward ±14 mm so their full
   dark-chocolate glaze silhouette and baked golden underside pop clearly past the
   marshmallow flanks with zero awkward seam overlap.
3. Clear dorsal back spikes, bolder glowing golden eyes (`r=30`), and slightly wider tail
   sway (`X=+165`) so the spiky coral mace ball clears the center neck cleanly even in
   Chính diện (front view) while shining in all 5 views!

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) tilts front (-Y) UP; rotation(x=+deg) tilts front (-Y) DOWN.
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
    BISCUIT_LT,
    BISCUIT_RIM,
    CandyShowcase,
    add_candy_corn,
    add_goofy_eye,
    add_sharp_tooth,
    basis_from_forward,
)

# Reference-matched palette for Thủy Quái Kẹo (hydra_x.png)
PEPPERMINT_TOP = "fffaf4"
PEPPERMINT_SHADE = "f0ccd0"
RED_SPIKE = "df3f4a"
RED_SPIKE_HI = "ff8280"
RED_BROW = "cc2634"

MARSH_PINK = "f7aac0"
MARSH_PINK_HI = "ffd4e0"
MARSH_CREAM = "fff5e8"
MARSH_SHADE = "d4829a"
TORSO_CORE = "eb9ab2"

ECLAIR_GOLD = "d49248"
ECLAIR_LT = "f0ba74"
ECLAIR_DK = "9e5e26"
CHOC_GLAZE = "592c1b"
CHOC_GLAZE_LT = "7e462d"
CHOC_GLAZE_DK = "38180e"

WAFER_GOLD = "efc278"
WAFER_LT = "fae0a2"
WAFER_DK = "b4763a"
WAFER_CREAM = "fff4dc"

MOUTH_DARK = "46101d"
MOUTH_MID = "6e1e30"
TONGUE_PINK = "ee6b88"
TONGUE_HI = "ffa4b8"
NOSTRIL_DARK = "55121e"

MACE_PINK = "ec666c"
MACE_HI = "ffa6a2"
MACE_DK = "b63642"
MACE_SPIKE = "df4e56"
MACE_SPIKE_TIP = "ffaaa4"

EYE_GOLD = "ffdd2e"
EYE_CORE = "fff696"
EYE_RIM = "c94812"


def helical_stripe_tube(
    g,
    path,
    r,
    n=12,
    steps=1,
    period=62.0,
    twist_turns=1.0,
    col_fn=None,
    normal=None,
    cap_start=True,
    cap_end=True,
    bone="Root",
    u_offset=0.0,
):
    """Sweep a closed oval with SEAM-FREE helical peppermint red/white stripes (v=0.91)."""
    pts = list(map(V, path))
    radii = r if isinstance(r, list) else [r] * len(pts)
    assert len(radii) == len(pts)
    radii = [V(a if isinstance(a, tuple) else (a, a)) for a in radii]
    if steps > 1:
        pts = spline(pts, steps)
        radii = spline(radii, steps)

    rows = []
    length = 0.0
    axis = None
    m_rings = len(pts)
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        after = pts[min(m_rings - 1, i + 1)]
        tangent = (after - prev).normalized()
        if normal is not None:
            axis = V(normal).cross(tangent)
            if axis.length < 1e-4:
                axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
        elif axis is None:
            axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
        else:
            axis = axis - tangent * axis.dot(tangent)
            if axis.length < 1e-4:
                axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
        axis.normalize()
        other = tangent.cross(axis)
        w, h = radii[i]
        t = i / max(1, m_rings - 1)
        row = []
        for k in range(n + 1):
            frac = k / n
            a = tau * frac
            ca, sa = cos(a), sin(a)
            pos = p + max(0.35, w) * ca * axis + max(0.35, h) * sa * other
            col = col_fn(t, a) if col_fn is not None else tint(PEPPERMINT_SHADE, PEPPERMINT_TOP, smooth(sa * 0.5 + 0.55))
            u = (length / period + twist_turns * frac + u_offset) / 8.0
            row.append(g.point(pos, col, bone, (u, 0.91)))
        rows.append(row)

    for a_row, b_row in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((a_row[k], a_row[k + 1], b_row[k + 1], b_row[k]))
    if cap_start:
        g.faces.append(tuple(rows[0][n - 1 :: -1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:n]))
    return pts, radii


def add_closed_plush_rope(
    g,
    center,
    rot_mat,
    rx,
    ry,
    r_tube,
    n_seg=22,
    n_prof=6,
    turns=4,
    phase=0.0,
    colors=(MARSH_PINK, MARSH_CREAM),
    wobble_z=0.0,
    wobble_freq=2,
):
    """Seamless cyclic 2-strand pillowy twisted marshmallow rope loop with ZERO kink!

    Uses the loop's exact local +Z normal so the two braided strands twist smoothly and
    periodically around an oval lying in the local XY plane — plump, soft, and delicious.
    """
    center = V(center)
    k = len(colors)
    # Build centerline points & exact radial frame around oval in local XY plane
    ring_p = []
    ring_r = []
    ring_t = []
    up_v = (rot_mat @ Z).normalized()

    for i in range(n_seg):
        a = tau * i / n_seg
        ca, sa = cos(a), sin(a)
        local_p = V((rx * ca, ry * sa, wobble_z * cos(wobble_freq * a)))
        ring_p.append(center + rot_mat @ local_p)

    for i in range(n_seg):
        p_prev = ring_p[(i - 1) % n_seg]
        p_next = ring_p[(i + 1) % n_seg]
        tang = (p_next - p_prev).normalized()
        rad_out = tang.cross(up_v).normalized()
        # Ensure rad_out points outward from center
        if rad_out.dot(ring_p[i] - center) < 0.0:
            rad_out = -rad_out
        true_up = rad_out.cross(tang).normalized()
        ring_t.append(tang)
        ring_r.append((rad_out, true_up))

    strand_off = r_tube * 0.41
    strand_rad = r_tube * 0.63
    for s in range(k):
        base_col = colors[s]
        hi_col = MARSH_PINK_HI if base_col == MARSH_PINK else "ffffff"
        # Precompute exact helical strand centerline so cross-section is perpendicular to
        # the STRAND tangent itself — plump round marshmallows with ZERO ribbon pinching!
        c_pts = []
        rads_loc = []
        for i in range(n_seg):
            frac = i / n_seg
            tw = tau * (turns * frac + s / k) + phase
            rad_out, true_up = ring_r[i]
            c_pts.append(ring_p[i] + (cos(tw) * rad_out + sin(tw) * true_up) * strand_off)
            rads_loc.append(strand_rad * (1.0 + 0.06 * cos(tw)))

        rows = []
        for i in range(n_seg):
            st = (c_pts[(i + 1) % n_seg] - c_pts[(i - 1) % n_seg]).normalized()
            rad_out, _true_up = ring_r[i]
            s_n1 = rad_out - st * rad_out.dot(st)
            if s_n1.length < 1e-4:
                s_n1 = Z - st * Z.dot(st)
            s_n1.normalize()
            s_n2 = st.cross(s_n1).normalized()
            rad_local = rads_loc[i]
            row = []
            for j in range(n_prof):
                b = tau * j / n_prof
                cb, sb = cos(b), sin(b)
                pos = c_pts[i] + (cb * s_n1 + sb * s_n2) * rad_local
                shade = smooth(0.55 * sb + 0.45 * cb + 0.35)
                col = tint(MARSH_SHADE, base_col, smooth(0.45 + 0.55 * shade))
                if shade > 0.72:
                    col = tint(col, hi_col, (shade - 0.72) * 1.4)
                row.append(g.point(pos, col, "Root"))
            rows.append(row)
        g.loft(rows, loop=True)


def add_dorsal_spike(g, base, tip, r_base, n=5, base_col=RED_SPIKE, tip_col=RED_SPIKE_HI, flatten_axis=None, flat=0.56):
    """Slightly flattened shark-fin-like dorsal spike with crisp tip."""
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    if flatten_axis is not None:
        side = V(flatten_axis)
        side = (side - tang * side.dot(tang)).normalized()
    else:
        side = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    fb = tang.cross(side).normalized()
    rows = []
    for f, s, col in [(0.0, 1.0, base_col), (0.46, 0.62, base_col), (0.95, 0.12, tip_col)]:
        p = base.lerp(tip, f)
        rows.append([
            g.point(p + side * (cos(a) * r_base * s * flat) + fb * (sin(a) * r_base * s), col, "Root")
            for a in angles(n)
        ])
    g.loft(rows)


def add_layered_wafer_bracer(g, center, rot_mat, sx, sy, sz):
    """Thick rectangular vanilla wafer sandwich bracer with crisp diagonal waffle faces
    on front/back and alternating golden wafer / white cream layers on the sides."""
    center = V(center)
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5

    layers = [
        (-hx, WAFER_DK),
        (-hx * 0.68, WAFER_GOLD),
        (-hx * 0.64, WAFER_CREAM),
        (-hx * 0.36, WAFER_CREAM),
        (-hx * 0.32, WAFER_GOLD),
        (hx * 0.32, WAFER_GOLD),
        (hx * 0.36, WAFER_CREAM),
        (hx * 0.64, WAFER_CREAM),
        (hx * 0.68, WAFER_GOLD),
        (hx, WAFER_DK),
    ]
    rows = []
    for lx, col in layers:
        row = []
        for sy_s, sz_s in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            q = V((lx, sy_s * hy * 0.94, sz_s * hz * 0.96))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)

    for fy_s in (-1, 1):
        p_face = center + rot_mat @ V((0, fy_s * (hy * 0.94), 0))
        plate_rows = []
        for s_xz, depth, col in [
            (1.02, -4.0, WAFER_DK),
            (1.0, 5.5, WAFER_GOLD),
            (0.92, 11.0, WAFER_LT),
        ]:
            row = []
            for sx_s, sz_s in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                lx = sx_s * hx * s_xz
                lz = sz_s * hz * s_xz
                q = V((lx, fy_s * depth, lz))
                uv = pastry(lx, lz, 28, holes=False) if depth > 4.0 else (0.5, 0.07)
                row.append(g.point(p_face + rot_mat @ q, col, "Root", uv))
            plate_rows.append(row)
        g.loft(plate_rows)


def build_torso_and_collar(g):
    # Inner plump pink core tucked cleanly inside the marshmallow coils (zero gaps anywhere!)
    torso_c = V((0, 38, 382))
    g.egg(torso_c, (158, 224, 148), TORSO_CORE, "Root", 12, 8, rot=rotation(x=-6))

    # --- 4 Plush horizontal/slightly-pitched marshmallow rope coils wrapping the FULL body! ---
    # Matching hydra_x.png: plump alternating pink & white twisted marshmallow rings hugging
    # the chest, belly, flanks, AND rump seamlessly with ZERO bare pink chest or butt!
    coil_specs = [
        # (center_y, center_z, rx, ry, r_tube, pitch_x_deg, n_seg, turns, phase)
        (26, 286, 140, 194, 52, -6, 22, 3, 0.0),
        (36, 352, 168, 228, 56, -7, 24, 3, 1.0),
        (46, 420, 168, 224, 56, -8, 24, 3, 2.0),
        (72, 476, 134, 184, 48, -12, 20, 3, 0.6),
    ]
    for cy, cz, rx, ry, rt, pitch, n_seg, turns, ph in coil_specs:
        add_closed_plush_rope(
            g,
            (0, cy, cz),
            rotation(x=pitch),
            rx,
            ry,
            rt,
            n_seg=n_seg,
            n_prof=6,
            turns=turns,
            phase=ph,
            colors=(MARSH_PINK, MARSH_CREAM),
        )

    # Extra plump lower chest / belly pillow wrap closing the front bottom under-belly cleanly
    add_closed_plush_rope(
        g,
        (0, 6, 242),
        rotation(x=-2),
        104,
        140,
        46,
        n_seg=16,
        n_prof=6,
        turns=2,
        phase=1.2,
        colors=(MARSH_CREAM, MARSH_PINK),
    )

    # --- Chunky 2-strand twisted marshmallow neck collar framing base of all 3 necks ---
    add_closed_plush_rope(
        g,
        (0, -104, 514),
        rotation(x=24),
        176,
        134,
        58,
        n_seg=26,
        n_prof=7,
        turns=4,
        phase=0.3,
        colors=(MARSH_PINK, MARSH_CREAM),
        wobble_z=12.0,
        wobble_freq=2,
    )

    # --- Chunky red coral dorsal spine spikes down the back behind the collar ---
    for sy, sz, tip_dy, tip_dz, rb in [
        (82, 542, 24, 62, 22),
        (140, 524, 26, 60, 21),
        (196, 502, 28, 56, 19),
        (250, 474, 28, 50, 17),
        (300, 438, 26, 44, 16),
    ]:
        add_dorsal_spike(g, (0, sy, sz), (0, sy + tip_dy, sz + tip_dz), rb, n=5, flatten_axis=X)


def build_dragon_head(g, neck_end, head_rot, scale=1.0, u_off=0.0):
    """Chunky fierce roaring peppermint-striped dragon head matching hydra_x.png.
    Rear skull tapers continuously with helical stripes — NO plain white bald cap from behind!"""
    c = V(neck_end)

    def hp(x, y, z):
        return c + head_rot @ (V((x, y, z)) * scale)

    def hs(v):
        return v * scale

    # --- Skull + snout: continuous helical peppermint-striped loft from rounded BACK to snout tip ---
    skull_path = [
        hp(0, 76, 4),
        hp(0, 56, 12),
        hp(0, 12, 20),
        hp(0, -38, 16),
        hp(0, -86, 6),
        hp(0, -120, -2),
    ]
    skull_radii = [
        (hs(34), hs(30)),
        (hs(68), hs(62)),
        (hs(86), hs(74)),
        (hs(78), hs(64)),
        (hs(60), hs(46)),
        (hs(38), hs(30)),
    ]
    helical_stripe_tube(
        g,
        skull_path,
        skull_radii,
        n=14,
        steps=1,
        period=hs(54.0),
        twist_turns=1.0,
        normal=head_rot @ Z,
        u_offset=u_off,
    )

    # Raised nostril bumps + dark recessed nostrils at snout tip
    for sx, _ in SIDES:
        g.egg(hp(sx * 25, -104, 20), (hs(16), hs(17), hs(13)), PEPPERMINT_TOP, "Root", 7, 4, rot=head_rot)
        g.egg(hp(sx * 26, -118, 18), (hs(7), hs(5), hs(6)), NOSTRIL_DARK, "Root", 6, 4, rot=head_rot)

    # --- Dark roaring mouth interior ---
    g.egg(hp(0, -44, -26), (hs(56), hs(64), hs(44)), MOUTH_DARK, "Root", 9, 5, rot=head_rot)
    g.egg(hp(0, -24, -28), (hs(46), hs(42), hs(36)), MOUTH_MID, "Root", 7, 4, rot=head_rot)

    # --- Wide-open articulated lower jaw (rot x=+34 swings front (-Y) DOWN wide open!) ---
    jaw_rot = head_rot @ rotation(x=34)
    jaw_pivot = hp(0, 2, -28)

    def jp(x, y, z):
        return jaw_pivot + jaw_rot @ (V((x, y, z)) * scale)

    helical_stripe_tube(
        g,
        [jp(0, 14, -14), jp(0, -34, -16), jp(0, -76, -14), jp(0, -106, -8)],
        [(hs(58), hs(28)), (hs(56), hs(28)), (hs(46), hs(24)), (hs(30), hs(16))],
        n=10,
        steps=1,
        period=hs(50.0),
        twist_turns=1.0,
        normal=jaw_rot @ Z,
        u_offset=u_off + 0.3,
    )

    # Broad glossy coral-pink roaring tongue curving cleanly inside the lower jaw
    tongue_pts = [jp(0, -14, 6), jp(0, -48, 14), jp(0, -80, 10), jp(0, -98, 2)]
    g.tube(
        tongue_pts,
        [(hs(28), hs(11)), (hs(32), hs(12)), (hs(26), hs(10)), (hs(14), hs(6))],
        lambda t, a: tint(TONGUE_PINK, TONGUE_HI, smooth(sin(a) * 0.5 + 0.5)),
        "Root",
        n=8,
        steps=1,
        normal=jaw_rot @ Z,
    )

    # --- Sharp chunky fangs: ivory upper fangs + golden/candy-corn lower fangs ---
    for sx, _ in SIDES:
        add_sharp_tooth(
            g,
            hp(sx * 34, -92, -14),
            hp(sx * 32, -98, -54),
            hs(12.5),
            n=5,
            col=WHITE,
            base_col="f0e0c4",
        )
        add_sharp_tooth(
            g,
            hp(sx * 48, -58, -16),
            hp(sx * 46, -62, -38),
            hs(8.5),
            n=5,
            col=WHITE,
            base_col="f0e0c4",
        )
        add_candy_corn(
            g,
            jp(sx * 26, -86, 6),
            jp(sx * 24, -90, 42),
            hs(11.0),
            n=5,
        )
        add_sharp_tooth(
            g,
            jp(sx * 40, -54, 4),
            jp(sx * 38, -58, 28),
            hs(7.5),
            n=5,
            col=WHITE,
            base_col="f0e0c4",
        )

    # --- Glowing fierce golden-yellow eyes using add_goofy_eye (smooth sclera + lens-cap discs) ---
    for sx, _ in SIDES:
        ep = hp(sx * 50, -44, 34)
        look_dir = head_rot @ V((sx * 0.42, -0.89, 0.12))
        add_goofy_eye(
            g,
            ep,
            hs(30.0),
            EYE_CORE,
            EYE_RIM,
            look_dir,
            side_sign=sx,
            iris_scale=0.67,
            dark_pupil=0.0,
            sclera_col=EYE_GOLD,
            sclera_n=14,
            sclera_m=9,
        )
        # Bold angry slanting crimson V-brow arch hugging top edge of each eye
        brow_pts = [
            hp(sx * 16, -70, 50),
            hp(sx * 50, -52, 66),
            hp(sx * 80, -24, 66),
        ]
        g.tube(
            brow_pts,
            [hs(12), hs(14), hs(10)],
            RED_BROW,
            "Root",
            n=6,
            steps=1,
        )

    # --- 5-Horn Crown: 1 center peppermint horn + 4 stepped candy-corn horns ---
    helical_stripe_tube(
        g,
        [hp(0, 14, 66), hp(0, 30, 114), hp(0, 46, 154)],
        [hs(24), hs(14), hs(3.8)],
        n=7,
        steps=1,
        period=hs(36.0),
        twist_turns=1.0,
        u_offset=u_off + 0.5,
    )
    for sx, _ in SIDES:
        add_candy_corn(g, hp(sx * 46, 20, 50), hp(sx * 88, 48, 124), hs(20), n=6)
        add_candy_corn(g, hp(sx * 64, 22, 8), hp(sx * 116, 46, 42), hs(16), n=6)


def build_necks_and_heads(g):
    # Muscular, cohesive S-curved 3-neck triad nestled snugly inside the plush collar
    necks = [
        # Center tallest neck
        (
            [(0, -96, 492), (0, -148, 655), (0, -104, 835), (0, -146, 995), (0, -196, 1085)],
            [78, 64, 56, 52, 52],
            rotation(x=10),
            1.08,
            0.0,
            6,
        ),
        # Character's RIGHT neck (-X, viewer LEFT in 3/4)
        (
            [(-68, -90, 490), (-142, -124, 620), (-196, -138, 765), (-228, -166, 860), (-268, -198, 882)],
            [66, 54, 48, 44, 46],
            rotation(x=14, z=-24),
            0.96,
            0.35,
            5,
        ),
        # Character's LEFT neck (+X, viewer RIGHT in 3/4)
        (
            [(68, -90, 490), (138, -114, 642), (188, -126, 795), (218, -150, 902), (258, -182, 926)],
            [66, 54, 48, 44, 46],
            rotation(x=12, z=26),
            0.96,
            0.65,
            5,
        ),
    ]

    for path, radii, h_rot, h_scale, u_off, n_spikes in necks:
        pts, rads = helical_stripe_tube(
            g,
            path,
            radii,
            n=12,
            steps=4,
            period=76.0,
            twist_turns=1.0,
            u_offset=u_off,
        )
        n_pts = len(pts)
        for s_idx in range(n_spikes):
            frac = 0.24 + 0.58 * (s_idx / max(1, n_spikes - 1))
            idx = min(n_pts - 2, max(1, int(round(frac * (n_pts - 1)))))
            p = pts[idx]
            tang = (pts[idx + 1] - pts[idx - 1]).normalized()
            back_n = Y - tang * Y.dot(tang)
            if back_n.length < 0.2:
                back_n = Z - tang * Z.dot(tang)
            back_n.normalize()
            r_loc = rads[idx].x
            side_ax = tang.cross(back_n).normalized()
            sp_base = p + back_n * (r_loc * 0.72)
            sp_tip = p + back_n * (r_loc * 0.72 + 44 * (1.0 - 0.28 * s_idx / max(1, n_spikes))) - tang * 10
            add_dorsal_spike(g, sp_base, sp_tip, 16.0 * (1.0 - 0.20 * s_idx / max(1, n_spikes)), n=5, flatten_axis=side_ax)

        head_center = V(path[-1]) + h_rot @ V((0, -24 * h_scale, 8 * h_scale))
        build_dragon_head(g, head_center, h_rot, scale=h_scale, u_off=u_off)


def build_leg(g, hip_pos, knee_pos, ankle_pos, paw_pos, is_front=True, side_sign=1):
    """Articulated pastry dragon leg matching hydra_x.png:
    Plump chocolate-dipped eclair upper leg -> golden biscuit knuckle joint ->
    wide layered golden waffle-sandwich lower bracer -> chocolate dragon paw + 3 sharp peppermint claws.
    """
    hip = V(hip_pos)
    knee = V(knee_pos)
    ankle = V(ankle_pos)
    paw = V(paw_pos)

    up_dir = (knee - hip).normalized()
    up_mat, up_r, _up_u, _up_f = basis_from_forward(up_dir)
    up_mid = hip.lerp(knee, 0.50)
    up_len = (knee - hip).length
    eclair_r = 62.0 if is_front else 66.0
    eclair_len = up_len * 0.58

    # Golden baked eclair base
    g.egg(
        up_mid,
        (eclair_r, eclair_r * 0.96, eclair_len),
        lambda q: tint(ECLAIR_DK, ECLAIR_LT, smooth(-q.z * 0.3 + 0.55)),
        "Root",
        10,
        7,
        rot=up_mat,
    )
    # Thick glossy dark-chocolate glaze draped smoothly over outer/top side of eclair
    out_dir = V((side_sign * 0.72, -0.50 if is_front else -0.38, 0.44)).normalized()
    glaze_c = up_mid + out_dir * 18.0
    g.egg(
        glaze_c,
        (eclair_r * 0.97, eclair_r * 0.90, eclair_len * 0.88),
        lambda q: tint(CHOC_GLAZE_DK, CHOC_GLAZE_LT, smooth(q.z * 0.4 + 0.55)),
        "Root",
        10,
        6,
        rot=up_mat,
    )
    # 4 plump glossy chocolate drip lobes along bottom edge of glaze
    for di in (-1.3, -0.45, 0.45, 1.3):
        drip_p = glaze_c + up_dir * (eclair_len * 0.58) + up_r * (di * 19.0)
        g.egg(drip_p, (18, 16, 26 + (5 if abs(di) < 0.6 else 0)), CHOC_GLAZE, "Root", 6, 4, rot=up_mat)

    # Golden baked biscuit knee/elbow knuckle joint
    g.egg(knee, (50, 50, 48), lambda q: tint(BISCUIT_RIM, BISCUIT_LT, smooth(q.z * 0.5 + 0.5)), "Root", 8, 5)

    # Lower leg: wide chunky layered golden waffle-sandwich bracer
    low_dir = (ankle - knee).normalized()
    low_mid = knee.lerp(ankle, 0.52)
    low_len = (ankle - knee).length
    fwd_face = V((side_sign * 0.34, -0.94, 0.0)).normalized()
    right_ax = fwd_face.cross(-low_dir).normalized()
    true_fwd = (-low_dir).cross(right_ax).normalized()
    bracer_rot = Matrix((right_ax, -true_fwd, -low_dir)).transposed()
    b_sx = 96.0 if is_front else 86.0
    b_sy = 72.0 if is_front else 68.0
    b_sz = low_len * 0.98
    add_layered_wafer_bracer(g, low_mid, bracer_rot, b_sx, b_sy, b_sz)

    # Chocolate dragon paw grounded cleanly at Z=0
    paw_r = 66.0 if is_front else 58.0
    g.egg(paw + V((0, 0, 42)), (paw_r, paw_r * 1.08, 42), lambda q: tint(CHOC_GLAZE_DK, CHOC_GLAZE_LT, smooth(q.z * 0.55 + 0.5)), "Root", 10, 6)
    for ti, tang_deg in enumerate([-26.0, 0.0, 26.0]):
        ta = radians(tang_deg)
        td = V((sin(ta), -cos(ta), 0.0))
        knuckle = paw + td * (paw_r * 0.70) + V((0, 0, 24))
        g.egg(knuckle, (25, 31, 24), CHOC_GLAZE, "Root", 6, 4)
        cb = knuckle + td * 14.0 + V((0, 0, -2))
        cm = cb + td * 26.0 + V((0, 0, -4))
        ct = cm + td * 24.0 + V((0, 0, -14))
        helical_stripe_tube(
            g,
            [cb, cm, ct],
            [15.5, 10.0, 2.8],
            n=6,
            steps=1,
            period=28.0,
            twist_turns=1.0,
            u_offset=0.2 * ti,
        )


def build_legs(g):
    # Front legs: heroic forward-braced stance tucked firmly into marshmallow shoulders
    for sx, _ in SIDES:
        build_leg(
            g,
            hip_pos=(sx * 160, -98, 412),
            knee_pos=(sx * 180, -142, 256),
            ankle_pos=(sx * 176, -182, 82),
            paw_pos=(sx * 178, -206, 0),
            is_front=True,
            side_sign=sx,
        )
    # Rear legs: compact stout haunches tucked firmly into marshmallow hips
    for sx, _ in SIDES:
        build_leg(
            g,
            hip_pos=(sx * 164, 148, 384),
            knee_pos=(sx * 184, 182, 226),
            ankle_pos=(sx * 174, 166, 76),
            paw_pos=(sx * 174, 134, 0),
            is_front=False,
            side_sign=sx,
        )


def build_tail_and_mace(g):
    # Muscular S-curved helical peppermint tail sweeping clearly to +X so mace pops in ALL views
    tail_path = [
        (0, 212, 362),
        (38, 356, 330),
        (98, 484, 396),
        (152, 520, 540),
        (168, 456, 672),
        (165, 412, 768),
    ]
    tail_rads = [72, 54, 42, 34, 28, 25]
    pts, rads = helical_stripe_tube(
        g,
        tail_path,
        tail_rads,
        n=10,
        steps=4,
        period=66.0,
        twist_turns=1.0,
        u_offset=0.15,
    )

    n_pts = len(pts)
    for s_idx in range(5):
        frac = 0.10 + 0.34 * (s_idx / 4.0)
        idx = min(n_pts - 2, max(1, int(round(frac * (n_pts - 1)))))
        p = pts[idx]
        tang = (pts[idx + 1] - pts[idx - 1]).normalized()
        up_n = Z - tang * Z.dot(tang)
        if up_n.length < 0.2:
            up_n = -Y - tang * (-Y).dot(tang)
        up_n.normalize()
        r_loc = rads[idx].x
        sp_base = p + up_n * (r_loc * 0.72)
        sp_tip = sp_base + up_n * (40 - s_idx * 4) + tang * 6
        add_dorsal_spike(g, sp_base, sp_tip, 15 - s_idx * 1.4, n=5, flatten_axis=X)

    # Spiky coral-pink candy morningstar mace ball
    mace_c = V((165, 404, 822))
    mace_r = 80.0
    g.egg(
        mace_c,
        (mace_r, mace_r, mace_r),
        lambda q: tint(MACE_DK, MACE_HI, smooth(q.z * 0.55 + 0.45)),
        "Root",
        14,
        9,
    )
    golden = pi * (3.0 - sqrt(5.0))
    n_mace_spikes = 16
    for i in range(n_mace_spikes):
        z_v = 1.0 - (i / float(n_mace_spikes - 1)) * 2.0
        r_xy = sqrt(max(0.0, 1.0 - z_v * z_v))
        theta = golden * i
        d = V((cos(theta) * r_xy, sin(theta) * r_xy, z_v)).normalized()
        if d.z < -0.78 and d.y > -0.1:
            continue
        add_dorsal_spike(
            g,
            mace_c + d * (mace_r * 0.78),
            mace_c + d * (mace_r * 1.54),
            22.0,
            n=6,
            base_col=MACE_SPIKE,
            tip_col=MACE_SPIKE_TIP,
            flat=1.0,
        )


def build():
    g = CandyShowcase("hydra", triangle_budget=18000)
    build_torso_and_collar(g)
    build_necks_and_heads(g)
    build_legs(g)
    build_tail_and_mace(g)
    g.export_showcase(target_height=1380, ground=True)


if __name__ == "__main__":
    build()
