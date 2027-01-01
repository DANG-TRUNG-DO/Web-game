"""Thủy Quái Ngố (sillyhydra) — Showcase Static 3D Model v2 (3★ Sử Thi, L_size).

Zero-decimation showcase build (raw_tris <= 18,000) refining every detail from v1 inspection:
1. Tighter, livelier 3-head cluster matching sillyhydra_x.webp: shorter curvier center peppermint
   neck, curvier S-arched pastel yellow-head neck, smoother pink-donut neck entering lower-rear
   dough rim so the open donut hole stays unobstructed from all 5 angles.
2. Zero decimation: prints per-part triangle counts and optimizes hidden/tiny geometry segments
   (sprinkles, rope cross-sections, eye discs, sandwich scallops, torso core) while keeping
   hero silhouettes razor-sharp.
3. Playfully lifted front-right (-X) pink gumdrop hoof clearly ~95 mm above ground while the
   other 3 hooves (yellow, purple, orange) stand firmly flat on Z=0.
4. Seamless plump back dome on the yellow frosted donut head (removed redundant inner ring seam);
   pulled yellow mouth/teeth/tongue cleanly into frosting face; warmer milk-chocolate sandwich
   slabs with wider, smoother flopping pink tongue.
5. Larger, prouder feathered golden waffle wings fanning upward & outward behind the necks on
   sturdier lollipop sticks.
6. Wider fanned multi-strand candy tail so rainbow sour belt, marshmallow twist, dark licorice
   rope, mini pastel twist, and curly red licorice whip all read cleanly from every angle.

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
    add_sharp_tooth,
    add_sprinkle_pill,
    basis_from_forward,
)

# Palette closely matched to sillyhydra_x.webp
DOUGH_TOP = "f0ba70"
DOUGH = "d9954b"
DOUGH_DK = "aa632e"

ICING_PINK = "f782ab"
ICING_PINK_HI = "ffbfd6"

ICING_YELLOW = "ffd854"
ICING_YELLOW_HI = "fff0a6"

CREAM_FILL = "fff6e2"
CREAM_SHADE = "e6d4b8"
PEPPERMINT_TOP = "fffaf4"
PEPPERMINT_SHADE = "f0ccd0"

SANDWICH_CHOC = "7a452d"
SANDWICH_CHOC_LT = "96583b"

WAFFLE_GOLD = "efb862"
WAFFLE_RIM = "b87634"

SNOUT_PINK = "f89cbb"
NOSTRIL_RIM = "8e324d"
NOSTRIL_IN = "3b1220"

MOUTH_DARK = "3c1220"
MOUTH_MID = "682136"
TONGUE = "f2688f"
TONGUE_LT = "ff9ab8"
TONGUE_GROOVE = "bd325b"

MARSH_PINK = "ffb4cb"
MARSH_BLUE = "a4e2f7"
MARSH_CREAM = "fff7e4"
LICORICE_DARK = "4a2a24"
LICORICE_DK_HI = "6c4338"
LICORICE_RED = "e84658"
LICORICE_RED_HI = "ff7e8b"

JELLY_SPECS = [
    ("ef6588", "ffa6c0"),  # front-right (-X): strawberry pink (lifted)
    ("f8cf46", "fff09e"),  # front-left (+X): sunny yellow
    ("a964b8", "e0a8eb"),  # back-right (-X): grape purple
    ("f68c3d", "ffc694"),  # back-left (+X): tangerine orange
]

RAINBOW_STOPS = [
    "f45b69",  # red-pink
    "ff9f43",  # orange
    "ffd93d",  # yellow
    "6bcb77",  # green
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
    """Wrapper around CandyShowcase add_goofy_eye with lean crisp segment counts."""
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
        sclera_n=16,
        sclera_m=10,
    )


def helical_stripe_tube(
    g,
    path,
    r,
    n=10,
    steps=2,
    period=54.0,
    twist_turns=1.0,
    col_fn=None,
    normal=None,
    cap_start=True,
    cap_end=True,
    u_offset=0.0,
):
    """Sweep a closed oval with SEAM-FREE helical red/white peppermint stripes (UV v=0.91)."""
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
            col = (
                col_fn(t, a)
                if col_fn is not None
                else tint(PEPPERMINT_SHADE, PEPPERMINT_TOP, smooth(sa * 0.5 + 0.55))
            )
            u = (length / period + twist_turns * frac + u_offset) / 8.0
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


def add_plush_twisted_rope(g, path, r_path, colors, turns=3.0, steps=2, n=5, shade_col="c48e9a"):
    """Smooth multi-strand marshmallow rope with cross-sections aligned to EACH strand's tangent."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = spline([V((r, 0, 0)) for r in r_path], steps) if steps > 1 else [V((r, 0, 0)) for r in r_path]
    k = len(colors)
    m = len(pts)
    strand_off_ratio = 0.44 if k == 2 else 0.48
    strand_rad_ratio = 0.61 if k == 2 else 0.53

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
                col = tint(base_col, shade_col, 0.15 * max(0.0, -sa))
                row.append(g.point(pos, col, "Root"))
            rows.append(row)
        g.loft(rows)


def add_candy_cane_world(g, base, out_dir, up_dir, length=78.0, hook_r=22.0, r=9.8):
    """Build a red/white striped candy-cane antenna directly from explicit base, outward, and up vectors."""
    base = V(base)
    out_v = V(out_dir).normalized()
    up_v = V(up_dir).normalized()
    out_v = (out_v - up_v * out_v.dot(up_v)).normalized()
    pts = [
        base - up_v * 14.0,
        base + up_v * (length * 0.44) + out_v * (hook_r * 0.18),
        base + up_v * (length * 0.80) + out_v * (hook_r * 0.56),
        base + up_v * (length * 0.94) + out_v * (hook_r * 1.12),
        base + up_v * (length * 0.78) + out_v * (hook_r * 1.66),
        base + up_v * (length * 0.52) + out_v * (hook_r * 1.72),
    ]
    rads = [r, r, r * 0.97, r * 0.94, r * 0.88, r * 0.72]
    helical_stripe_tube(g, pts, rads, n=6, steps=2, period=26.0, twist_turns=1.0)
    g.egg(pts[-1], r * 0.70, "e03e4f", "Root", 6, 3)


def add_gumdrop_hoof(g, center, rot_mat, top_r, bot_r, height, col_base, col_hi, n=10):
    """Glossy flared bell-shaped gumdrop hoof with flat bottom (bottom sits at local z=0)."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    profile = [
        (bot_r * 0.86, 0.0, col_base),
        (bot_r * 1.00, height * 0.12, col_base),
        (bot_r * 1.02, height * 0.30, tint(col_base, col_hi, 0.22)),
        (bot_r * 0.86, height * 0.60, tint(col_base, col_hi, 0.44)),
        (top_r * 1.06, height * 0.88, tint(col_base, col_hi, 0.60)),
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
    # Glossy jelly highlight pill on front-outer flank
    g.egg(
        center + rm @ V((bot_r * 0.30, -bot_r * 0.56, height * 0.56)),
        (7.5, 4.8, 10.0),
        "ffffff",
        "Root",
        5,
        3,
        rot=rm,
    )


def add_rainbow_ribbon(g, path, widths, thick=7.5, steps=3):
    """Flat wide fluttering rainbow sour-belt ribbon painted directly in crisp vertex colors."""
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    wds = spline([V((w, 0, 0)) for w in widths], steps) if steps > 1 else [V((w, 0, 0)) for w in widths]
    k_stripes = len(RAINBOW_STOPS)
    m = len(pts)

    rows = []
    for i in range(m):
        tang = (pts[min(m - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        t = i / max(1, m - 1)
        up_ref = V((0.08 * sin(t * 3.6), 0.0, 1.0)).normalized()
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
    # Right-hand rule around +X: rotation(x=-10) tilts front (-Y) gently UP!
    torso_center = V((0, 42, 316))
    torso_rot = rotation(x=-10)
    tw, tl, th = 236, 366, 206

    # Single crisp recessed dark-cocoa core slab + slightly proud matte front chest panel
    g.box(torso_center, (tw, tl, th), 14, CHOCO_TRENCH, "Root", rot=torso_rot)
    g.box(
        torso_center + torso_rot @ V((0, -tl * 0.5 - 2, 2)),
        (tw - 22, 14, th - 26),
        6,
        CHOCO_BASE,
        "Root",
        rot=torso_rot,
    )
    # Little embedded chocolate crumbs on front panel
    for lx, lz, cr in [(-64, 48, 5.2), (34, 62, 4.6), (66, 12, 5.0), (-28, -42, 4.8), (40, -56, 5.0)]:
        g.egg(torso_center + torso_rot @ V((lx, -tl * 0.5 - 9, lz)), cr, CHOCO_DARK, "Root", 5, 3)

    # 2x3 raised beveled milk-chocolate tablets on both sides (±X)
    for sx, _ in SIDES:
        for col in range(3):
            for row in range(2):
                ly = -108 + col * 108
                lz = -44 + row * 88
                sq_pos = torso_center + torso_rot @ V((sx * (tw * 0.5 - 1), ly, lz))
                add_chocolate_tablet(
                    g, sq_pos, torso_rot, 98, 78, depth=17, normal_axis="x", normal_sign=sx
                )

    # 2x3 raised beveled milk-chocolate tablets on top (+Z)
    for col in range(3):
        for row in range(2):
            ly = -108 + col * 108
            lx = -50 + row * 100
            sq_pos = torso_center + torso_rot @ V((lx, ly, th * 0.5 - 1))
            add_chocolate_tablet(
                g, sq_pos, torso_rot, 92, 98, depth=14, normal_axis="z", normal_sign=1
            )

    # Scalloped golden digestive biscuit corner patches (front-top, front-bottom, rear-top, rear-bottom)
    for sx, _ in SIDES:
        for ly, lz, rx, rz, roll in [
            (-146, 68, 45, 42, 24),
            (-132, -62, 42, 42, -16),
            (148, 64, 44, 42, -22),
            (146, -58, 38, 38, 18),
        ]:
            bp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 9), ly, lz))
            add_scalloped_biscuit_patch(
                g, bp, torso_rot @ rotation(x=roll * sx), rx, rz, thick=14, lobes=9, out_sign=sx, n=12
            )

    return torso_center, torso_rot, tw, tl, th


def build_center_head(g, torso_center, torso_rot, tl):
    """Center (tallest): curvier red/white peppermint neck + warm square ice-cream sandwich head."""
    head_c = V((0, -148, 816))
    head_rot = rotation(x=-5, y=-4, z=2)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    # Graceful S-curving peppermint candy-cane neck (shorter & livelier than v1!)
    neck_start = torso_center + torso_rot @ V((0, -tl * 0.5 + 24, 42))
    neck_pts = [
        neck_start,
        V((0, -182, 466)),
        V((0, -214, 566)),
        V((0, -172, 676)),
        hp(0, 0, -76),
    ]
    helical_stripe_tube(g, neck_pts, [42, 37, 34, 33, 35], n=10, steps=3, period=52.0, twist_turns=1.0)

    # Ice-cream sandwich proportions
    sw, sd, sh = 216, 94, 188
    slab_d = 26

    # Thick creamy vanilla ice-cream center filling
    g.box(hp(0, 0, 0), (sw - 14, sd - 20, sh - 14), 12, CREAM_FILL, "Root", rot=head_rot)

    # Front (-Y) and Back (+Y) warm milk-chocolate wafer biscuit slabs with pinhole pastry UV
    for fy in (-1, 1):
        yc = fy * (sd * 0.5 - slab_d * 0.5)
        g.box(
            hp(0, yc, 0),
            (sw, slab_d, sh),
            8,
            SANDWICH_CHOC,
            "Root",
            rot=head_rot,
            uv=lambda q: pastry(q.x, q.z, 26, holes=True),
        )
        # Subtle raised biscuit inner face relief on front only (saves tris on flat back)
        if fy == -1:
            g.box(
                hp(0, -sd * 0.5 + 2, 0),
                (sw - 34, 8, sh - 32),
                5,
                SANDWICH_CHOC_LT,
                "Root",
                rot=head_rot,
                uv=lambda q: pastry(q.x, q.z, 26, holes=True),
            )
        # Scalloped wavy cookie edge bumps all along top, bottom, left, right edges
        for i in range(6):
            tx = -sw * 0.42 + i * (sw * 0.84 / 5.0)
            for sz in (-1, 1):
                g.egg(
                    hp(tx, yc, sz * (sh * 0.5 - 3)),
                    (19, slab_d * 0.52, 13),
                    SANDWICH_CHOC,
                    "Root",
                    5,
                    3,
                    rot=head_rot,
                )
        for j in range(4):
            tz = -sh * 0.36 + j * (sh * 0.72 / 3.0)
            for sx in (-1, 1):
                g.egg(
                    hp(sx * (sw * 0.5 - 3), yc, tz),
                    (13, slab_d * 0.52, 20),
                    SANDWICH_CHOC,
                    "Root",
                    5,
                    3,
                    rot=head_rot,
                )

    front_y = -sd * 0.5 - 4

    # Derpy bulging googly eyes (slightly pulled inward so they don't overhang too far in side view!)
    add_eye_compact(
        g,
        hp(-62, front_y - 10, 32),
        34,
        "402620",
        "261512",
        head_rot @ V((0.18, -0.96, 0.14)),
        -1,
        iris_scale=0.22,
        dark_pupil=0.14,
    )
    add_eye_compact(
        g,
        hp(60, front_y - 13, 38),
        42,
        "402620",
        "261512",
        head_rot @ V((-0.20, -0.96, 0.16)),
        1,
        iris_scale=0.19,
        dark_pupil=0.12,
    )

    # Cute tiny pink piglet nose between the eyes
    g.egg(hp(0, front_y - 10, 2), (20, 12, 13), SNOUT_PINK, "Root", 8, 5, rot=head_rot)
    for sx in (-1, 1):
        g.egg(hp(sx * 7, front_y - 20, 1), (4.5, 4, 4.5), NOSTRIL_IN, "Root", 5, 3, rot=head_rot)

    # Wide goofy open dark mouth
    g.egg(hp(0, front_y - 2, -44), (72, 16, 36), MOUTH_DARK, "Root", 12, 6, rot=head_rot)
    g.egg(hp(0, front_y - 6, -54), (58, 12, 22), MOUTH_MID, "Root", 8, 5, rot=head_rot)

    # Upper goofy uneven blocky white teeth (gap-toothed grin!)
    for tx, tw_t, th_t, tz_off in [
        (-46, 13, 14, -18),
        (-13, 17, 17, -17),
        (18, 17, 16, -18),
        (48, 12, 13, -19),
    ]:
        g.box(hp(tx, front_y - 14, tz_off), (tw_t, 9, th_t), 2.2, WHITE, "Root", rot=head_rot)

    # Wider, plump playful pink tongue flopping smoothly out to viewer's left (-X)
    tongue_path = [
        hp(-12, front_y - 4, -46),
        hp(-28, front_y - 24, -64),
        hp(-42, front_y - 36, -94),
        hp(-46, front_y - 32, -126),
        hp(-40, front_y - 24, -142),
    ]

    def tongue_col(_t, a):
        base = tint(TONGUE, TONGUE_LT, smooth(sin(a) * 0.5 + 0.45))
        groove = smooth(1.0 - abs(sin(a) - 0.90) / 0.20) if sin(a) > 0.72 else 0.0
        return tint(base, TONGUE_GROOVE, groove * 0.75)

    g.tube(
        tongue_path,
        [(23, 10), (28, 10), (29, 10), (24, 9), (12, 6)],
        tongue_col,
        "Root",
        n=8,
        steps=2,
        normal=head_rot @ V((-0.3, -0.94, 0.1)),
    )


def build_right_donut_head(g, torso_center, torso_rot, tl):
    """Right (-X, viewer's left): 2-strand pink-cream marshmallow neck + open-hole pink frosted donut head."""
    head_c = V((-236, -228, 636))
    head_rot = rotation(z=-18) @ rotation(x=86)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    major_r = 78
    minor_r = 44

    # 2-strand pink & cream twisted marshmallow neck entering the lower-right-rear rim (keeps hole open!)
    neck_start = torso_center + torso_rot @ V((-66, -tl * 0.5 + 28, 36))
    neck_end = hp(50, -48, -32)
    neck_pts = [
        neck_start,
        V((-130, -192, 404)),
        V((-182, -218, 480)),
        V((-200, -212, 560)),
        neck_end,
    ]
    add_plush_twisted_rope(g, neck_pts, [42, 39, 36, 33, 29], (MARSH_PINK, MARSH_CREAM), turns=2.6, steps=3, n=6)

    # Classic open-hole pink frosted donut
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
        n=20,
        m=10,
        drip_freq=7,
        drip_amp=0.18,
    )

    # Scalloped pink frosting drip lobes along upper/side outer rim
    for i in range(9):
        ang = -0.10 * pi + (1.20 * pi) * (i / 8.0)
        lx = cos(ang) * (major_r + minor_r * 0.88)
        ly = sin(ang) * (major_r + minor_r * 0.88)
        g.egg(hp(lx, ly, 4.0), (15, 15, 16), ICING_PINK, "Root", 7, 4, rot=head_rot)

    # Surface-normal sprinkles strictly flush on pink frosting
    def donut_sprinkle(theta_deg, phi_deg, yaw_deg, col):
        th = theta_deg * pi / 180.0
        ph = phi_deg * pi / 180.0
        ct, st = cos(th), sin(th)
        cp, sp = cos(ph), sin(ph)
        r_surf = minor_r * 1.045 + 1.5
        r_maj = major_r + r_surf * cp
        pos_l = V((r_maj * ct, r_maj * st, r_surf * sp))
        n_l = V((cp * ct, cp * st, sp)).normalized()
        t_theta = V((-st, ct, 0.0))
        t_phi = n_l.cross(t_theta).normalized()
        yw = yaw_deg * pi / 180.0
        dir_l = (t_theta * cos(yw) + t_phi * sin(yw)) * 15.0
        add_sprinkle_pill(g, head_c + head_rot @ pos_l, head_rot @ dir_l, col, r=4.2, n=4)

    sprinkles = [
        (100, 82, 20, 0),
        (78, 72, -32, 2),
        (124, 68, 40, 1),
        (56, 56, 15, 3),
        (146, 54, -22, 4),
        (36, 48, 52, 2),
        (166, 46, -45, 3),
        (88, 44, 68, 1),
        (114, 38, -14, 3),
        (184, 52, 20, 0),
        (-4, 54, -26, 4),
        (68, 92, -10, 5),
        (132, 86, 26, 2),
        (198, 68, 35, 1),
        (-22, 66, -30, 0),
        (48, 86, 12, 5),
    ]
    for td, pd, yd, ci in sprinkles:
        donut_sprinkle(td, pd, yd, SPRINKLES[ci % len(SPRINKLES)])

    # Two cute red-and-white striped candy-cane antennae curling outward from top rim
    up_w = (head_rot @ Y).normalized()
    right_w = (head_rot @ X).normalized()
    fwd_w = (head_rot @ Z).normalized()
    for sx in (-1, 1):
        base_a = hp(sx * 54, 96, -2)
        out_v = right_w * sx + fwd_w * 0.14
        add_candy_cane_world(g, base_a, out_v, up_w + right_w * (sx * 0.22), length=76.0, hook_r=22.0, r=9.8)

    # Goofy asymmetric bulging eyes framing the open donut hole (BLUE right/-X, YELLOW left/+X)
    add_eye_compact(
        g,
        hp(-68, 28, 40),
        29,
        "3ec7ff",
        "1d5a94",
        head_rot @ V((-0.18, 0.18, 0.96)),
        -1,
        iris_scale=0.38,
        dark_pupil=0.14,
    )
    add_eye_compact(
        g,
        hp(68, 30, 42),
        33,
        "ffcb1e",
        "c26214",
        head_rot @ V((0.18, 0.16, 0.96)),
        1,
        iris_scale=0.34,
        dark_pupil=0.0,
    )

    # Cute pink pig snout pulled cleanly into the lower rim of the donut (below the hole!)
    g.egg(hp(0, -78, 36), (42, 26, 24), SNOUT_PINK, "Root", 12, 7, rot=head_rot)
    for sx in (-1, 1):
        g.egg(hp(sx * 14, -72, 54), (7.0, 5.5, 5.5), NOSTRIL_RIM, "Root", 6, 3, rot=head_rot)
        g.egg(hp(sx * 14, -72, 57), (4.6, 3.8, 4.0), NOSTRIL_IN, "Root", 5, 3, rot=head_rot)

    # Happy open dark smile under snout + twin adorable square white buck teeth!
    g.egg(hp(0, -98, 24), (32, 16, 13), MOUTH_DARK, "Root", 10, 5, rot=head_rot)
    g.egg(hp(0, -104, 30), (20, 8, 8), TONGUE, "Root", 7, 4, rot=head_rot)
    for sx in (-1, 1):
        g.box(hp(sx * 8.5, -102, 37), (12.5, 13, 8.0), 2.0, WHITE, "Root", rot=head_rot)


def build_left_yellow_head(g, torso_center, torso_rot, tl):
    """Left (+X, viewer's right): curvier 3-strand pastel neck + seamless yellow frosted donut head."""
    head_c = V((234, -184, 718))
    head_rot = rotation(z=18) @ rotation(x=82)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    # Graceful S-curving 3-strand pink / sky-blue / cream twisted marshmallow neck
    neck_start = torso_center + torso_rot @ V((66, -tl * 0.5 + 28, 36))
    neck_end = hp(-34, -56, -24)
    neck_pts = [
        neck_start,
        V((118, -166, 434)),
        V((180, -188, 520)),
        V((206, -172, 620)),
        neck_end,
    ]
    add_plush_twisted_rope(
        g, neck_pts, [42, 39, 36, 33, 29], (MARSH_PINK, MARSH_BLUE, MARSH_CREAM), turns=2.6, steps=3, n=6
    )

    outer_r = 114
    thick_y = 92

    # Single seamless plump golden-baked donut cushion body (clean dome in back view — ZERO ring seam!)
    g.egg(
        head_c,
        (outer_r, outer_r, thick_y * 0.58),
        lambda q: tint(DOUGH_DK, DOUGH_TOP, smooth(q.y * 0.45 + 0.58)),
        "Root",
        20,
        10,
        rot=head_rot,
        shape=0.92,
    )

    # Sunny yellow frosting cap covering front (+Z local) & upper surface with scalloped wavy drips
    g.egg(
        hp(0, 4, 15),
        (outer_r * 0.99, outer_r * 0.96, thick_y * 0.51),
        lambda q: tint(ICING_YELLOW, ICING_YELLOW_HI, smooth(q.y * 0.55 + q.z * 0.45 + 0.25)),
        "Root",
        20,
        10,
        rot=head_rot,
        shape=0.94,
    )
    # Scalloped yellow icing drips around outer perimeter
    for i in range(12):
        ang = tau * i / 12.0
        lx = cos(ang) * (outer_r * 0.92)
        ly = sin(ang) * (outer_r * 0.90)
        g.egg(hp(lx, ly, 4.0 + 4.0 * sin(i * 1.9)), (20, 20, 18), ICING_YELLOW, "Root", 7, 4, rot=head_rot)

    # Colorful sprinkles along the upper yellow frosting crown
    for i in range(12):
        ang = -0.05 * pi + (1.10 * pi) * (i / 11.0)
        rad = outer_r * (0.76 if i % 2 == 0 else 0.62)
        pos_l = V((cos(ang) * rad, sin(ang) * rad, thick_y * 0.54))
        dir_l = V((-sin(ang + 0.35), cos(ang + 0.35), 0.0)) * 16.0
        add_sprinkle_pill(g, hp(*pos_l), head_rot @ dir_l, SPRINKLES[(i + 2) % len(SPRINKLES)], r=4.2, n=4)

    # Goofy bulging eyes looking up/derpy
    add_eye_compact(
        g,
        hp(-44, 34, 46),
        28,
        "36231e",
        "241612",
        head_rot @ V((-0.24, 0.26, 0.93)),
        -1,
        iris_scale=0.23,
        dark_pupil=0.14,
    )
    add_eye_compact(
        g,
        hp(44, 30, 48),
        31,
        "36231e",
        "241612",
        head_rot @ V((0.16, 0.28, 0.94)),
        1,
        iris_scale=0.21,
        dark_pupil=0.13,
    )

    # Cute warm round bulbous yellow-gold nose right between eyes & mouth
    g.egg(hp(0, 6, 58), (16, 13, 13), "f7be34", "Root", 8, 5, rot=head_rot)

    # HUGE wide open laughing dark mouth nestled smoothly INSIDE the yellow frosting face!
    g.egg(hp(0, -34, 46), (68, 42, 18), MOUTH_DARK, "Root", 14, 7, rot=head_rot)
    g.egg(hp(0, -49, 52), (48, 22, 11), TONGUE, "Root", 8, 5, rot=head_rot)
    # Upper sharp teeth (bold crisp grin matching sillyhydra_x.webp)
    for tx in [-46, -22, 4, 28, 48]:
        add_sharp_tooth(g, hp(tx, -3, 57), hp(tx * 0.92, -31, 61), 10.5, n=5)
    # Lower sharp teeth
    for tx in [-38, -14, 12, 36]:
        add_sharp_tooth(g, hp(tx, -69, 54), hp(tx * 0.92, -46, 59), 9.6, n=5)


def add_feathered_waffle_wing(g, stick_base, stick_tip, sx):
    """Larger proud feathered golden waffle wing fanning upward & outward on a sturdy lollipop stick."""
    base, tip = V(stick_base), V(stick_tip)
    g.tube([base, tip], [10.5, 10.5], WHITE, "Root", n=7, steps=1)

    wing_rot = rotation(z=sx * 16) @ rotation(x=-12) @ rotation(y=sx * -28)
    wing_origin = base.lerp(tip, 0.72)

    sections = [
        (-20, -38, 38, 9.0),
        (20, -56, 46, 10.0),
        (66, -78, 54, 10.0),   # feather lobe 1
        (94, -54, 58, 9.5),    # notch
        (128, -64, 62, 9.0),   # feather lobe 2
        (152, -34, 66, 8.5),   # notch
        (188, -36, 70, 8.0),   # feather lobe 3
        (234, 30, 70, 6.2),    # crisp outer wingtip!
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
            uv = pastry(px, pz, 26, holes=False)
            row.append(g.point(p_world, col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    # White vanilla icing glaze dripping along top leading edge
    icing_pts = [
        wing_origin + wing_rot @ V((sx * -12, 0, 38)),
        wing_origin + wing_rot @ V((sx * 52, 0, 52)),
        wing_origin + wing_rot @ V((sx * 120, 0, 62)),
        wing_origin + wing_rot @ V((sx * 188, 0, 70)),
        wing_origin + wing_rot @ V((sx * 232, 0, 64)),
    ]
    g.tube(icing_pts, [(16, 17), (18, 18), (17, 18), (16, 17), (12, 13)], CREAM_FILL, "Root", n=6, steps=1)
    for lx, lz in [(22, 36), (72, 42), (126, 48), (178, 54)]:
        for fy in (-1, 1):
            g.egg(
                wing_origin + wing_rot @ V((sx * lx, fy * 13, lz)),
                (13, 8.0, 14),
                CREAM_FILL,
                "Root",
                5,
                3,
                rot=wing_rot,
            )
    for k, (lx, lz) in enumerate([(14, 52), (62, 60), (112, 68), (162, 74), (206, 74)]):
        for fy in (-1, 1):
            sp = wing_origin + wing_rot @ V((sx * lx, fy * 14, lz))
            dv = wing_rot @ V((sx * 15, 0, 3))
            add_sprinkle_pill(g, sp, dv, SPRINKLES[(k + (0 if sx < 0 else 2)) % len(SPRINKLES)], r=3.9, n=4)


def build_wings(g, torso_center, torso_rot, tw):
    for sx, _ in SIDES:
        base = torso_center + torso_rot @ V((sx * (tw * 0.5 - 6), 34, 52))
        tip = base + V((sx * 102, 68, 174))
        add_feathered_waffle_wing(g, base, tip, sx)


def build_tail(g, torso_center, torso_rot, tl):
    """Fanned joyful multi-strand candy tail burst emerging from rear face (+Y) of chocolate bar."""
    root = torso_center + torso_rot @ V((0, tl * 0.5 - 12, 16))

    # 1) Pastel pink-cream-blue twisted marshmallow plume sweeping up & outward (+X)
    add_plush_twisted_rope(
        g,
        [root + V((14, 0, 14)), V((48, 294, 360)), V((82, 386, 434)), V((102, 456, 502))],
        [24, 21, 17, 11],
        (MARSH_PINK, MARSH_CREAM, MARSH_BLUE),
        turns=3.0,
        steps=2,
        n=5,
    )

    # 2) Dark twisted licorice rope sweeping up & outward (-X)
    add_plush_twisted_rope(
        g,
        [root + V((-22, 4, 22)), V((-62, 306, 388)), V((-56, 408, 462)), V((-36, 496, 496))],
        [18, 16, 14, 9],
        (LICORICE_DARK, LICORICE_DK_HI),
        turns=3.4,
        steps=2,
        n=5,
        shade_col="2c1614",
    )

    # 3) Wide fluttering vibrant RAINBOW sour-belt ribbon!
    add_rainbow_ribbon(
        g,
        [
            root + V((0, 0, -10)),
            V((0, 310, 326)),
            V((-12, 412, 354)),
            V((-2, 502, 320)),
            V((-8, 574, 298)),
        ],
        [46, 54, 56, 50, 38],
        thick=7.5,
        steps=3,
    )

    # 4) Thin pink-blue mini candy twist fluttering lower-left (+X)
    add_plush_twisted_rope(
        g,
        [root + V((26, 0, -18)), V((68, 306, 292)), V((114, 396, 298)), V((138, 472, 272))],
        [12, 11, 9, 6],
        (MARSH_PINK, MARSH_BLUE),
        turns=2.8,
        steps=2,
        n=5,
    )

    # 5) Curly bright red licorice whip sweeping low-right (-X) & curling upward
    g.tube(
        [
            root + V((-20, 0, -28)),
            V((-48, 298, 244)),
            V((-38, 382, 196)),
            V((-12, 456, 214)),
            V((18, 502, 186)),
        ],
        [10.5, 9.5, 8.5, 7.5, 5.0],
        lambda t, a: tint(LICORICE_RED, LICORICE_RED_HI, smooth(sin(a) * 0.5 + 0.5)),
        "Root",
        n=6,
        steps=2,
    )


def build_legs(g, torso_center, torso_rot, tw, tl):
    """4 diagonal-striped wafer-roll legs with fluted Oreo cuffs & glossy gumdrop hooves.
    Front-right (-X) pink hoof playfully LIFTED ~95 mm off the ground; other 3 grounded FLAT at Z=0!
    """
    hoof_h = 62.0

    leg_configs = [
        # 0: Front-Right (-X, viewer's left): PLAYFULLY LIFTED HIGH & KICKING FORWARD!
        (
            V((-tw * 0.5 + 14, -tl * 0.5 + 48, -62)),
            V((-176, -214, 246)),
            V((-226, -296, 160)),
            V((-248, -326, 128)),
            rotation(x=46, y=-24),
            0,
        ),
        # 1: Front-Left (+X): grounded flat at Z=0 (yellow hoof)
        (
            V((tw * 0.5 - 14, -tl * 0.5 + 48, -62)),
            V((142, -110, 166)),
            V((140, -96, 56)),
            V((140, -96, 0.0)),
            rotation(),
            1,
        ),
        # 2: Back-Right (-X): grounded flat at Z=0 (purple hoof)
        (
            V((-tw * 0.5 + 14, tl * 0.5 - 52, -62)),
            V((-138, 146, 152)),
            V((-136, 156, 56)),
            V((-136, 156, 0.0)),
            rotation(),
            2,
        ),
        # 3: Back-Left (+X): grounded flat at Z=0 (orange hoof)
        (
            V((tw * 0.5 - 14, tl * 0.5 - 52, -62)),
            V((140, 154, 152)),
            V((142, 162, 56)),
            V((142, 162, 0.0)),
            rotation(),
            3,
        ),
    ]

    for hip_l, knee, ankle, hoof_p, hoof_r, ci in leg_configs:
        hip = torso_center + torso_rot @ hip_l
        g.wafer_stick([hip, knee], [27, 25], stripe_period=20, n=9, steps=1)
        g.wafer_stick([knee, ankle], [24, 22], stripe_period=18, n=9, steps=1)

        shin_dir = (ankle - knee).normalized()
        cuff_rot, _, _, _ = basis_from_forward(shin_dir)
        add_oreo(g, knee.lerp(ankle, 0.24), 44, thickness=25, rot=cuff_rot, n=12)

        cb, ch = JELLY_SPECS[ci]
        add_gumdrop_hoof(g, hoof_p, hoof_r, top_r=25, bot_r=44, height=hoof_h, col_base=cb, col_hi=ch, n=10)


def build():
    g = CandyShowcase("sillyhydra", triangle_budget=18000)

    def mark(label, prev):
        cur = g.raw_triangles()
        print(f"  [tris] {label:16s}: +{cur - prev:5d} (total {cur:5d})")
        return cur

    t0 = 0
    torso_center, torso_rot, tw, tl, th = build_torso(g)
    t0 = mark("torso", t0)
    build_center_head(g, torso_center, torso_rot, tl)
    t0 = mark("center_head", t0)
    build_right_donut_head(g, torso_center, torso_rot, tl)
    t0 = mark("right_donut", t0)
    build_left_yellow_head(g, torso_center, torso_rot, tl)
    t0 = mark("left_yellow", t0)
    build_wings(g, torso_center, torso_rot, tw)
    t0 = mark("wings", t0)
    build_tail(g, torso_center, torso_rot, tl)
    t0 = mark("tail", t0)
    build_legs(g, torso_center, torso_rot, tw, tl)
    t0 = mark("legs", t0)

    g.export_showcase(target_height=1080, ground=True)


if __name__ == "__main__":
    build()
