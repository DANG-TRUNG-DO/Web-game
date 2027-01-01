"""Khổng Lồ Ngố (sillykhonglo) — Showcase Static 3D Model v2 (4★ Huyền Thoại).

Refinements from v1 visual inspection:
1. Candy-cane antennae: fixed inverted `-X` rotation by building both canes cleanly in world space.
2. Neck-to-head join: re-routed neck cleanly into the LOWER-REAR golden dough rim (+Y behind snout/mouth)
   so the goofy open smile, buck teeth & tongue are 100% unobstructed and the donut hole stays OPEN
   from front, 3/4, side, AND back views.
3. Peppermint collar & caramel band: aligned EXACTLY via `basis_from_forward(tangent)` (eliminating
   backwards tilt) and removed duplicate inner ring (zero z-fighting); snug chunky fit!
4. Donut frosting sprinkles: computed directly on exact outer torus normal (zero buried sprinkles!).
5. Snout, open smile, buck teeth & tongue: enlarged and pulled cleanly forward for expressive goofy silhouette.
6. Tail waffle tiles & red licorice bow: enlarged and positioned along the outer curve so both waffles
   and bow loops read crisply from 3/4 and side views; richer pastel -> cocoa/berry transition.
7. Slightly wider sturdy chocolate bar, larger scalloped biscuit corner patches, and broader grounded
   wafer-leg stance with chunky wide cookie disc feet.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import atan2, cos, degrees, pi, sin, tau
from pathlib import Path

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
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_SPONGE,
    CHOCO_TRENCH,
    CandyShowcase,
    add_candy_cane,
    add_chocolate_tablet,
    add_donut_ring,
    add_goofy_eye,
    add_oreo,
    add_scalloped_biscuit_patch,
    add_sprinkle_pill,
    add_twisted_rope,
    add_waffle_tile,
    basis_from_forward,
)

# Palette tuned to sillykhonglo_x.webp
DOUGH_TOP = "f0ba70"
DOUGH = "d9954b"
DOUGH_DK = "aa632e"

ICING_HI = "ffb8d0"
ICING_PINK = "f782ab"
ICING_EDGE = "d4507d"
SNOUT_PINK = "f89cbb"
NOSTRIL_RIM = "8e324d"
NOSTRIL_IN = "3b1220"

MOUTH_DARK = "3c1220"
MOUTH_MID = "632034"
TONGUE_LT = "ff94b6"
TONGUE = "f2628d"
TONGUE_GROOVE = "be315c"

CARAMEL_BAND = "c98448"
LICORICE_RED = "e24252"
LICORICE_DK = "ad2434"
WAFFLE_GOLD = "efb862"
WAFFLE_RIM = "b87634"
MARSH_COLORS = ("ffb2ca", "fff7e2", "9ae4f7")
TAIL_TIP_COLORS = ("e06884", "6f3a26", "fff0d8")


def add_golden_waffle_cracker(g, center, rot_mat, sx, sy, th):
    """Crisp golden waffle-grid square cracker with waffle pattern visible on front & back faces."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    g.box(
        center,
        (sx, sy, th),
        min(5.0, th * 0.30),
        WAFFLE_RIM,
        "Root",
        rot=rm,
        uv=lambda q, s=max(sx, sy): pastry(q.y if abs(q.x) > abs(q.y) else q.x, q.z, max(10.0, s * 0.28), holes=False),
    )
    # Raised bright golden waffle grid plates on BOTH faces (+X and -X or +Z and -Z along th axis)
    for sz in (-1, 1):
        g.box(
            center + (rm @ Z) * (sz * th * 0.38),
            (max(4.0, sx - 8.0), max(4.0, sy - 8.0), max(4.0, th * 0.32)),
            min(3.5, th * 0.18),
            WAFFLE_GOLD,
            "Root",
            rot=rm,
            uv=lambda q, s=sy: pastry(q.x, q.y, max(9.0, s * 0.30), holes=False),
        )


def add_tail_rope_transition(g, path, r_path, base_colors, tip_colors, turns=3.8, steps=3, n=6):
    """3-strand braided rope smoothly shifting from pastel marshmallow to cocoa/berry swirl near tip."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = spline([V((r, 0, 0)) for r in r_path], steps) if steps > 1 else [V((r, 0, 0)) for r in r_path]
    k = len(base_colors)
    strand_paths = [[] for _ in range(k)]
    strand_rads = [[] for _ in range(k)]
    axis = None
    for i, p in enumerate(pts):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        t = i / max(1, len(pts) - 1)
        r = rads[i].x
        for s in range(k):
            ang = tau * (turns * t + s / k)
            off = (cos(ang) * axis + sin(ang) * other) * (r * 0.44)
            strand_paths[s].append(p + off)
            strand_rads[s].append(r * 0.57)
    for s in range(k):
        c0 = base_colors[s]
        c1 = tip_colors[s]

        def strand_col(t, a, col0=c0, col1=c1):
            mix = smooth((t - 0.58) / 0.22)
            base = tint(col0, col1, mix)
            return tint(base, "9b686a", 0.14 * max(0.0, -sin(a)))

        g.tube(strand_paths[s], strand_rads[s], strand_col, "Root", n=n)


def build_torso(g):
    # Right-hand rule around +X: rotation(x=-9) pitches front (-Y) gently UP!
    torso_center = V((0, 56, 396))
    torso_rot = rotation(x=-9)
    tw, tl, th = 252, 412, 226

    # Core dark cocoa trench slab + warm cocoa sponge shell
    g.box(torso_center, (tw, tl, th), 16, CHOCO_TRENCH, "Root", rot=torso_rot)
    g.box(torso_center, (tw - 6, tl + 8, th - 6), 13, CHOCO_SPONGE, "Root", rot=torso_rot)

    # Smooth matte chocolate end panel & crumbs on front (-Y) chest face
    g.box(
        torso_center + torso_rot @ V((0, -tl * 0.5 - 2, 2)),
        (tw - 28, 14, th - 30),
        7,
        CHOCO_BASE,
        "Root",
        rot=torso_rot,
    )
    for lx, lz, cr in [(-68, 52, 5.2), (38, 66, 4.6), (72, 14, 5.4), (-26, -48, 4.8), (44, -64, 5.2)]:
        g.egg(torso_center + torso_rot @ V((lx, -tl * 0.5 - 9, lz)), cr, CHOCO_DARK, "Root", 6, 4)

    # Crisp 2x3 beveled milk-chocolate bar tablets on both sides (±X)
    for sx, _ in SIDES:
        for col in range(3):
            for row in range(2):
                ly = -122 + col * 122
                lz = -48 + row * 96
                sq_pos = torso_center + torso_rot @ V((sx * (tw * 0.5 - 1), ly, lz))
                add_chocolate_tablet(g, sq_pos, torso_rot, 112, 86, depth=18, normal_axis="x", normal_sign=sx)

    # Crisp 2x3 beveled milk-chocolate bar tablets on top (+Z)
    for col in range(3):
        for row in range(2):
            ly = -122 + col * 122
            lx = -55 + row * 110
            sq_pos = torso_center + torso_rot @ V((lx, ly, th * 0.5 - 1))
            add_chocolate_tablet(g, sq_pos, torso_rot, 100, 112, depth=15, normal_axis="z", normal_sign=1)

    # 4 scalloped golden digestive biscuit corner patches per side (±X), boldly capping corners
    for sx, _ in SIDES:
        for ly, lz, rx, rz, roll in [
            (-162, 74, 50, 46, 26),
            (-158, -62, 46, 48, -16),
            (164, 72, 50, 46, -24),
            (160, -68, 46, 46, 18),
        ]:
            bp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 10), ly, lz))
            add_scalloped_biscuit_patch(
                g, bp, torso_rot @ rotation(x=roll * sx), rx, rz, thick=15, lobes=10, out_sign=sx, n=16
            )

    return torso_center, torso_rot, tw, tl, th


def build_neck(g, torso_center, torso_rot, tl, head_c, head_rot):
    # Neck leaves solidly from front face (-Y) of the chocolate bar, sweeps strongly forward,
    # rises vertically, then curves cleanly into the LOWER-REAR golden dough of the donut head
    # (strictly BEHIND the snout/mouth/tongue AND strictly BELOW the open donut hole!).
    neck_start = torso_center + torso_rot @ V((0, -tl * 0.5 + 34, 18))
    neck_end = head_c + V((0, 38, -124))  # solidly embedded into lower-REAR golden dough rim, zero hole peek!
    neck_pts = [
        neck_start,
        V((0, -236, 492)),
        V((0, -326, 616)),
        V((0, -342, 766)),
        V((0, -278, 872)),
        neck_end,
    ]
    neck_r = [64, 58, 54, 50, 46, 39]
    add_twisted_rope(g, neck_pts, neck_r, MARSH_COLORS, turns=4.2, steps=3, n=6)

    # Sample spline for EXACT tangent-aligned collar bands via basis_from_forward!
    pts = spline([V(p) for p in neck_pts], 3)
    rads = spline([V((r, 0, 0)) for r in neck_r], 3)

    # 1) Single clean chunky peppermint candy collar hugging lower-mid neck (~30%) — ZERO z-fighting!
    idx_c = int(round(0.30 * (len(pts) - 1)))
    p_c = pts[idx_c]
    t_c = (pts[min(len(pts) - 1, idx_c + 1)] - pts[max(0, idx_c - 1)]).normalized()
    mat_c, _, _, _ = basis_from_forward(t_c)
    r_c = rads[idx_c].x
    collar_pts = [p_c + mat_c @ V((cos(a) * (r_c * 1.00), sin(a) * (r_c * 1.00), 0)) for a in angles(20)]
    g.tube(collar_pts, 25.0, WHITE, "Root", n=10, stripe=24, loop=True)

    # 2) Snug thin golden caramel band hugging upper-mid neck (~60%) matching sillykhonglo_x.webp
    idx_b = int(round(0.60 * (len(pts) - 1)))
    p_b = pts[idx_b]
    t_b = (pts[min(len(pts) - 1, idx_b + 1)] - pts[max(0, idx_b - 1)]).normalized()
    mat_b, _, _, _ = basis_from_forward(t_b)
    r_b = rads[idx_b].x
    g.ring(p_b, r_b * 0.93, 8.5, CARAMEL_BAND, "Root", rot=mat_b, n=18, m=7)


def build_head(g):
    # Open-hole donut head tilted slightly upward facing -Y (front)
    head_c = V((0, -262, 1044))
    head_rot = rotation(x=84)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    major_r = 104
    minor_r = 58

    # Iconic open-hole frosted donut (scalloped pink frosting on front +Z local -> -Y world, dough back/bottom)
    add_donut_ring(
        g,
        head_c,
        major_r,
        minor_r,
        dough_col=DOUGH,
        dough_dk=DOUGH_DK,
        icing_col=ICING_PINK,
        icing_hi=ICING_HI,
        rot_mat=head_rot,
        n=26,
        m=14,
        drip_freq=7,
        drip_amp=0.18,
    )

    # Plump scalloped frosting drip lobes hugging the upper/side outer rim (skips lower mouth)
    for i in range(11):
        ang = -0.18 * pi + (1.36 * pi) * (i / 10.0)
        lx = cos(ang) * (major_r + minor_r * 0.88)
        ly = sin(ang) * (major_r + minor_r * 0.88)
        g.egg(hp(lx, ly, 6.0), (19, 19, 20), ICING_PINK, "Root", 7, 5, rot=head_rot)

    # Place every sprinkle STRICTLY flush along the exact frosted torus surface normal (zero buried!)
    def donut_sprinkle(theta_deg, phi_deg, yaw_deg, col):
        th = theta_deg * pi / 180.0
        ph = phi_deg * pi / 180.0
        ct, st = cos(th), sin(th)
        cp, sp = cos(ph), sin(ph)
        # Frosting cap radius = minor_r * 1.045, push +1.6mm outward so pill sits proudly flush!
        r_surf = minor_r * 1.045 + 1.6
        r_maj = major_r + r_surf * cp
        pos_l = V((r_maj * ct, r_maj * st, r_surf * sp))
        n_l = V((cp * ct, cp * st, sp)).normalized()
        t_theta = V((-st, ct, 0.0))
        t_phi = n_l.cross(t_theta).normalized()
        yw = yaw_deg * pi / 180.0
        dir_l = (t_theta * cos(yw) + t_phi * sin(yw)) * 18.0
        add_sprinkle_pill(g, head_c + head_rot @ pos_l, head_rot @ dir_l, col, r=5.2, n=6)

    sprinkle_angles = [
        # (theta_deg around donut, phi_deg elevation on front frosting, yaw_deg, color_idx)
        (96, 86, 15, 0),
        (78, 72, -35, 2),
        (114, 70, 50, 3),
        (90, 58, 80, 1),
        (150, 74, 25, 2),
        (168, 60, -40, 3),
        (182, 76, 65, 5),
        (198, 62, 10, 0),
        (214, 72, -55, 1),
        (30, 74, -20, 4),
        (12, 62, 45, 3),
        (-2, 78, -60, 1),
        (-18, 64, 20, 2),
        (-34, 74, 55, 0),
        (134, 48, 30, 3),
        (46, 48, -30, 2),
        (228, 56, 35, 3),
        (-48, 56, -35, 4),
        (160, 42, 70, 1),
        (20, 42, -70, 5),
    ]
    for th_d, ph_d, yw_d, ci in sprinkle_angles:
        donut_sprinkle(th_d, ph_d, yw_d, SPRINKLES[ci % len(SPRINKLES)])

    # 2 cute red-and-white striped candy-cane antennae standing cleanly UP in world space!
    # Right cane (-X, viewer's left in front view) hooks outward to -X; Left cane (+X) hooks outward to +X!
    add_candy_cane(
        g,
        head_c + V((-56, -2, 146)),
        rotation(y=-20, z=168),
        scale=0.92,
        r_base=14.5,
    )
    add_candy_cane(
        g,
        head_c + V((56, -2, 146)),
        rotation(y=20, z=12),
        scale=0.92,
        r_base=14.5,
    )

    # 2 Asymmetric Goofy Bulging Eyes flanking the UPPER open donut hole (ZERO shell bleed!)
    # Character's RIGHT eye (-X, closer eye in 2D reference): vivid golden-yellow iris!
    add_goofy_eye(
        g,
        hp(-67, 68, 56),
        38,
        "ffcb1e",
        "c26214",
        head_rot @ V((-0.14, 0.14, 0.98)),
        -1,
        iris_scale=0.39,
        dark_pupil=0.0,
        sclera_n=22,
        sclera_m=12,
    )
    # Character's LEFT eye (+X, far/snout side in 2D reference): slightly larger sky-blue iris!
    add_goofy_eye(
        g,
        hp(67, 74, 56),
        43,
        "3ec7ff",
        "1d5a94",
        head_rot @ V((0.14, 0.16, 0.98)),
        1,
        iris_scale=0.41,
        dark_pupil=0.14,
        sclera_n=22,
        sclera_m=12,
    )

    # Cute prominent protruding pink snout muzzle below the open hole (leaves central hole 100% OPEN!)
    snout_c = hp(0, -82, 54)
    g.egg(snout_c + head_rot @ V((0, 0, 18)), (62, 40, 48), SNOUT_PINK, "Root", 16, 10, rot=head_rot)
    # Two crisp recessed dark cocoa nostrils on the nose tip
    for sx, _ in SIDES:
        g.egg(snout_c + head_rot @ V((sx * 23, 5, 60)), (12, 9, 6), NOSTRIL_RIM, "Root", 8, 5, rot=head_rot)
        g.egg(snout_c + head_rot @ V((sx * 23, 4, 63)), (7.5, 5.5, 4), NOSTRIL_IN, "Root", 7, 4, rot=head_rot)

    # Wide goofy open smiling mouth directly underneath the snout muzzle (100% CLEAR of neck!)
    mouth_c = hp(0, -126, 46)
    g.egg(mouth_c + head_rot @ V((0, 4, 2)), (52, 34, 30), MOUTH_DARK, "Root", 14, 8, rot=head_rot)
    g.egg(mouth_c + head_rot @ V((0, 8, 12)), (40, 24, 18), MOUTH_MID, "Root", 10, 6, rot=head_rot)

    # Warm toasted golden-dough lower lip/chin framing the open smile from below
    g.tube(
        [
            mouth_c + head_rot @ V((-58, 30, -2)),
            mouth_c + head_rot @ V((-38, -28, 10)),
            mouth_c + head_rot @ V((0, -44, 16)),
            mouth_c + head_rot @ V((38, -28, 10)),
            mouth_c + head_rot @ V((58, 30, -2)),
        ],
        [17, 18, 19, 18, 17],
        lambda t, a: tint(DOUGH_DK, DOUGH_TOP, smooth(sin(a) * 0.5 + 0.55)),
        "Root",
        n=10,
        steps=2,
        normal=head_rot @ Z,
    )

    # 2 cute prominent square-ish white buck teeth popping cleanly at upper mouth edge
    for sx, _ in SIDES:
        g.box(
            mouth_c + head_rot @ V((sx * 15, 7, 32)),
            (19, 24, 16),
            3.5,
            WHITE,
            "Root",
            rot=head_rot,
        )

    # Glossy pink tongue lolling playfully over the lower front lip (ZERO tooth piercing!)
    tongue_path = [
        mouth_c + head_rot @ V((-14, -10, 14)),
        mouth_c + head_rot @ V((-18, -36, 28)),
        mouth_c + head_rot @ V((-14, -62, 32)),
        mouth_c + head_rot @ V((-8, -80, 22)),
    ]

    def tongue_col(_t, a):
        base = tint(TONGUE, TONGUE_LT, smooth(sin(a) * 0.55 + 0.35))
        groove = smooth(1.0 - abs(sin(a) - 0.90) / 0.18) if sin(a) > 0.70 else 0.0
        return tint(base, TONGUE_GROOVE, groove * 0.78)

    g.tube(
        tongue_path,
        [(20, 9.5), (23, 10.5), (19, 9.0), (8.5, 4.5)],
        tongue_col,
        "Root",
        n=10,
        steps=2,
        normal=head_rot @ Z,
    )

    return head_c, head_rot


def build_legs(g, torso_center, torso_rot, tw):
    # Wider grounded stance matching sillykhonglo_x.webp
    leg_specs = [
        # (side_x, local_y, foot_x, foot_y)
        (-1, -152, -126, -138),
        (1, -152, 126, -138),
        (-1, 152, -126, 224),
        (1, 152, 126, 224),
    ]
    for sx, ly, fx, fy in leg_specs:
        # Anchor top of wafer stick solidly into lower side corner of chocolate bar
        top = torso_center + torso_rot @ V((sx * (tw * 0.42), ly, -64))
        bot = V((fx, fy, 20))
        mid = top.lerp(bot, 0.54)

        g.wafer_stick([top, mid, bot], [34, 30, 29], stripe_period=20, n=10, steps=2)

        # Tilt Oreo knee ring perpendicular to leg axis using exact basis_from_forward!
        leg_dir = (top - bot).normalized()
        oreo_mat, _, _, _ = basis_from_forward(leg_dir)
        add_oreo(g, mid, 52, thickness=32, rot=oreo_mat, n=16)

        # Flat wide golden digestive cookie disc foot seated 100% FLAT at Z=0
        foot_c = V((fx, fy, 17))
        cookie_uv = lambda q: pastry(q.x, q.y, 26, holes=True)
        rows = []
        for s_r, lz, col in [
            (0.95, -17.0, BISCUIT_RIM),
            (1.03, -6.0, BISCUIT),
            (1.00, 9.0, BISCUIT),
            (0.88, 17.0, BISCUIT_LT),
        ]:
            row = []
            for a in angles(18):
                sc = 1.0 + 0.025 * cos(12 * a)
                lx = 72 * s_r * sc * cos(a)
                ly_f = 72 * s_r * sc * sin(a)
                uv = cookie_uv(V((lx, ly_f, 0))) if lz > 4.0 else (0.5, 0.07)
                row.append(g.point(foot_c + V((lx, ly_f, lz)), col, "Root", uv))
            rows.append(row)
        g.loft(rows)

        # Subtle baked dark dimple/chip dots around outer top rim of cookie disc
        for i in range(8):
            ang = tau * i / 8 + 0.2
            g.egg(foot_c + V((cos(ang) * 48, sin(ang) * 48, 16.5)), (5.8, 5.8, 3.2), CHOCO_DARK, "Root", 6, 4)


def build_tail(g, torso_center, torso_rot, tl):
    # Starts solidly inside the rear face (+Y) of the chocolate bar,
    # sweeps out gracefully, dips slightly, then curls UP (+Z) and forward (-Y)!
    tail_base = torso_center + torso_rot @ V((0, tl * 0.5 - 42, -6))
    tail_pts = [
        tail_base,
        V((0, 366, 316)),
        V((0, 496, 340)),
        V((0, 574, 428)),
        V((0, 544, 530)),
        V((0, 456, 562)),
        V((0, 370, 508)),
    ]
    tail_r = [52, 44, 38, 31, 24, 17, 10]
    add_tail_rope_transition(g, tail_pts, tail_r, MARSH_COLORS, TAIL_TIP_COLORS, turns=4.2, steps=3, n=6)

    pts = spline([V(p) for p in tail_pts], 3)
    rads = spline([V((r, 0, 0)) for r in tail_r], 3)

    def tail_frame(frac):
        idx = min(len(pts) - 1, int(round(frac * (len(pts) - 1))))
        p_cur = pts[idx]
        tang = (pts[min(len(pts) - 1, idx + 1)] - pts[max(0, idx - 1)]).normalized()
        up_v = V((0.0, -tang.z, tang.y)).normalized()
        if up_v.z < 0.0:
            up_v = -up_v
        pitch = degrees(atan2(tang.z, tang.y))
        return p_cur, rads[idx].x, tang, up_v, pitch

    # 1) Larger golden waffle-grid square crackers hugging both outer sides of lower tail curve (~0.24)
    #    (readable loud & proud in left/right/3-4/back views, matching sillykhonglo_x.webp!)
    p1, r1, t1, u1, pitch1 = tail_frame(0.24)
    for sx, _ in SIDES:
        add_golden_waffle_cracker(
            g,
            p1 + V((sx * (r1 * 0.72), 0, 4)) + u1 * (r1 * 0.14),
            rotation(x=pitch1 - 12, y=sx * 72),
            80,
            82,
            18,
        )

    # 2) Prominent red licorice ribbon bow wrapped cleanly around the tail (~0.40)
    pb, rb, tb, ub, pitch_b = tail_frame(0.40)
    band_mat, _, _, _ = basis_from_forward(tb)
    g.ring(pb, rb * 0.96, 8.5, LICORICE_RED, "Root", rot=band_mat, n=18, m=6)
    knot_p = pb + ub * (rb * 1.05)
    g.egg(knot_p, (12, 11, 11), LICORICE_DK, "Root", 7, 5)
    for sx in (-1, 1):
        loop_c = knot_p + V((sx * 28, -4, 24))
        g.ring(loop_c, 23, 7.0, LICORICE_RED, "Root", rot=rotation(x=pitch_b + 12, y=sx * 36), n=14, m=6)
        # Playful dangling ribbon tail curled downward along side of marshmallow tail
        g.tube(
            [knot_p, knot_p + V((sx * 20, -10, -22)), knot_p + V((sx * 36, -6, -54))],
            [6.5, 5.5, 3.6],
            LICORICE_RED,
            "Root",
            n=6,
            steps=2,
        )

    # 3) Tiny dark chocolate stick sliver embedded cleanly into marshmallow tail (~0.51)
    ps, rs, ts, us, pitch_s = tail_frame(0.51)
    g.box(ps + us * (rs * 0.45), (16, 48, 12), 2.5, CHOCO_DARK, "Root", rot=rotation(x=pitch_s + 22, z=14))

    # 4) Smaller golden waffle-grid square crackers hugging both outer sides near upper curl (~0.59)
    p2, r2, t2, u2, pitch2 = tail_frame(0.59)
    for sx, _ in SIDES:
        add_golden_waffle_cracker(
            g,
            p2 + V((sx * (r2 * 0.72), 0, 2)) + u2 * (r2 * 0.14),
            rotation(x=pitch2 + 12, y=sx * 72),
            66,
            66,
            16,
        )


def build():
    g = CandyShowcase("sillykhonglo", triangle_budget=18000)
    torso_center, torso_rot, tw, tl, th = build_torso(g)
    head_c, head_rot = build_head(g)
    build_neck(g, torso_center, torso_rot, tl, head_c, head_rot)
    build_legs(g, torso_center, torso_rot, tw)
    build_tail(g, torso_center, torso_rot, tl)
    g.export_showcase(target_height=1260, ground=True)


if __name__ == "__main__":
    build()
