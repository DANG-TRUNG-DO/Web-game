"""Cá Voi Kem (cavoikem) — Showcase Static 3D Model v4 (3-star Epic XL_size).

Rebuilt with CandyShowcase zero-decimation standard (raw_tris <= 18,000) matching
reference: assets/art/creatures/candy_creature/formatted/3star/XL_size/cavoikem_x.webp

Key fixes from v1 visual inspection:
1. Solid outward-normal lofting (`add_solid_loft`): fixed inverted winding on the whale body
   loft that caused the hollow/boat appearance on the back in v1!
2. Forehead ice-cream sandwich & waffle nose pad seated mathematically on the pink head dome
   surface (`ellipsoid_point`) so BOTH sit proudly visible instead of buried inside the head!
3. Body surface frame helper (`body_frame(t)`): every beveled chocolate bar tablet, cream seam,
   brown biscuit nape patch, and golden digestive cracker band seats directly on the true body
   surface with zero gaps and zero floating.
4. Eliminated vertical pink sausage drips on cheeks; sculpted lush scalloped pink frosting collar
   hugging the head-to-chocolate seam smoothly.
5. Enlarged chunky marshmallow upper/lower teeth (iconic big center buck teeth!) and plumper
   curved tongue flopping boldly out to the LEFT (+X) side clear of all teeth.
6. Replaced flat/buried sprinkles with mathematically surface-seated sprinkles & glossy jellybeans
   visible across ALL 5 views on the pink head, chin, and cotton-candy cloud (zero floating).
7. Thicker, wider, gracefully flared scalloped waffle pectoral fins grounded solidly at Z=0.
8. Wispy fluted cotton-candy spray jet, slightly lower/wider billowing puff cloud, tilted
   red-and-white striped blowhole straw, and form-fitting scalloped white icing fluke dips
   (eliminating the v1 hotdog bulge).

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
    CHOCO_TRENCH,
    CandyShowcase,
    add_chocolate_tablet,
    add_goofy_eye,
    add_sprinkle_pill,
    add_twisted_rope,
)

# Palette closely matched to cavoikem_x.webp
PINK_ICING = "f98db7"
PINK_HI = "ffc7dc"
PINK_DRIP = "d9608f"
PINK_CREAM = "fbd4e2"

WAFFLE_LT = "f7cc80"
WAFFLE_MID = "eab05e"
WAFFLE_RIM = "df9c4d"
WAFFLE_DK = "b67236"

BISCUIT_LIP_LT = "f5c982"
BISCUIT_LIP = "e5a75b"
BISCUIT_LIP_DK = "b87439"

CHOCO_BISCUIT_TOP = "ab6e4c"
CHOCO_BISCUIT = "8b5237"
CHOCO_BISCUIT_DK = "5a301e"

CREAM_FILL = "fff7ea"
CREAM_SHADE = "ebd9c2"

MOUTH_DARK = "481623"
MOUTH_MID = "712536"
TONGUE_LT = "ff9ab7"
TONGUE = "f2668f"
TONGUE_GROOVE = "bd315b"

COTTON_LT = "ffe0ec"
COTTON_PINK = "f7a8c6"
COTTON_SHADE = "e382a6"

MARSH_COLORS = ("ffc0d6", "fff9ee", "ffe3ed")
JELLY_COLS = [
    ("ef5872", "ffb2c0"),
    ("5cc6f0", "bdf0ff"),
    ("ffd03b", "fff2a8"),
    ("f78b36", "ffd4a6"),
    ("77d9a6", "c9ffdf"),
]

# Isotropic 1:1 square diamond waffle UV calibration (band y in [0.155, 0.485])
WAFFLE_U_HALF = 0.46
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 8.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)  # ~25.38


def waffle_uv(x, y, span=260.0):
    u = 0.5 + WAFFLE_U_HALF * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.32 + WAFFLE_V_HALF * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def biscuit_uv(x, y, span=95.0):
    u = 0.5 + 0.44 * max(-1.0, min(1.0, x / max(1.0, span)))
    v = 0.65 + 0.125 * max(-1.0, min(1.0, y / max(1.0, span)))
    return (u, v)


def ellipsoid_point(center, radii, direction, embed=0.0):
    """Exact point & outward unit normal on an ellipsoid surface along direction."""
    rx, ry, rz = radii
    d = V(direction).normalized()
    denom = sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    pt_rel = d / denom
    nrm = V((pt_rel.x / (rx * rx), pt_rel.y / (ry * ry), pt_rel.z / (rz * rz))).normalized()
    return V(center) + pt_rel - nrm * embed, nrm


def add_solid_loft(g, rows, cap=True, loop=False):
    """Loft vertex-index rows with mathematically guaranteed OUTWARD normals."""
    all_pts = [g.pts[idx] for row in rows for idx in row]
    center = sum(all_pts, V((0, 0, 0))) / len(all_pts)
    n_seg = len(rows[0])
    pairs = list(zip(rows, rows[1:] + ([rows[0]] if loop else [])))
    dot_sum = 0.0
    for a, b in pairs:
        for i in range(n_seg):
            p0, p1, p2 = g.pts[a[i - 1]], g.pts[a[i]], g.pts[b[i]]
            nrm = (p1 - p0).cross(p2 - p0)
            tri_c = (p0 + p1 + p2) / 3.0
            dot_sum += nrm.dot(tri_c - center)
    flip = dot_sum < 0.0
    for a, b in pairs:
        for i in range(n_seg):
            if flip:
                g.faces.append((a[i - 1], b[i - 1], b[i], a[i]))
            else:
                g.faces.append((a[i - 1], a[i], b[i], b[i - 1]))
    if cap and not loop:
        if flip:
            g.faces.append(tuple(rows[0]))
            g.faces.append(tuple(rows[-1][::-1]))
        else:
            g.faces.append(tuple(rows[0][::-1]))
            g.faces.append(tuple(rows[-1]))


class CaVoiKem(CandyShowcase):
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

            # Crisp 1:1 square diamond waffle pockets in band y in [0.155, 0.485]
            u = x_norm * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            edge = np.minimum(np.abs((u + v) % 1.0 - 0.5), np.abs((u - v) % 1.0 - 0.5))
            ridge = 1.0 - np.exp(-((edge / 0.13) ** 3.2))
            bevel = np.exp(-(((edge - 0.16) / 0.06) ** 2.0))
            wafer_val = np.clip(0.98 - 0.28 * ridge + 0.09 * bevel, 0.56, 1.0)
            w_zone = (y_norm > 0.155) & (y_norm < 0.485)
            pixels[w_zone, 0] = wafer_val[w_zone] ** 0.58
            pixels[w_zone, 1] = wafer_val[w_zone] ** 1.05
            pixels[w_zone, 2] = wafer_val[w_zone] ** 1.50

            # Warm golden digestive biscuit pinholes in band y in [0.505, 0.795]
            bu = x_norm * 14.0
            bv = (y_norm - 0.65) * 14.0
            bdot = ((bu % 1.0) - 0.5) ** 2 + ((bv % 1.0) - 0.5) ** 2
            cookie = np.clip(
                0.96 - 0.52 * np.exp(-bdot / 0.011) + 0.07 * np.exp(-(((np.sqrt(bdot) - 0.145) / 0.045) ** 2)),
                0.38,
                1.0,
            )
            b_zone = (y_norm > 0.505) & (y_norm < 0.795)
            pixels[b_zone, 0] = cookie[b_zone] ** 0.72
            pixels[b_zone, 1] = cookie[b_zone] ** 1.15
            pixels[b_zone, 2] = cookie[b_zone] ** 1.52

            # Clean red-and-white diagonal candy-cane / straw stripes in y > 0.82
            s_zone = y_norm > 0.82
            s_phase = (x_norm * 8.0) % 1.0
            pixels[s_zone, :3] = [1.0, 0.98, 0.94]
            red_mask = s_zone & (s_phase < 0.44)
            pixels[red_mask, :3] = [0.92, 0.25, 0.33]
            dark_edge = s_zone & (s_phase < 0.06)
            pixels[dark_edge, :3] = [0.72, 0.16, 0.24]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


def add_mirrored_candy_cane(g, base, scale=0.90, side_sign=1, r_base=14.5, stripe_period=28, tip_col="d93848"):
    """Candy cane arching up and curving cleanly OUTWARD in ±X (exact X=0 mirror)."""
    pts = [
        V((0, 0, 0)),
        V((0, 0, 48)),
        V((14, 0, 88)),
        V((40, 0, 108)),
        V((66, 0, 96)),
        V((75, 0, 68)),
    ]
    rot_pos = rotation(x=-14, y=22, z=-16)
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
        n=9,
        steps=2,
        stripe=stripe_period * scale,
    )
    g.egg(world[-1], r * 0.66, tip_col, "Root", 7, 4)


# Shared whale body spine so EVERY armor plate, cracker, and mount seats mathematically flush
BODY_SPINE = [
    V((0, -172, 306)),
    V((0, -96, 300)),
    V((0, 0, 300)),
    V((0, 112, 310)),
    V((0, 226, 338)),
    V((0, 332, 396)),
]
BODY_RADII = [
    (176, 162),
    (212, 192),
    (210, 192),
    (184, 174),
    (138, 134),
    (80, 82),
]
_BODY_PTS = spline(BODY_SPINE, 4)
_BODY_RADS = spline([V((w, h, 0)) for w, h in BODY_RADII], 4)


def body_frame(idx):
    p = _BODY_PTS[idx]
    prev = _BODY_PTS[max(0, idx - 1)]
    nxt = _BODY_PTS[min(len(_BODY_PTS) - 1, idx + 1)]
    tang = (nxt - prev).normalized()
    right = X
    up = right.cross(tang).normalized()
    if up.z < 0:
        up = -up
    rw, rh = _BODY_RADS[idx].x, _BODY_RADS[idx].y
    return p, tang, right, up, rw, rh


def body_surface(idx, theta, embed=0.0):
    """Point and outward unit normal on the whale body shell at ring idx and angle theta."""
    p, tang, right, up, rw, rh = body_frame(idx)
    ca, sa = cos(theta), sin(theta)
    # Slightly plumper belly curve, gently arched upper back
    z_mod = 1.05 if sa < 0 else 0.96
    rel = right * (rw * ca) + up * (rh * sa * z_mod)
    nrm = (right * (ca / rw) + up * (sa / (rh * z_mod))).normalized()
    return p + rel - nrm * embed, nrm, tang


def add_whale_body_loft(g):
    """Solid watertight waffle-belly / cocoa-back whale torso with guaranteed outward normals."""
    n = 24
    rows = []
    arc_len = 0.0
    for i in range(len(_BODY_PTS)):
        p, tang, right, up, rw, rh = body_frame(i)
        if i > 0:
            arc_len += (p - _BODY_PTS[i - 1]).length
        row = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            z_mod = 1.05 if sa < 0 else 0.96
            wp = p + right * (rw * ca) + up * (rh * sa * z_mod)
            if sa < -0.02:
                col = tint(WAFFLE_DK, WAFFLE_LT, smooth(sa * 0.9 + 0.95))
                uv = (
                    0.5 + 0.44 * max(-1.0, min(1.0, (arc_len - 250.0) / 290.0)),
                    0.32 + 0.138 * max(-1.0, min(1.0, ca * 0.92)),
                )
            else:
                col = tint(CHOCO_TRENCH, CHOCO_BASE, smooth(0.82 - sa * 0.35))
                uv = (0.5, 0.07)
            row.append(g.point(wp, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True, loop=False)


def place_surface_tablet(g, idx, theta, sy, sz, depth=26, embed=7.0):
    """Place a beveled chocolate tablet mathematically flush onto body_surface(idx, theta)."""
    pos, nrm, tang = body_surface(idx, theta, embed=embed)
    # Build orthonormal frame: local +X = nrm, local +Y = tang projected, local +Z = up
    y_ax = (tang - nrm * tang.dot(nrm)).normalized()
    z_ax = nrm.cross(y_ax).normalized()
    rm = Matrix((nrm, y_ax, z_ax)).transposed()
    add_chocolate_tablet(g, pos, rm, sy=sy, sz=sz, depth=depth, normal_axis="x", normal_sign=1)


def add_curved_waffle_fin(g, side_sign=1):
    """Thick chunky scalloped waffle pectoral fin attached via pink dollop & pin, grounded at Z=0."""
    # Embed pink frosting dollop & pin squarely into the lower chocolate flank
    mount, nrm, _ = body_surface(6, 0.02 if side_sign > 0 else (pi - 0.02), embed=5.0)
    mount = V((mount.x, mount.y + 10, mount.z - 52))
    g.egg(mount, (28, 30, 30), lambda q: tint(PINK_DRIP, PINK_HI, smooth(q.z * 0.6 + 0.5)), "Root", 10, 6)

    # Fin sweeps outward (±X), downward (-Z), and slightly backward (+Y) so tips ground at Z=0
    origin = V((mount.x + side_sign * 14, mount.y + 10, mount.z - 20))
    pin_end = origin + V((side_sign * 22, 8, -10))
    g.tube([mount, pin_end], [13.0, 11.5], PINK_CREAM, "Root", n=8, steps=1)
    g.egg(pin_end, (14, 14, 11), PINK_ICING, "Root", 7, 4)

    dir_len = V((side_sign * 0.62, 0.36, -0.696)).normalized()
    ref_front = V((0, -1, 0))
    dir_chord = (ref_front - dir_len * ref_front.dot(dir_len)).normalized()
    dir_norm = dir_len.cross(dir_chord).normalized()
    if dir_norm.x * side_sign < 0:
        dir_norm = -dir_norm

    length = 285.0
    stations = [
        (0.00, 58, 20),
        (0.14, 74, 23),
        (0.30, 88, 24),
        (0.46, 94, 23),
        (0.62, 88, 20),
        (0.76, 76, 17),
        (0.88, 58, 14),
        (0.96, 38, 11),
        (1.00, 18, 8),
    ]
    n_ring = 14
    rows = []
    for t, hw, ht in stations:
        bow = -18.0 * sin(t * pi)
        center = origin + dir_len * (t * length) + dir_norm * bow
        scallop = 1.0 + 0.11 * sin(t * pi * 5.0)
        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            # Scalloped crispy cookie edge on trailing (-chord) edge
            c_mod = scallop if ca < 0 else (1.0 + 0.04 * sin(t * pi * 4.0))
            lc = ca * hw * c_mod
            ln = (abs(sa) ** 0.58) * (1.0 if sa >= 0 else -1.0) * ht
            wp = center + dir_chord * lc + dir_norm * ln
            is_face = abs(sa) > 0.30
            if is_face:
                col = tint(WAFFLE_RIM, WAFFLE_LT, 0.56 + 0.44 * (1.0 - t * 0.4))
                uv = waffle_uv(t * length - length * 0.5, lc, span=152.0)
            else:
                col = WAFFLE_DK
                uv = (0.5, 0.07)
            row.append(g.point(wp, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True, loop=False)

    # Raised pink icing ring eyelet right where the pin passes onto the outer fin face
    hole_c = origin + dir_len * 36.0 + dir_norm * 18.0
    g.egg(hole_c, (20, 20, 9), PINK_HI, "Root", 10, 5)


def add_sculpted_fluke_blade(g, side_sign=1):
    """Broad double-heart waffle tail fluke with form-fitting thin scalloped white icing dip."""
    base = V((side_sign * 12, 412, 518))
    fluke_spine = [
        base + V((0, 0, 0)),
        base + V((side_sign * 78, 12, 26)),
        base + V((side_sign * 162, 24, 72)),
        base + V((side_sign * 234, 28, 134)),
        base + V((side_sign * 268, 26, 170)),
    ]
    pts = spline(fluke_spine, 2)
    chords = [68, 84, 102, 108, 102, 88, 68, 44, 18]
    thicks = [19, 18, 17, 16, 15, 13, 11, 9, 6]
    while len(chords) < len(pts):
        chords.append(chords[-1])
        thicks.append(thicks[-1])

    frames = []
    for i, p in enumerate(pts):
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        face_n = V((0, -0.82, 0.57)).normalized()
        chord = tang.cross(face_n).normalized()
        if chord.z < 0:
            chord = -chord
        face_n = chord.cross(tang).normalized()
        frames.append((p, tang, chord, face_n))

    n_ring = 14
    rows = []
    for i, (p, tang, chord, face_n) in enumerate(frames):
        t = i / max(1, len(pts) - 1)
        hw = chords[i]
        ht = thicks[i]
        row = []
        for a in angles(n_ring):
            ca, sa = cos(a), sin(a)
            lc = ca * hw * (1.10 if ca > 0 else 0.90)
            ln = (abs(sa) ** 0.58) * (1.0 if sa >= 0 else -1.0) * ht
            wp = p + chord * lc + face_n * ln
            is_face = abs(sa) > 0.28
            if is_face:
                col = tint(WAFFLE_RIM, WAFFLE_LT, 0.58 + 0.35 * (ca * 0.5 + 0.5))
                uv = waffle_uv(t * 280.0 - 140.0, lc, span=155.0)
            else:
                col = WAFFLE_DK
                uv = (0.5, 0.07)
            row.append(g.point(wp, col, "Root", uv))
        rows.append(row)
    add_solid_loft(g, rows, cap=True, loop=False)

    # Form-fitting scalloped white icing dip wrapping tightly over upper edge (ZERO hotdog bulge!)
    dip_rows = []
    for i in range(2, len(frames)):
        p, tang, chord, face_n = frames[i]
        t = (i - 2) / max(1, len(frames) - 3)
        hw = chords[i]
        ht = thicks[i]
        # Top edge reaches ca=+1.10*hw; dip drapes down over outer upper edge
        top_c = 1.12 * hw
        # Scalloped wavy lower drip line
        drip_depth = hw * (0.54 + 0.16 * sin(t * pi * 5.0))
        mid_c = top_c - drip_depth * 0.5
        half_c = drip_depth * 0.54
        dip_ht = ht + 4.8  # hugs tightly with just 4.8mm icing thickness!
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            lc = mid_c + ca * half_c
            ln = (abs(sa) ** 0.52) * (1.0 if sa >= 0 else -1.0) * dip_ht
            wp = p + chord * lc + face_n * ln
            col = tint(CREAM_SHADE, CREAM_FILL, smooth(ca * 0.5 + 0.6))
            row.append(g.point(wp, col, "Root"))
        dip_rows.append(row)
    add_solid_loft(g, dip_rows, cap=True, loop=False)

    # Embedded colorful sprinkles visible on BOTH front & back icing faces
    for idx_i, (p_idx, tilt_a) in enumerate([(3, 0.4), (5, -0.5), (7, 0.3)]):
        p, tang, chord, face_n = frames[min(len(frames) - 1, p_idx)]
        hw = chords[min(len(chords) - 1, p_idx)]
        ht = thicks[min(len(thicks) - 1, p_idx)]
        c_pos = hw * 0.80
        for f_sign in (-1, 1):
            sp = p + chord * c_pos + face_n * (f_sign * (ht + 5.2))
            sd = (tang * cos(tilt_a) + chord * sin(tilt_a)) * 20.0
            col = SPRINKLES[(idx_i * 2 + (1 if side_sign > 0 else 0) + (1 if f_sign < 0 else 0)) % len(SPRINKLES)]
            add_sprinkle_pill(g, sp, sd, col, r=4.8, n=5)


def build():
    g = CaVoiKem("cavoikem", triangle_budget=18000)
    B = "Root"

    # ── 1. SOLID WATERTIGHT WAFFLE-CONE BODY CORE ──
    add_whale_body_loft(g)

    # ── 2. HUGE PINK-FROSTED HEAD & WIDE TOOTHY MOUTH ──
    dome_c = V((0, -218, 376))
    dome_r = (212, 186, 158)
    g.egg(
        dome_c,
        dome_r,
        lambda q: tint(PINK_DRIP, PINK_HI, smooth(q.z * 0.55 + 0.48 - q.y * 0.14)),
        B,
        22,
        12,
    )

    # Smooth scalloped pink frosting rim collar hugging the head-to-chocolate seam
    # Closed torus ring (NO flat end-cap disc!) wrapping cleanly around Y=-108
    collar_rows = []
    collar_c = V((0, -108, 314))
    for a in angles(24):
        ca, sa = cos(a), sin(a)
        drip_sc = 1.0 + 0.068 * sin(9.0 * a + 0.3)
        rx = 208 * drip_sc
        rz = 190 * drip_sc
        if sa < -0.5:
            rx *= 0.90
        base_pt = collar_c + V((rx * ca, 0.0, rz * sa))
        rad_dir = V((ca, 0.0, sa)).normalized()
        row = []
        for b in angles(10):
            cb, sb = cos(b), sin(b)
            # Plump scalloped rounded frosting torus, gently elongated backward along +Y
            dy = sb * (28.0 + (12.0 * sin(9.0 * a + 0.3) if sb > 0.0 else 0.0))
            dr = cb * 22.0
            wp = base_pt + rad_dir * dr + V((0.0, dy, 0.0))
            col = tint(PINK_DRIP, PINK_HI if sb < 0.25 else PINK_ICING, smooth(sa * 0.4 + 0.6))
            row.append(g.point(wp, col, B))
        collar_rows.append(row)
    add_solid_loft(g, collar_rows, cap=False, loop=True)

    # Secondary inner pink neck filler sphere bridging head dome & body core smoothly (ZERO gap!)
    g.egg((0, -142, 326), (196, 124, 152), tint(PINK_DRIP, PINK_ICING, 0.45), B, 16, 9)

    # Upper golden biscuit lip arching high across the big cheerful grin
    upper_lip_pts = [
        V((-172, -214, 300)),
        V((-140, -326, 318)),
        V((-70, -384, 338)),
        V((0, -396, 344)),
        V((70, -384, 338)),
        V((140, -326, 318)),
        V((172, -214, 300)),
    ]
    g.tube(
        upper_lip_pts,
        [(26, 22), (31, 25), (32, 26), (32, 26), (32, 26), (31, 25), (26, 22)],
        lambda t, a: tint(BISCUIT_LIP_DK, BISCUIT_LIP_LT, smooth(sin(a) * 0.5 + 0.55)),
        B,
        n=10,
        steps=2,
    )

    # Lower golden biscuit chin lip curving wide below the grin
    lower_lip_pts = [
        V((-164, -208, 282)),
        V((-136, -310, 206)),
        V((-68, -366, 166)),
        V((0, -380, 154)),
        V((68, -366, 166)),
        V((136, -310, 206)),
        V((164, -208, 282)),
    ]
    g.tube(
        lower_lip_pts,
        [(26, 22), (32, 25), (34, 28), (35, 29), (34, 28), (32, 25), (26, 22)],
        lambda t, a: tint(BISCUIT_LIP_DK, BISCUIT_LIP_LT, smooth(sin(a) * 0.5 + 0.55)),
        B,
        n=10,
        steps=2,
    )

    # Lush pink icing brow lip overhanging cleanly right above the upper biscuit lip
    upper_glaze_pts = [
        V((-188, -220, 340)),
        V((-154, -322, 354)),
        V((-74, -378, 372)),
        V((0, -390, 376)),
        V((74, -378, 372)),
        V((154, -322, 354)),
        V((188, -220, 340)),
    ]
    g.tube(
        upper_glaze_pts,
        [(24, 22), (30, 26), (30, 24), (28, 22), (30, 24), (30, 26), (24, 22)],
        lambda t, a: tint(PINK_DRIP, PINK_HI, smooth(sin(a) * 0.55 + 0.55)),
        B,
        n=10,
        steps=2,
    )

    # Thick pink frosted chin apron hugging tightly under the lower lip
    chin_glaze_pts = [
        V((-144, -258, 190)),
        V((-98, -326, 140)),
        V((0, -352, 120)),
        V((98, -326, 140)),
        V((144, -258, 190)),
    ]
    g.tube(
        chin_glaze_pts,
        [(24, 20), (36, 28), (42, 30), (36, 28), (24, 20)],
        lambda t, a: tint(PINK_DRIP, PINK_HI, smooth(sin(a) * 0.4 + 0.52)),
        B,
        n=10,
        steps=2,
    )
    g.egg(
        (0, -248, 184),
        (170, 150, 74),
        lambda q: tint(PINK_DRIP, PINK_ICING, smooth(q.y * -0.4 + 0.55)),
        B,
        18,
        10,
    )

    # Deep dark burgundy mouth interior cavity recessed safely behind teeth
    g.egg((0, -264, 248), (146, 130, 98), lambda q: tint(MOUTH_DARK, MOUTH_MID, smooth(-q.y * 0.4 + 0.4)), B, 16, 10)

    # 6 BIG chunky rounded marshmallow UPPER teeth (huge iconic front buck teeth!)
    upper_teeth_spec = [
        (-112, -324, 294, 38, 28, 52, 48),
        (-66, -364, 298, 44, 32, 62, 22),
        (-22, -384, 302, 48, 34, 68, 6),
        (22, -384, 302, 48, 34, 68, -6),
        (66, -364, 298, 44, 32, 62, -22),
        (112, -324, 294, 38, 28, 52, -48),
    ]
    for tx, ty, tz, sw, sd, sh, yaw in upper_teeth_spec:
        g.box((tx, ty, tz), (sw, sd, sh), 10, WHITE, B, rot=rotation(x=10, z=yaw))

    # 5 Lower chunky marshmallow teeth — LEFT (+X) channel cleared cleanly for tongue!
    lower_teeth_spec = [
        (-106, -304, 206, 34, 26, 42, 42),
        (-64, -342, 190, 38, 28, 48, 20),
        (-20, -360, 182, 42, 30, 52, 6),
        (18, -362, 182, 36, 26, 46, -6),
        (118, -280, 218, 32, 24, 36, -52),
    ]
    for tx, ty, tz, sw, sd, sh, yaw in lower_teeth_spec:
        g.box((tx, ty, tz), (sw, sd, sh), 9, WHITE, B, rot=rotation(x=-12, z=yaw))

    # Plump juicy pink tongue arching boldly out over the LEFT (+X) lower lip clear of all teeth!
    tongue_spine = [
        V((6, -242, 228)),
        V((48, -296, 232)),
        V((86, -352, 208)),
        V((110, -386, 162)),
        V((114, -392, 122)),
    ]
    t_pts = spline(tongue_spine, 3)
    t_rads = spline([V((50, 26, 0)), V((56, 28, 0)), V((54, 26, 0)), V((44, 22, 0)), V((26, 13, 0))], 3)
    t_rows = []
    for i, p in enumerate(t_pts):
        t = i / max(1, len(t_pts) - 1)
        prev = t_pts[max(0, i - 1)]
        nxt = t_pts[min(len(t_pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        right = (X - tang * X.dot(tang)).normalized()
        up = tang.cross(right).normalized()
        if up.z < 0 and t < 0.7:
            up = -up
        rw, rh = t_rads[i].x, t_rads[i].y
        row = []
        for a in angles(12):
            ca, sa = cos(a), sin(a)
            groove = -0.24 * exp_approx(ca * 3.5) if sa > 0.2 else 0.0
            wp = p + right * (ca * rw) + up * ((sa + groove) * rh)
            is_groove = sa > 0.45 and abs(ca) < 0.24 and 0.15 < t < 0.85
            col = TONGUE_GROOVE if is_groove else tint(TONGUE, TONGUE_LT, smooth(sa * 0.55 + 0.45))
            row.append(g.point(wp, col, B))
        t_rows.append(row)
    add_solid_loft(g, t_rows, cap=True, loop=False)

    # ── 3. FOREHEAD CHOCOLATE ICE-CREAM SANDWICH + WAFFLE NOSE PAD (EXACT SURFACE SEATING!) ──
    sand_pos, sand_nrm = ellipsoid_point(dome_c, dome_r, (0, -0.64, 0.77), embed=-10.0)
    # Build local frame: local +Z = sand_nrm, local +X = X, local +Y = sand_nrm × X
    sand_y = sand_nrm.cross(X).normalized()
    sand_rot = Matrix((X, sand_y, sand_nrm)).transposed()
    # Bottom chocolate biscuit
    g.box(sand_pos + sand_nrm * -20, (124, 150, 20), 6, CHOCO_BISCUIT, B, rot=sand_rot, uv=lambda q: biscuit_uv(q.x, q.y, 76))
    # Thick bright vanilla cream slab
    g.box(sand_pos, (118, 144, 26), 5, CREAM_FILL, B, rot=sand_rot)
    # Top dark chocolate biscuit with pinhole cookie texture
    g.box(sand_pos + sand_nrm * 20, (124, 150, 20), 6, CHOCO_BISCUIT_TOP, B, rot=sand_rot, uv=lambda q: biscuit_uv(q.x, q.y, 76))

    # Square golden waffle nose pad tucked snugly in front of the sandwich on the lower brow
    nose_pos, nose_nrm = ellipsoid_point(dome_c, dome_r, (0, -0.95, 0.31), embed=-7.0)
    nose_y = nose_nrm.cross(X).normalized()
    nose_rot = Matrix((X, nose_y, nose_nrm)).transposed()
    g.box(nose_pos, (94, 76, 26), 6, WAFFLE_MID, B, rot=nose_rot, uv=lambda q: waffle_uv(q.x, q.y, 68))

    # ── 4. TWIN MIRROR-SYMMETRIC CANDY-CANE ANTENNAE (SEATED ON UPPER BROW!) ──
    for s, _ in SIDES:
        cane_base, _ = ellipsoid_point(dome_c, dome_r, (s * 0.44, -0.26, 0.86), embed=10.0)
        add_mirrored_candy_cane(g, cane_base, scale=0.92, side_sign=s, r_base=14.5, stripe_period=28)

    # ── 5. BULGING GOOFY MISMATCHED EYES (ZERO concentric shell bleed!) ──
    # RIGHT eye (-X): SKY BLUE iris + dark pupil
    re_pos, re_nrm = ellipsoid_point(dome_c, dome_r, (-0.72, -0.64, 0.28), embed=4.0)
    re_look = V((-0.44, -0.88, 0.14)).normalized()
    g.egg(re_pos - re_look * 18, (60, 56, 60), PINK_DRIP, B, 14, 8)
    add_goofy_eye(
        g,
        re_pos,
        r=54,
        iris_col="46acee",
        iris_rim="205991",
        look_dir=re_look,
        side_sign=-1,
        iris_scale=0.41,
        dark_pupil=0.16,
        sclera_col="fffaff",
        sclera_n=22,
        sclera_m=12,
    )

    # LEFT eye (+X): BRIGHT YELLOW iris (goofy asymmetrical stare!)
    le_pos, le_nrm = ellipsoid_point(dome_c, dome_r, (0.72, -0.64, 0.28), embed=4.0)
    le_look = V((0.46, -0.87, 0.12)).normalized()
    g.egg(le_pos - le_look * 18, (60, 56, 60), PINK_DRIP, B, 14, 8)
    add_goofy_eye(
        g,
        le_pos,
        r=54,
        iris_col="fac728",
        iris_rim="a96e14",
        look_dir=le_look,
        side_sign=1,
        iris_scale=0.39,
        dark_pupil=0.0,
        sclera_col="fffaff",
        sclera_n=22,
        sclera_m=12,
    )

    # ── 6. SURFACE-SEATED SPRINKLES ON PINK HEAD & CHIN (ZERO BURIED, ZERO FLOATING!) ──
    head_sprinkle_dirs = [
        (-0.56, -0.50, 0.66, (0.6, 0.2, 0.7)),
        (0.56, -0.50, 0.66, (-0.6, 0.2, 0.7)),
        (-0.78, -0.34, 0.52, (0.2, 0.8, 0.4)),
        (0.78, -0.34, 0.52, (-0.2, 0.8, 0.4)),
        (-0.92, -0.20, 0.34, (0.1, 0.7, -0.6)),
        (0.92, -0.20, 0.34, (-0.1, 0.7, -0.6)),
        (-0.42, 0.08, 0.90, (0.8, 0.4, 0.1)),
        (0.42, 0.08, 0.90, (-0.8, 0.4, 0.1)),
        (-0.84, -0.18, -0.05, (0.2, 0.8, 0.5)),
        (0.84, -0.18, -0.05, (-0.2, 0.8, 0.5)),
        (-0.66, -0.44, -0.14, (0.5, 0.5, -0.5)),
        (0.66, -0.44, -0.14, (-0.5, 0.5, -0.5)),
        (-0.32, -0.82, 0.48, (0.8, -0.3, 0.3)),
        (0.32, -0.82, 0.48, (-0.8, -0.3, 0.3)),
    ]
    for i, (dx, dy, dz, sv) in enumerate(head_sprinkle_dirs):
        sp, sn = ellipsoid_point(dome_c, dome_r, (dx, dy, dz), embed=0.5)
        tang = (V(sv) - sn * V(sv).dot(sn)).normalized() * 20.0
        add_sprinkle_pill(g, sp + sn * 2.5, tang, SPRINKLES[i % len(SPRINKLES)], r=5.0, n=5)

    # Chin frosting sprinkles
    chin_sprinkles = [
        (-102, -328, 126, (20, 10, 6)),
        (-44, -364, 106, (22, 2, 4)),
        (16, -366, 104, (18, -12, 4)),
        (74, -346, 114, (18, -10, 8)),
        (122, -298, 140, (12, -18, 10)),
        (-132, -288, 146, (14, 18, 10)),
    ]
    for i, (sx, sy, sz, dv) in enumerate(chin_sprinkles):
        add_sprinkle_pill(g, (sx, sy, sz), dv, SPRINKLES[(i + 1) % len(SPRINKLES)], r=4.8, n=5)

    # ── 7. CHOCOLATE BAR ARMOR + BROWN BISCUIT NAPE + GOLDEN DIGESTIVE BAND ──
    # Nape brown chocolate biscuit patch right behind blowhole collar (flush on top spine!)
    nape_p, nape_nrm, nape_t = body_surface(3, pi * 0.5, embed=12.0)
    nape_rot = Matrix((X, nape_nrm.cross(X).normalized(), nape_nrm)).transposed()
    g.box(nape_p + nape_nrm * 14, (192, 134, 34), 10, CHOCO_BISCUIT, B, rot=nape_rot, uv=lambda q: biscuit_uv(q.x, q.y, 92))
    # Pink frosting puddle & collar around the blowhole straw right on top of the nape biscuit
    g.egg(nape_p + nape_nrm * 26 + V((0, -10, 0)), (64, 56, 18), PINK_ICING, B, 12, 6)
    g.egg(nape_p + nape_nrm * 24 + V((-42, 12, -4)), (32, 32, 13), PINK_HI, B, 8, 5)
    g.egg(nape_p + nape_nrm * 24 + V((38, 18, -4)), (30, 30, 13), PINK_HI, B, 8, 5)

    # Subtle pale-pink wafer cream seam line running down both flanks between chocolate rows
    for s, _ in SIDES:
        seam_theta = 0.34 if s > 0 else (pi - 0.34)
        seam_pts = [body_surface(i, seam_theta, embed=3.0)[0] for i in [4, 7, 10, 12]]
        g.tube(seam_pts, [7.0, 7.0, 7.0, 6.5], PINK_CREAM, B, n=6, steps=1)

    # Main Chocolate Bar Armor: 3 snug columns front-to-back × 6 beveled tablets wrapping flanks & back!
    col_indices = [5, 8, 11]
    row_thetas = [0.06, 0.62, 1.18, pi - 1.18, pi - 0.62, pi - 0.06]
    for ci, idx in enumerate(col_indices):
        sy = [80, 82, 78][ci]
        sz = [88, 86, 78][ci]
        for th in row_thetas:
            place_surface_tablet(g, idx, th, sy=sy, sz=sz, depth=28, embed=9.0)

    # Golden Digestive Biscuit Band wrapping solidly behind the chocolate bar (idx=14)
    for th in [0.16, 0.88, pi * 0.5, pi - 0.88, pi - 0.16]:
        bp, bn, bt = body_surface(14, th, embed=10.0)
        by_ax = (bt - bn * bt.dot(bn)).normalized()
        bz_ax = bn.cross(by_ax).normalized()
        bm = Matrix((bn, by_ax, bz_ax)).transposed()
        g.box(
            bp + bn * 14,
            (36, 94, 108 if abs(th - pi * 0.5) > 0.2 else 118),
            9,
            BISCUIT_LT if sin(th) > 0.6 else BISCUIT,
            B,
            rot=bm,
            uv=lambda q: biscuit_uv(q.y, q.z, 70),
        )

    # Secondary narrow chocolate bar band transitioning snugly into marshmallow tail (idx=17)
    for th in [0.22, 0.96, pi * 0.5, pi - 0.96, pi - 0.22]:
        place_surface_tablet(g, 17, th, sy=62 if abs(th - pi * 0.5) > 0.2 else 66, sz=62, depth=26, embed=8.0)

    # Seamless rear tail-wrist cap sphere closing the body-to-marshmallow transition from behind
    rear_p, _, _ = body_surface(len(_BODY_PTS) - 1, pi * 0.5, embed=0.0)
    g.egg((0, 326, 392), (96, 78, 92), tint(WAFFLE_MID, CHOCO_BASE, 0.55), B, 14, 8)

    # ── 8. BLOWHOLE STRIPED STRAW & BILLOWING COTTON-CANDY SPOUT ──
    straw_p0 = V((0, -82, 480))
    straw_p1 = V((0, -48, 594))
    g.egg(straw_p0 + V((0, 0, 12)), (38, 38, 16), PINK_ICING, B, 12, 6)
    g.tube([straw_p0, straw_p1], [24, 22], WHITE, B, n=12, steps=2, stripe=30)

    # Graceful fluted wispy cotton-candy spray jet flaring smoothly INSIDE the cloud lobes
    jet_pts = [
        V((0, -48, 586)),
        V((0, -38, 636)),
        V((0, -24, 694)),
        V((0, -14, 756)),
    ]
    jet_rads = [19, 32, 72, 114]
    jet_rows = []
    for i, p in enumerate(jet_pts):
        t = i / max(1, len(jet_pts) - 1)
        row = []
        for a in angles(16):
            flute = 1.0 + 0.14 * sin(8.0 * a) * (0.25 + 0.75 * t)
            r = jet_rads[i] * flute
            wp = p + V((r * cos(a), r * sin(a) * 0.86, 0))
            col = tint(COTTON_PINK, COTTON_LT, smooth(t * 0.95))
            row.append(g.point(wp, col, B))
        jet_rows.append(row)
    add_solid_loft(g, jet_rows, cap=True, loop=False)

    # Lush wide cartoon cotton-candy cloud puff (slightly lower height for bolder whale scale!)
    puff_c = V((0, -12, 796))
    cloud_lobes = [
        (0, 0, 0, 114, 96, 86),
        (-96, -8, -18, 86, 76, 70),
        (100, -6, -14, 88, 78, 72),
        (-68, 18, 52, 76, 68, 66),
        (72, 16, 56, 78, 70, 68),
        (0, -12, 82, 86, 74, 70),
        (-138, 2, 10, 58, 54, 50),
        (142, 6, 12, 60, 54, 52),
        (0, 42, 18, 78, 64, 64),
        (-28, -42, 12, 68, 60, 56),
        (34, -40, 18, 64, 58, 54),
    ]
    for dx, dy, dz, rx, ry, rz in cloud_lobes:
        g.egg(
            puff_c + V((dx, dy, dz)),
            (rx, ry, rz),
            lambda q: tint(COTTON_SHADE, COTTON_LT, smooth(q.z * 0.55 + 0.55)),
            B,
            11,
            6,
        )

    # Glossy jellybeans & sprinkles studded cleanly on FRONT, SIDES, TOP, & BACK of cloud lobes!
    cloud_jelly_specs = [
        # (lobe_index, dir_vec)
        (9, (-0.3, -0.9, 0.2)),
        (10, (0.4, -0.9, 0.3)),
        (1, (-0.5, -0.8, 0.1)),
        (2, (0.5, -0.8, 0.2)),
        (5, (0.0, -0.6, 0.8)),
        (6, (-0.8, -0.3, 0.5)),
        (7, (0.8, -0.3, 0.5)),
        (8, (0.2, 0.9, 0.3)),
        (3, (-0.5, 0.6, 0.6)),
        (4, (0.5, 0.6, 0.6)),
    ]
    for i, (li, dv) in enumerate(cloud_jelly_specs):
        dx, dy, dz, rx, ry, rz = cloud_lobes[li]
        lc = puff_c + V((dx, dy, dz))
        jp, jn = ellipsoid_point(lc, (rx, ry, rz), dv, embed=2.0)
        cb, ch = JELLY_COLS[i % len(JELLY_COLS)]
        jm = Matrix((X if abs(jn.x) < 0.9 else Y, jn, X)).transposed()
        g.egg(jp + jn * 4, (17, 11, 11), lambda q, c0=cb, c1=ch: tint(c0, c1, smooth(q.z * 0.6 + 0.5)), B, 8, 5, rot=rotation(i * 35, i * 22, i * 47))

    cloud_sprinkle_specs = [
        (9, (-0.6, -0.7, 0.4), (1, 0, -0.5)),
        (10, (0.6, -0.7, -0.3), (-1, 0.2, 0.5)),
        (5, (-0.2, -0.8, 0.5), (0.8, 0.1, 0.6)),
        (1, (-0.8, -0.4, -0.3), (0.3, 0.7, 0.6)),
        (2, (0.8, -0.4, -0.2), (-0.4, 0.8, 0.3)),
        (8, (-0.4, 0.8, 0.4), (0.9, 0.2, -0.4)),
        (0, (0.1, 0.7, 0.7), (0.7, -0.5, 0.2)),
    ]
    for i, (li, dv, sv) in enumerate(cloud_sprinkle_specs):
        dx, dy, dz, rx, ry, rz = cloud_lobes[li]
        lc = puff_c + V((dx, dy, dz))
        sp, sn = ellipsoid_point(lc, (rx, ry, rz), dv, embed=0.5)
        tang = (V(sv) - sn * V(sv).dot(sn)).normalized() * 22.0
        add_sprinkle_pill(g, sp + sn * 3.0, tang, SPRINKLES[(i + 2) % len(SPRINKLES)], r=5.0, n=5)

    # ── 9. THICK SCALLOPED WAFFLE PECTORAL FINS (GROUNDED SOLIDLY AT Z=0) ──
    for s, _ in SIDES:
        add_curved_waffle_fin(g, side_sign=s)

    # ── 10. TWISTED PASTEL MARSHMALLOW TAIL WRIST & DOUBLE-HEART WAFFLE FLUKE ──
    # Ensure marshmallow wrist blends warmly from rear cap
    tail_path = [
        V((0, 316, 386)),
        V((0, 366, 438)),
        V((0, 408, 498)),
    ]
    g.egg((0, 326, 396), (62, 54, 62), CREAM_FILL, B, 10, 6)
    g.tube(tail_path, [48, 40, 32], CREAM_FILL, B, n=10, steps=2)
    add_twisted_rope(
        g,
        tail_path,
        [56, 48, 42],
        MARSH_COLORS,
        turns=1.65,
        steps=4,
        n=6,
        shade_col="d8aab8",
    )

    # Central waffle fluke hub bridge rising neatly between both blades
    g.egg((0, 412, 528), (52, 36, 46), WAFFLE_MID, B, 12, 7, uv=lambda q: waffle_uv(q.x, q.z, 76))

    # Broad curved twin waffle tail flukes + form-fitting scalloped white icing dips
    for s, _ in SIDES:
        add_sculpted_fluke_blade(g, side_sign=s)

    g.export_showcase(target_height=1050, ground=True)


def exp_approx(val):
    return 1.0 / (1.0 + val * val)


if __name__ == "__main__":
    build()
