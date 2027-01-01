"""Shared showcase-grade 3D sculpting helpers for Card War Candy creatures.

Extracted from the verified zero-decimation t_rex v6 pipeline:
- Custom diagonal cocoa/cream wafer-roll stripe band painted in free y < 0.044 UV strip
- Clean forward-stacked flat lens-cap eyes (zero concentric shell bleed)
- Crisp stepped 3-band candy-corn cones, beveled chocolate bar tablets, fluted Oreos,
  scalloped digestive biscuit patches, braided pastel ropes, candy canes, gumdrops,
  wafer-grid tiles, sprinkle pills, lollipops, and open-hole frosted donuts.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP; rotation(x=+deg) pitches front (-Y) DOWN.
"""

from math import cos, pi, sin, sqrt, tau

import numpy as np
from mathutils import Matrix

from candy_sculpt import (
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

CHOCO_BASE = "734026"
CHOCO_TRENCH = "4c2415"
CHOCO_MID = "8a4f2f"
CHOCO_TOP = "a66640"
CHOCO_SPONGE = "7d472b"
CHOCO_DARK = "4e2518"

BISCUIT_LT = "f3c67c"
BISCUIT = "e2a457"
BISCUIT_RIM = "b97236"

OREO_DARK = "3e1f16"
OREO_MID = "5c3123"
WAFER_STICK = "f0b879"
WAFFLE_LT = "a86840"
WAFFLE_EDGE = "572e1c"


class CandyShowcase(Candy):
    def __init__(self, slug, unit=0.001, triangle_budget=18000):
        super().__init__(slug, unit=unit, triangle_budget=triangle_budget)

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

    def raw_triangles(self):
        return sum(max(0, len(f) - 2) for f in self.faces)

    def export_showcase(self, target_height=1050, ground=True):
        raw_tris = self.raw_triangles()
        print(
            f"[{self.name}] Raw authored vertices={len(self.pts)}, "
            f"faces={len(self.faces)}, raw_tris={raw_tris}, budget={self.triangle_budget}"
        )
        if raw_tris > self.triangle_budget:
            print(
                f"[WARNING] {self.name} raw_tris ({raw_tris}) EXCEEDS budget ({self.triangle_budget})! "
                "Decimate will run and may blur vertex colors — tighten segment counts!"
            )
        self.finish_static(ground=ground, target_height=target_height)


def basis_from_forward(fwd):
    """Build an orthonormal rotation matrix whose local +Z equals normalized fwd."""
    f = V(fwd).normalized()
    ref = Z if abs(f.z) < 0.92 else X
    r = ref.cross(f).normalized()
    u = f.cross(r).normalized()
    return Matrix((r, u, f)).transposed(), r, u, f


def add_eye_cap_disc(g, center, mat, r_xy, thick, col, n=20):
    """Crisp bevelled circular disc oriented with mat local +Z = look_dir."""
    g.disc(center, r_xy, r_xy, thick, col, "Root", rot=mat, n=n)


def add_goofy_eye(
    g,
    center,
    r,
    iris_col,
    iris_rim,
    look_dir,
    side_sign=1,
    iris_scale=0.39,
    dark_pupil=0.14,
    sclera_col="fffaff",
    sclera_n=24,
    sclera_m=14,
):
    """Clean cartoon bulging eye with ZERO concentric shell bleed.
    All iris/pupil/highlight layers are crisp circular discs stacked cleanly forward
    strictly along look_dir outside the sclera curvature.
    """
    center = V(center)
    mat, right_v, up_v, fwd_v = basis_from_forward(look_dir)

    g.egg(center, (r, r, r), sclera_col, "Root", sclera_n, sclera_m)

    rim_r = r * (iris_scale + 0.052)
    iris_r = r * iris_scale
    seat = r * sqrt(max(0.1, 1.0 - (rim_r / r) ** 2))

    add_eye_cap_disc(g, center + fwd_v * (seat + 1.8), mat, rim_r, 5.2, iris_rim, n=20)
    add_eye_cap_disc(g, center + fwd_v * (seat + 4.0), mat, iris_r, 4.4, iris_col, n=20)
    top_off = seat + 5.8
    if dark_pupil > 0.0:
        add_eye_cap_disc(g, center + fwd_v * (top_off + 1.2), mat, r * dark_pupil, 3.6, "28121f", n=14)
        top_off += 2.2

    hi_pos = center + fwd_v * (top_off + 2.4) + right_v * (-side_sign * r * 0.11) + up_v * (r * 0.14)
    add_eye_cap_disc(g, hi_pos, mat, r * 0.115, 3.0, "ffffff", n=10)
    hi2_pos = center + fwd_v * (top_off + 1.8) + right_v * (side_sign * r * 0.14) + up_v * (-r * 0.14)
    add_eye_cap_disc(g, hi2_pos, mat, r * 0.058, 2.6, "fff7de", n=8)


def add_candy_corn(g, base, tip, r_base, n=7):
    """Crisp stepped 3-band candy-corn cone (yellow -> orange -> white)."""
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


def add_sharp_tooth(g, base, tip, r_base, n=7, col=WHITE, base_col="ece0c6"):
    base, tip = V(base), V(tip)
    tang = (tip - base).normalized()
    axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
    other = tang.cross(axis)
    rows = []
    for f, scale, c in [
        (0.0, 1.0, base_col),
        (0.18, 0.94, col),
        (0.58, 0.54, col),
        (0.92, 0.16, col),
    ]:
        p = base.lerp(tip, f)
        rows.append([g.point(p + (cos(a) * axis + sin(a) * other) * (r_base * scale), c, "Root") for a in angles(n)])
    g.loft(rows)


def add_scalloped_biscuit_patch(g, center, rot_mat, rx, rz, thick=12, lobes=10, out_sign=1, n=16):
    center = V(center)
    rows = []
    for s_r, ox, col in [
        (0.94, -thick * 0.15, BISCUIT_RIM),
        (1.02, thick * 0.34, BISCUIT_RIM),
        (0.98, thick * 0.72, BISCUIT),
        (0.84, thick * 0.86, BISCUIT_LT),
    ]:
        row = []
        for a in angles(n):
            sc = 1.0 + 0.08 * cos(lobes * a)
            ly = rx * s_r * sc * cos(a)
            lz = rz * s_r * sc * sin(a)
            lx = out_sign * ox
            uv = pastry(ly, lz, 28, holes=True) if ox > thick * 0.5 else (0.5, 0.07)
            row.append(g.point(center + rot_mat @ V((lx, ly, lz)), col, "Root", uv))
        rows.append(row)
    g.loft(rows)


def add_chocolate_tablet(
    g,
    center,
    rot_mat,
    sy,
    sz,
    depth=18,
    normal_axis="x",
    normal_sign=1,
    trench_col=CHOCO_TRENCH,
    base_col=CHOCO_BASE,
    mid_col=CHOCO_MID,
    top_col=CHOCO_TOP,
):
    """Two-step beveled milk-chocolate tablet with dark recessed trench."""
    center = V(center)
    steps_spec = [
        (1.02, 0.0, trench_col),
        (0.97, 0.28 * depth, base_col),
        (0.84, 0.82 * depth, mid_col),
        (0.75, 1.00 * depth, top_col),
    ]
    rows = []
    for s_xy, h, col in steps_spec:
        hy = sy * 0.5 * s_xy
        hz = sz * 0.5 * s_xy
        row = []
        for iy, iz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
            if normal_axis == "x":
                q = V((normal_sign * h, iy * hy, iz * hz))
            elif normal_axis == "y":
                q = V((iy * hy, normal_sign * h, iz * hz))
            else:
                q = V((iy * hy, iz * hz, normal_sign * h))
            row.append(g.point(center + rot_mat @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_oreo(g, center, r, thickness=28, rot=None, n=16, cream_col=WHITE):
    center = V(center)
    rot_m = rot if rot is not None else rotation()
    profile = [
        (0.94, -thickness * 0.50, OREO_DARK, True),
        (1.02, -thickness * 0.34, OREO_MID, True),
        (1.02, -thickness * 0.18, OREO_DARK, True),
        (0.94, 0.0, cream_col, False),
        (1.02, thickness * 0.18, OREO_DARK, True),
        (1.02, thickness * 0.34, OREO_MID, True),
        (0.94, thickness * 0.50, OREO_DARK, True),
    ]
    rows = []
    for s_r, lz, col, fluted in profile:
        row = []
        for a in angles(n):
            sc = (1.0 + 0.032 * cos(12 * a)) if fluted else 1.0
            q = V((r * s_r * sc * cos(a), r * s_r * sc * sin(a), lz))
            row.append(g.point(center + rot_m @ q, col, "Root"))
        rows.append(row)
    g.loft(rows)


def add_twisted_rope(g, path, r_path, colors, turns=3.0, steps=3, n=6, loop=False, shade_col="c98c9c"):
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
            lambda t, a, c=base_col: tint(c, shade_col, 0.14 * max(0.0, -sin(a))),
            "Root",
            n=n,
            loop=loop,
        )


def add_candy_cane(g, base, rot_mat, scale=1.0, r_base=15.0, stripe_period=24, tip_col="e04252"):
    pts = [
        V((0, 0, 0)),
        V((0, 0, 52)),
        V((12, 0, 92)),
        V((38, 0, 110)),
        V((66, 0, 98)),
        V((75, 0, 72)),
    ]
    world = [V(base) + rot_mat @ (p * scale) for p in pts]
    r = r_base * scale
    g.tube(
        world,
        [r, r, r * 0.98, r * 0.95, r * 0.90, r * 0.68],
        WHITE,
        "Root",
        n=10,
        steps=3,
        stripe=stripe_period * scale,
    )
    g.egg(world[-1], r * 0.68, tip_col, "Root", 8, 4)


def add_gumdrop(g, pos, rot_mat, rx, ry, rz, col_base, col_hi, n=10, m=6):
    pos = V(pos)
    rm = rot_mat if rot_mat is not None else rotation()
    g.egg(
        pos,
        (rx, ry, rz),
        lambda q, cb=col_base, ch=col_hi: tint(cb, ch, smooth(q.z * 0.8 + 0.3)),
        "Root",
        n,
        m,
        rot=rm,
        shape=0.86,
    )
    g.egg(pos + rm @ V((rx * 0.36, -ry * 0.40, rz * 0.36)), rx * 0.16, "ffffff", "Root", 6, 4)


def add_waffle_tile(g, center, rot_mat, sx, sy, th, edge_col=WAFFLE_EDGE, top_col=WAFFLE_LT):
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    up_v = rm @ Z
    g.box(center, (sx, sy, th), min(5, th * 0.3), edge_col, "Root", rot=rm)
    g.box(
        center + up_v * (th * 0.40),
        (max(4, sx - 8), max(4, sy - 8), max(4, th * 0.34)),
        min(4, th * 0.2),
        top_col,
        "Root",
        rot=rm,
        uv=lambda q, sy=sy: pastry(q.x, q.y, max(8, sy * 0.34), holes=False),
    )


def add_sprinkle_pill(g, center, dir_vec, col, r=5.6, n=6):
    p = V(center)
    dv = V(dir_vec) * 0.5
    g.tube([p - dv, p + dv], [r, r], col, "Root", n=n)


def add_lollipop(
    g,
    stick_base,
    stick_tip,
    disc_r,
    disc_thick=24,
    disc_col="ff6b9d",
    stripe_col=WHITE,
    stick_r=10,
    rot_mat=None,
    n=18,
):
    """Crisp spiral/swirl lollipop disc mounted on a smooth stick."""
    base, tip = V(stick_base), V(stick_tip)
    g.tube([base, tip], [stick_r, stick_r], WHITE, "Root", n=8, steps=1)
    rm = rot_mat if rot_mat is not None else rotation(x=90)
    center = tip + rm @ V((0, disc_r * 0.72, 0))

    def swirl_col(q):
        from math import atan2

        ang = atan2(q.y, q.x)
        rad = sqrt(q.x * q.x + q.y * q.y) / max(1.0, disc_r)
        wave = sin(ang * 2.0 + rad * 13.0)
        return disc_col if wave > 0.0 else stripe_col

    g.disc(center, disc_r, disc_r, disc_thick, swirl_col, "Root", rot=rm, n=n)


def add_donut_ring(
    g,
    center,
    major_r,
    minor_r,
    dough_col="dfa05a",
    dough_dk="b46d34",
    icing_col="f782ab",
    icing_hi="ffb8d0",
    rot_mat=None,
    n=22,
    m=12,
    drip_freq=7,
    drip_amp=0.18,
):
    """Open-hole torus donut with scalloped frosting cap covering the upper/front half."""
    center = V(center)
    rm = rot_mat if rot_mat is not None else rotation()
    rows = []
    for a in angles(n):
        ca, sa = cos(a), sin(a)
        drip_edge = 0.08 + drip_amp * sin(drip_freq * a + 0.5)
        row = []
        for b in angles(m):
            cb, sb = cos(b), sin(b)
            r = major_r + minor_r * cb
            q = V((r * ca, r * sa, minor_r * sb))
            if sb > drip_edge:
                q *= 1.045
                col = tint(icing_col, icing_hi, smooth((sb - drip_edge) * 1.1))
            else:
                col = tint(dough_dk, dough_col, smooth(cb * 0.5 + 0.5))
            row.append(g.point(center + rm @ q, col, "Root"))
        rows.append(row)
    g.loft(rows, loop=True)
