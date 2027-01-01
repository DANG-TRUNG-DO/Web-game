"""Khủng Long Bạo Chúa (t_rex) — Showcase Static 3D Model v5 (4-star Legendary).

Clean, zero-decimation build (raw triangles <= 17,800) fixing every defect from v4 review:
1. Eyes: removed floating pink brow tubes & concentric pink shell causing jagged bleed.
   Rebuilt with high-res smooth white scleras + forward-stacked flat lens-cap iris/pupil/highlights
   aligned strictly to look direction (crisp circular blue RIGHT/-X and yellow LEFT/+X eyes).
2. Tail wafers & gumdrops: added 5th tip wafer tile and derived every gumdrop's exact position
   from its wafer's top normal so ALL 5 gumdrops sit firmly embedded (ZERO floating tip!).
3. Cheek webs: completely removed messy pink jaw-hinge web tubes; clean sculpted biscuit hinges.
4. Teeth & tongue: cleared dedicated left-side exit channel so ZERO lower teeth pierce the tongue;
   tongue arches cleanly up over the chocolate gum rim and hangs clear of the jaw & torso;
   tongue groove painted directly in vertex color (ZERO z-fighting).
5. Arms: removed mini Oreo elbow discs (cleaner silhouette matching T-REX_x.webp).

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import atan2, cos, degrees, pi, sin, sqrt, tau
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    SPRINKLES,
    WHITE,
    Candy,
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

# Palette closely matched to T-REX_x.webp
CHOCO_BASE = "734026"
CHOCO_TRENCH = "4c2415"
CHOCO_MID = "8a4f2f"
CHOCO_TOP = "a66640"
CHOCO_SPONGE = "7d472b"
CHOCO_DARK = "4e2518"
CHIP_DARK = "3b1a10"

BISCUIT_LT = "f3c67c"
BISCUIT = "e2a457"
BISCUIT_RIM = "b97236"
DOUGH_TOP = "f0ba70"
DOUGH = "d9954b"
DOUGH_DK = "aa632e"

ICING_HI = "ffb8d0"
ICING_PINK = "f782ab"
ICING_EDGE = "d4507d"
NOSTRIL_RIM = "8e324d"
NOSTRIL_IN = "3b1220"

MOUTH_DARK = "3c1220"
MOUTH_MID = "632034"
TONGUE_LT = "ff94b6"
TONGUE = "f2628d"
TONGUE_GROOVE = "be315c"

OREO_DARK = "3e1f16"
OREO_MID = "5c3123"

WAFER_STICK = "f0b879"
WAFFLE_LT = "a86840"
WAFFLE_EDGE = "572e1c"

MARSH_COLORS = ("ffb2ca", "fff7e2", "9ae4f7")
GUMDROPS = [
    ("f26b96", "ffb6ce"),  # pink
    ("6ecde8", "c2f2ff"),  # sky blue
    ("f78a32", "ffd2a0"),  # orange
    ("9cd456", "daf7a8"),  # lime
    ("ec588c", "ffb8d2"),  # tip magenta
]


class TRex(Candy):
    def _material(self, mesh):
        super()._material(mesh)
        # Paint crisp diagonal cocoa/cream wafer-roll stripes into free y < 0.044 band
        nodes = mesh.materials[0].node_tree.nodes
        image = next((n.image for n in nodes if n.type == "TEX_IMAGE"), None)
        if image is not None:
            w, h = image.size
            pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [1.0, 0.96, 0.89]
            stripe_mask = (np.arange(w) * 8) % w < int(w * 0.43)
            pixels[:band_h, stripe_mask, :3] = [0.56, 0.35, 0.24]
            image.pixels.foreach_set(pixels.ravel())
            image.pack()

    def wafer_stick(self, path, radii, stripe_period=20, n=9, steps=2):
        first = len(self.pts)
        self.tube(path, radii, WAFER_STICK, "Root", n=n, steps=steps, stripe=stripe_period)
        for i in range(first, len(self.pts)):
            self.uv[i] = (self.uv[i][0], 0.021)


def basis_from_forward(fwd):
    """Build an orthonormal rotation matrix whose local +Z equals normalized fwd."""
    f = V(fwd).normalized()
    ref = Z if abs(f.z) < 0.92 else X
    r = ref.cross(f).normalized()
    u = f.cross(r).normalized()
    from mathutils import Matrix
    return Matrix((r, u, f)).transposed(), r, u, f


def add_candy_corn(g, base, tip, r_base, n=7):
    """Crisp 3-band candy-corn cone (yellow -> orange -> white) with stepped rings."""
    base, tip = V(base), V(tip)
    fracs = [0.0, 0.38, 0.42, 0.72, 0.76, 0.95, 1.0]
    cols = ["ffc814", "ffc814", "f4660c", "f4660c", WHITE, WHITE, WHITE]
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, col in zip(fracs, cols):
        p = base.lerp(tip, f)
        r = max(1.2, r_base * (1.0 - 0.86 * (f ** 1.04)))
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    g.loft(rows)


def add_sharp_tooth(g, base, tip, r_base, n=7):
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, scale, col in [
        (0.0, 1.0, "ece0c6"),
        (0.18, 0.94, WHITE),
        (0.58, 0.54, WHITE),
        (0.92, 0.16, WHITE),
    ]:
        p = base.lerp(tip, f)
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * (r_base * scale), col, "Root") for a in angles(n)])
    g.loft(rows)


def add_scalloped_biscuit_patch(g, center, rot_mat, rx, rz, thick=12, lobes=10, out_sign=1):
    center = V(center)
    rows = []
    for s_r, ox, col in [
        (0.94, -thick * 0.15, BISCUIT_RIM),
        (1.02, thick * 0.34, BISCUIT_RIM),
        (0.98, thick * 0.72, BISCUIT),
        (0.84, thick * 0.86, BISCUIT_LT),
    ]:
        row = []
        for a in angles(16):
            sc = 1.0 + 0.08 * cos(lobes * a)
            ly = rx * s_r * sc * cos(a)
            lz = rz * s_r * sc * sin(a)
            lx = out_sign * ox
            uv = pastry(ly, lz, 28, holes=True) if ox > thick * 0.5 else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ V((lx, ly, lz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_chocolate_tablet(g, center, rot_mat, sy, sz, depth=18, normal_axis="x", normal_sign=1):
    center = V(center)
    steps_spec = [
        (1.02, 0.0, CHOCO_TRENCH),
        (0.97, 0.28 * depth, CHOCO_BASE),
        (0.84, 0.82 * depth, CHOCO_MID),
        (0.75, 1.00 * depth, CHOCO_TOP),
    ]
    rows = []
    for s_xy, h, col in steps_spec:
        hy = sy * 0.5 * s_xy
        hz = sz * 0.5 * s_xy
        row = []
        for iy, iz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            if normal_axis == "x":
                q = V((normal_sign * h, iy * hy, iz * hz))
            else:
                q = V((iy * hy, iz * hz, normal_sign * h))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_oreo(g, center, r, thickness=28, rot=None):
    center = V(center)
    rot_m = rot if rot is not None else rotation()
    profile = [
        (0.94, -thickness * 0.50, OREO_DARK, True),
        (1.02, -thickness * 0.34, OREO_MID, True),
        (1.02, -thickness * 0.18, OREO_DARK, True),
        (0.94, 0.0, WHITE, False),
        (1.02, thickness * 0.18, OREO_DARK, True),
        (1.02, thickness * 0.34, OREO_MID, True),
        (0.94, thickness * 0.50, OREO_DARK, True),
    ]
    rows = []
    for s_r, lz, col, fluted in profile:
        row = []
        for a in angles(16):
            sc = (1.0 + 0.032 * cos(12 * a)) if fluted else 1.0
            q = V((r * s_r * sc * cos(a), r * s_r * sc * sin(a), lz))
            row.append(g.point(center + rot_m @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_twisted_rope(g, path, r_path, colors, turns=3.0, steps=3, n=6, loop=False):
    pts = spline([V(p) for p in path], steps) if steps > 1 else [V(p) for p in path]
    rads = spline([V((r, 0, 0)) for r in r_path], steps) if steps > 1 else [V((r, 0, 0)) for r in r_path]
    k = len(colors)
    strand_paths = [[] for _ in range(k)]
    strand_rads = [[] for _ in range(k)]
    axis = None
    for i, p in enumerate(pts):
        prev = pts[i - 1] if i or loop else pts[0]
        nxt = pts[(i + 1) % len(pts)] if loop else pts[min(len(pts) - 1, i + 1)]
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
        base_col = colors[s]
        g.tube(
            strand_paths[s],
            strand_rads[s],
            lambda t, a, c=base_col: tint(c, "c98c9c", 0.14 * max(0.0, -sin(a))),
            "Root",
            n=n,
            loop=loop,
        )


def add_candy_cane(g, base, rot_mat, scale=1.0):
    pts = [
        V((0, 0, 0)),
        V((0, 0, 52)),
        V((12, 0, 92)),
        V((38, 0, 110)),
        V((66, 0, 98)),
        V((75, 0, 72)),
    ]
    world = [V(base) + rot_mat @ (p * scale) for p in pts]
    r = 15.0 * scale
    g.tube(world, [r, r, r * 0.98, r * 0.95, r * 0.90, r * 0.68], WHITE, "Root", n=10, steps=3, stripe=24 * scale)
    g.egg(world[-1], r * 0.68, "e04252", "Root", 8, 4)


def add_eye_cap_disc(g, center, mat, r_xy, thick, col, n=20):
    """Crisp clean bevelled circular disc oriented with mat local +Z = look_dir."""
    g.disc(center, r_xy, r_xy, thick, col, "Root", rot=mat, n=n)


def add_goofy_eye(g, center, r, iris_col, iris_rim, look_dir, side_sign, iris_scale=0.39, dark_pupil=0.14):
    """Clean cartoon bulging eye with ZERO concentric pink shell bleed.
    All iris/pupil/highlight layers are crisp circular discs stacked cleanly forward
    strictly along look_dir outside the sclera curvature.
    """
    center = V(center)
    mat, right_v, up_v, fwd_v = basis_from_forward(look_dir)

    # Smooth glossy white sclera emerging cleanly right out of the pink frosting
    g.egg(center, (r, r, r), "fffaff", "Root", 24, 14)

    # Calculate clean seat distance on the sclera front so discs NEVER grazing-intersect!
    rim_r = r * (iris_scale + 0.052)
    iris_r = r * iris_scale
    seat = r * sqrt(max(0.1, 1.0 - (rim_r / r) ** 2))

    # Crisp outer iris border disc
    add_eye_cap_disc(g, center + fwd_v * (seat + 1.8), mat, rim_r, 5.2, iris_rim, n=20)
    # Bright vivid iris disc (sky-blue RIGHT/-X, golden-yellow LEFT/+X)
    add_eye_cap_disc(g, center + fwd_v * (seat + 4.0), mat, iris_r, 4.4, iris_col, n=20)
    top_off = seat + 5.8
    if dark_pupil > 0.0:
        add_eye_cap_disc(g, center + fwd_v * (top_off + 1.2), mat, r * dark_pupil, 3.6, "28121f", n=14)
        top_off += 2.2

    # Crisp twin white specular highlight discs
    hi_pos = center + fwd_v * (top_off + 2.4) + right_v * (-side_sign * r * 0.11) + up_v * (r * 0.14)
    add_eye_cap_disc(g, hi_pos, mat, r * 0.115, 3.0, "ffffff", n=10)
    hi2_pos = center + fwd_v * (top_off + 1.8) + right_v * (side_sign * r * 0.14) + up_v * (-r * 0.14)
    add_eye_cap_disc(g, hi2_pos, mat, r * 0.058, 2.6, "fff7de", n=8)


def build_torso(g):
    torso_center = V((0, 48, 398))
    torso_rot = rotation(x=-31)
    tw, tl, th = 250, 360, 222

    # Rounded dark-cocoa core slab + warm milk chocolate front bevel
    g.box(torso_center, (tw, tl, th), 18, CHOCO_TRENCH, "Root", rot=torso_rot)
    g.box(torso_center, (tw - 6, tl + 8, th - 6), 14, CHOCO_SPONGE, "Root", rot=torso_rot)
    g.box(
        torso_center + torso_rot @ V((0, -tl * 0.5 - 3, 4)),
        (tw - 34, 18, th - 36),
        8,
        CHOCO_MID,
        "Root",
        rot=torso_rot,
    )

    # Subtle front chest crumbs
    for lx, lz, cr in [(-62, 54, 5.5), (26, 68, 4.8), (68, 18, 6.0), (-28, -22, 5.0), (42, -52, 5.5)]:
        cp = torso_center + torso_rot @ V((lx, -tl * 0.5 - 11, lz))
        g.egg(cp, cr, CHOCO_DARK, "Root", 6, 4)

    # Deep 2x3 raised chocolate bar tablets on both sides (±X)
    for sx, _ in SIDES:
        for col in range(3):
            for row in range(2):
                ly = -108 + col * 108
                lz = -48 + row * 96
                sq_pos = torso_center + torso_rot @ V((sx * (tw * 0.5 - 1), ly, lz))
                add_chocolate_tablet(g, sq_pos, torso_rot, 98, 86, depth=18, normal_axis="x", normal_sign=sx)

    # Deep 2x3 raised chocolate bar tablets on top (+Z)
    for col in range(3):
        for row in range(2):
            ly = -108 + col * 108
            lx = -54 + row * 108
            sq_pos = torso_center + torso_rot @ V((lx, ly, th * 0.5 - 1))
            add_chocolate_tablet(g, sq_pos, torso_rot, 96, 98, depth=16, normal_axis="z", normal_sign=1)

    # 4 scalloped golden digestive biscuit corner patches on each side
    for sx, _ in SIDES:
        for ly, lz, rx, rz, roll in [
            (-140, 74, 44, 42, 18),
            (-136, -54, 42, 46, -12),
            (146, 66, 46, 44, -20),
            (142, -68, 44, 42, 14),
        ]:
            bp = torso_center + torso_rot @ V((sx * (tw * 0.5 + 10), ly, lz))
            add_scalloped_biscuit_patch(g, bp, torso_rot @ rotation(x=roll * sx), rx, rz, thick=14, out_sign=sx)

    return torso_center, torso_rot, tw, tl, th


def build_neck(g):
    # Stout continuous inner marshmallow neck sloped forward from chest into rear skull
    g.tube(
        [(0, -68, 470), (0, -86, 535), (0, -96, 610), (0, -104, 678)],
        [(80, 74), (76, 70), (78, 72), (84, 76)],
        "f6d4de",
        "Root",
        n=10,
        steps=1,
    )
    # Chunky twisted pastel marshmallow collar ruff tucked cleanly behind the jaw hinge
    for z_off, y_off, rad, t_r, turns in [
        (528, -80, 80, 28, 3.0),
        (568, -88, 74, 25, -2.5),
    ]:
        ring_pts = []
        for i in range(19):
            ang = tau * i / 18
            ring_pts.append(V((cos(ang) * rad, y_off + sin(ang) * (rad * 0.82), z_off + sin(ang) * 18)))
        add_twisted_rope(g, ring_pts, [t_r] * len(ring_pts), MARSH_COLORS, turns=turns, steps=1, n=6, loop=True)


def build_head(g):
    # Right-hand rule around +X: negative X rotation pitches snout (-Y) UP!
    head_pivot = V((0, -148, 668))
    head_rot = rotation(x=-10)

    def hp(x, y, z):
        return head_pivot + head_rot @ V((x, y, z))

    # --- Solid golden toasted biscuit skull + wide protruding snout ---
    skull_path = [
        hp(0, 88, 42),
        hp(0, 14, 48),
        hp(0, -78, 38),
        hp(0, -184, 24),
        hp(0, -268, 12),
    ]
    skull_radii = [
        (108, 100),
        (124, 104),
        (118, 92),
        (104, 74),
        (78, 54),
    ]
    g.tube(
        skull_path,
        skull_radii,
        lambda t, a: tint(DOUGH_DK, DOUGH_TOP, smooth((sin(a) + 0.52) * 0.9)),
        "Root",
        n=16,
        steps=2,
        normal=head_rot @ Z,
    )
    # Seal back of skull smoothly with warm golden biscuit dome
    g.egg(hp(0, 74, 34), (110, 74, 100), BISCUIT, "Root", 14, 8, rot=head_rot)

    # Full, proud golden upper-jaw biscuit rim band clearly visible BELOW strawberry drips
    g.tube(
        [hp(0, -8, -4), hp(0, -100, -6), hp(0, -196, -8), hp(0, -268, -6)],
        [(116, 40), (114, 42), (102, 36), (78, 28)],
        lambda t, a: tint(BISCUIT, BISCUIT_LT, smooth(sin(a) * 0.5 + 0.55)),
        "Root",
        n=14,
        steps=2,
        normal=head_rot @ Z,
    )

    # Clean sculpted crescent golden biscuit jaw-hinges tucked smoothly into cheeks
    # (NO pink cheek web tubes!)
    for sx, _ in SIDES:
        g.tube(
            [
                hp(sx * 90, 46, 24),
                hp(sx * 92, 22, -20),
                hp(sx * 84, -4, -64),
            ],
            [(22, 46), (25, 46), (22, 34)],
            lambda t, a: tint(BISCUIT_RIM, BISCUIT_LT, smooth(cos(a) * 0.4 + 0.6)),
            "Root",
            n=10,
            steps=2,
            normal=head_rot @ Y,
        )

    # --- Continuous rounded strawberry-pink frosting cap ---
    cap_rows = []
    u_stations = [
        (90, 112, 66, 78),
        (36, 130, 74, 94),
        (-34, 128, 70, 96),
        (-106, 120, 62, 86),
        (-182, 108, 52, 74),
        (-248, 90, 40, 58),
        (-288, 56, 30, 40),
    ]
    for i, (ly, rx, z_mid, z_top) in enumerate(u_stations):
        row = []
        for a in angles(18):
            ca, sa = cos(a), sin(a)
            if sa < 0.0:
                drip = 11.0 + 9.0 * sin(5.0 * a + i * 1.1)
                lz = z_mid - 10.0 - drip * (1.0 - 0.3 * (i / 6.0))
                lx = ca * rx * 1.03
                col = ICING_EDGE if sa < -0.7 else ICING_PINK
            else:
                lz = z_mid + sa * z_top
                lx = ca * rx
                col = tint(ICING_PINK, ICING_HI, smooth(sa * 1.05))
            row.append(g.point(hp(lx, ly, lz), col, "Root"))
        cap_rows.append(row)
    g.loft(cap_rows)

    # Smooth rounded dome sealing the BACK of the frosting cap
    g.egg(
        hp(0, 74, 80),
        (116, 74, 84),
        lambda q: tint(ICING_PINK, ICING_HI, smooth(q.z * 0.75 + 0.3)),
        "Root",
        14,
        8,
        rot=head_rot,
    )
    # Smooth rounded cap sealing the FRONT snout frosting
    g.egg(
        hp(0, -266, 54),
        (80, 56, 46),
        lambda q: tint(ICING_PINK, ICING_HI, smooth(q.z * 0.75 + 0.3)),
        "Root",
        12,
        7,
        rot=head_rot,
    )

    # Plump merged glossy pink drip lobes high along upper biscuit cheek/snout line
    drip_specs = [
        (-116, 6, 42, 23, 27),
        (-116, -60, 38, 23, 29),
        (-108, -134, 34, 22, 27),
        (-94, -208, 30, 22, 25),
        (-64, -264, 28, 21, 23),
        (0, -292, 30, 22, 22),
        (64, -264, 28, 21, 23),
        (94, -208, 30, 22, 25),
        (108, -134, 34, 22, 27),
        (116, -60, 38, 23, 29),
        (116, 6, 42, 23, 27),
    ]
    for lx, ly, lz, rx, rz in drip_specs:
        g.egg(hp(lx, ly, lz), (rx, rx * 0.94, rz), ICING_PINK, "Root", 8, 5, rot=head_rot)

    # Two puffy pink nostril mounds + recessed dark cocoa nostrils
    for sx, _ in SIDES:
        g.egg(hp(sx * 35, -276, 72), (24, 22, 19), ICING_PINK, "Root", 9, 6, rot=head_rot)
        g.egg(hp(sx * 37, -294, 68), (13, 8, 10), NOSTRIL_RIM, "Root", 8, 5, rot=head_rot)
        g.egg(hp(sx * 37, -297, 66), (9, 6, 7), NOSTRIL_IN, "Root", 7, 4, rot=head_rot)

    # Crisp colorful sprinkles seated flush across pink frosting cap (20 clean pills)
    sprinkle_specs = [
        (-52, -182, 112, (22, 8, 4)),
        (46, -194, 108, (-18, 12, 5)),
        (-8, -142, 140, (20, -8, 2)),
        (-86, -108, 128, (10, 20, -6)),
        (88, -116, 126, (-12, 18, -8)),
        (-36, -68, 156, (18, 14, 2)),
        (36, -56, 156, (-16, 16, 2)),
        (0, -14, 162, (22, 2, 0)),
        (-106, -156, 86, (6, 20, -12)),
        (104, -160, 84, (-8, 20, -12)),
        (-26, -242, 100, (18, 6, -8)),
        (30, -244, 98, (-18, 8, -8)),
        (-66, -218, 90, (12, 18, -8)),
        (70, -214, 90, (-14, 18, -8)),
        (-80, -26, 142, (14, 18, -6)),
        (80, -20, 142, (-14, 18, -6)),
        (-56, -144, 126, (18, 12, -4)),
        (58, -150, 124, (-16, 14, -4)),
        (-42, 20, 148, (18, 12, -4)),
        (44, 22, 146, (-16, 14, -4)),
    ]
    for i, (lx, ly, lz, d) in enumerate(sprinkle_specs):
        p = hp(lx, ly, lz)
        dv = head_rot @ V(d) * 0.5
        g.tube([p - dv, p + dv], [5.8, 5.8], SPRINKLES[i % len(SPRINKLES)], "Root", n=6)

    # --- Clean goofy asymmetric bulging eyes (NO pink brow blobs, NO bleed!) ---
    # Character's RIGHT eye (-X): slightly smaller, VIVID SKY-BLUE iris
    add_goofy_eye(
        g,
        hp(-58, -138, 130),
        45,
        "3ec7ff",
        "1d5a94",
        head_rot @ V((-0.30, -0.92, 0.22)),
        -1,
        iris_scale=0.41,
        dark_pupil=0.14,
    )
    # Character's LEFT eye (+X, facing viewer in 3/4 art): BIGGER popping, VIVID GOLDEN-YELLOW iris
    add_goofy_eye(
        g,
        hp(62, -124, 140),
        56,
        "ffcb1e",
        "c26214",
        head_rot @ V((0.30, -0.92, 0.26)),
        1,
        iris_scale=0.33,
        dark_pupil=0.0,
    )

    # --- Two red-and-white striped candy-cane horns behind the eyes ---
    add_candy_cane(g, hp(-60, -10, 144), head_rot @ rotation(y=-20, z=155), scale=0.98)
    add_candy_cane(g, hp(60, -10, 144), head_rot @ rotation(y=20, z=25), scale=0.98)

    # --- Deep dark-maroon roaring mouth interior (clean, no cheek web tubes!) ---
    g.egg(hp(0, -102, -32), (86, 124, 68), MOUTH_DARK, "Root", 12, 7, rot=head_rot)
    g.egg(hp(0, -58, -32), (74, 82, 58), MOUTH_MID, "Root", 10, 6, rot=head_rot)

    # --- 8 crisp sharp white upper teeth clearly visible below golden biscuit rim ---
    upper_teeth = [
        (-86, -118, 15, 48),
        (-74, -168, 16, 52),
        (-52, -216, 17, 54),
        (-22, -248, 16, 50),
        (22, -248, 16, 50),
        (52, -216, 17, 54),
        (74, -168, 16, 52),
        (86, -118, 15, 48),
    ]
    for lx, ly, rb, tl in upper_teeth:
        add_sharp_tooth(g, hp(lx, ly, -18), hp(lx * 0.94, ly - 10, -18 - tl), rb, n=7)

    # --- Wide-open golden biscuit lower jaw (positive X rot swings front (-Y) DOWN wide open!) ---
    jaw_rot = rotation(x=24)
    jaw_pivot = head_pivot + V((0, -24, -46))

    def jp(x, y, z):
        return jaw_pivot + jaw_rot @ V((x, y, z))

    g.tube(
        [jp(0, 26, -24), jp(0, -64, -26), jp(0, -162, -24), jp(0, -236, -16)],
        [(90, 38), (94, 42), (86, 38), (66, 30)],
        lambda t, a: tint(DOUGH_DK, BISCUIT_LT, smooth((sin(a) + 0.35) * 0.85)),
        "Root",
        n=14,
        steps=2,
        normal=jaw_rot @ Z,
    )
    # Dark chocolate fudge gum lining along top rim of lower jaw
    g.tube(
        [jp(0, 18, 6), jp(0, -68, 4), jp(0, -166, 2), jp(0, -232, 4)],
        [(88, 21), (90, 22), (84, 19), (64, 16)],
        CHOCO_DARK,
        "Root",
        n=12,
        steps=2,
        normal=jaw_rot @ Z,
    )

    # Lower teeth on RIGHT (-X) & FRONT only — leaving clean left-side (+X) channel for the tongue!
    lower_teeth = [
        (-66, -102, False, 14, 46),
        (-54, -150, True, 17, 54),
        (-34, -194, False, 14, 48),
        (-13, -220, True, 17, 52),
        (13, -220, False, 14, 48),
        (36, -194, True, 17, 50),
    ]
    for lx, ly, is_cc, rb, tl in lower_teeth:
        tb = jp(lx, ly, 14)
        tt = jp(lx * 0.94, ly - 10, 14 + tl)
        if is_cc:
            add_candy_corn(g, tb, tt, rb, n=7)
        else:
            add_sharp_tooth(g, tb, tt, rb, n=7)

    # --- Thick glossy pink tongue arching cleanly UP over the LEFT (+X) gum rim ---
    # Clears every lower tooth (exit at ly = -100..-140, behind the front-left tooth at ly = -194)
    # and clears both the lower jaw chin & the front-left corner of the chocolate torso!
    tongue_path = [
        jp(12, -52, 26),        # rooted deep inside throat
        jp(56, -86, 40),        # rises cleanly ABOVE dark-chocolate gum rim!
        jp(96, -116, 26),       # arches gracefully over the left (+X) jaw edge
        jp(116, -124, -22),     # hangs clearly outside jaw, clear of teeth
        jp(120, -112, -88),     # drops cleanly forward of torso shoulder
        jp(108, -96, -122),     # tapered rounded pink tip
    ]

    def tongue_color(_t, a):
        base = tint(TONGUE, TONGUE_LT, smooth(sin(a) * 0.55 + 0.35))
        # Paint crisp recessed center groove directly via vertex color (ZERO z-fighting!)
        groove = smooth(1.0 - abs(sin(a) - 0.92) / 0.18) if sin(a) > 0.72 else 0.0
        return tint(base, TONGUE_GROOVE, groove * 0.78)

    g.tube(
        tongue_path,
        [(30, 13), (36, 14), (37, 14), (34, 13), (26, 11), (9, 6)],
        tongue_color,
        "Root",
        n=12,
        steps=3,
        normal=V((0.88, -0.34, 0.30)),
    )


def build_arms(g, torso_center, torso_rot, tw):
    for sx, _ in SIDES:
        sh = torso_center + torso_rot @ V((sx * (tw * 0.5 + 12), -136, -54))
        el = sh + V((sx * 20, -68, -46))
        wr = el + V((-sx * 6, -58, -38))
        # Clean continuous striped wafer-roll arms (no elbow Oreo discs matching T-REX_x.webp)
        g.wafer_stick([sh, el, wr], [20, 16.5, 14], stripe_period=18, n=9, steps=2)
        g.egg(wr + V((0, -14, -8)), (17, 21, 15), BISCUIT, "Root", 8, 5)
        for cx in (-8, 8):
            cb = wr + V((cx, -26, -12))
            ct = cb + V((cx * 0.35, -24, -36))
            add_candy_corn(g, cb, ct, 8.5, n=7)


def build_legs_and_feet(g, torso_center, torso_rot, tw):
    for sx, _ in SIDES:
        hip = torso_center + torso_rot @ V((sx * (tw * 0.5 + 6), 132, -62))
        knee = V((sx * 124, 16, 206))
        ankle = V((sx * 120, 62, 66))

        g.wafer_stick([hip, knee], [35, 29], stripe_period=24, n=10, steps=2)
        g.wafer_stick([knee, ankle], [28, 24.5], stripe_period=22, n=10, steps=2)
        add_oreo(g, knee, 52, thickness=32, rot=rotation(x=10, y=sx * 8))
        add_oreo(g, ankle + V((0, 0, -4)), 44, thickness=24, rot=rotation(x=4))

        # Chunky chocolate-chip cookie foot grounded FLAT at Z=0
        fc = V((sx * 124, 2, 30))
        foot_rows = []
        for s_r, lz, col in [
            (0.96, 0.0, BISCUIT_RIM),
            (1.02, 18.0, BISCUIT),
            (0.97, 42.0, BISCUIT),
            (0.84, 56.0, BISCUIT_LT),
            (0.55, 62.0, BISCUIT_LT),
        ]:
            row = []
            for a in angles(16):
                front_bias = 1.18 if sin(a) < 0 else 0.88
                lx = 70 * s_r * front_bias * cos(a)
                ly = 98 * s_r * sin(a)
                uv = pastry(lx, ly, 30, holes=True) if lz > 40 else (0.5, 0.07)
                row.append(g.point(fc + V((lx, ly, lz - 30.0)), col, "Root", uv))
            foot_rows.append(row)
        g.loft(foot_rows)

        chips = [
            (-26, -34, 58), (22, -46, 56), (4, -10, 61), (-38, 12, 55),
            (36, 4, 56), (-14, 42, 57), (26, 44, 54), (0, 68, 48),
        ]
        for lx, ly, lz in chips:
            g.egg(fc + V((lx, ly, lz - 30.0)), (12, 13, 8.5), CHIP_DARK, "Root", 7, 4)

        for tx_off, ty_off, dx, dy in [
            (-44, -82, -26, -54),
            (0, -96, 0, -60),
            (44, -82, 26, -54),
        ]:
            tb = fc + V((tx_off, ty_off, -4))
            tt = fc + V((tx_off + dx, ty_off + dy, -12))
            add_candy_corn(g, tb, tt, 22, n=7)


def build_tail(g, torso_center, torso_rot):
    # Seat base squarely inside rear face of chocolate bar so no flat strand cap pokes out below
    tail_path = [
        torso_center + torso_rot @ V((0, 148, -2)),
        V((0, 290, 260)),
        V((0, 412, 342)),
        V((0, 514, 436)),
        V((0, 612, 506)),
    ]
    tail_rads = [62, 56, 45, 33, 20]
    add_twisted_rope(g, tail_path, tail_rads, MARSH_COLORS, turns=3.2, steps=3, n=6)

    # Sample exact spline center & radii so every wafer & gumdrop seats solidly onto the rope!
    pts = spline([V(p) for p in tail_path], 3)
    rads = spline([V((r, 0, 0)) for r in tail_rads], 3)

    # 5 chocolate wafer-grid tiles (4 main + 1 small 5th tip tile matching T-REX_x.webp!)
    # Every gumdrop is placed directly on its wafer's exact top surface normal — ZERO floating!
    stations = [
        (0.22, 114, 96, 30, (40, 36, 46), GUMDROPS[0]),
        (0.46, 98, 82, 26, (34, 31, 40), GUMDROPS[1]),
        (0.68, 78, 66, 22, (27, 25, 34), GUMDROPS[2]),
        (0.86, 58, 50, 18, (21, 19, 27), GUMDROPS[3]),
        (0.99, 36, 34, 14, (14, 14, 19), GUMDROPS[4]),
    ]
    for frac, sy, sx, th, (grx, gry, grz), (col_base, col_hi) in stations:
        idx = min(len(pts) - 1, int(round(frac * (len(pts) - 1))))
        p_cur = pts[idx]
        p_prev = pts[max(0, idx - 1)]
        p_next = pts[min(len(pts) - 1, idx + 1)]
        tang = (p_next - p_prev).normalized()
        # Outward upward normal perpendicular to tail spine in YZ plane
        up_vec = V((0.0, -tang.z, tang.y)).normalized()
        if up_vec.z < 0.0:
            up_vec = -up_vec
        pitch_deg = degrees(atan2(tang.z, tang.y))
        trot = rotation(x=pitch_deg)

        # Embed wafer bottom firmly ~35% into the braided marshmallow rope top!
        r_local = rads[idx].x
        tp = p_cur + up_vec * (r_local * 0.44)
        g.box(tp, (sx, sy, th), 5, WAFFLE_EDGE, "Root", rot=trot)
        g.box(
            tp + up_vec * (th * 0.40),
            (sx - 8, sy - 8, th * 0.34),
            4,
            WAFFLE_LT,
            "Root",
            rot=trot,
            uv=lambda q, sy=sy: pastry(q.x, q.y, sy * 0.34, holes=False),
        )

        # Seat gumdrop solidly ~38% into top face of its own wafer tile!
        gp = tp + up_vec * (th * 0.42 + grz * 0.46)
        g.egg(
            gp,
            (grx, gry, grz),
            lambda q, cb=col_base, ch=col_hi: tint(cb, ch, smooth(q.z * 0.8 + 0.3)),
            "Root",
            10,
            6,
            rot=trot,
            shape=0.86,
        )
        g.drop(gp + trot @ V((grx * 0.38, -gry * 0.42, grz * 0.38)), grx * 0.16, "ffffff", "Root")


def build():
    g = TRex("t_rex", triangle_budget=18000)
    torso_center, torso_rot, tw, tl, th = build_torso(g)
    build_neck(g)
    build_head(g)
    build_arms(g, torso_center, torso_rot, tw)
    build_legs_and_feet(g, torso_center, torso_rot, tw)
    build_tail(g, torso_center, torso_rot)
    raw_tris = sum(max(0, len(f) - 2) for f in g.faces)
    print(f"[TRex v5] Raw authored vertices={len(g.pts)}, faces={len(g.faces)}, raw_tris={raw_tris}")
    g.finish_static(ground=True, target_height=1080)


if __name__ == "__main__":
    build()
