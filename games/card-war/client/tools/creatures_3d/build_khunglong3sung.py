"""Khủng Long Ba Sừng (khunglong3sung) — Showcase Static 3D Model v2 (4-star Legendary).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/4star/XL_size/khunglong3sung_x.webp

Fixes from v1 inspection:
1. Fixed mirror-symmetric candy-cane placement: v1 had the right (-X) cane hook
   inward across the forehead icing; v2 mirrors mathematically across X=0 so BOTH
   candy canes emerge cleanly beside the outer eye rims and curve outward & down.
2. Fixed 3.17:1 horizontal squish in the custom waffle-grid UV band (0.155..0.485):
   calibrated u_freq=8.0 vs v_freq=25.4 so EVERY diamond waffle pocket on the frill,
   brow horns, and snout tiles is an exact crisp 1:1 square matching the reference!
3. Warmed wafer-roll leg stripes in the y < 0.044 band from bright white/dark-brown
   to authentic golden wafer-tan / warm milk-chocolate stripes.
4. Enriched waffle-cone brow horns with crisp isotropic waffle-cone diamonds and
   slightly thicker, friendlier proportions matching the 2D art.
5. Merged upper-rear digestive biscuit corner patch seamlessly around the side+top edge.
6. Plumped white frill icing drape, scalloped drips, hooves, buck teeth, tongue,
   and orange lollipop tail tip; softened quadruped leg stance angles.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import numpy as np
from mathutils import Matrix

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
    tint,
)
from candy_showcase import (
    CHOCO_BASE,
    CHOCO_DARK,
    CHOCO_SPONGE,
    CHOCO_TRENCH,
    BISCUIT,
    BISCUIT_LT,
    BISCUIT_RIM,
    CandyShowcase,
    add_candy_corn,
    add_chocolate_tablet,
    add_goofy_eye,
    add_oreo,
    add_scalloped_biscuit_patch,
    add_sprinkle_pill,
    add_twisted_rope,
)

# Palette closely matched to khunglong3sung_x.webp
WAFFLE_LT = "f7cc7d"
WAFFLE_MID = "eab05e"
WAFFLE_RIM = "ebac5c"
WAFFLE_EDGE = "bd7430"

ICING_WHITE = "fffaf2"
ICING_CREAM = "f4e7d4"
ICING_EDGE = "e8d9c3"

MARSH_COLORS = ("f7a6be", "fff6e2")

HEAD_BISCUIT = "eaa95c"
HEAD_BISCUIT_LT = "f7ce88"
HEAD_BISCUIT_DK = "ba7336"

NOSTRIL_RIM = "88451e"
NOSTRIL_IN = "3d1a0d"

MOUTH_DARK = "491824"
MOUTH_MID = "762838"

TONGUE_LT = "ff9ab8"
TONGUE = "f0628d"
TONGUE_GROOVE = "b82d58"

LICORICE = "3d231d"
LOLLI_ORANGE = "f27824"
LOLLI_HI = "ffad58"
LOLLI_RIM = "cc5514"

# Hoof colors (base, top highlight) matching reference left-to-right
HOOF_PINK = ("e45d78", "ffabbe")     # Front-Right (-X)
HOOF_YELLOW = ("f4bf22", "ffec80")   # Front-Left (+X)
HOOF_PURPLE = ("b064a6", "e6ace0")   # Back-Right (-X)
HOOF_ORANGE = ("f07622", "ffc27a")   # Back-Left (+X)

# Waffle UV band geometry calibration:
# In the texture band y in [0.155, 0.485], usable span is du=0.92, dv=0.29 (ratio 3.1724).
# Using u_freq=8.0, v_freq=25.38 makes 1:1 PERFECT SQUARE diamond waffle pockets!
WAFFLE_U_HALF = 0.46
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)  # ~25.38


def waffle_uv(x, y, span=260.0):
    """Map local (x, y) in [-span, span] cleanly into the isotropic waffle band."""
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def add_mirrored_candy_cane(g, base, scale=0.82, side_sign=1, r_base=14.5, stripe_period=23, tip_col="e04252"):
    """Build a red-and-white striped candy cane that hooks cleanly OUTWARD in ±X
    with exact mathematical mirror symmetry across X=0!
    """
    pts = [
        V((0, 0, 0)),
        V((0, 0, 48)),
        V((14, 0, 88)),
        V((40, 0, 108)),
        V((68, 0, 96)),
        V((78, 0, 68)),
    ]
    # Tilt slightly outward and forward; mirror X cleanly for side_sign == -1
    rot_pos = rotation(x=6, y=38, z=-14)
    world = []
    for p in pts:
        q = rot_pos @ (p * scale)
        world.append(V(base) + V((q.x * side_sign, q.y, q.z)))
    r = r_base * scale
    g.tube(
        world,
        [r, r, r * 0.98, r * 0.95, r * 0.88, r * 0.66],
        WHITE,
        "Root",
        n=10,
        steps=3,
        stripe=stripe_period * scale,
    )
    g.egg(world[-1], r * 0.66, tip_col, "Root", 8, 4)


class Triceratops(CandyShowcase):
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

            # 1. Warm golden wafer-roll diagonal stripes in free y < 0.044 band
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [0.97, 0.82, 0.56]  # warm golden wafer cream
            stripe_mask = (np.arange(w) * 8) % w < int(w * 0.42)
            pixels[:band_h, stripe_mask, :3] = [0.54, 0.30, 0.16]  # rich milk-chocolate cocoa

            # 2. Razor-sharp ISOTROPIC 1:1 diamond waffle grid in 0.155..0.485 band
            zone = (y_norm > 0.155) & (y_norm < 0.485)
            u = (x_norm - 0.5) * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            # Diagonal grid (matches angled waffle pockets in khunglong3sung_x.webp)
            d1 = np.abs(((u + v) % 1.0) - 0.5)
            d2 = np.abs(((u - v) % 1.0) - 0.5)
            edge = np.minimum(d1, d2)
            # Crisp raised flat-top ridge near edge <= 0.125, recessed caramel pocket near 0.5
            # Wait: d1=0.5 is at integer+0.5? Wait! (u+v)%1=0.5 -> d1=0 -> grid line at u+v = n+0.5!
            # So edge=0 is the waffle RIB center, edge=0.5 is the pocket center!
            rib = np.clip((0.14 - edge) / 0.055, 0.0, 1.0)
            bevel = np.exp(-((edge - 0.14) / 0.048) ** 2)
            pocket_floor = np.clip((edge - 0.17) / 0.12, 0.0, 1.0)
            # Bright buttery ridge (1.02), rich warm toasted caramel pocket (0.64)
            lum = 0.72 + 0.30 * rib - 0.11 * pocket_floor + 0.05 * bevel
            pixels[zone, 0] = np.clip(lum[zone] ** 0.58, 0.0, 1.0)
            pixels[zone, 1] = np.clip(lum[zone] ** 1.04, 0.0, 1.0)
            pixels[zone, 2] = np.clip(lum[zone] ** 1.62, 0.0, 1.0)

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


def build_torso(g):
    torso_center = V((0, 74, 376))
    torso_rot = rotation(x=-2)
    tw, tl, th = 260, 380, 226

    # Dark cocoa recessed core + sponge front face + crisp outer framing
    g.box(torso_center, (tw, tl, th), 16, CHOCO_TRENCH, "Root", rot=torso_rot)
    g.box(torso_center, (tw - 6, tl + 8, th - 8), 14, CHOCO_SPONGE, "Root", rot=torso_rot)
    # Front chest chocolate-bar edge inset panel (facing -Y behind neck & legs)
    g.box(
        torso_center + torso_rot @ V((0, -tl * 0.5 - 3, 2)),
        (tw - 30, 14, th - 32),
        7,
        CHOCO_BASE,
        "Root",
        rot=torso_rot,
    )
    # Subtle cocoa crumbs on front chest
    for lx, lz, cr in [(-64, 52, 5.2), (38, 60, 4.6), (-22, -26, 5.5), (56, -42, 4.8), (12, 16, 4.2)]:
        g.egg(torso_center + torso_rot @ V((lx, -tl * 0.5 - 10, lz)), cr, CHOCO_DARK, "Root", 6, 4)

    # 2x3 raised beveled chocolate bar tablets on BOTH sides (±X)
    for sx, _ in SIDES:
        for col in range(3):
            for row in range(2):
                ly = -115 + col * 115
                lz = -53 + row * 106
                sq_pos = torso_center + torso_rot @ V((sx * (tw * 0.5 - 1), ly, lz))
                add_chocolate_tablet(
                    g, sq_pos, torso_rot, 104, 94, depth=18, normal_axis="x", normal_sign=sx
                )

    # 2x3 raised beveled chocolate bar tablets on TOP (+Z)
    for col in range(3):
        for row in range(2):
            ly = -115 + col * 115
            lx = -60 + row * 120
            sq_pos = torso_center + torso_rot @ V((lx, ly, th * 0.5 - 1))
            add_chocolate_tablet(
                g, sq_pos, torso_rot, 104, 106, depth=16, normal_axis="z", normal_sign=1
            )

    # Colorful sprinkle pills scattered on TOP and sides of the chocolate bar
    top_sprinkles = [
        (-86, -124, (22, 10, 0)), (-42, -92, (-18, 12, 0)), (28, -130, (16, 14, 0)),
        (82, -88, (-16, -14, 0)), (-66, -18, (20, -8, 0)), (12, -8, (-14, 18, 0)),
        (68, 12, (18, 12, 0)), (-28, 42, (20, 6, 0)), (48, 72, (-18, 10, 0)),
        (-84, 96, (16, 14, 0)), (-16, 124, (-20, 8, 0)), (62, 134, (14, -16, 0)),
        (16, -54, (18, 10, 0)), (-54, 62, (-16, 14, 0)),
    ]
    for i, (lx, ly, d) in enumerate(top_sprinkles):
        sp = torso_center + torso_rot @ V((lx, ly, th * 0.5 + 17))
        add_sprinkle_pill(g, sp, torso_rot @ V(d), SPRINKLES[i % len(SPRINKLES)], r=5.2, n=5)

    side_sprinkles = [
        (-90, 26, (0, 18, 12)), (-18, 66, (0, -16, 14)), (52, 42, (0, 16, -12)),
        (88, -12, (0, 18, 10)), (-42, -56, (0, 14, 16)), (18, -32, (0, -18, -10)),
    ]
    for sx, _ in SIDES:
        for i, (ly, lz, d) in enumerate(side_sprinkles):
            sp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 19), ly, lz))
            add_sprinkle_pill(
                g, sp, torso_rot @ V(d), SPRINKLES[(i + (0 if sx < 0 else 3)) % len(SPRINKLES)], r=5.0, n=5
            )

    # Scalloped golden digestive biscuit corner patches (seamlessly wrapped corners!)
    biscuit_uv = lambda q: pastry(q.y, q.z, 26, holes=True)
    for sx, _ in SIDES:
        for ly, lz, rx, rz, roll in [
            (-148, -68, 46, 46, 10),   # lower-front patch behind front leg
            (142, 76, 56, 52, -16),    # big upper-rear patch
            (148, -70, 46, 44, 16),    # lower-rear patch behind back leg
        ]:
            bp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 10), ly, lz))
            add_scalloped_biscuit_patch(
                g, bp, torso_rot @ rotation(x=roll * sx), rx, rz, thick=15, lobes=10, out_sign=sx, n=14
            )
        # Wrap upper-rear biscuit patch continuously over the top edge corner
        tp = torso_center + torso_rot @ V((sx * (tw * 0.5 - 38), 144, th * 0.5 + 10))
        add_scalloped_biscuit_patch(
            g, tp, torso_rot @ rotation(y=-90, z=10 * sx), 44, 42, thick=11, lobes=9, out_sign=1, n=12
        )
        # Flush rounded biscuit shoulder blending side + top patch cleanly without ear protrusion
        corner_p = torso_center + torso_rot @ V((sx * (tw * 0.5 - 2), 144, th * 0.5 - 2))
        g.egg(corner_p, (18, 42, 18), BISCUIT_LT, "Root", 8, 5, rot=torso_rot, uv=biscuit_uv)

    return torso_center, torso_rot, tw, tl, th


def build_neck(g):
    # Inner solid marshmallow core connecting chest to head/frill so zero gaps show
    g.tube(
        [(0, -86, 412), (0, -134, 434), (0, -172, 464)],
        [(90, 82), (96, 86), (92, 82)],
        "f6d6e0",
        "Root",
        n=10,
        steps=1,
    )
    # Chunky twisted pink + cream marshmallow collar hugging beneath the jaw & cheeks
    ring_pts = []
    for i in range(17):
        ang = tau * i / 16
        ring_pts.append(V((cos(ang) * 100, -124 + sin(ang) * 26, 418 + sin(ang) * 92)))
    add_twisted_rope(
        g, ring_pts, [31] * len(ring_pts), MARSH_COLORS, turns=4.0, steps=2, n=6, loop=True
    )


def build_frill(g):
    frill_c = V((0, -158, 606))
    frill_rot = rotation(x=74)  # tilts top edge gently backward; local +Z faces front (-Y)
    frill_r = 262.0

    def w_uv(q):
        return waffle_uv(q.x, q.y, span=frill_r * 1.02)

    # Thick golden waffle frill disc with crisp isotropic diagonal waffle pockets on BOTH faces
    g.disc(frill_c, frill_r, frill_r, 42, WAFFLE_LT, "Root", rot=frill_rot, n=36, uv=w_uv)
    # Golden toasted outer crust rim torus
    g.ring(
        frill_c,
        frill_r - 2.0,
        24.0,
        lambda q: tint(WAFFLE_EDGE, WAFFLE_RIM, smooth(q.y * 0.45 + 0.55)),
        "Root",
        rot=frill_rot,
        n=36,
        m=8,
    )

    # Continuous thick glossy WHITE icing drape arching across the upper frill arc
    arc_steps = 24
    ang_start = -radians(102)
    ang_end = radians(102)
    rows = []
    profile = [
        (0.80, -25.0, ICING_EDGE),
        (0.95, -30.0, ICING_CREAM),
        (1.07, -18.0, ICING_WHITE),
        (1.11, 0.0, ICING_WHITE),
        (1.07, 19.0, ICING_WHITE),
        (0.95, 32.0, ICING_WHITE),
        (0.78, 32.0, ICING_WHITE),
        (0.70, 27.0, ICING_CREAM),
    ]
    for i in range(arc_steps + 1):
        t = i / arc_steps
        rad = ang_start + (ang_end - ang_start) * t
        end_fade = smooth(min(t, 1.0 - t) / 0.14)
        drip_wave = 0.072 * sin(t * pi * 9.0) + 0.036 * cos(t * pi * 15.0)
        row = []
        for s_r, lz, col in profile:
            if s_r < 0.84 and lz > 0:
                eff_r = frill_r * (s_r - drip_wave * end_fade)
            else:
                eff_r = frill_r * (s_r - (1.0 - end_fade) * 0.08)
            lx = sin(rad) * eff_r
            ly = cos(rad) * eff_r
            eff_z = lz * (0.48 + 0.52 * end_fade)
            row.append(g.point(frill_c + frill_rot @ V((lx, ly, eff_z)), col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Extra plump hanging icing drip teardrops on front face for classic cartoon look
    for deg, r_frac, rx, ry in [
        (-76, 0.70, 17, 30),
        (-46, 0.67, 19, 36),
        (-16, 0.69, 18, 32),
        (14, 0.66, 20, 38),
        (44, 0.69, 18, 32),
        (74, 0.71, 17, 28),
    ]:
        rad = radians(deg)
        dp = frill_c + frill_rot @ V((sin(rad) * frill_r * r_frac, cos(rad) * frill_r * r_frac, 27))
        g.egg(dp, (rx, ry, 13), ICING_WHITE, "Root", 8, 5, rot=frill_rot)

    # Colorful sprinkle pills embedded cleanly onto front face of the white frill icing
    for i in range(18):
        deg = -88 + i * (176.0 / 17.0)
        rad = radians(deg)
        r_s = frill_r * (0.84 + 0.06 * ((i % 3) - 1))
        sp = frill_c + frill_rot @ V((sin(rad) * r_s, cos(rad) * r_s, 32.5))
        s_ang = rad + (0.6 if i % 2 == 0 else -0.5)
        d = frill_rot @ V((cos(s_ang) * 19, -sin(s_ang) * 19, 0))
        add_sprinkle_pill(g, sp, d, SPRINKLES[i % len(SPRINKLES)], r=5.1, n=5)

    # 11 crisp stepped 3-band CANDY-CORN spikes radiating cleanly around the frill rim
    for deg in [-112, -90, -68, -45, -22, 0, 22, 45, 68, 90, 112]:
        rad = radians(deg)
        base = frill_c + frill_rot @ V((sin(rad) * (frill_r - 12.0), cos(rad) * (frill_r - 12.0), 0))
        tip = frill_c + frill_rot @ V((sin(rad) * (frill_r + 84.0), cos(rad) * (frill_r + 84.0), 6.0))
        add_candy_corn(g, base, tip, 28.5, n=8)

    return frill_c, frill_rot, frill_r


def build_head(g):
    head_c = V((0, -214, 494))
    head_rot = rotation(x=-8)

    def hp(x, y, z):
        return head_c + head_rot @ V((x, y, z))

    biscuit_uv = lambda q: pastry(q.x, q.z, 28, holes=True)

    # Rounded golden toasted biscuit skull & cheeks extending cleanly forward from frill
    g.egg(
        hp(0, 16, 12),
        (134, 108, 122),
        lambda q: tint(HEAD_BISCUIT_DK, HEAD_BISCUIT_LT, smooth(q.z * 0.55 + 0.5)),
        "Root",
        18,
        10,
        rot=head_rot,
        uv=biscuit_uv,
    )

    # Subtle biscuit freckles/crumbs on cheeks
    for sx, _ in SIDES:
        for ly, lz, cr in [(-48, -32, 4.2), (-20, -56, 3.8), (10, -22, 4.5), (-72, 10, 3.6)]:
            g.egg(hp(sx * 118, ly, lz), cr, HEAD_BISCUIT_DK, "Root", 5, 3)

    # White icing tuft draped across forehead between the two brow horns + drips + sprinkles
    tuft_c = hp(0, -18, 114)
    g.egg(tuft_c, (74, 56, 29), ICING_WHITE, "Root", 14, 7, rot=head_rot)
    for lx, ly, rx, ry in [(-38, -56, 16, 22), (0, -65, 19, 28), (36, -56, 16, 20)]:
        g.egg(hp(lx, ly, 97), (rx, ry, 14), ICING_WHITE, "Root", 8, 5, rot=head_rot)
    for i, (lx, ly, lz, d) in enumerate([
        (-36, -34, 136, (16, 8, -4)), (-8, -22, 142, (14, -10, 2)),
        (22, -32, 138, (-16, 10, -2)), (44, -16, 132, (12, 14, -4)),
        (-18, -48, 127, (18, 6, -6)),
    ]):
        add_sprinkle_pill(g, hp(lx, ly, lz), head_rot @ V(d), SPRINKLES[i % len(SPRINKLES)], r=4.8, n=5)

    # --- Boxy-rounded snout bridge with 3 distinct ISOTROPIC WAFFLE-GRID tiles ---
    snout_c = hp(0, -124, -22)
    snout_rot = head_rot @ rotation(x=10)

    def sp(x, y, z):
        return snout_c + snout_rot @ V((x, y, z))

    g.box(snout_c, (130, 152, 94), 16, HEAD_BISCUIT, "Root", rot=snout_rot, uv=biscuit_uv)

    def tile_uv_top(q):
        return waffle_uv(q.x, q.y, span=145.0)

    def tile_uv_side(q):
        return waffle_uv(q.y, q.z, span=145.0)

    # Top bridge waffle tile (spanning cleanly between the eyes down to nose horn)
    g.box(sp(0, 12, 47), (78, 120, 16), 5, WAFFLE_LT, "Root", rot=snout_rot, uv=tile_uv_top)
    # Side cheek waffle tiles flanking left & right of snout bridge
    for sx, _ in SIDES:
        g.box(
            sp(sx * 65, -4, 4),
            (18, 108, 70),
            5,
            WAFFLE_LT,
            "Root",
            rot=snout_rot,
            uv=tile_uv_side,
        )

    # Cute rounded golden-biscuit snout tip / beak lip + dark recessed nostrils
    g.egg(sp(0, -76, -12), (76, 44, 50), HEAD_BISCUIT_LT, "Root", 14, 8, rot=snout_rot, uv=biscuit_uv)
    for sx, _ in SIDES:
        g.egg(sp(sx * 33, -110, 4), (13, 8, 11), NOSTRIL_RIM, "Root", 8, 5, rot=snout_rot)
        g.egg(sp(sx * 33, -114, 2), (9, 5, 7), NOSTRIL_IN, "Root", 7, 4, rot=snout_rot)

    # --- 3 SIGNATURE HORNS ---
    # 2 tall golden WAFFLE-CONE brow horns with crisp isotropic waffle-cone diamonds!
    for sx, _ in SIDES:
        hb = hp(sx * 80, 12, 88)
        ht = hp(sx * 182, -162, 286)
        tang = (ht - hb).normalized()
        axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        other = tang.cross(axis)
        n_seg = 14
        steps = 6
        rows = []
        for s_i in range(steps + 1):
            t = s_i / steps
            p = hb.lerp(ht, t)
            col = tint(WAFFLE_LT, WAFFLE_EDGE, smooth((t - 0.62) / 0.38))
            r = 48.0 * (1.0 - 0.87 * t)
            row = []
            for a_i in range(n_seg):
                ang = tau * a_i / n_seg
                # Wrap angle along u (span ~0.92 * 1/2 circumference) and height along v cleanly
                u_val = (a_i / n_seg - 0.5) * 2.0 * 1.1
                v_val = (t - 0.5) * 2.0 * 1.5
                uv = (
                    0.5 + WAFFLE_U_HALF * 0.72 * u_val,
                    0.32 + WAFFLE_V_HALF * 0.95 * (v_val * 0.65),
                )
                row.append(g.point(p + (cos(ang) * axis + sin(ang) * other) * r, col, "Root", uv))
            rows.append(row)
        g.loft(rows)

    # 1 stout 3-band CANDY-CORN nose horn embedded firmly into top snout bridge
    add_candy_corn(g, sp(0, -52, 36), sp(0, -82, 148), 31.0, n=10)

    # --- 2 GOOFY BULGING EYES (zero concentric shell bleed!) ---
    add_goofy_eye(
        g,
        hp(-77, -64, 40),
        46,
        "2a1610",
        "5c3522",
        head_rot @ V((-0.30, -0.94, 0.16)),
        -1,
        iris_scale=0.19,
        dark_pupil=0.12,
        sclera_n=22,
        sclera_m=12,
    )
    add_goofy_eye(
        g,
        hp(77, -64, 44),
        50,
        "2a1610",
        "5c3522",
        head_rot @ V((0.26, -0.95, 0.16)),
        1,
        iris_scale=0.18,
        dark_pupil=0.11,
        sclera_n=22,
        sclera_m=12,
    )

    # --- 2 EXACTLY MIRROR-SYMMETRIC MINI CANDY CANES curving OUTWARD flanking the eyes ---
    for sx, _ in SIDES:
        add_mirrored_candy_cane(g, hp(sx * 116, -22, 54), scale=0.84, side_sign=sx)

    # --- HAPPY OPEN MOUTH, 2 SQUARE BUCK TEETH & GROOVED PINK TONGUE ---
    g.egg(hp(0, -76, -86), (78, 72, 54), MOUTH_DARK, "Root", 12, 6, rot=head_rot)
    g.egg(hp(0, -48, -84), (66, 54, 44), MOUTH_MID, "Root", 10, 5, rot=head_rot)

    jaw_rot = rotation(x=24)
    jaw_pivot = hp(0, -24, -84)

    def jp(x, y, z):
        return jaw_pivot + jaw_rot @ V((x, y, z))

    g.tube(
        [jp(0, 14, -22), jp(0, -56, -24), jp(0, -120, -18)],
        [(78, 30), (77, 32), (59, 24)],
        lambda t, a: tint(HEAD_BISCUIT_DK, HEAD_BISCUIT_LT, smooth((sin(a) + 0.35) * 0.85)),
        "Root",
        n=12,
        steps=2,
        normal=jaw_rot @ Z,
    )
    g.tube(
        [jp(0, 4, 2), jp(0, -58, 2), jp(0, -116, 4)],
        [(72, 16), (68, 16), (52, 13)],
        MOUTH_DARK,
        "Root",
        n=10,
        steps=2,
        normal=jaw_rot @ Z,
    )

    # 2 iconic white slightly-rounded SQUARE BUCK TEETH hanging from upper beak lip
    for sx, _ in SIDES:
        g.box(sp(sx * 22, -84, -66), (29, 16, 38), 4, WHITE, "Root", rot=snout_rot)

    # Plump cute pink tongue lolling happily out over LEFT (+X) side of lower jaw
    # Groove painted directly via vertex color (ZERO z-fighting!)
    tongue_path = [
        jp(6, -38, 14),
        jp(32, -80, 22),
        jp(56, -112, -2),
        jp(64, -118, -42),
        jp(58, -106, -74),
    ]

    def tongue_col(_t, a):
        base = tint(TONGUE, TONGUE_LT, smooth(sin(a) * 0.55 + 0.35))
        groove = smooth(1.0 - abs(sin(a) - 0.90) / 0.20) if sin(a) > 0.70 else 0.0
        return tint(base, TONGUE_GROOVE, groove * 0.80)

    g.tube(
        tongue_path,
        [(25, 11), (29, 12.5), (28, 12.5), (23, 10.5), (10, 6)],
        tongue_col,
        "Root",
        n=10,
        steps=3,
        normal=V((0.86, -0.35, 0.35)),
    )


def build_legs_and_hooves(g, torso_center, torso_rot, tw):
    # Softer, sturdier quadruped stance matching reference silhouette
    leg_specs = [
        (-1, -142, -138, -96, 186, -124, -106, HOOF_PINK),     # Front-Right (-X) pink
        (1, -142, 138, -96, 186, 124, -106, HOOF_YELLOW),      # Front-Left (+X) yellow
        (-1, 144, -136, 200, 186, -122, 214, HOOF_PURPLE),     # Back-Right (-X) purple
        (1, 144, 136, 200, 186, 122, 214, HOOF_ORANGE),        # Back-Left (+X) orange
    ]
    for sx, hip_y, kx, ky, kz, ax, ay, (h_base, h_hi) in leg_specs:
        hip = torso_center + torso_rot @ V((sx * (tw * 0.5 + 8), hip_y, -64))
        knee = V((kx, ky, kz))
        ankle = V((ax, ay, 56))

        g.wafer_stick([hip, knee], [29, 25], stripe_period=20, n=10, steps=2)
        g.wafer_stick([knee, ankle], [25, 22], stripe_period=18, n=10, steps=2)

        add_oreo(g, knee, 46, thickness=28, rot=rotation(x=5 if hip_y < 0 else -5, y=sx * 4), n=16)

        # Chunky bell-shaped GUMDROP hoof grounded FLAT at Z=0!
        hoof_c = V((ax, ay, 0))
        rows = []
        for s_r, lz, col in [
            (0.95, 0.0, tint(h_base, "5c2838", 0.14)),
            (1.05, 14.0, h_base),
            (0.97, 36.0, tint(h_base, h_hi, 0.25)),
            (0.81, 56.0, tint(h_base, h_hi, 0.55)),
            (0.65, 68.0, h_hi),
            (0.32, 74.0, h_hi),
        ]:
            row = []
            for a in angles(14):
                row.append(g.point(hoof_c + V((54 * s_r * cos(a), 54 * s_r * sin(a), lz)), col, "Root"))
            rows.append(row)
        g.loft(rows)
        # Cute glossy white sugar highlight pill on front of each gumdrop hoof
        g.egg(hoof_c + V((sx * 16, -37, 42)), (10.5, 6, 13.5), "ffffff", "Root", 6, 4)


def build_tail(g, torso_center, torso_rot, tl):
    tail_path = [
        torso_center + torso_rot @ V((0, tl * 0.5 - 22, 8)),
        V((0, 344, 348)),
        V((0, 426, 330)),
        V((0, 496, 358)),
    ]
    add_twisted_rope(g, tail_path, [45, 39, 31, 22], MARSH_COLORS, turns=2.6, steps=3, n=6)

    stem_pts = [
        V((0, 482, 352)),
        V((0, 528, 368)),
        V((0, 568, 404)),
        V((0, 588, 440)),
    ]
    g.tube(stem_pts, [12, 10, 9, 8], LICORICE, "Root", n=8, steps=3)

    lolli_c = V((0, 594, 474))
    g.egg(
        lolli_c,
        46,
        lambda q: tint(LOLLI_ORANGE, LOLLI_HI, smooth(q.z * 0.65 - q.y * 0.35 + 0.3)),
        "Root",
        16,
        10,
    )
    g.ring(lolli_c, 44, 8.5, LOLLI_RIM, "Root", rot=rotation(x=28, y=22), n=16, m=6)
    g.egg(lolli_c + V((-15, -33, 20)), (12, 7, 14), "ffffff", "Root", 6, 4)


def build():
    g = Triceratops("khunglong3sung", triangle_budget=18000)
    torso_center, torso_rot, tw, tl, th = build_torso(g)
    build_neck(g)
    build_frill(g)
    build_head(g)
    build_legs_and_hooves(g, torso_center, torso_rot, tw)
    build_tail(g, torso_center, torso_rot, tl)
    g.export_showcase(target_height=1060, ground=True)


if __name__ == "__main__":
    build()
