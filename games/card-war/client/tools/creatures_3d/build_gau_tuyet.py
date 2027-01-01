"""Gấu Tuyết Kem (gau_tuyet) — Showcase Static 3D Model v2 (2-star Rare, L_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/2star/L_size/gau_tuyet_x.png

v2 polish fixes from v1 5-view visual inspection:
1. Hit strict zero-decimation budget (raw_tris ~16,500-17,600 <= 18,000).
2. Replaced flat-capped hexagonal fur spikes with smooth tucked rounded-teardrop fur locks
   (NO exposed flat base polygons on back, belly, forehead, or shoulders!).
3. Replaced sharp pointed popsicle/shoulder icing drips with lush bulbous rounded frosting
   drip teardrops matching creamy melted ice-cream.
4. Enlarged & prouder hero chocolate brownie chunks across chest, belly, right arm, thighs,
   and back; pulled ALL shoulder sprinkles cleanly outward so every pastel pill pops!
5. Enriched left-arm hanging elbow fur tufts, refined V-shaped fluffy beard integration,
   made eyes slightly bigger & smile wider/happier, and ensured waffle-horn seams face back (+Y).
6. Softened ankle cuffs with wider overlapping rounded fur locks planted solidly over Z=0 wafer feet.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
"""

import sys
from math import atan2, cos, degrees, pi, radians, sin, sqrt, tau
from pathlib import Path

import numpy as np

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
    rotation,
    smooth,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_goofy_eye,
    add_sprinkle_pill,
)

# ── Palette matched directly to gau_tuyet_x.png ──────────────────────────────
MINT_FROST = "f4fdfb"     # creamy snow-white icing & beard tips
MINT_LIGHT = "dbf6ee"     # lit mint fur
MINT_BODY = "bce8da"      # core mint ice-cream fur
MINT_SHADE = "8dc9bc"     # recessed/lower fur shadow

FACE_LIGHT = "c9eeea"     # cheek / muzzle highlight
FACE_MID = "a1dad6"       # cool aqua face plate
FACE_SHADE = "75b8b7"     # eye socket / under-brow tint

ICE_BASE = "6bc9c7"       # translucent aqua crystal root
ICE_MID = "a9ecea"        # crystal mid facet
ICE_TIP = "e8fcfc"        # sharp snowy-cyan crystal tip

DRIP_TOP = "f4fdfc"       # frosting cape / cap top
DRIP_SHADE = "bce5e5"     # cool underside drip edge

WAFER_LIGHT = "efc27c"    # golden wafer ridge tint
WAFER_MID = "d89950"      # mid baked wafer
WAFER_DARK = "a8652e"     # toasted rim / seam

CLAW_BASE = "633826"      # dark cocoa claw base
CLAW_TIP = "34190f"       # glossy dark claw tip

CHOCO_LIGHT = "834f3a"    # lit chocolate chunk facet
CHOCO_MID = "583123"      # milk-dark brownie chunk
CHOCO_DARK = "361b12"     # chunk recess/edge

NOSE_BASE = "3d5d67"      # slate teal nose
NOSE_HI = "749ca7"        # soft nose sheen
NOSE_DARK = "20353d"      # nostril dimple

MOUTH_IN = "4a2026"       # dark berry mouth interior
MOUTH_LIP = "5f9697"      # crisp smile rim
TONGUE_MID = "dd7b7e"     # coral-pink tongue
TONGUE_HI = "f3a5a7"      # tongue center highlight

POP_MINT = "95e2d8"       # popsicle mint body
POP_FLUTE = "66bcb5"      # popsicle recessed groove
POP_RIM = "c7f5ee"        # popsicle lit bevel rim

STICK_CREAM = "fdf7ee"    # stick stripe vertex tint

POP_SPRINKLES = ["eb687c", "f4c554", "6fd1b5", "69bded", "ef8fc0", "b18ee8"]

# Isotropic 1:1 diamond waffle UV band calibration (y in [0.155, 0.485])
WAFFLE_U_HALF = 0.45
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)


def waffle_uv(x, y, span=120.0):
    """Map local (x, y) into the calibrated 1:1 square diamond waffle UV band."""
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


class GauTuyet(CandyShowcase):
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

            # 1. Warm cinnamon-red & cream peppermint stick band in y < 0.044
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [1.0, 0.96, 0.91]
            stripe_phase = (np.arange(w) * 4.0 / w) % 1.0
            stripe_mask = stripe_phase < 0.44
            pixels[:band_h, stripe_mask, :3] = [0.71, 0.35, 0.28]
            edge_mask = (stripe_phase >= 0.42) & (stripe_phase < 0.46)
            pixels[:band_h, edge_mask, :3] = [0.85, 0.58, 0.50]

            # 2. Razor-sharp isotropic 1:1 diamond waffle grid in y in (0.155, 0.485)
            zone = (y_norm > 0.155) & (y_norm < 0.485)
            u = (x_norm - 0.5) * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            d1 = np.abs(((u + v) % 1.0) - 0.5)
            d2 = np.abs(((u - v) % 1.0) - 0.5)
            edge = np.minimum(d1, d2)
            rib = np.clip((0.15 - edge) / 0.055, 0.0, 1.0)
            bevel = np.exp(-((edge - 0.15) / 0.045) ** 2)
            pocket = np.clip((edge - 0.17) / 0.14, 0.0, 1.0)
            lum = 0.72 + 0.30 * rib - 0.14 * pocket + 0.05 * bevel
            pixels[zone, 0] = np.clip(lum[zone] ** 0.56, 0.0, 1.0)
            pixels[zone, 1] = np.clip(lum[zone] ** 1.02, 0.0, 1.0)
            pixels[zone, 2] = np.clip(lum[zone] ** 1.68, 0.0, 1.0)

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


# ── Custom Sculpt Helpers ─────────────────────────────────────────────────────
def loft_open_uv(g, rows, cap_start=True, cap_end=True):
    """Loft grid where each row has an explicit duplicated seam column (no wrap)."""
    ncols = len(rows[0])
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(ncols - 1):
            g.faces.append((r0[i], r0[i + 1], r1[i + 1], r1[i]))
    if cap_start:
        g.faces.append(tuple(rows[0][:-1][::-1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:-1]))


def add_soft_tuft(g, base, tip, r_width, r_depth, col_base, col_tip, out_dir=None, n=7, bend=0.0):
    """Smooth fluffy teardrop fur lock with rounded tucked pole root (zero exposed flat cap!)."""
    base, tip = V(base), V(tip)
    axis_vec = tip - base
    length = axis_vec.length
    if length < 1e-3:
        return
    tang = axis_vec / length
    if out_dir is not None:
        out_v = V(out_dir) - tang * V(out_dir).dot(tang)
        if out_v.length < 1e-3:
            out_v = (X if abs(tang.x) < 0.9 else Y).cross(tang)
        out_v.normalize()
    else:
        out_v = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    side_v = tang.cross(out_v).normalized()

    # Taper smoothly at root pole AND swell plushly mid-body before soft rounded tip
    root_pole = g.point(base - tang * (length * 0.14), col_base, "Root")
    tip_pole = g.point(tip + out_v * bend, col_tip, "Root")
    rings_spec = [
        (0.06, 0.78, 0.74, 0.02, col_base),
        (0.30, 1.00, 0.94, 0.24, tint(col_base, col_tip, 0.28)),
        (0.64, 0.66, 0.62, 0.68, tint(col_base, col_tip, 0.68)),
        (0.88, 0.28, 0.26, 0.92, col_tip),
    ]
    rows = []
    for f, sw, sd, bf, col in rings_spec:
        p = base.lerp(tip, f) + out_v * (bend * bf * bf)
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            off = side_v * (ca * r_width * sw) + out_v * (sa * r_depth * sd)
            row.append(g.point(p + off, col, "Root"))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n):
            g.faces.append((r0[i - 1], r0[i], r1[i], r1[i - 1]))
    for i in range(n):
        g.faces.append((root_pole, rows[0][i], rows[0][i - 1]))
        g.faces.append((tip_pole, rows[-1][i - 1], rows[-1][i]))


def add_icing_drip(g, top, bot, r_width, r_depth, col_top=DRIP_TOP, col_bot=DRIP_SHADE, out_dir=None, n=8):
    """Smooth bulbous rounded cream-icing drip tongue (never pointy!)."""
    top, bot = V(top), V(bot)
    axis_vec = bot - top
    length = axis_vec.length
    if length < 1e-3:
        return
    tang = axis_vec / length
    if out_dir is not None:
        out_v = V(out_dir) - tang * V(out_dir).dot(tang)
        if out_v.length < 1e-3:
            out_v = (X if abs(tang.x) < 0.9 else Y).cross(tang)
        out_v.normalize()
    else:
        out_v = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    side_v = tang.cross(out_v).normalized()

    root_pole = g.point(top - tang * (r_depth * 0.6), col_top, "Root")
    bot_pole = g.point(bot + tang * (r_depth * 0.55), col_bot, "Root")
    # Classic thick melted-icing silhouette: neck -> gentle waist -> bulbous rounded droplet
    rings_spec = [
        (0.05, 0.92, 0.86, col_top),
        (0.42, 0.78, 0.78, tint(col_top, col_bot, 0.25)),
        (0.76, 1.00, 0.96, tint(col_top, col_bot, 0.58)),
        (0.95, 0.68, 0.66, col_bot),
    ]
    rows = []
    for f, sw, sd, col in rings_spec:
        p = top.lerp(bot, f)
        row = [
            g.point(p + side_v * (cos(a) * r_width * sw) + out_v * (sin(a) * r_depth * sd), col, "Root")
            for a in angles(n)
        ]
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n):
            g.faces.append((r0[i - 1], r0[i], r1[i], r1[i - 1]))
    for i in range(n):
        g.faces.append((root_pole, rows[0][i], rows[0][i - 1]))
        g.faces.append((bot_pole, rows[-1][i - 1], rows[-1][i]))


def add_ice_crystal(g, base, tip, r_base, n=6, base_col=ICE_BASE, mid_col=ICE_MID, tip_col=ICE_TIP):
    """Crisp faceted translucent-look ice spike with stepped bevel collar."""
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (Y if abs(tang.y) < 0.9 else X).cross(tang).normalized()
    other = tang.cross(axis)
    spec = [
        (0.00, 1.00, base_col),
        (0.18, 1.06, base_col),
        (0.56, 0.64, mid_col),
        (0.86, 0.24, tip_col),
    ]
    rows = []
    for f, s, col in spec:
        p = base.lerp(tip, f)
        r = r_base * s
        row = [
            g.point(p + (cos(a) * axis + sin(a) * other) * (r * (1.06 if i % 2 == 0 else 0.90)), col, "Root")
            for i, a in enumerate(angles(n))
        ]
        rows.append(row)
    tip_pole = g.point(tip, tip_col, "Root")
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(n):
            g.faces.append((r0[i - 1], r0[i], r1[i], r1[i - 1]))
    g.faces.append(tuple(rows[0][::-1]))
    for i in range(n):
        g.faces.append((tip_pole, rows[-1][i - 1], rows[-1][i]))


def add_choco_chunk(g, pos, size, rot_mat):
    """Bold chunky angular faceted dark-chocolate brownie piece embedded in fur."""
    pos = V(pos)
    sx, sy, sz = [v * 0.5 for v in size]
    spec = [
        (-sz, 0.72, CHOCO_DARK),
        (-sz * 0.22, 1.00, CHOCO_MID),
        (sz * 0.62, 0.94, CHOCO_MID),
        (sz, 0.68, CHOCO_LIGHT),
    ]
    corners = [(1.0, 0.88), (0.05, 1.04), (-0.96, 0.90), (-1.00, -0.84), (0.08, -1.00), (0.94, -0.86)]
    rows = []
    for lz, s, col in spec:
        rows.append([g.point(pos + rot_mat @ V((cx * sx * s, cy * sy * s, lz)), col, "Root") for cx, cy in corners])
    g.loft(rows)


def add_claw(g, base, mid, tip, r_base, n=6):
    """Curved glossy dark-chocolate claw tapering to a sharp point."""
    g.tube(
        [V(base), V(mid), V(tip)],
        [r_base, r_base * 0.66, max(1.8, r_base * 0.14)],
        lambda t, a: tint(CLAW_BASE, CLAW_TIP, smooth(t * 1.15) * 0.85 + 0.15 * max(0.0, -sin(a))),
        "Root",
        n=n,
        steps=1,
    )


def add_waffle_horn(g, base, tip, r_base, r_tip, n=12, segs=5):
    """Golden waffle cone with seamless cylindrical diamond UV (seam tucked cleanly to +Y back!)."""
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    # Force axis toward +Y so angle a=0 (UV seam) faces straight BACK away from viewer!
    axis = (Y - tang * Y.dot(tang)).normalized()
    other = tang.cross(axis)
    rows = []
    for j in range(segs + 1):
        t = j / segs
        p = base.lerp(tip, t)
        r = r_base + (r_tip - r_base) * (t ** 0.92)
        col = tint(WAFER_DARK, WAFER_LIGHT, 0.28 + 0.65 * t)
        row = []
        for i in range(n + 1):
            frac = i / n
            a = tau * frac
            u = 0.08 + 0.84 * frac
            v = 0.32 + (t - 0.5) * 0.22
            q = (cos(a) * axis + sin(a) * other) * r
            row.append(g.point(p + q, col, "Root", (u, v)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


def add_helical_stick(g, bot, top, radius=18.5, n=10, segs=16, turns=9.0):
    """Seamless helical peppermint-striped stick using the custom y<0.044 UV band."""
    bot, top = V(bot), V(top)
    tang = (top - bot).normalized()
    axis = (Y - tang * Y.dot(tang)).normalized()
    other = tang.cross(axis)
    rows = []
    for j in range(segs + 1):
        t = j / segs
        p = bot.lerp(top, t)
        r = radius * (0.86 + 0.14 * t)
        row = []
        for i in range(n + 1):
            frac = i / n
            a = tau * frac
            u_lin = frac * 0.25 + t * turns * 0.25
            q = (cos(a) * axis + sin(a) * other) * r
            col = tint("e8dcd2", STICK_CREAM, 0.55 + 0.45 * max(0.0, -sin(a)))
            row.append(g.point(p + q, col, "Root", (u_lin, 0.021)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


# ── Body Parts ────────────────────────────────────────────────────────────────
def build_torso_and_back(g):
    # Chunky pear-shaped mint yeti body
    g.egg(
        (0, 8, 395),
        (216, 178, 224),
        lambda q: tint(MINT_SHADE, MINT_LIGHT, smooth(0.45 + 0.48 * q.z - 0.22 * q.y)),
        "Root",
        n=20,
        m=12,
        shape=0.90,
    )
    # Full soft rounded belly puff
    g.egg(
        (0, -82, 355),
        (164, 104, 162),
        lambda q: tint(MINT_BODY, MINT_FROST, smooth(0.32 + 0.55 * q.z - 0.25 * q.y)),
        "Root",
        n=16,
        m=9,
        shape=0.93,
    )
    # Rounded back hump for full 3/4 and rear silhouette
    g.egg(
        (0, 88, 425),
        (172, 98, 175),
        lambda q: tint(MINT_SHADE, MINT_BODY, smooth(0.38 + 0.52 * q.z)),
        "Root",
        n=14,
        m=8,
        shape=0.92,
    )

    # Smooth tucked side flank fur locks hugging the torso silhouette cleanly
    for s, _ in SIDES:
        side_tufts = [
            ((s * 150, -24, 466), (s * 222, -30, 366), 54, 30, MINT_BODY, MINT_LIGHT),
            ((s * 164, -6, 376), (s * 234, -12, 266), 56, 32, MINT_BODY, MINT_LIGHT),
            ((s * 152, 12, 290), (s * 210, 6, 192), 52, 30, MINT_SHADE, MINT_BODY),
            ((s * 112, -88, 250), (s * 126, -110, 176), 44, 24, MINT_BODY, MINT_LIGHT),
            ((s * 148, 72, 386), (s * 204, 96, 286), 54, 30, MINT_SHADE, MINT_BODY),
        ]
        for b, t, rw, rd, cb, ct in side_tufts:
            add_soft_tuft(g, b, t, rw, rd, cb, ct, out_dir=(s, -0.25, -0.05), n=7, bend=4)

    # Flush flowing lower belly & rear fur skirts (hugging curves seamlessly!)
    belly_fringe = [
        ((0, -96, 262), (0, -122, 174), 52, 24, MINT_BODY, MINT_LIGHT),
        ((-62, -92, 268), (-82, -118, 186), 48, 22, MINT_BODY, MINT_LIGHT),
        ((62, -92, 268), (82, -118, 186), 48, 22, MINT_BODY, MINT_LIGHT),
        # Rear lower fur skirt hugging back curve
        ((0, 98, 276), (0, 134, 186), 60, 26, MINT_SHADE, MINT_BODY),
        ((-78, 92, 284), (-104, 128, 198), 54, 24, MINT_SHADE, MINT_BODY),
        ((78, 92, 284), (104, 128, 198), 54, 24, MINT_SHADE, MINT_BODY),
        # Continuous plush upper back flowing mane
        ((0, 98, 566), (0, 152, 398), 78, 30, MINT_LIGHT, MINT_FROST),
        ((-82, 94, 568), (-118, 144, 412), 66, 28, MINT_BODY, MINT_LIGHT),
        ((82, 94, 568), (118, 144, 412), 66, 28, MINT_BODY, MINT_LIGHT),
    ]
    for b, t, rw, rd, cb, ct in belly_fringe:
        out = (0, -1 if b[1] < 0 else 1, -0.05)
        add_soft_tuft(g, b, t, rw, rd, cb, ct, out_dir=out, n=8, bend=4)


def build_beard(g):
    """Lush, smoothly integrated V-shaped fluffy yeti chest beard."""
    # Core rounded beard apron smoothly cradling under chin
    g.egg(
        (0, -112, 548),
        (130, 74, 82),
        lambda q: tint(MINT_SHADE, MINT_FROST, smooth(0.42 + 0.50 * q.z - 0.15 * q.y)),
        "Root",
        n=16,
        m=9,
    )
    # Soft layered teardrop beard locks forming a clean cohesive V-shape
    locks = [
        ((0, -130, 584), (0, -174, 412), 62, 32, MINT_LIGHT, MINT_FROST, 7),
        ((-54, -126, 594), (-46, -162, 456), 54, 28, MINT_BODY, MINT_FROST, 6),
        ((54, -126, 594), (46, -162, 456), 54, 28, MINT_BODY, MINT_FROST, 6),
        ((-94, -104, 612), (-114, -136, 498), 50, 26, MINT_BODY, MINT_LIGHT, 5),
        ((94, -104, 612), (114, -136, 498), 50, 26, MINT_BODY, MINT_LIGHT, 5),
        ((-118, -78, 646), (-162, -98, 560), 42, 24, MINT_LIGHT, MINT_FROST, 4),
        ((118, -78, 646), (162, -98, 560), 42, 24, MINT_LIGHT, MINT_FROST, 4),
    ]
    for b, t, rw, rd, cb, ct, bend in locks:
        add_soft_tuft(g, b, t, rw, rd, cb, ct, out_dir=(0, -1, -0.04), n=8, bend=bend)


def build_head_and_face(g):
    # Fluffy outer hood/head
    g.egg(
        (0, -12, 682),
        (166, 154, 152),
        lambda q: tint(MINT_BODY, MINT_FROST, smooth(0.32 + 0.62 * q.z - 0.12 * q.y)),
        "Root",
        n=20,
        m=12,
        shape=0.94,
    )

    # Recessed cool aqua-blue face plate
    g.egg(
        (0, -118, 668),
        (120, 64, 92),
        lambda q: tint(FACE_SHADE, FACE_LIGHT, smooth(0.45 + 0.35 * q.z - 0.4 * q.y)),
        "Root",
        n=18,
        m=10,
    )
    # Soft smiling cheek puffs flanking mouth
    for s, _ in SIDES:
        g.egg(
            (s * 70, -146, 636),
            (46, 30, 34),
            lambda q: tint(FACE_MID, FACE_LIGHT, smooth(0.3 + 0.6 * q.z)),
            "Root",
            n=10,
            m=6,
        )

    # Soft fluffy forehead bangs & side fringe hugging the curved brow smoothly
    bangs = [
        ((0, -78, 800), (14, -148, 728), 54, 28, MINT_LIGHT, MINT_FROST, 6),
        ((-46, -72, 796), (-64, -142, 722), 50, 26, MINT_LIGHT, MINT_FROST, 6),
        ((50, -72, 796), (70, -140, 722), 50, 26, MINT_LIGHT, MINT_FROST, 6),
        ((-84, -56, 772), (-124, -112, 696), 48, 24, MINT_BODY, MINT_FROST, 5),
        ((84, -56, 772), (124, -112, 696), 48, 24, MINT_BODY, MINT_FROST, 5),
        ((-108, -44, 710), (-158, -80, 650), 42, 22, MINT_LIGHT, MINT_FROST, 4),
        ((108, -44, 710), (158, -80, 650), 42, 22, MINT_LIGHT, MINT_FROST, 4),
        # Plush rear crown tufts hugging head smoothly
        ((0, 62, 784), (0, 134, 666), 68, 26, MINT_LIGHT, MINT_FROST, 5),
        ((-70, 58, 764), (-114, 122, 660), 58, 24, MINT_BODY, MINT_LIGHT, 4),
        ((70, 58, 764), (114, 122, 660), 58, 24, MINT_BODY, MINT_LIGHT, 4),
    ]
    for b, t, rw, rd, cb, ct, bend in bangs:
        add_soft_tuft(g, b, t, rw, rd, cb, ct, out_dir=(0, -1 if b[1] < 0 else 1, 0.2), n=8, bend=bend)

    # Top creamy soft-serve whipped swirl crest
    g.egg((0, -18, 796), (96, 86, 52), MINT_FROST, "Root", n=14, m=7)
    g.tube(
        [(-4, -18, 810), (18, -22, 845), (-10, -14, 875), (12, -2, 898), (28, 8, 908)],
        [56, 38, 22, 10, 3.5],
        lambda t, a: tint(DRIP_SHADE, MINT_FROST, smooth(0.35 + 0.65 * sin(a) * 0.5 + 0.4 * t)),
        "Root",
        n=10,
        steps=2,
    )

    # Small pointed leaf-shaped yeti ears jutting horizontally below horns
    for s, _ in SIDES:
        ear_base = V((s * 136, -18, 722))
        ear_tip = V((s * 208, -16, 720))
        g.tube(
            [ear_base, ear_base.lerp(ear_tip, 0.48) + V((0, 0, -4)), ear_tip],
            [(29, 19), (24, 13), (4.5, 4)],
            lambda t, a: tint(MINT_SHADE, MINT_FROST, 0.4 + 0.55 * t),
            "Root",
            n=9,
            steps=2,
        )
        g.cone((s * 150, -30, 720), (s * 194, -24, 719), 13, 3, FACE_SHADE, "Root", n=6)

    # Waffle-cone horns with thick dripping ice-frost caps & icicles (seam facing +Y back)
    for s, _ in SIDES:
        h_base = V((s * 96, -10, 768))
        h_tip = V((s * 172, -2, 868))
        add_waffle_horn(g, h_base, h_tip, 44, 13, n=12, segs=5)

        cap_base = h_base.lerp(h_tip, 0.42) + V((s * 8, -4, 6))
        cap_tip = h_tip + V((s * 18, -4, 22))
        g.tube(
            [cap_base, cap_base.lerp(cap_tip, 0.5), cap_tip],
            [(36, 30), (27, 22), (4.5, 4.5)],
            lambda t, a: tint(ICE_BASE, ICE_TIP, smooth(0.35 + 0.65 * t)),
            "Root",
            n=9,
            steps=2,
        )
        ic1_top = h_base.lerp(h_tip, 0.58) + V((s * 24, -12, 2))
        add_ice_crystal(g, ic1_top, ic1_top + V((s * 8, -4, -64)), 12, n=5, base_col=DRIP_SHADE, mid_col=ICE_MID, tip_col=ICE_TIP)
        ic2_top = h_base.lerp(h_tip, 0.78) + V((s * 26, -10, -4))
        add_ice_crystal(g, ic2_top, ic2_top + V((s * 10, -2, -52)), 9, n=5, base_col=ICE_MID, mid_col=ICE_TIP, tip_col=ICE_TIP)

        # Smaller inner aqua ice crystal spike flanking the center swirl
        add_ice_crystal(g, (s * 54, 12, 804), (s * 76, 18, 882), 18, n=6)

    # Clean forward-stacked brown cartoon eyes (ZERO concentric shell bleed!)
    for s, _ in SIDES:
        eye_c = V((s * 49, -158, 678))
        look = V((s * 0.14, -0.98, 0.03))
        add_goofy_eye(
            g,
            eye_c,
            r=29.0,
            iris_col="5c2d19",
            iris_rim="2c1209",
            look_dir=look,
            side_sign=s,
            iris_scale=0.54,
            dark_pupil=0.29,
            sclera_col="ffffff",
            sclera_n=18,
            sclera_m=10,
        )
        # Thick arched friendly snowy-white furry eyebrows
        g.tube(
            [
                (s * 20, -172, 720),
                (s * 49, -175, 732),
                (s * 82, -162, 720),
                (s * 98, -148, 708),
            ],
            [11.5, 16.5, 13.0, 5.5],
            lambda t, a: tint(MINT_LIGHT, MINT_FROST, 0.35 + 0.65 * max(0.0, sin(a))),
            "Root",
            n=8,
            steps=2,
        )

    # Broad rounded dark slate-teal bear nose with soft highlight & nostrils
    g.egg(
        (0, -176, 650),
        (28, 17, 15.5),
        lambda q: tint(NOSE_DARK, NOSE_BASE, smooth(0.35 + 0.6 * q.z)),
        "Root",
        n=12,
        m=7,
    )
    g.egg((-6, -189, 656), (12, 5.5, 4.5), NOSE_HI, "Root", n=8, m=4)
    for s, _ in SIDES:
        g.drop((s * 12, -189, 646), (4.5, 3.5, 3.5), NOSE_DARK, "Root")

    # Wide joyful open smile
    g.egg((0, -158, 613), (66, 26, 26), MOUTH_IN, "Root", n=14, m=7)
    g.egg(
        (0, -168, 601),
        (38, 18, 12.5),
        lambda q: tint(TONGUE_MID, TONGUE_HI, smooth(0.3 + 0.6 * q.z - 0.3 * q.y)),
        "Root",
        n=10,
        m=5,
    )
    g.tube(
        [(-68, -148, 631), (-38, -174, 621), (0, -181, 618), (38, -174, 621), (68, -148, 631)],
        [5.5, 7.0, 7.0, 7.0, 5.5],
        MOUTH_LIP,
        "Root",
        n=7,
        steps=2,
    )
    g.tube([(-30, -172, 597), (0, -176, 595), (30, -172, 597)], [5.5, 6.0, 5.5], "f5efe4", "Root", n=5, steps=2)
    for s, _ in SIDES:
        g.cone((s * 38, -172, 600), (s * 44, -176, 626), 9.5, 2.0, WHITE, "Root", n=6)


def build_shoulders_and_spikes(g):
    """Draped snow-white shoulder frosting capes with smooth bulbous drips, ice spikes & proud sprinkles."""
    for s, _ in SIDES:
        sh_c = V((s * 204, 2, 520))
        g.egg(
            sh_c,
            (96, 94, 78),
            lambda q: tint(DRIP_SHADE, DRIP_TOP, smooth(0.3 + 0.7 * q.z)),
            "Root",
            n=16,
            m=9,
            shape=0.92,
        )
        # Smooth bulbous melted-icing drip lobes hanging over upper arm, chest & back
        drips = [
            ((s * 165, -70, 514), (s * 168, -76, 466), 24, 18),
            ((s * 212, -68, 502), (s * 224, -74, 444), 26, 20),
            ((s * 254, -28, 494), (s * 274, -32, 438), 26, 18),
            ((s * 262, 26, 496), (s * 282, 30, 446), 25, 18),
            ((s * 212, 74, 508), (s * 224, 82, 456), 24, 18),
        ]
        for top, bot, rw, rd in drips:
            add_icing_drip(g, top, bot, rw, rd, out_dir=(s * 0.6, -0.4 if top[1] < 0 else 0.4, 0), n=7)

        # Twin faceted aqua ice crystal spikes jutting out of each shoulder cape
        add_ice_crystal(g, (s * 216, 4, 558), (s * 300, 12, 684), 37, n=6)
        add_ice_crystal(g, (s * 248, -8, 526), (s * 324, -4, 590), 23, n=6)

        # Proud colorful sprinkles sitting cleanly ON TOP of the shoulder cape surface
        sprinkle_specs = [
            ((s * 162, -76, 566), (s * 13, 3, 9)),
            ((s * 198, -90, 554), (s * 11, -3, -12)),
            ((s * 238, -74, 544), (s * 14, 5, 8)),
            ((s * 182, -93, 522), (s * 12, -3, -9)),
            ((s * 276, -50, 514), (s * 6, 13, -8)),
            ((s * 218, -70, 582), (s * 14, 3, -7)),
            ((s * 162, -48, 594), (s * 13, 5, 7)),
            ((s * 182, 84, 562), (s * 13, -4, 8)),
            ((s * 240, 76, 542), (s * 12, 5, -9)),
        ]
        for idx, (pos, dv) in enumerate(sprinkle_specs):
            add_sprinkle_pill(
                g,
                pos,
                dv,
                POP_SPRINKLES[(idx + (0 if s < 0 else 2)) % len(POP_SPRINKLES)],
                r=5.0,
                n=5,
            )


def build_arms_and_hands(g):
    # ── Right Arm (-X, viewer's left): hanging powerfully with open wafer hand ──
    g.tube(
        [V((-206, 4, 502)), V((-262, -12, 412)), V((-292, -32, 314)), V((-272, -56, 232))],
        [78, 82, 74, 58],
        lambda t, a: tint(MINT_SHADE, MINT_LIGHT, smooth(0.3 + 0.65 * max(0.0, -sin(a)) * 0.6 + 0.3 * (1 - t))),
        "Root",
        n=12,
        steps=2,
    )
    # Soft tucked outer sleeve fur tufts along right arm
    for b, t, rw, rd in [
        ((-266, -12, 444), (-328, -22, 358), 42, 30),
        ((-288, -28, 360), (-346, -42, 274), 40, 28),
        ((-282, -46, 280), (-324, -62, 214), 34, 26),
    ]:
        add_soft_tuft(g, b, t, rw, rd, MINT_BODY, MINT_LIGHT, out_dir=(-1, -0.25, -0.05), n=6, bend=8)

    # Right golden wafer hand
    rh_c = V((-258, -68, 192))
    rh_rot = rotation(x=12, y=-14, z=10)
    g.egg(
        rh_c,
        (56, 46, 54),
        lambda q: tint(WAFER_DARK, WAFER_LIGHT, smooth(0.45 + 0.45 * q.z - 0.3 * q.y)),
        "Root",
        n=14,
        m=9,
        rot=rh_rot,
        uv=lambda q: waffle_uv(q.x, q.z, span=88.0),
    )
    r_fingers = [
        (V((-296, -78, 178)), V((-310, -96, 148)), V((-304, -108, 130)), V((-286, -112, 120)), 18, 10),
        (V((-272, -88, 162)), V((-280, -106, 130)), V((-270, -118, 112)), V((-248, -118, 106)), 20, 11),
        (V((-244, -88, 160)), V((-244, -106, 128)), V((-232, -116, 112)), V((-212, -112, 108)), 19, 10.5),
        (V((-214, -76, 188)), V((-196, -92, 168)), V((-192, -100, 152)), V((-202, -98, 138)), 19, 10),
    ]
    for fb, fm, cm, ct, fr, cr in r_fingers:
        g.tube([fb, fm], [fr, fr * 0.78], lambda t, a: tint(WAFER_DARK, WAFER_LIGHT, 0.55 - 0.25 * t), "Root", n=7)
        add_claw(g, fm, cm, ct, cr, n=5)

    # ── Left Arm (+X, viewer's right): bent forward gripping the tall popsicle ──
    g.tube(
        [V((206, 4, 502)), V((262, -18, 422)), V((308, -62, 378)), V((342, -104, 404))],
        [76, 78, 70, 56],
        lambda t, a: tint(MINT_SHADE, MINT_LIGHT, smooth(0.32 + 0.6 * max(0.0, -sin(a)) * 0.6)),
        "Root",
        n=12,
        steps=2,
    )
    # Visible shaggy hanging elbow/sleeve fur tufts off raised left arm (iconic ref detail!)
    for b, t, rw, rd in [
        ((268, -18, 406), (294, -26, 294), 40, 28),
        ((312, -52, 368), (336, -68, 266), 36, 26),
        ((352, -78, 386), (382, -96, 298), 32, 24),
        ((326, -34, 418), (364, -46, 336), 30, 22),
    ]:
        add_soft_tuft(g, b, t, rw, rd, MINT_BODY, MINT_FROST, out_dir=(1, -0.25, -0.15), n=6, bend=7)

    # Popsicle grip coordinate anchor
    stick_bot = V((308, -122, 16))
    stick_top = V((398, -122, 562))
    grip_pos = stick_bot.lerp(stick_top, 0.72)
    stick_tilt = degrees(atan2(stick_top.x - stick_bot.x, stick_top.z - stick_bot.z))
    grip_rot = rotation(y=stick_tilt)

    # Left wafer palm behind/outer side of stick
    g.egg(
        grip_pos + grip_rot @ V((20, 18, 2)),
        (52, 46, 56),
        lambda q: tint(WAFER_DARK, WAFER_LIGHT, smooth(0.45 + 0.45 * q.z - 0.3 * q.y)),
        "Root",
        n=14,
        m=9,
        rot=grip_rot,
        uv=lambda q: waffle_uv(q.x, q.z, span=88.0),
    )
    # 4 curled wafer fingers wrapping around FRONT of stick with dark claws
    for idx, dz in enumerate([-32, -11, 10, 31]):
        f_wrap_r = grip_pos + grip_rot @ V((26, -6, dz))
        f_wrap_f = grip_pos + grip_rot @ V((6, -28, dz))
        f_wrap_l = grip_pos + grip_rot @ V((-18, -22, dz))
        g.tube(
            [f_wrap_r, f_wrap_f, f_wrap_l],
            [14.5, 13.5, 11.5],
            lambda t, a: tint(WAFER_DARK, WAFER_LIGHT, 0.48 + 0.25 * max(0.0, -sin(a))),
            "Root",
            n=7,
        )
        add_claw(
            g,
            f_wrap_l,
            grip_pos + grip_rot @ V((-31, -12, dz - 2)),
            grip_pos + grip_rot @ V((-34, 4, dz - 6)),
            8.0 if idx in (1, 2) else 7.2,
            n=5,
        )
    t_b = grip_pos + grip_rot @ V((-16, 16, 36))
    t_m = grip_pos + grip_rot @ V((-26, -4, 46))
    t_e = grip_pos + grip_rot @ V((-14, -22, 48))
    g.tube([t_b, t_m, t_e], [16, 14, 11], WAFER_MID, "Root", n=6)
    add_claw(g, t_e, grip_pos + grip_rot @ V((-4, -28, 44)), grip_pos + grip_rot @ V((6, -24, 38)), 7.5, n=5)

    return stick_bot, stick_top, grip_rot


def build_popsicle(g, stick_bot, stick_top, pop_rot):
    """Tall fluted mint popsicle with bulbous cream-icing drips & colorful sprinkles."""
    axis_up = (stick_top - stick_bot).normalized()
    add_helical_stick(g, stick_bot, stick_top, radius=18.5, n=10, segs=16, turns=9.0)
    g.egg(stick_bot, (16.5, 16.5, 10.0), "d99588", "Root", n=8, m=5, rot=pop_rot)

    pop_c = stick_top + axis_up * 104.0
    g.box(pop_c, (132, 62, 224), 28, POP_MINT, "Root", rot=pop_rot)

    # Two crisp recessed vertical flutes + bright central rib on front & back
    for s_face in (-1, 1):
        for dx in (-26, 26):
            g.egg(
                pop_c + pop_rot @ V((dx, s_face * 29.0, -8)),
                (14.5, 6.5, 74),
                POP_FLUTE,
                "Root",
                n=8,
                m=5,
                rot=pop_rot,
            )
        g.egg(
            pop_c + pop_rot @ V((0, s_face * 30.0, -8)),
            (10.5, 5.5, 72),
            POP_RIM,
            "Root",
            n=8,
            m=4,
            rot=pop_rot,
        )

    # Lush creamy snow-white frosting cap dome
    g.egg(
        pop_c + pop_rot @ V((0, 0, 74)),
        (73, 40, 54),
        lambda q: tint(DRIP_SHADE, DRIP_TOP, smooth(0.35 + 0.65 * q.z)),
        "Root",
        n=16,
        m=9,
        rot=pop_rot,
    )
    # Smooth bulbous rounded cream-icing drip tongues (zero pointy shards!)
    cap_drips = [
        (-48, -28, 60, 12, 16, 13),
        (-22, -32, 58, 0, 17, 13),
        (8, -32, 60, 16, 16, 12),
        (36, -30, 58, -6, 17, 13),
        (58, -10, 60, 16, 14, 12),
        (-58, -8, 60, 22, 14, 12),
        # Back drips
        (-36, 30, 58, 6, 17, 13),
        (4, 32, 60, 20, 16, 12),
        (38, 28, 58, 2, 17, 13),
    ]
    for dx, dy, z_top, z_bot, rw, rd in cap_drips:
        p_top = pop_c + pop_rot @ V((dx, dy, z_top))
        p_bot = pop_c + pop_rot @ V((dx, dy * 1.03, z_bot))
        add_icing_drip(g, p_top, p_bot, rw, rd, out_dir=pop_rot @ V((0, -1 if dy < 0 else 1, 0)), n=7)

    # Subtle bottom glossy mint-frost drips
    for dx, z_bot in [(-34, -132), (34, -138), (50, -126)]:
        p_top = pop_c + pop_rot @ V((dx, -10, -104))
        p_bot = pop_c + pop_rot @ V((dx, -10, z_bot))
        add_icing_drip(g, p_top, p_bot, 9.5, 8.0, col_top=POP_MINT, col_bot=POP_RIM, out_dir=pop_rot @ (-Y), n=6)

    # Pastel sprinkles across top dome of popsicle (front, crown, back)
    pop_sp_coords = [
        (-32, -31, 96), (-10, -36, 110), (16, -35, 102), (38, -28, 92),
        (-24, -37, 76), (2, -38, 82), (26, -36, 72), (-42, -26, 68),
        (42, -24, 62), (-8, -37, 56), (18, -35, 52),
        (-16, -12, 124), (14, -8, 124), (0, 10, 122),
        (-24, 34, 90), (10, 35, 96), (30, 30, 74), (-6, 36, 66),
    ]
    for i, (dx, dy, dz) in enumerate(pop_sp_coords):
        ang = 0.7 if i % 2 == 0 else -0.65
        d_vec = pop_rot @ V((12 * cos(ang), 2, 12 * sin(ang)))
        add_sprinkle_pill(
            g,
            pop_c + pop_rot @ V((dx, dy, dz)),
            d_vec,
            POP_SPRINKLES[i % len(POP_SPRINKLES)],
            r=4.1,
            n=5,
        )


def build_legs_and_feet(g):
    """Short thick furry legs, plush ankle cuffs, wide grounded wafer feet & 4 claws each."""
    for s, _ in SIDES:
        g.tube(
            [(s * 106, 6, 250), (s * 116, 4, 165), (s * 124, -2, 82)],
            [78, 70, 66],
            lambda t, a: tint(MINT_SHADE, MINT_LIGHT, smooth(0.28 + 0.65 * max(0.0, -sin(a)) * 0.65)),
            "Root",
            n=12,
            steps=2,
        )
        # 6 wider plush rounded fur locks overlapping cleanly onto the wafer foot top
        for deg in [-150, -98, -46, 8, 80, 145]:
            a = radians(deg)
            rx, ry = cos(a), sin(a)
            b = V((s * 124 + rx * 52, -2 + ry * 48, 122))
            t = V((s * 124 + rx * 76, -2 + ry * 72, 62))
            add_soft_tuft(g, b, t, 36, 26, MINT_BODY, MINT_LIGHT, out_dir=(rx, ry, -0.1), n=6, bend=6)

        foot_yaw = s * 16.0
        f_rot = rotation(z=foot_yaw)
        foot_c = V((s * 132, -26, 36))
        g.egg(
            foot_c,
            (82, 96, 40),
            lambda q: tint(WAFER_DARK, WAFER_LIGHT, smooth(0.42 + 0.52 * q.z - 0.15 * q.y)),
            "Root",
            n=16,
            m=9,
            rot=f_rot,
            shape=0.86,
            uv=lambda q: waffle_uv(q.x, q.y, span=120.0),
        )
        for dx, dy, flare_x, cr in [(-52, -72, -16, 15.0), (-19, -90, -4, 16.5), (18, -90, 4, 16.5), (50, -72, 16, 14.5)]:
            cb = foot_c + f_rot @ V((dx, dy, 0))
            cb.z = 32
            cm = foot_c + f_rot @ V((dx + flare_x * 0.45, dy - 18, 0))
            cm.z = 21
            ct = foot_c + f_rot @ V((dx + flare_x * 0.85, dy - 32, 0))
            ct.z = 3
            add_claw(g, cb, cm, ct, cr, n=6)


def build_chocolate_chunks(g):
    """Bold hero dark-chocolate brownie chunks embedded neatly halfway into fur & frosting."""
    chunks = [
        # Torso chest/belly hero chunks (seated cleanly inward so never peg-like!)
        ((-90, -158, 424), (46, 22, 44), (16, 24, -18)),
        ((94, -154, 416), (40, 20, 38), (-12, 18, 30)),
        ((-98, -148, 296), (48, 22, 46), (18, -20, 12)),
        ((88, -150, 304), (40, 20, 40), (-14, 16, -24)),
        ((20, -172, 344), (26, 16, 24), (12, 30, 18)),
        ((-26, -166, 392), (18, 14, 18), (-10, 20, 10)),
        ((32, -158, 248), (22, 15, 20), (16, -16, 15)),
        ((-14, -166, 492), (22, 15, 20), (12, 10, -24)),
        # Beard / chest edge accents
        ((-78, -152, 520), (22, 14, 22), (20, 16, -12)),
        ((82, -144, 526), (20, 14, 20), (-16, 14, 20)),
        # Forehead / crown frosting chunks
        ((30, -130, 792), (28, 18, 24), (16, 12, 20)),
        ((-54, -116, 784), (22, 16, 20), (-14, 22, -16)),
        # Shoulder frosting chunks (balanced neatly beside sprinkles)
        ((-202, -72, 558), (22, 14, 22), (18, -16, 24)),
        ((216, -66, 552), (22, 14, 22), (-16, 20, -18)),
        # Right arm (-X) prominent chunk angled toward front-outer face
        ((-304, -84, 362), (42, 28, 42), (14, 32, 36)),
        ((-284, -96, 276), (26, 20, 26), (-12, 22, 14)),
        # Left arm (+X)
        ((312, -72, 412), (26, 18, 26), (12, -28, 18)),
        # Legs
        ((-134, -70, 164), (32, 20, 30), (12, -22, 14)),
        ((134, -68, 174), (32, 20, 30), (-14, 20, -12)),
        # Back (neatly embedded halfway into back curve, clearly visible from rear!)
        ((0, 182, 434), (48, 28, 44), (16, 16, 28)),
        ((-108, 158, 344), (40, 28, 38), (-12, 26, 18)),
        ((112, 156, 354), (40, 28, 38), (18, -18, -22)),
        ((-54, 166, 284), (26, 20, 24), (12, -22, 16)),
        ((62, 146, 518), (26, 20, 24), (-14, 20, -14)),
    ]
    for pos, size, ang in chunks:
        add_choco_chunk(g, pos, size, rotation(*ang))


def build():
    g = GauTuyet("gau_tuyet", unit=0.001, triangle_budget=18000)

    build_torso_and_back(g)
    build_beard(g)
    build_head_and_face(g)
    build_shoulders_and_spikes(g)
    stick_bot, stick_top, pop_rot = build_arms_and_hands(g)
    build_popsicle(g, stick_bot, stick_top, pop_rot)
    build_legs_and_feet(g)
    build_chocolate_chunks(g)

    g.export_showcase(target_height=940, ground=True)


if __name__ == "__main__":
    build()
