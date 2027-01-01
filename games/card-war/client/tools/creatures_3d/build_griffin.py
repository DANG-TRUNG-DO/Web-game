"""Điểu Sư Kẹo / Candy Manticore (griffin) — Showcase Static 3D Model v2 (3-star XL_size).

Zero-decimation build (raw_tris <= 18,000) fixing every defect found in v1 preview:
1. Grounded legs & paws: leg cores and ankles now extend solidly into broad chocolate
   paws (zero floating gap!), with sturdier lion proportions and plumper chocolate tablets.
2. Crisp diagonal waffle diamond UVs: localized coordinates passed to pastry() on wings,
   chest, biscuit flanks, and waffle-cone stinger so UVs never clamp into vertical stripes!
3. Bold protruding candy-corn spikes: pushed outward (r_in=184..198 -> r_out=298..324,
   r_base=34..38) so all 3 stepped bands (yellow -> orange -> white) pop cleanly past the fluff.
4. Softer blush cotton-candy mane: dominant warm pastel pink with subtle soft sky-blue wisps,
   fuller rear shoulder volume, snugger face recess, and flowing chest tufts.
5. Crisper rainbow lollipop face & fierce heterochromatic eyes: clean rainbow bands without
   muddy green overlap, dedicated lion-tan muzzle mask, larger cinnamon-roll ears, and
   recessed sculpted brow arcs framing vivid blue (-X) / red-orange (+X) eyes.
6. Organic caramel mantle & thicker twisted licorice tail: replaced skinny rib-like drips
   with a thick glossy scalloped caramel drape and plump varied teardrops; thickened the
   3-strand glossy licorice arch and scaled tail height harmoniously above the wings.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z), grounded at Z=0.
Right-hand rule around +X: rotation(x=-deg) tilts front UP; rotation(x=+deg) tilts front DOWN.
"""

import math
import sys
from math import atan2, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_showcase import (
    CHOCO_BASE,
    CHOCO_DARK,
    CandyShowcase,
    V,
    WHITE,
    X,
    Y,
    Z,
    add_candy_corn,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sharp_tooth,
    add_sprinkle_pill,
    add_twisted_rope,
    angles,
    basis_from_forward,
    pastry,
    rotation,
    smooth,
    tint,
)
from candy_sculpt import SIDES, SPRINKLES

# Reference-matched palette for Điểu Sư Kẹo (griffin_x.png)
WAFER_GOLD = "f8d084"
WAFER_WARM = "e9bc70"
CREAM_LAYER = "fff3db"

SPONGE_GOLD = "f2c37a"
SPONGE_SHADE = "d99e52"

CARAMEL_TOP = "f0a648"
CARAMEL_MID = "d6812c"
CARAMEL_DK = "a35418"

MANE_PINK = "f9b6cc"
MANE_PINK_HI = "ffdae7"
MANE_PINK_SHADE = "e58faa"
MANE_BLUE = "cce1f7"
MANE_BLUE_HI = "e4f0fc"

LION_TAN = "e6bc7c"
LION_TAN_DK = "ba8340"
LION_CHIN = "f2d9ac"
NOSE_DARK = "3a1c12"
MOUTH_DARK = "49121c"
MOUTH_MID = "6e202c"
TONGUE_PINK = "ea6f84"
TONGUE_HI = "ff9eb0"

CHOC_BONE = "552a1b"
CHOC_BONE_LT = "7c4329"
CHOC_PAW = "5e311f"
CHOC_PAW_LT = "7e462d"
CHOC_PAW_DK = "3e1c11"

LICORICE_A = "322d3b"
LICORICE_B = "443d50"
LICORICE_C = "554d63"
LICORICE_SHADE = "1d1924"

MACE_ORANGE = "f68726"
MACE_DEEP = "df5626"
MACE_GOLD = "ffd340"
MACE_CREAM = "fff2c6"
SPIKE_CORAL = "e85c3c"
SPIKE_PEACH = "ffab70"
SPIKE_TIP = "ffecd8"

CLAW_IVORY = "f6dfb3"
CLAW_BASE = "c99d62"


def local_pastry(x, y, step, holes=False):
    """Wrap-safe diagonal wafer/biscuit UV mapping centered around (0, 0).
    Uses modulo/folding along Y only when needed? Better: keep step big enough that
    all centered local coordinates stay inside the texture band [-0.128, +0.128]
    with crisp visible diamonds!"""
    # Note: in Confection texture, 16 repeats across V=1.0 -> 0.256 band holds ~4.1 diamond cells.
    # For crisp visible diamonds across a 400mm wing or torso, divide by (16 * step).
    u = 0.5 + x / (16.0 * step)
    v_off = max(-0.124, min(0.124, y / (16.0 * step)))
    v = (0.65 if holes else 0.32) + v_off
    return (u, v)


def add_lollipop_face_col(q):
    """Crisp radial rainbow lollipop bands over forehead & cheeks, with a clean
    warm golden lion-tan fur mask over the central brow ridge, nose bridge & muzzle."""
    # Shift swirl center slightly to nose bridge so stripes fan cleanly across upper face
    ang = atan2(q.z + 0.08, q.x)
    rad = sqrt(q.x * q.x + (q.z + 0.08) ** 2)
    # Rotate swirl slightly so forehead displays vivid coral-pink, sunny yellow & sky blue
    swirl = ang + rad * 1.15 - 0.85
    palette = [
        "f25c78",  # coral pink-red
        "ffd84d",  # sunny yellow
        "58c8f2",  # sky blue
        "fff5e2",  # warm cream
        "ff8e42",  # tangerine orange
        "f25c78",  # coral repeat for rich warm upper face (mint moved off forehead)
    ]
    t = ((swirl + pi) / tau) * len(palette)
    idx = int(t) % len(palette)
    nxt = (idx + 1) % len(palette)
    frac = t - int(t)
    rainbow = tint(palette[idx], palette[nxt], smooth((frac - 0.86) / 0.14))

    # Tight lion-tan fur mask strictly over the lower snout/muzzle and nose bridge
    # (keeps forehead & cheeks vivid crisp rainbow stripes!)
    bridge_w = smooth(1.0 - abs(q.x) * 3.1) * smooth((0.12 - q.z) * 2.8)
    lower_muzzle = smooth((-0.34 - q.z) * 3.2) * smooth(1.0 - abs(q.x) * 1.4)
    tan_mask = max(bridge_w * 0.90, lower_muzzle * 0.88)
    tan_col = tint(LION_TAN_DK, LION_TAN, smooth(0.65 - q.z * 0.45))
    return tint(rainbow, tan_col, tan_mask)


def add_wing_bay(g, apex, p1, p2, thick=15.0, bow=24.0, scallop=0.22, nu=4, nv=3, side_sign=1):
    """Watertight solid curved wing membrane bay spanning apex -> concave edge (p1 -> p2).
    Uses centered local UV coordinates so waffle diamonds render crisply without clamping."""
    apex, p1, p2 = V(apex), V(p1), V(p2)
    e1 = p1 - apex
    e2 = p2 - apex
    nrm = e1.cross(e2)
    if nrm.length < 1e-4:
        return
    nrm.normalize()
    if nrm.y > 0.0:
        nrm = -nrm

    # Wing center reference for crisp non-clamped waffle diamond UV
    uv_cx = side_sign * 340.0
    uv_cz = 600.0

    def bay_pos(u, v):
        edge = p1.lerp(p2, v)
        mid_dip = sin(pi * v)
        edge_pull = (apex - edge) * (scallop * mid_dip)
        pt = apex.lerp(edge + edge_pull, u)
        # Gentle rearward aerodynamic camber
        pt += nrm * (-bow * sin(pi * u) * (0.45 + 0.55 * mid_dip))
        return pt

    def bay_uv(pt):
        # Local coordinates centered at wing mid so v spans [-0.11, +0.11] with crisp ~8x6 diamonds!
        lx = (pt.x * side_sign) - 340.0
        lz = pt.z - uv_cz
        return local_pastry(lx, lz, 128.0, holes=False)

    front_grid, back_grid = [], []
    half_t = thick * 0.5
    for iu in range(nu + 1):
        u = 0.06 + 0.94 * (iu / nu)
        f_row, b_row = [], []
        for iv in range(nv + 1):
            v = iv / nv
            pt = bay_pos(u, v)
            col = tint(WAFER_WARM, WAFER_GOLD, smooth(0.28 + 0.72 * u - 0.14 * abs(v - 0.5)))
            uv = bay_uv(pt)
            f_row.append(g.point(pt + nrm * half_t, col, "Root", uv))
            b_row.append(g.point(pt - nrm * half_t, col, "Root", uv))
        front_grid.append(f_row)
        back_grid.append(b_row)

    for iu in range(nu):
        for iv in range(nv):
            g.faces.append((
                front_grid[iu][iv],
                front_grid[iu + 1][iv],
                front_grid[iu + 1][iv + 1],
                front_grid[iu][iv + 1],
            ))
            g.faces.append((
                back_grid[iu][iv],
                back_grid[iu][iv + 1],
                back_grid[iu + 1][iv + 1],
                back_grid[iu + 1][iv],
            ))

    for iv in range(nv):
        g.faces.append((front_grid[0][iv], front_grid[0][iv + 1], back_grid[0][iv + 1], back_grid[0][iv]))
        g.faces.append((front_grid[nu][iv], back_grid[nu][iv], back_grid[nu][iv + 1], front_grid[nu][iv + 1]))
    for iu in range(nu):
        g.faces.append((front_grid[iu][0], back_grid[iu][0], back_grid[iu + 1][0], front_grid[iu + 1][0]))
        g.faces.append((front_grid[iu][nv], front_grid[iu + 1][nv], back_grid[iu + 1][nv], back_grid[iu][nv]))


def add_claw_curved(g, base, dir_vec, length=52.0, r_base=11.0, peppermint=True, n=6):
    base = V(base)
    fwd = V(dir_vec).normalized()
    pts = [
        base,
        base + fwd * (length * 0.44) + V((0, 0, length * 0.14)),
        base + fwd * (length * 0.80) + V((0, 0, -length * 0.08)),
        base + fwd * length + V((0, 0, -length * 0.30)),
    ]
    rads = [r_base, r_base * 0.78, r_base * 0.42, 2.2]
    if peppermint:
        g.tube(pts, rads, WHITE, "Root", n=n, steps=2, stripe=24)
    else:
        g.tube(pts, rads, lambda t, a: tint(CLAW_BASE, CLAW_IVORY, smooth(t * 1.1)), "Root", n=n, steps=2)


def add_sugar_spike(g, base, tip, r_base=17.0, n=7):
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, sc, col in [
        (0.0, 1.0, SPIKE_CORAL),
        (0.32, 0.76, MACE_ORANGE),
        (0.68, 0.42, SPIKE_PEACH),
        (0.96, 0.10, SPIKE_TIP),
    ]:
        p = base.lerp(tip, f)
        r = max(1.4, r_base * sc)
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * r, col, "Root") for a in angles(n)])
    g.loft(rows)


def build_torso(g):
    """Wafer-sandwich chest + sponge-cake flanks + thick glossy scalloped caramel mantle."""
    sections = [
        (-154, 96, 258, 444, True),
        (-136, 124, 236, 466, True),
        (-62, 126, 236, 468, False),
        (28, 118, 244, 456, False),
        (126, 120, 254, 448, False),
        (206, 112, 266, 434, False),
        (234, 84, 286, 412, False),
    ]
    n_ring = 12
    rows = []
    for y, hw, zb, zt, is_chest in sections:
        zc = (zb + zt) * 0.5
        hh = (zt - zb) * 0.5
        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            sx = math.copysign(abs(ca) ** 0.56, ca) * hw
            sz = math.copysign(abs(sa) ** 0.56, sa) * hh
            pz = zc + sz
            if is_chest:
                col = WAFER_GOLD
                uv = local_pastry(sx, pz - 350.0, 56.0, holes=False)
            elif y >= 220:
                # Keep rear cap strictly plain warm biscuit so UV never crosses rainbow/wafer bands
                col = SPONGE_GOLD
                uv = (0.5, 0.07)
            else:
                col = tint(SPONGE_SHADE, SPONGE_GOLD, smooth((pz - zb) / (zt - zb)))
                uv = local_pastry(y - 35.0, pz - 350.0, 64.0, holes=True)
            row.append(g.point((sx, y, pz), col, "Root", uv))
        rows.append(row)
    g.loft(rows)

    # Separate clean cream wafer sandwich stripe along bottom belly & chest
    g.box((0, 32, 248), (222, 360, 26), 10, CREAM_LAYER, "Root")

    # Crisp beveled front waffle chest plate + cream sandwich border
    g.box(
        (0, -148, 344),
        (220, 36, 176),
        12,
        WAFER_GOLD,
        "Root",
        rot=rotation(x=-6),
        uv=lambda q: local_pastry(q.x, q.z, 54.0, holes=False),
    )
    g.box((0, -146, 250), (210, 40, 26), 8, CREAM_LAYER, "Root")

    # Thick glossy amber caramel mantle draped over back & rump
    g.egg(
        (0, 42, 434),
        (136, 212, 66),
        lambda q: tint(CARAMEL_MID, CARAMEL_TOP, smooth(q.z * 1.1 + 0.35)),
        "Root",
        12,
        6,
    )
    g.egg(
        (0, 188, 408),
        (118, 76, 62),
        lambda q: tint(CARAMEL_MID, CARAMEL_TOP, smooth(q.z + 0.35)),
        "Root",
        10,
        5,
    )
    # Clean warm biscuit rump cap covering rear seam completely
    g.egg((0, 214, 344), (96, 44, 72), SPONGE_GOLD, "Root", 10, 5)
    # Thick organic caramel edge blobs & plump varied teardrops hugging both flanks
    for s, _ in SIDES:
        drip_specs = [
            (-36, 408, 32, 42, 36),
            (18, 404, 34, 44, 68),
            (78, 398, 32, 44, 40),
            (138, 392, 36, 46, 62),
        ]
        for dy, dz, rx, ry, dlen in drip_specs:
            g.egg(
                (s * 116, dy, dz - dlen * 0.25),
                (rx, ry, dlen * 0.72 + 24),
                lambda q: tint(CARAMEL_DK, CARAMEL_TOP, smooth(q.z * 0.75 + 0.45)),
                "Root",
                7,
                4,
            )


def build_leg(g, s, is_front, shoulder_pt, knee_pt, ankle_pt, paw_pt):
    """Chunky articulated chocolate-bar lion leg solidly anchored into its broad paw (ZERO gap)."""
    sh, kn, ak, pw = map(V, (shoulder_pt, knee_pt, ankle_pt, paw_pt))
    paw_anchor = V((pw.x, pw.y, 34))

    # Broad caramel glaze shoulder / haunch cap with 2 soft overlapping drips
    cap_r = (66, 80, 62) if is_front else (68, 88, 66)
    g.egg(
        sh + V((s * 10, 4, 18)),
        cap_r,
        lambda q: tint(CARAMEL_MID, CARAMEL_TOP, smooth(q.z * 0.9 + 0.35)),
        "Root",
        10,
        6,
    )
    g.egg(sh + V((s * 50, -18, -18)), (28, 32, 42), CARAMEL_MID, "Root", 7, 4)
    g.egg(sh + V((s * 50, 24, -26)), (28, 34, 52), CARAMEL_MID, "Root", 7, 4)

    # Solid continuous inner dark-chocolate leg core extending ALL THE WAY into paw_anchor!
    g.tube([sh, kn, ak, paw_anchor], [50, 46, 42, 40], CHOCO_DARK, "Root", n=6, steps=2)
    g.egg(kn, (44, 46, 38), CHOCO_BASE, "Root", 7, 4)
    g.egg(ak, (40, 42, 32), CHOCO_BASE, "Root", 7, 4)

    def place_segment_tablets(p_top, p_bot, count, width_y, width_x):
        seg = p_bot - p_top
        seg_len = seg.length
        tang = seg.normalized()
        up_l = -tang
        right_l = Y.cross(up_l).normalized()
        fwd_l = up_l.cross(right_l).normalized()
        rot_l = Matrix((right_l, fwd_l, up_l)).transposed()
        cell_h = (seg_len * 0.96) / count
        for i in range(count):
            frac = 0.08 + 0.86 * ((i + 0.5) / count)
            c = p_top.lerp(p_bot, frac)
            # Front tablet (facing -Y)
            add_chocolate_tablet(
                g,
                c + fwd_l * 34,
                rot_l,
                width_x,
                cell_h * 0.92,
                depth=16,
                normal_axis="y",
                normal_sign=1,
            )
            # Outer side tablet (facing s * X)
            add_chocolate_tablet(
                g,
                c + right_l * (s * 34),
                rot_l,
                width_y,
                cell_h * 0.92,
                depth=16,
                normal_axis="x",
                normal_sign=s,
            )
            # Rear tablet (facing +Y)
            add_chocolate_tablet(
                g,
                c - fwd_l * 32,
                rot_l,
                width_x * 0.92,
                cell_h * 0.92,
                depth=13,
                normal_axis="y",
                normal_sign=-1,
            )

    if is_front:
        place_segment_tablets(sh, kn, 2, 70, 72)
        place_segment_tablets(kn, ak, 3, 64, 68)
        # Small pink/white curved wrist spurs peeking off the back edge
        for f_off, dz in [(0.38, 6), (0.68, -4)]:
            sp_b = kn.lerp(ak, f_off) + V((s * 8, 34, dz))
            add_claw_curved(g, sp_b, (s * 0.25, 0.88, 0.34), length=38, r_base=9.0, peppermint=True, n=5)
    else:
        place_segment_tablets(sh, kn, 2, 76, 68)
        place_segment_tablets(kn, ak, 2, 62, 64)
        sp_b = kn.lerp(ak, 0.30) + V((s * 6, 34, 8))
        add_claw_curved(g, sp_b, (s * 0.2, 0.9, 0.28), length=36, r_base=8.5, peppermint=True, n=5)

    # Broad dark-chocolate lion paw planted cleanly flat on Z=0
    paw_c = V((pw.x, pw.y, 40))
    g.egg(paw_c, (58, 66, 40), CHOC_PAW, "Root", 10, 5)
    g.box((pw.x, pw.y - 6, 16), (96, 106, 32), 14, CHOC_PAW_DK, "Root")

    # Plump toe knuckles + sharp curved peppermint claws
    toe_offsets = [-36, -12, 12, 36] if is_front else [-29, 0, 29]
    for tx in toe_offsets:
        spread = tx * 0.012
        ty_off = -54 + abs(tx) * 0.24
        toe_pos = V((pw.x + tx, pw.y + ty_off, 28))
        g.egg(toe_pos, (20, 26, 22), CHOC_PAW_LT, "Root", 7, 4)
        claw_base = toe_pos + V((0, -18, 2))
        add_claw_curved(g, claw_base, (spread, -1.0, -0.08), length=48 if is_front else 44, r_base=11.0, peppermint=True, n=6)


def build_head_and_mane(g):
    """Lush blush cotton-candy mane (full front + back volume), bold protruding 3-band
    candy corns, sprinkles, rainbow lollipop face, cinnamon-roll ears & fierce roaring snout."""
    head_c = V((0, -198, 522))
    mane_c = V((0, -158, 534))

    # Solid layered core domes inside mane (pink dominant + soft blush-blue rear depth)
    g.egg(mane_c + V((0, 14, 4)), (168, 124, 178), MANE_PINK, "Root", 10, 6)
    g.egg(mane_c + V((0, 66, 12)), (148, 98, 152), MANE_PINK_SHADE, "Root", 10, 5)

    # Outer ring of 14 billowy cotton-candy puffs — primarily warm blush pink
    # with subtle soft sky-blue wisps on lower/outer edges (matching reference!)
    puff_count = 14
    for i in range(puff_count):
        a = tau * i / puff_count + pi * 0.5
        rx_ring = 164 + 16 * sin(a * 2.0 - pi * 0.3)
        rz_ring = 172 + 22 * max(0.0, sin(a)) - 14 * max(0.0, -sin(a))
        px = cos(a) * rx_ring
        pz = sin(a) * rz_ring
        py = -4 + 26 * (1.0 - abs(cos(a)))
        pr = 76 + 14 * (i % 2)
        is_blue_wisp = i in (5, 9)  # subtle pastel sky-blue wisps instead of harsh rings
        col_fn = (
            (lambda q: tint(MANE_BLUE, MANE_BLUE_HI, smooth(q.z * 0.7 + 0.45)))
            if is_blue_wisp
            else (lambda q: tint(MANE_PINK_SHADE, MANE_PINK_HI, smooth(q.z * 0.65 - q.y * 0.35 + 0.42)))
        )
        g.egg(mane_c + V((px, py, pz)), (pr, pr * 0.94, pr * 1.02), col_fn, "Root", 9, 5)

    # Swirling whipped cotton-candy crest curl atop the mane
    crest_pts = [
        mane_c + V((-14, -22, 192)),
        mane_c + V((8, -10, 236)),
        mane_c + V((-16, 22, 266)),
        mane_c + V((-42, 48, 250)),
    ]
    g.tube(
        crest_pts,
        [70, 56, 36, 14],
        lambda t, a: tint(MANE_PINK, MANE_PINK_HI, smooth(t * 0.8 + sin(a) * 0.3)),
        "Root",
        n=8,
        steps=2,
    )
    # Fuller rounded rear & shoulder puffs so side/back views look lush and sculptural
    for off, rad, col_a, col_b in [
        ((-88, -10, 176), (66, 60, 62), MANE_PINK, MANE_PINK_HI),
        ((86, -8, 178), (66, 60, 62), MANE_PINK, MANE_PINK_HI),
        ((-126, 62, 86), (78, 76, 78), MANE_PINK_SHADE, MANE_PINK),
        ((126, 62, 86), (78, 76, 78), MANE_PINK_SHADE, MANE_PINK),
        ((-56, 98, 134), (72, 68, 72), MANE_PINK, MANE_PINK_HI),
        ((56, 98, 134), (72, 68, 72), MANE_PINK, MANE_PINK_HI),
        ((0, 96, -24), (104, 72, 82), MANE_PINK_SHADE, MANE_BLUE_HI),
    ]:
        g.egg(
            mane_c + V(off),
            rad,
            lambda q, ca=col_a, cb=col_b: tint(ca, cb, smooth(q.z * 0.65 + 0.4)),
            "Root",
            7,
            4,
        )

    # Flowing fluffy chest beard tufts curling downward onto the wafer chest
    tuft_pts = [
        mane_c + V((-8, -42, -142)),
        mane_c + V((-2, -52, -188)),
        mane_c + V((-16, -48, -226)),
    ]
    g.tube(tuft_pts, [54, 34, 10], lambda t, a: tint(MANE_PINK_SHADE, MANE_PINK_HI, 1.0 - t * 0.45), "Root", n=7, steps=2)
    for s in (-1, 1):
        g.tube(
            [mane_c + V((s * 70, -28, -138)), mane_c + V((s * 84, -26, -180)), mane_c + V((s * 66, -22, -204))],
            [42, 26, 9],
            MANE_BLUE_HI if s == 1 else MANE_PINK,
            "Root",
            n=6,
            steps=2,
        )

    # 10 BOLD candy-corn spikes splayed symmetrically clear of the stinger cone!
    corn_specs = [
        (114, 190, 314, 36),   # upper-left crown
        (68, 192, 318, 37),    # upper-right crown (clear of center cone!)
        (42, 192, 312, 35),    # upper-mid-right
        (14, 192, 308, 35),    # mid-right
        (-12, 190, 304, 34),   # mid-lower-right
        (-42, 184, 294, 33),   # lower-right
        (-134, 182, 294, 33),  # lower-left cheek
        (166, 188, 306, 36),   # mid-left cheek
        (140, 186, 302, 34),   # upper-left cheek
        (-66, 172, 276, 30),   # bottom-right tuft
    ]
    for deg, r_in, r_out, rb in corn_specs:
        a = radians(deg)
        dir_v = V((cos(a), -0.22, sin(a))).normalized()
        base = mane_c + dir_v * r_in
        tip = mane_c + dir_v * r_out
        add_candy_corn(g, base, tip, rb, n=7)

    # Rainbow sugar sprinkles embedded flush across the fluffy front & back mane
    sprinkle_spots = [
        (-112, -70, 152, (16, 4, 8)),
        (-56, -78, 194, (18, 2, -6)),
        (12, -74, 208, (16, -2, 10)),
        (68, -72, 188, (-12, 4, 14)),
        (124, -72, 140, (8, 4, 18)),
        (158, -68, 78, (14, 2, -12)),
        (162, -64, 12, (-8, 2, 18)),
        (144, -72, -64, (14, 4, 10)),
        (104, -76, -122, (18, 2, -6)),
        (-110, -76, -116, (16, 2, 12)),
        (-152, -72, -52, (12, 2, -14)),
        (-164, -68, 22, (8, 4, 18)),
        (-154, -70, 94, (16, 2, -8)),
        (-28, -86, 166, (16, 0, 8)),
        (36, -84, 166, (16, 0, -8)),
        (98, -78, 126, (10, 4, 16)),
        (-98, -78, 126, (-12, 4, 16)),
        (0, -82, -154, (16, 2, 6)),
        (-58, -80, -140, (14, 2, -10)),
        (58, -80, -140, (14, 2, 10)),
        (-48, 114, 148, (16, -4, 10)),
        (48, 116, 138, (16, 4, -8)),
        (0, 128, 86, (18, 0, 6)),
    ]
    for i, (ox, oy, oz, dv) in enumerate(sprinkle_spots):
        add_sprinkle_pill(g, mane_c + V((ox, oy, oz)), dv, SPRINKLES[i % len(SPRINKLES)], r=5.4, n=5)

    # Prominent cinnamon-roll caramel spiral lion ears peeking proudly from upper mane corners
    for s, _ in SIDES:
        ear_c = head_c + V((s * 94, -36, 108))
        ear_rot = rotation(x=82, y=s * 10, z=-s * 18)
        g.disc(ear_c, 42, 42, 26, CARAMEL_MID, "Root", rot=ear_rot, n=12)
        spiral_pts, spiral_rads = [], []
        for k in range(11):
            t = k / 10.0
            ang = s * (t * tau * 1.45 + 0.3)
            rad = 7.0 + t * 26.0
            spiral_pts.append(ear_c + ear_rot @ V((rad * cos(ang), rad * sin(ang), -14.0)))
            spiral_rads.append(7.4 - 1.4 * t)
        g.tube(spiral_pts, spiral_rads, CHOC_BONE, "Root", n=5, steps=1)

    # Rainbow swirl lollipop lion face dome recessed snugly inside pink mane
    g.egg(head_c + V((0, -24, 0)), (118, 86, 118), add_lollipop_face_col, "Root", 20, 11)

    # Sculpted golden-tan fierce brow arcs framing eyes
    for s, _ in SIDES:
        brow_pts = [
            head_c + V((s * 12, -104, 34)),
            head_c + V((s * 44, -99, 54)),
            head_c + V((s * 78, -82, 46)),
        ]
        g.tube(brow_pts, [15, 18, 12], LION_TAN_DK, "Root", n=6, steps=2)

    # Heterochromatic glossy eyes (BLUE right/-X, RED-ORANGE left/+X)
    for s, iris_c, rim_c in [
        (-1, "26b8f7", "0f4c82"),
        (1, "f24222", "80160c"),
    ]:
        ep = head_c + V((s * 46, -90, 26))
        look = V((s * 0.22, -0.97, 0.06)).normalized()
        add_goofy_eye(
            g,
            ep,
            r=24.0,
            iris_col=iris_c,
            iris_rim=rim_c,
            look_dir=look,
            side_sign=s,
            iris_scale=0.68,
            dark_pupil=0.18,
            sclera_col="fffaff",
            sclera_n=16,
            sclera_m=9,
        )

    # Sculpted roaring lion snout, whisker pads, nose, open mouth, tongue & fangs
    g.egg(head_c + V((0, -102, -4)), (38, 42, 34), LION_TAN, "Root", 10, 6)
    for s in (-1, 1):
        g.egg(head_c + V((s * 30, -106, -30)), (32, 30, 24), LION_TAN, "Root", 9, 5)
        for wx, wz in [(s * 18, -32), (s * 30, -28), (s * 24, -40)]:
            g.drop(head_c + V((wx, -134, wz)), 3.2, NOSE_DARK, "Root")

    g.egg(head_c + V((0, -134, -8)), (25, 18, 17), NOSE_DARK, "Root", 10, 5, shape=0.82)
    g.egg(head_c + V((-7, -148, -3)), (6, 4, 4), "a67862", "Root", 6, 4)

    g.egg(head_c + V((0, -92, -62)), (48, 44, 44), MOUTH_DARK, "Root", 10, 6)
    g.egg(head_c + V((0, -106, -48)), (40, 26, 16), MOUTH_MID, "Root", 9, 4)

    g.egg(head_c + V((0, -94, -92)), (44, 46, 24), LION_TAN_DK, "Root", 10, 5)
    g.egg(head_c + V((0, -110, -102)), (36, 30, 16), LION_CHIN, "Root", 8, 4)

    tongue_pts = [
        head_c + V((0, -78, -72)),
        head_c + V((0, -108, -76)),
        head_c + V((0, -124, -84)),
    ]
    g.tube(
        tongue_pts,
        [(24, 12), (25, 11), (18, 9)],
        lambda t, a: tint(TONGUE_PINK, TONGUE_HI, smooth(sin(a) * 0.6 + 0.4)),
        "Root",
        n=7,
        steps=2,
    )

    for s in (-1, 1):
        add_sharp_tooth(g, head_c + V((s * 28, -122, -38)), head_c + V((s * 25, -126, -68)), 9.5, n=6)
        add_sharp_tooth(g, head_c + V((s * 24, -118, -84)), head_c + V((s * 22, -122, -62)), 8.2, n=6)
    for ix in [-12, -4, 4, 12]:
        add_sharp_tooth(g, head_c + V((ix, -125, -36)), head_c + V((ix, -126, -48)), 4.2, n=5)
        add_sharp_tooth(g, head_c + V((ix, -118, -86)), head_c + V((ix, -119, -76)), 3.8, n=5)


def build_wings(g):
    """Majestic wide-swept bat/dragon waffle wings with crisp diamond waffle UV."""
    for s, _ in SIDES:
        sh = V((s * 96, -34, 430))
        elbow = V((s * 258, 28, 704))
        mid_lead = V((s * 432, 84, 818))
        tip = V((s * 590, 132, 844))
        f1 = V((s * 532, 144, 608))
        f2 = V((s * 402, 132, 488))
        f3 = V((s * 258, 114, 404))
        root_low = V((s * 108, 68, 388))

        add_wing_bay(g, elbow, tip, f1, thick=15, bow=26, scallop=0.22, nu=4, nv=3, side_sign=s)
        add_wing_bay(g, elbow, f1, f2, thick=15, bow=24, scallop=0.24, nu=4, nv=3, side_sign=s)
        add_wing_bay(g, elbow, f2, f3, thick=15, bow=22, scallop=0.24, nu=4, nv=3, side_sign=s)
        add_wing_bay(g, elbow, f3, root_low, thick=15, bow=18, scallop=0.20, nu=3, nv=3, side_sign=s)

        # Bold dark chocolate bone frame
        g.tube([sh, sh.lerp(elbow, 0.52) + V((0, 10, -16)), elbow], [34, 28, 24], CHOC_BONE, "Root", n=7, steps=2)
        g.tube([elbow, mid_lead, tip], [25, 19, 9], lambda t, a: tint(CHOC_BONE, CHOC_BONE_LT, smooth(sin(a) * 0.5 + 0.3)), "Root", n=7, steps=2)
        g.egg(elbow, (28, 26, 26), CHOC_BONE_LT, "Root", 8, 5)
        add_claw_curved(g, elbow + V((0, -8, 12)), (s * 0.14, -0.22, 1.0), length=88, r_base=15.0, peppermint=False, n=6)

        for fpt in (f1, f2, f3):
            mid = elbow.lerp(fpt, 0.52) + V((0, -8, 14))
            g.tube([elbow, mid, fpt], [16, 12, 7], CHOC_BONE, "Root", n=6, steps=2)
        g.tube([sh, root_low], [20, 15], CHOC_BONE, "Root", n=6, steps=1)
        g.tube([elbow, root_low], [14, 10], CHOC_BONE, "Root", n=6, steps=2)


def build_tail(g):
    """Chunky high-arching 3-strand twisted glossy licorice tail + hard-candy mace + waffle stinger."""
    tail_path = [
        (0, 198, 382),
        (0, 326, 424),
        (0, 412, 536),
        (0, 434, 692),
        (0, 382, 858),
        (0, 250, 976),
        (0, 96, 1006),
        (0, -48, 944),
        (0, -132, 872),
    ]
    tail_rads = [52, 50, 47, 44, 41, 38, 35, 31, 27]
    add_twisted_rope(
        g,
        tail_path,
        tail_rads,
        [LICORICE_A, LICORICE_B, LICORICE_C],
        turns=6.5,
        steps=3,
        n=5,
        shade_col=LICORICE_SHADE,
    )

    mace_c = V((0, -162, 846))
    stinger_dir = V((0, -0.84, -0.54)).normalized()
    mace_rot, right_v, up_v, fwd_v = basis_from_forward(stinger_dir)

    def mace_col(q):
        band = q.z * 0.8 + q.x * 0.55
        if abs(band) < 0.16:
            return MACE_CREAM
        if abs(band) < 0.34:
            return MACE_GOLD
        return tint(MACE_DEEP, MACE_ORANGE, smooth(q.z * 0.8 + 0.5))

    g.egg(mace_c, (74, 74, 74), mace_col, "Root", 14, 8, rot=mace_rot)
    g.ring(mace_c, 73, 10, MACE_GOLD, "Root", rot=mace_rot, n=12, m=5)

    for i in range(6):
        a = tau * i / 6.0 + pi / 6.0
        d = (cos(a) * right_v + sin(a) * up_v).normalized()
        add_sugar_spike(g, mace_c + d * 62, mace_c + d * 128, r_base=18.0, n=6)
    d_rear = (-fwd_v * 0.35 + up_v * 0.94).normalized()
    add_sugar_spike(g, mace_c + d_rear * 62, mace_c + d_rear * 116, r_base=16.0, n=6)

    g.ring(mace_c + fwd_v * 60, 44, 11, MACE_ORANGE, "Root", rot=mace_rot, n=12, m=6)

    cone_pts = [mace_c + fwd_v * (54 + 174 * f) for f in (0.0, 0.33, 0.66, 1.0)]
    cone_rads = [44, 31, 17, 3.5]
    first = len(g.pts)
    g.tube(cone_pts, cone_rads, WAFER_GOLD, "Root", n=12, steps=1)
    for idx in range(first, len(g.pts)):
        p = g.pts[idx] / g.unit
        rel = p - mace_c
        along = rel.dot(fwd_v) - 140.0
        around = atan2(rel.dot(up_v), rel.dot(right_v))
        g.uv[idx] = local_pastry(around * 44.0, along * 1.1, 48.0, holes=False)


def build():
    g = CandyShowcase("griffin", triangle_budget=18000)

    build_torso(g)

    # 4 sturdy articulated lion legs with natural fierce stride (lowered ankles for full bar coverage)
    build_leg(g, -1, True, (-126, -112, 386), (-134, -138, 248), (-140, -176, 86), (-144, -196, 38))
    build_leg(g, 1, True, (126, -100, 386), (134, -112, 248), (140, -150, 86), (144, -170, 38))
    build_leg(g, -1, False, (-118, 164, 368), (-126, 130, 260), (-132, 210, 96), (-134, 184, 38))
    build_leg(g, 1, False, (118, 174, 368), (126, 144, 260), (132, 222, 96), (134, 196, 38))

    build_head_and_mane(g)
    build_wings(g)
    build_tail(g)

    g.export_showcase(target_height=1260, ground=True)


if __name__ == "__main__":
    build()
