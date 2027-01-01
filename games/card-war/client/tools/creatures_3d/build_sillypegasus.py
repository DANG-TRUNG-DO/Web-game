"""Thiên Mã Ngố (sillypegasus) — Showcase Static 3D Model v2 (2★ Hiếm, L_size).

Zero-decimation showcase build (raw_tris <= 18,000) refining every detail from v1 5-view QA:
1. Open see-through donut hole from ALL front/3/4 angles: split the lush wavy cotton-candy
   mane into fluffy side-sweeping curtains flanking the outer donut rim & neck instead of
   crossing behind the center hole.
2. Clean, prominent twisted pink-and-white marshmallow rope neck: raised head slightly and
   anchored neck cleanly on the top-front edge of the chocolate bar (zero white triangle
   poking through the chest panel!), showing 2.2 plump diagonal twists from front/3/4/side.
3. Larger, prouder notched golden waffle wings rotated broadside toward side-3/4/front views
   (not edge-on in side view!), with thicker dripping white icing glaze, brighter sprinkles,
   and visible diagonal white lollipop sticks anchored cleanly into the chocolate bar back.
4. Smoother sculpted horse snout & upturned lips (no protruding tube corners in side profile),
   bigger open donut hole (major=104, minor=46), chunkier candy-cane horns, brighter flush
   sprinkles, and derpy wide-eyed mismatched googly eyes (smaller blue -X, bigger yellow +X).
5. Fuller fanned rainbow sour-belt tail (3 waving ribbons + arching red licorice + lower spiral
   curl) reading joyfully from side, 3/4, and rear views.
6. Sturdier trotting wafer-roll legs with cleaner Oreo knee cuffs and more expressive forward
   kick on the lifted pink front-right hoof; yellow & purple hooves firmly grounded at Z=0.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) tilts front (-Y) UP; rotation(x=+deg) tilts front (-Y) DOWN.
"""

import sys
from math import cos, pi, sin, tau
from pathlib import Path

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
    pastry,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_TRENCH,
    CandyShowcase,
    add_chocolate_tablet,
    add_donut_ring,
    add_goofy_eye,
    add_oreo,
    add_scalloped_biscuit_patch,
    add_sprinkle_pill,
    basis_from_forward,
)

# Palette closely matched to sillypegasus_x.webp
DOUGH = "d9964e"
DOUGH_DK = "aa632e"

ICING_PINK = "f788b2"
ICING_PINK_HI = "ffc4dc"

MANE_PINK = "f9a4c6"
MANE_LIGHT = "ffd0e4"
MANE_SHADE = "e07aa6"

MARSH_WHITE = "fff7ee"
MARSH_PINK = "f8b2cb"
MARSH_SHADE = "d88fa8"

PEPPERMINT_TOP = "fffaf4"
PEPPERMINT_SHADE = "f0ccd0"

WAFFLE_GOLD = "f0ba64"
WAFFLE_RIM = "b97834"
CREAM_FILL = "fff7e6"

SNOUT_PINK = "f7a3be"
SNOUT_HI = "ffcada"
SNOUT_LIP = "e88aa6"
NOSTRIL_RIM = "9c3d59"
NOSTRIL_IN = "431624"

MOUTH_DARK = "451624"
TONGUE = "f0688e"
TONGUE_HI = "ff9ab8"

LICORICE_RED = "e84658"
LICORICE_RED_HI = "ff8290"

# Gumdrop hooves: front-right pink (lifted), front-left yellow (grounded),
# back-right purple (grounded), back-left orange (lifted)
JELLY_SPECS = [
    ("ef688d", "ffa8c2"),  # 0: front-right (-X) strawberry pink
    ("f8cf46", "fff09e"),  # 1: front-left (+X) sunny yellow
    ("b46bc0", "e4b2ee"),  # 2: back-right (-X) grape purple
    ("f68c3d", "ffc490"),  # 3: back-left (+X) tangerine orange
]

RAINBOW_STOPS = [
    "f45b69",  # red-pink
    "ff9f43",  # orange
    "ffd93d",  # yellow
    "6bcb77",  # mint green
    "4d96ff",  # sky blue
    "9b72cf",  # violet
]


def add_eye_compact(
    g,
    center,
    r,
    iris_col,
    iris_rim,
    look_dir,
    side_sign=1,
    iris_scale=0.39,
    dark_pupil=0.14,
):
    add_goofy_eye(
        g,
        center,
        r,
        iris_col,
        iris_rim,
        look_dir,
        side_sign=side_sign,
        iris_scale=iris_scale,
        dark_pupil=dark_pupil,
        sclera_n=18,
        sclera_m=11,
    )


def helical_stripe_tube(
    g,
    path,
    r,
    n=8,
    steps=2,
    period=28.0,
    twist_turns=1.0,
    col_fn=None,
    normal=None,
    cap_start=True,
    cap_end=True,
):
    """Seam-free helical red/white peppermint tube (UV v=0.91)."""
    pts = list(map(V, path))
    radii = r if isinstance(r, list) else [r] * len(pts)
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
            col = (
                col_fn(t, a)
                if col_fn is not None
                else tint(PEPPERMINT_SHADE, PEPPERMINT_TOP, smooth(sa * 0.5 + 0.55))
            )
            u = (length / period + twist_turns * frac) / 8.0
            row.append(g.point(pos, col, "Root", (u, 0.91)))
        rows.append(row)

    for a_row, b_row in zip(rows, rows[1:]):
        for k in range(n):
            g.faces.append((a_row[k], a_row[k + 1], b_row[k + 1], b_row[k]))
    if cap_start:
        g.faces.append(tuple(rows[0][n - 1 :: -1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:n]))
    return pts, radii


def add_plush_twisted_rope(g, path, r_path, colors, turns=2.2, steps=4, n=9, shade_col=MARSH_SHADE):
    """Smooth plump 2-strand twisted marshmallow rope with rounded caps."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = spline([V((r, 0, 0)) for r in r_path], steps) if steps > 1 else [V((r, 0, 0)) for r in r_path]
    k = len(colors)
    m = len(pts)
    strand_off_ratio = 0.46 if k == 2 else 0.48
    strand_rad_ratio = 0.62 if k == 2 else 0.53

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

    for s in range(k):
        base_col = colors[s]
        c_pts = []
        r_loc = []
        for i in range(m):
            t = i / max(1, m - 1)
            ang = tau * (turns * t + s / k)
            ax, ot = frames[i]
            rr = rads[i].x
            c_pts.append(pts[i] + (cos(ang) * ax + sin(ang) * ot) * (rr * strand_off_ratio))
            r_loc.append(rr * strand_rad_ratio)

        rows = []
        for i in range(m):
            st = (c_pts[min(m - 1, i + 1)] - c_pts[max(0, i - 1)]).normalized()
            ax = frames[i][0]
            n1 = ax - st * ax.dot(st)
            if n1.length < 1e-4:
                n1 = Z - st * Z.dot(st)
            n1.normalize()
            n2 = st.cross(n1).normalized()
            rr = r_loc[i]
            row = []
            for a in angles(n):
                ca, sa = cos(a), sin(a)
                pos = c_pts[i] + (ca * n1 + sa * n2) * rr
                col = tint(base_col, shade_col, 0.14 * max(0.0, -sa))
                row.append(g.point(pos, col, "Root"))
            rows.append(row)
        g.loft(rows)
        g.egg(c_pts[0], r_loc[0] * 0.94, base_col, "Root", 7, 4)
        g.egg(c_pts[-1], r_loc[-1] * 0.92, base_col, "Root", 7, 4)


def add_candy_cane_horn(g, base, out_dir, up_dir, length=98.0, hook_r=30.0, r=13.0):
    """Chunky red/white striped candy-cane horn emerging from the donut outer rim."""
    base = V(base)
    out_v = V(out_dir).normalized()
    up_v = V(up_dir).normalized()
    out_v = (out_v - up_v * out_v.dot(up_v)).normalized()
    pts = [
        base - up_v * 20.0,
        base + up_v * (length * 0.44) + out_v * (hook_r * 0.16),
        base + up_v * (length * 0.80) + out_v * (hook_r * 0.56),
        base + up_v * (length * 0.96) + out_v * (hook_r * 1.16),
        base + up_v * (length * 0.80) + out_v * (hook_r * 1.72),
        base + up_v * (length * 0.52) + out_v * (hook_r * 1.76),
    ]
    rads = [r, r, r * 0.97, r * 0.94, r * 0.88, r * 0.72]
    helical_stripe_tube(g, pts, rads, n=8, steps=2, period=27.0, twist_turns=1.0)
    g.egg(pts[-1], r * 0.70, "e03e4f", "Root", 6, 3)


def add_gumdrop_hoof(g, center, rot_mat, top_r, bot_r, height, col_base, col_hi, n=12):
    """Glossy flared bell-shaped gumdrop hoof with flat bottom (bottom sits at local z=0)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    profile = [
        (bot_r * 0.86, 0.0, col_base),
        (bot_r * 1.00, height * 0.12, col_base),
        (bot_r * 1.02, height * 0.30, tint(col_base, col_hi, 0.22)),
        (bot_r * 0.86, height * 0.60, tint(col_base, col_hi, 0.46)),
        (top_r * 1.06, height * 0.88, tint(col_base, col_hi, 0.62)),
        (top_r * 0.92, height * 1.00, col_hi),
    ]
    rows = []
    for rad, lz, col in profile:
        row = []
        for a in angles(n):
            q = V((rad * cos(a), rad * sin(a), lz))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)
    g.egg(
        center + rm @ V((bot_r * 0.28, -bot_r * 0.56, height * 0.56)),
        (7.5, 4.6, 10.5),
        "ffffff",
        "Root",
        6,
        3,
        rot=rm,
    )


def add_rainbow_ribbon(g, path, widths, thick=7.8, steps=3, roll_amp=0.14):
    """Flat wide fluttering rainbow sour-belt ribbon painted in crisp vertex colors."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    wds = spline([V((w, 0, 0)) for w in widths], steps) if steps > 1 else [V((w, 0, 0)) for w in widths]
    k_stripes = len(RAINBOW_STOPS)
    m = len(pts)

    rows = []
    for i in range(m):
        tang = (pts[min(m - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        t = i / max(1, m - 1)
        up_ref = V((roll_amp * sin(t * 4.2), 0.0, 1.0)).normalized()
        up_v = (up_ref - tang * up_ref.dot(tang)).normalized()
        side_v = tang.cross(up_v).normalized()
        hw = wds[i].x * 0.5
        ht = thick * 0.5
        row = []
        for j in range(k_stripes + 1):
            frac = j / k_stripes
            col = RAINBOW_STOPS[min(k_stripes - 1, j)]
            row.append(g.point(pts[i] + up_v * ((frac * 2.0 - 1.0) * hw) - side_v * ht, col, "Root"))
        for j in range(k_stripes, -1, -1):
            frac = j / k_stripes
            col = RAINBOW_STOPS[min(k_stripes - 1, j)]
            row.append(g.point(pts[i] + up_v * ((frac * 2.0 - 1.0) * hw) + side_v * ht, col, "Root"))
        rows.append(row)
    g.loft(rows)


def build_torso(g):
    """Chunky beveled milk-chocolate bar torso tilting gently front-up (-10 deg)."""
    torso_center = V((0, 50, 336))
    torso_rot = rotation(x=-10)
    tw, tl, th = 216, 350, 200

    # Recessed dark-cocoa core slab + slightly proud matte front chest panel
    g.box(torso_center, (tw, tl, th), 14, CHOCO_TRENCH, "Root", rot=torso_rot)
    g.box(
        torso_center + torso_rot @ V((0, -tl * 0.5 - 2, 2)),
        (tw - 22, 14, th - 26),
        6,
        CHOCO_BASE,
        "Root",
        rot=torso_rot,
    )
    # Cocoa crumb specks on front chest panel
    for lx, lz, cr in [(-58, 48, 5.2), (32, 60, 4.6), (62, 10, 5.0), (-28, -40, 4.8), (36, -54, 5.0)]:
        g.egg(torso_center + torso_rot @ V((lx, -tl * 0.5 - 9, lz)), cr, CHOCO_DARK, "Root", 5, 3)

    # 2x3 raised beveled milk-chocolate pillow tablets on both flanks (±X)
    for sx, _ in SIDES:
        for col in range(3):
            for row in range(2):
                ly = -104 + col * 104
                lz = -43 + row * 86
                sq_pos = torso_center + torso_rot @ V((sx * (tw * 0.5 - 1), ly, lz))
                add_chocolate_tablet(
                    g, sq_pos, torso_rot, 94, 76, depth=17, normal_axis="x", normal_sign=sx
                )

    # 2x3 raised beveled milk-chocolate tablets on top (+Z)
    for col in range(3):
        for row in range(2):
            ly = -104 + col * 104
            lx = -48 + row * 96
            sq_pos = torso_center + torso_rot @ V((lx, ly, th * 0.5 - 1))
            add_chocolate_tablet(
                g, sq_pos, torso_rot, 90, 94, depth=14, normal_axis="z", normal_sign=1
            )

    # Scalloped golden digestive biscuit corner patches hugging all 4 corners on both flanks
    for sx, _ in SIDES:
        for ly, lz, rx, rz, roll in [
            (-140, 66, 48, 44, 28),   # front-top corner
            (-126, -58, 46, 46, -18), # front-bottom corner (around front hip)
            (142, 62, 48, 44, -26),   # rear-top corner
            (140, -56, 42, 42, 18),   # rear-bottom corner (around rear hip)
        ]:
            bp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 9), ly, lz))
            add_scalloped_biscuit_patch(
                g, bp, torso_rot @ rotation(x=roll * sx), rx, rz, thick=14, lobes=9, out_sign=sx, n=12
            )

    return torso_center, torso_rot, tw, tl, th


def build_neck_and_head(g, torso_center, torso_rot, tl, th):
    """Prominent twisted pink/white marshmallow neck + open-hole pink donut head with flanking mane."""
    # Derive neck base cleanly on the TOP-front edge of the chocolate bar so ZERO clips the front chest panel!
    neck_base = torso_center + torso_rot @ V((0, -tl * 0.5 + 48, th * 0.5 + 4))
    head_c = V((0, -218, 722))
    # Right-hand rule around +X: rotation(x=+78) maps local +Z to (0, -sin(78), cos(78)) = forward & slightly UP!
    head_rot = rotation(x=78)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    major_r = 104.0
    minor_r = 46.0

    # Neck rises diagonally forward-and-up right into the lower donut dough rim (hole stays 100% OPEN!)
    neck_top = hp(0, -110, -14)
    neck_path = [
        neck_base + V((0, 6, -12)),
        neck_base + V((0, -48, 56)),
        V((0, -186, 514)),
        neck_top + V((0, 8, -4)),
    ]
    add_plush_twisted_rope(
        g,
        neck_path,
        [48, 46, 44, 42],
        (MARSH_WHITE, MARSH_PINK),
        turns=2.45,
        steps=4,
        n=9,
        shade_col=MARSH_SHADE,
    )

    # Open-hole pink-frosted glazed donut ring (hole radius = 104 - 46 = 58 mm, diameter 116 mm!)
    add_donut_ring(
        g,
        head_c,
        major_r,
        minor_r,
        dough_col=DOUGH,
        dough_dk=DOUGH_DK,
        icing_col=ICING_PINK,
        icing_hi=ICING_PINK_HI,
        rot_mat=head_rot,
        n=30,
        m=14,
        drip_freq=8,
        drip_amp=0.19,
    )

    # Brighter, chunkier colorful pill sprinkles flush on the pink frosted front face
    sprinkle_specs = [
        (92, -4, 18, 0),
        (110, 18, -32, 2),
        (74, 16, 44, 3),
        (124, -4, 62, 1),
        (56, -6, -48, 4),
        (158, 12, 22, 5),
        (178, -6, -35, 3),
        (196, 14, 52, 2),
        (214, -8, -18, 0),
        (22, 14, -28, 0),
        (2, -8, 42, 4),
        (-16, 14, -55, 1),
        (-34, -8, 26, 2),
        (82, -22, -15, 5),
        (102, 24, 70, 3),
        (140, 20, -12, 1),
        (38, 20, 14, 5),
        (168, -20, 64, 0),
        (-8, -20, -44, 3),
    ]
    for ang_deg, r_off, tw_deg, ci in sprinkle_specs:
        a = pi * ang_deg / 180.0
        rr = major_r + r_off
        cos_b = max(-0.85, min(0.85, r_off / minor_r))
        sin_b = (max(0.0, 1.0 - cos_b * cos_b)) ** 0.5
        lz = minor_r * sin_b * 1.045 + 1.8
        p_local = V((rr * cos(a), rr * sin(a), lz))
        t_ang = pi * tw_deg / 180.0
        dir_local = V((cos(t_ang) * 20.0, sin(t_ang) * 20.0, 0.0))
        add_sprinkle_pill(
            g,
            hp(p_local.x, p_local.y, p_local.z),
            head_rot @ dir_local,
            SPRINKLES[ci % len(SPRINKLES)],
            r=5.4,
            n=5,
        )

    # Two HUGE mismatched bulging googly eyes flanking the upper donut hole!
    # Character's right (-X, viewer's left): slightly smaller, sky-blue iris
    add_eye_compact(
        g,
        hp(-74, 54, 48),
        37,
        "44a8f2",
        "2464a4",
        head_rot @ V((-0.24, 0.14, 0.96)),
        side_sign=-1,
        iris_scale=0.38,
        dark_pupil=0.14,
    )
    # Character's left (+X, viewer's right): noticeably BIGGER, sunny-yellow iris
    add_eye_compact(
        g,
        hp(76, 44, 52),
        45,
        "ffd138",
        "c78614",
        head_rot @ V((0.18, 0.10, 0.98)),
        side_sign=1,
        iris_scale=0.36,
        dark_pupil=0.12,
    )

    # Goofy smiling rosy pink snout anchored cleanly into lower donut rim (hole above y=-58 stays 100% OPEN!)
    snout_c = hp(0, -104, 48)
    g.egg(
        snout_c,
        (78, 46, 56),
        lambda q: tint(SNOUT_PINK, SNOUT_HI, smooth(q.y * 0.6 + q.z * 0.5 + 0.15)),
        "Root",
        18,
        11,
        rot=head_rot,
    )
    # Two cute angled nostrils on upper front of snout
    for sx, _ in SIDES:
        g.egg(
            hp(sx * 26, -86, 94),
            (11.5, 8.8, 6.8),
            NOSTRIL_RIM,
            "Root",
            9,
            5,
            rot=head_rot @ rotation(z=sx * 18),
        )
        g.egg(
            hp(sx * 27, -87, 98),
            (6.8, 5.2, 4.8),
            NOSTRIL_IN,
            "Root",
            7,
            4,
            rot=head_rot @ rotation(z=sx * 18),
        )

    # Open goofy U-shaped smiling mouth cavity tucked smoothly inside snout face
    g.egg(hp(0, -144, 50), (48, 30, 32), MOUTH_DARK, "Root", 14, 8, rot=head_rot)
    # Rosy lower tongue inside mouth
    g.egg(
        hp(0, -158, 58),
        (34, 14, 20),
        lambda q: tint(TONGUE, TONGUE_HI, smooth(q.y * 0.6 + 0.3)),
        "Root",
        10,
        6,
        rot=head_rot,
    )
    # Smoothly blended upturned pink cheek lips hugging the muzzle (no harsh side bulge!)
    for sx, _ in SIDES:
        lip_pts = [
            hp(sx * 4, -172, 62),
            hp(sx * 34, -165, 60),
            hp(sx * 54, -142, 56),
            hp(sx * 58, -114, 52),
        ]
        g.tube(lip_pts, [12, 11.5, 11, 10], SNOUT_LIP, "Root", n=7, steps=2)
    # Rounded lower chin pad completing the happy jaw
    g.egg(hp(0, -170, 46), (48, 22, 32), SNOUT_PINK, "Root", 12, 7, rot=head_rot)

    # TWO BIG iconic white buck teeth hanging prominently from upper gum!
    for sx, _ in SIDES:
        g.box(
            hp(sx * 13.5, -130, 81),
            (23, 28, 14),
            5.0,
            WHITE,
            "Root",
            rot=head_rot @ rotation(x=6),
        )

    # Twin chunky red-and-white helical candy-cane horns emerging from upper outer rim of donut!
    for sx, _ in SIDES:
        horn_base = hp(sx * 88, 118, -2)
        out_dir = head_rot @ V((sx * 0.78, 0.56, -0.06))
        up_dir = head_rot @ V((sx * 0.32, 0.94, 0.08))
        add_candy_cane_horn(g, horn_base, out_dir, up_dir, length=98.0, hook_r=30.0, r=13.0)

    # Lush sculpted wavy pink cotton-candy mane:
    # CRITICAL: keep the central hole corridor (|x| < 68, y in [-64, +64]) 100% OPEN so the
    # donut hole is completely see-through from front and 3/4 views!
    # 1) Jaunty cotton-candy forelock tuft crowning top center between the horns
    forelock_locks = [
        ([(0, 134, 18), (-12, 178, 24), (-28, 212, -2), (-20, 216, -34)], [40, 44, 32, 12], MANE_LIGHT),
        ([(18, 132, 10), (36, 170, 10), (28, 198, -20), (10, 192, -44)], [34, 36, 26, 10], MANE_PINK),
        ([(-22, 132, 6), (-44, 166, 8), (-38, 192, -22), (-18, 182, -46)], [32, 34, 24, 10], MANE_PINK),
    ]
    for pts_l, rads_l, col_l in forelock_locks:
        g.tube(
            [hp(*p) for p in pts_l],
            rads_l,
            lambda t, a, c=col_l: tint(c, MANE_SHADE, 0.22 * max(0.0, -sin(a))),
            "Root",
            n=9,
            steps=3,
        )

    # 2) Upper crest billowing curls sweeping cleanly BACKWARD off the top of the donut (above hole!)
    crest_curls = [
        ([(0, 148, -24), (0, 164, -76), (0, 132, -132), (0, 88, -154)], [42, 46, 38, 16], MANE_LIGHT),
        ([(-38, 138, -28), (-56, 144, -84), (-64, 108, -138)], [36, 40, 18], MANE_PINK),
        ([(38, 138, -28), (56, 144, -84), (64, 108, -138)], [36, 40, 18], MANE_PINK),
    ]
    for pts_l, rads_l, col_l in crest_curls:
        g.tube(
            [hp(*p) for p in pts_l],
            rads_l,
            lambda t, a, c=col_l: tint(c, MANE_SHADE, 0.20 * max(0.0, -sin(a))),
            "Root",
            n=9,
            steps=3,
        )

    # 3) Sweeping wavy side curtains flanking OUTSIDE the hole (|x| >= 84) and swept cleanly
    #    BEHIND the marshmallow neck (negative local Z = world +Y) so the twisted neck stays clearly visible!
    for sx, _ in SIDES:
        side_strands = [
            # Outer plush billowing wave hugging the donut rear rim & sweeping BACK behind neck
            (
                [(sx * 76, 120, -44), (sx * 110, 74, -84), (sx * 112, 8, -120), (sx * 92, -62, -152), (sx * 72, -116, -196)],
                [36, 42, 42, 34, 13],
                MANE_PINK,
            ),
            # Inner swept rear curl flowing higher & back behind the outer rim (never entering hole!)
            (
                [(sx * 68, 94, -76), (sx * 88, 36, -122), (sx * 88, -32, -156), (sx * 70, -90, -188)],
                [30, 35, 34, 13],
                MANE_LIGHT,
            ),
            # Cute outward-flipping rear curl tip near top shoulder
            (
                [(sx * 94, -44, -128), (sx * 124, -86, -162), (sx * 142, -116, -192)],
                [24, 22, 10],
                MANE_PINK,
            ),
        ]
        for pts_l, rads_l, col_l in side_strands:
            g.tube(
                [hp(*p) for p in pts_l],
                rads_l,
                lambda t, a, c=col_l: tint(c, MANE_SHADE, 0.22 * max(0.0, -sin(a))),
                "Root",
                n=8,
                steps=3,
            )

    return head_c, head_rot


def add_feathered_waffle_wing(g, stick_base, stick_end, wing_origin, sx):
    """Larger, prouder notched golden waffle wing fanned broadside so it reads clearly in ALL 5 views!"""
    base, tip = V(stick_base), V(stick_end)
    # Visible white lollipop stick anchored inside chocolate bar & stopping cleanly on lower waffle face!
    g.tube([base, tip], [11.0, 10.2], WHITE, "Root", n=8, steps=1)

    # Rotate broad waffle face strongly outward & gently backward so it reads HUGE in Front, 3/4, Side & Rear!
    wing_rot = rotation(z=sx * 42) @ rotation(x=-8) @ rotation(y=sx * -34)
    wing_origin = V(wing_origin)

    # Bold full feathered waffle fan matching sillypegasus_x.webp!
    sections = [
        (-16, -34, 42, 10.0),
        (28, -68, 56, 11.0),
        (82, -104, 70, 11.0),   # bottom feather lobe 1
        (110, -64, 76, 10.2),   # crisp notch 1
        (152, -88, 82, 10.0),   # feather lobe 2
        (180, -44, 88, 9.2),    # crisp notch 2
        (224, -56, 94, 8.6),    # feather lobe 3
        (252, -12, 98, 8.0),    # crisp notch 3
        (304, 38, 94, 6.8),     # tall graceful pointed wingtip!
    ]

    rows = []
    for lx, zb, zt, ht in sections:
        wx = sx * lx
        zm = 0.5 * (zb + zt)
        row = []
        pts_sec = [
            (wx, -ht * 0.65, zt),
            (wx, -ht, zm),
            (wx, -ht * 0.65, zb),
            (wx, ht * 0.65, zb),
            (wx, ht, zm),
            (wx, ht * 0.65, zt),
        ]
        for px, py, pz in pts_sec:
            p_world = wing_origin + wing_rot @ V((px, py, pz))
            col = WAFFLE_GOLD if abs(py) >= ht * 0.9 else WAFFLE_RIM
            uv = pastry(px, pz, 28, holes=False)
            row.append(g.point(p_world, col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    # Thick glossy white vanilla icing glaze along top leading edge
    icing_pts = [
        wing_origin + wing_rot @ V((sx * -10, 0, 44)),
        wing_origin + wing_rot @ V((sx * 68, 0, 68)),
        wing_origin + wing_rot @ V((sx * 150, 0, 84)),
        wing_origin + wing_rot @ V((sx * 228, 0, 96)),
        wing_origin + wing_rot @ V((sx * 298, 0, 88)),
    ]
    g.tube(icing_pts, [(18, 19), (21, 21), (20, 20), (19, 19), (13, 14)], CREAM_FILL, "Root", n=7, steps=1)

    # Soft scalloped icing drips along BOTH faces of the wing
    for lx, lz in [(22, 42), (82, 54), (144, 66), (208, 76), (264, 76)]:
        for fy in (-1, 1):
            g.egg(
                wing_origin + wing_rot @ V((sx * lx, fy * 14.5, lz)),
                (16, 9.0, 18),
                CREAM_FILL,
                "Root",
                6,
                4,
                rot=wing_rot,
            )

    # Brighter colorful pill sprinkles on the white icing glaze (both faces)
    for k, (lx, lz) in enumerate([(18, 60), (70, 74), (126, 86), (182, 94), (234, 98), (274, 88)]):
        for fy in (-1, 1):
            sp = wing_origin + wing_rot @ V((sx * lx, fy * 16.0, lz))
            dv = wing_rot @ V((sx * 17, 0, 4 if k % 2 == 0 else -4))
            add_sprinkle_pill(g, sp, dv, SPRINKLES[(k + (0 if sx < 0 else 2)) % len(SPRINKLES)], r=4.6, n=4)

    # Small cream dot anchoring the lollipop stick visibly onto the lower-middle golden waffle face
    g.egg(tip, 12.0, CREAM_FILL, "Root", 7, 4)


def build_wings(g, torso_center, torso_rot, tw, th):
    for sx, _ in SIDES:
        base = torso_center + torso_rot @ V((sx * (tw * 0.5 - 16), 24, th * 0.5 - 10))
        # Shorten stick so tip ends cleanly on the lower golden waffle grid, NEVER poking into white icing!
        wing_origin = base + V((sx * 64, 58, 120))
        stick_end = base + V((sx * 82, 72, 148))
        add_feathered_waffle_wing(g, base, stick_end, wing_origin, sx)


def build_tail(g, torso_center, torso_rot, tl):
    """Lush fanned rainbow sour-belt tail (3 waving ribbons + arching & curly red licorice strands)."""
    root = torso_center + torso_rot @ V((0, tl * 0.5 - 10, 28))

    # 1) Main center-high wide fluttering RAINBOW sour-belt ribbon (arcs cleanly back off rear edge!)
    add_rainbow_ribbon(
        g,
        [
            root + V((0, 6, 18)),
            V((8, 316, 434)),
            V((-6, 416, 414)),
            V((16, 502, 352)),
            V((4, 574, 344)),
        ],
        [48, 56, 58, 50, 34],
        thick=8.0,
        steps=3,
        roll_amp=0.22,
    )

    # 2) Secondary fluttering rainbow ribbon fanning outward-right (-X)
    add_rainbow_ribbon(
        g,
        [
            root + V((-28, 4, 2)),
            V((-62, 308, 366)),
            V((-92, 396, 314)),
            V((-70, 472, 250)),
            V((-46, 532, 238)),
        ],
        [40, 46, 46, 38, 26],
        thick=7.2,
        steps=3,
        roll_amp=-0.28,
    )

    # 3) Shorter joyful rainbow ribbon fanning outward-left (+X) for balanced rear silhouette
    add_rainbow_ribbon(
        g,
        [
            root + V((28, 4, 4)),
            V((64, 306, 354)),
            V((94, 388, 308)),
            V((82, 456, 258)),
        ],
        [36, 42, 40, 28],
        thick=6.8,
        steps=3,
        roll_amp=0.28,
    )

    # 4) Top arching thin bright-red licorice strand
    g.tube(
        [
            root + V((14, 0, 28)),
            V((32, 296, 476)),
            V((54, 398, 504)),
            V((44, 490, 474)),
            V((58, 544, 442)),
        ],
        [9.8, 9.2, 8.5, 7.4, 5.0],
        lambda t, a: tint(LICORICE_RED, LICORICE_RED_HI, smooth(sin(a) * 0.5 + 0.5)),
        "Root",
        n=6,
        steps=3,
    )

    # 5) Lower curly bright-red licorice whip ending in a playful spiral loop!
    g.tube(
        [
            root + V((16, -4, -22)),
            V((40, 288, 304)),
            V((18, 352, 214)),
            V((40, 388, 176)),
            V((68, 358, 170)),
            V((62, 334, 204)),
            V((34, 344, 212)),
        ],
        [9.5, 8.8, 8.0, 7.4, 6.6, 5.6, 4.2],
        lambda t, a: tint(LICORICE_RED, LICORICE_RED_HI, smooth(sin(a) * 0.5 + 0.5)),
        "Root",
        n=6,
        steps=3,
    )


def build_legs(g, torso_center, torso_rot, tw, tl):
    """4 sturdier trotting diagonal-striped wafer-roll legs + fluted Oreo cuffs + glossy gumdrop hooves.
    Pose:
      - Front-right (-X, pink): lifted joyfully forward & kicked out off ground (~95 mm)
      - Front-left (+X, yellow): grounded flat at Z=0
      - Back-right (-X, purple): grounded flat at Z=0
      - Back-left (+X, orange): kicked playfully backward & lifted (~86 mm)
    """
    hoof_h = 64.0

    leg_configs = [
        # 0: Front-Right (-X): strawberry pink, LIFTED playfully forward!
        (
            V((-tw * 0.5 + 16, -tl * 0.5 + 48, -56)),
            V((-136, -228, 248)),
            V((-122, -270, 146)),
            V((-116, -284, 108)),
            rotation(x=-32, y=-8),
            0,
        ),
        # 1: Front-Left (+X): sunny yellow, GROUNDED flat at Z=0
        (
            V((tw * 0.5 - 16, -tl * 0.5 + 48, -56)),
            V((128, -162, 184)),
            V((124, -142, 56)),
            V((124, -142, 0.0)),
            rotation(),
            1,
        ),
        # 2: Back-Right (-X): grape purple, GROUNDED flat at Z=0
        (
            V((-tw * 0.5 + 16, tl * 0.5 - 50, -56)),
            V((-124, 136, 168)),
            V((-118, 178, 56)),
            V((-118, 178, 0.0)),
            rotation(),
            2,
        ),
        # 3: Back-Left (+X): tangerine orange, KICKED BACK & LIFTED!
        (
            V((tw * 0.5 - 16, tl * 0.5 - 50, -56)),
            V((128, 204, 176)),
            V((138, 304, 120)),
            V((142, 336, 86)),
            rotation(x=54, y=6),
            3,
        ),
    ]

    for hip_l, knee, ankle, hoof_p, hoof_r, ci in leg_configs:
        hip = torso_center + torso_rot @ hip_l
        g.wafer_stick([hip, knee], [27, 25], stripe_period=20, n=10, steps=1)
        g.wafer_stick([knee, ankle], [24, 22], stripe_period=18, n=10, steps=1)
        g.egg(knee, 24, "e8b070", "Root", 8, 5)

        # Orient Oreo cuff cleanly along knee bisector so cookies never clip flat
        d1 = (knee - hip).normalized()
        d2 = (ankle - knee).normalized()
        cuff_dir = (d1 * 0.4 + d2 * 0.6).normalized()
        cuff_rot, _, _, _ = basis_from_forward(cuff_dir)
        add_oreo(g, knee, 44, thickness=27, rot=cuff_rot, n=14)

        cb, ch = JELLY_SPECS[ci]
        add_gumdrop_hoof(g, hoof_p, hoof_r, top_r=25, bot_r=44, height=hoof_h, col_base=cb, col_hi=ch, n=12)


def build():
    g = CandyShowcase("sillypegasus", triangle_budget=18000)

    def mark(label, prev):
        cur = g.raw_triangles()
        print(f"  [tris] {label:16s}: +{cur - prev:5d} (total {cur:5d})")
        return cur

    t0 = 0
    torso_center, torso_rot, tw, tl, th = build_torso(g)
    t0 = mark("torso", t0)
    build_neck_and_head(g, torso_center, torso_rot, tl, th)
    t0 = mark("neck_and_head", t0)
    build_wings(g, torso_center, torso_rot, tw, th)
    t0 = mark("wings", t0)
    build_tail(g, torso_center, torso_rot, tl)
    t0 = mark("tail", t0)
    build_legs(g, torso_center, torso_rot, tw, tl)
    t0 = mark("legs", t0)

    g.export_showcase(target_height=940, ground=True)


if __name__ == "__main__":
    build()
