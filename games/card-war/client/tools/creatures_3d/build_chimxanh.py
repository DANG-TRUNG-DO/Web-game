"""Retopologize sample.glb and rig Chim Xanh for Card War.

Blender 5.3 -b --factory-startup -P build_chimxanh.py -- sample.glb [blend_folder]
Coordinates in front-reference pixels, center line x=432, z=610-row.
Blender -Y (beak) becomes Godot +Z. Tail clears the pad even on the downbeat.
"""

import itertools
import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rig_utils import OUT_DIR, create_armature, reset_scene

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
D, U = 0.8 * Y - 0.6 * Z, 0.6 * Y + 0.8 * Z
UNIT = 0.0018
ORIGIN = Z * 412
P, F, UV, COLORS, JOINT = [], [], [], [], []
BONES = []
SIDES = [(-1, "R"), (1, "L")]
SUGAR = ["ff6586", "ffda53", "93dd63", "fa87ce", "fff5ff", "bc79d8", "ff9659"]


def rgb(c):
    return V(bytes.fromhex(c)) / 255 if isinstance(c, str) else c


def point(p, c, joint, uv=(0.5, 0.09)):
    P.append((V(p) + ORIGIN) * UNIT)
    COLORS.append(rgb(c))
    JOINT.append(joint)
    UV.append(uv)
    return len(P) - 1


def loft(rows):
    for a, b in itertools.pairwise(rows):
        for i in range(len(a)):
            F.append((a[i - 1], a[i], b[i], b[i - 1]))
    F.extend((tuple(reversed(rows[0])), tuple(rows[-1])))


def orb(c, r, color, joint, axes=(X, Y, Z), n=12, m=8):
    u, v, w = [axis * scale for axis, scale in zip(axes, r)]
    rows = []
    for lat in np.linspace(-1.51, 1.51, m + 1):
        rows.append(
            [
                point(
                    V(c) + cos(lat) * (u * cos(a) + v * sin(a)) + w * sin(lat),
                    color,
                    joint,
                )
                for a in angles(n)
            ]
        )
    loft(rows)


def angles(n):
    return [tau * i / n for i in range(n)]


def tube(path, radii, color, joint, normal=X, n=8, stripe=0):
    """Tapered section along a centerline. Stripe UV follows arc length."""
    path = list(map(V, path))
    rows, length = [], 0
    for i, (p, r) in enumerate(zip(path, radii, strict=True)):
        if i:
            length += (p - path[i - 1]).length
        f = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        u = normal.cross(f).normalized()
        v = f.cross(u)
        w, h = r if isinstance(r, tuple) else (r, r)
        row = []
        for a in angles(n):
            uv = (
                (length / abs(stripe) + 0.044 * cos(a), 0.87 if stripe > 0 else 0.177)
                if stripe
                else (0.5, 0.09)
            )
            col = color[i] if isinstance(color, list) else color
            row.append(point(p + w * cos(a) * u + h * sin(a) * v, col, joint, uv))
        rows.append(row)
    loft(rows)


def candy_pattern():
    # Four seamless UV strips: white, cocoa embossing, waffle and peppermint.
    y, x = np.mgrid[0:512, 0:512] / 512.0
    img = np.ones((512, 512, 4), dtype=np.float32)
    for center, count, strength in [(0.345, 16, 0.235), (0.60, 16, 0.42)]:
        v = y - center
        delta = np.minimum(
            abs((count * (x + v)) % 1 - 0.5), abs((count * (x - v)) % 1 - 0.5)
        )
        ridge = np.exp(-((delta / 0.092) ** 4))
        groove = np.exp(-(((delta - 0.121) / 0.038) ** 2))
        tone = 1 - strength * (0.54 * (1 - ridge) + 0.46 * groove)
        band = abs(v) < 0.125
        img[band, :3] = tone[band, None] ** np.array([0.72, 1.0, 1.2])
    img[(abs(y - 0.177) < 0.032) & ((x * 4) % 1 < 0.48), :3] = [0.58, 0.46, 0.4]
    img[(y > 0.75) & ((x * 4) % 1 < 0.48), :3] = [1.0, 0.30, 0.32]
    tex = bpy.data.images.new("ChimXanh_Wafer", 512, 512, alpha=False)
    tex.pixels.foreach_set(img.ravel())
    tex.pack()
    return tex


def torso(source):
    """Resample radial sections of the original torso, excluding feet, wings and armor."""
    rows = []
    for t in range(-180, 166, 15):
        center = V((0, -100, -38)) + D * t
        row = []
        for a in angles(32):
            direction = X * sin(a) + U * cos(a)
            # Sample both sides to remove dents and compensate for the fused wing roots.
            depths = []
            for side in (-1, 1):
                ray = side * X * sin(a) + U * cos(a)
                for step in (-7, 0, 7):
                    origin = (center + D * step) * 0.001
                    ok, hit, _, _ = source.ray_cast(origin, ray)
                    if ok:
                        depths.append((origin - hit).length * 1000)
            limit = 106 - 29 * min(0, cos(a)) - 0.0015 * max(t - 30, 0) ** 2
            radius = min(float(np.median(depths)) if depths else limit, limit)
            p = D * (0.78 * t) + direction * (0.78 * radius)
            c = rgb("fff3da").lerp(rgb("d0ac93"), max(0, t / 270))
            if cos(a) > 0.3:
                c = rgb("3a568f")
            row.append(point(p, c, "Body"))
        rows.append(row)
    loft(rows)
    for _ in range(4):
        old = P.copy()
        for a, b, c in zip(rows, rows[1:], rows[2:]):
            for i, j in enumerate(b):
                P[j] = 0.4 * old[j] + 0.15 * (
                    old[a[i]] + old[c[i]] + old[b[i - 1]] + old[b[(i + 1) % len(b)]]
                )
    # Discard the source's world node, unreferenced texture and mesh before saving.
    bpy.data.objects.remove(source, do_unlink=True)
    for obj in list(bpy.context.scene.objects):
        if obj.type == "EMPTY":
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)


def tile(c, u, v, normal, w, h, radius, levels, curve=0, waffle=False):
    """Rounded and beveled biscuit or chocolate, bent around the ribcage."""
    rows = []
    for inset, z, col in levels:
        row = []
        for j, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for i in range(4):
                a = (j + i / 3) * pi / 2
                r = max(0.8, radius - inset)
                x = sx * (w - inset - r) + r * cos(a)
                y = sy * (h - inset - r) + r * sin(a)
                uv = (0.5 + x / 363, 0.60 + y / 606) if waffle else (0.5, 0.09)
                p = c + u * x + v * y + normal * (z - curve * (x * x + 0.34 * y * y))
                row.append(point(p, col, "Body", uv))
        rows.append(row)
    if curve:
        curved_tile(rows, c + normal * levels[-1][1], waffle)
    else:
        loft(rows)


def curved_tile(rows, center, waffle):
    # Fan over the crown instead of triangulating a non-planar outline.
    loft(rows)
    F.pop()
    mid = point(
        center,
        "ffd89d" if waffle else COLORS[rows[-1][0]],
        "Body",
        (0.5, 0.60) if waffle else (0.5, 0.09),
    )
    for i, j in enumerate(rows[-1]):
        F.append((mid, rows[-1][i - 1], j))


def sprinkle(p, normal, tangent, col):
    surface = BVHTree.FromPolygons(P, F)
    points = []
    for t in [-8, -6, 0, 6, 8]:
        start = (p + tangent * t + ORIGIN + normal * 38) * UNIT
        hit = surface.ray_cast(start, -normal, 65 * UNIT)[0]
        if hit is None:
            return
        points.append(hit / UNIT - ORIGIN + normal * 0.9)
    tube(points, [0.9, 2.6, 2.6, 2.6, 0.9], col, "Body", normal, 6)


def decor():
    # Ridged front cone
    tile(
        D * 4 - U * 112,
        X,
        D,
        -U,
        56,
        69,
        26,
        [
            (2, -26, "99542f"),
            (0, 1, "ad653d"),
            (3, 5, "ffda95"),
            (8, 6, "ffd89a"),
            (9, 4, "ffe0a2"),
        ],
        0.003,
        True,
    )
    # Six raised chocolate squares in a vanilla-pink frame
    c = U * 78 + D * 37
    tile(
        c,
        X,
        D,
        U,
        59,
        89,
        13,
        [(2, -20, "984c51"), (0, 4, "e790a5"), (4, 8, "ffe8de"), (8, 9, "fff7f0")],
    )
    tile(c, X, D, U, 51, 81, 6, [(0, 6, "552e24"), (0, 15, "542a20")])
    for i in [-1, 1]:
        for j in [-1, 0, 1]:
            tile(
                c + X * (i * 25) + D * (j * 52),
                X,
                D,
                U,
                24,
                25,
                4,
                [
                    (0, 14, "50261e"),
                    (0, 18, "79412b"),
                    (6, 24, "ae6743"),
                    (7, 24, "985639"),
                ],
            )
    # Iced blue rump and sprinkles below the back bar.
    rump = D * 129 + U * 33
    orb(rump, (48, 41, 56), "55b5e3", "Body", (X, U, D), 16, 10)
    for i, (x, y) in enumerate([(-26, 13), (2, 19), (24, 17), (12, 37), (-11, 34)]):
        tangent = X * cos(i * 1.8) + D * sin(i * 1.8)
        p = rump + X * x + D * y
        sprinkle(p, U, tangent, SUGAR[i])
    for s, _ in SIDES:
        n = 0.966 * s * X - 0.259 * U
        v = 0.259 * s * X + 0.966 * U
        p = n * 87 + D * 6
        tile(
            p,
            v,
            D,
            n,
            56,
            77,
            19,
            [
                (3, -27, "854830"),
                (0, 3, "a95d34"),
                (3, 8, "ebad65"),
                (6, 9, "ffdc99"),
                (10, 9, "bb743b"),
                (11, 10, "3978a6"),
                (14, 14, "87e6ff"),
                (19, 15, "62c7ef"),
            ],
            0.0026,
        )
        for i, (x, y) in enumerate(
            [
                (-25, -43),
                (7, -51),
                (26, -27),
                (-7, -21),
                (-28, 1),
                (6, 7),
                (25, 25),
                (-9, 35),
                (-27, 49),
                (13, 54),
                (29, -5),
            ]
        ):
            offset = v * cos(i * 2.3) + D * sin(i * 2.3)
            sprinkle(p + v * x + D * y, n, offset, SUGAR[i % 7])


def collar():
    axis = -0.55 * Y + 0.835 * Z
    forward = 0.835 * Y + 0.55 * Z
    c = V((0, -104, 64))
    rows = []
    for h, r, col in [
        (-12, 54, "d2828a"),
        (-16, 83, "bc6d80"),
        (-13, 87, "f3b2bd"),
        (-8, 87, "fff4f1"),
        (12, 73, "fff8ed"),
        (20, 48, "fff5f0"),
    ]:
        row = []
        for a in angles(80):
            drip = (cos(10 * a) + 1) * 0.5
            d = X * sin(a) - forward * cos(a)
            row.append(
                point(
                    c + d * r + axis * (h - max(0, 12 - h) * drip * 0.54), col, "Body"
                )
            )
        rows.append(row)
    loft(rows)
    # Complete the rear half of the segmented collar above the bar.
    for a in np.linspace(-0.86, 0.86, 6):
        radial = X * sin(a) + Y * cos(a)
        tile(
            V((0, -11, 67)) + radial * 65,
            X * cos(a) - Y * sin(a),
            Z,
            radial,
            11.3,
            14,
            4,
            [(0, -42, "542a1d"), (0, 8, "603423"), (3, 12, "884d35")],
        )
    for i, a in enumerate(angles(16)):
        radial = X * sin(a) - forward * cos(a)
        side = X * cos(a) + forward * sin(a)
        p = c + radial * 62 + axis * 20
        tile(
            p,
            side,
            axis,
            radial,
            12.8,
            16,
            5,
            [
                (0, -17, "50261c"),
                (0, 6, "593021"),
                (3, 11, "86472f"),
                (5, 12, "99583c"),
            ],
        )
        t = side * 0.72 + axis * ((-1) ** i * 0.65)
        mid = c + radial * 84 - axis * 4
        tube(
            [mid + t * j for j in [-6, -4, 4, 6]],
            [1, 2, 2, 1],
            SUGAR[i % 7],
            "Body",
            radial,
            5,
        )


def face():
    j = "Head"
    c = V((0, -138, 123))
    orb(c, (69, 74, 66), "3f68b6", j, n=28, m=16)
    # Wavy milk-chocolate hood, dipping between the eyes.
    rows = []
    for t, scale, col in [
        (0, 0.98, "512823"),
        (0, 1.02, "52281a"),
        (0.04, 1.04, "753d27"),
        (0.14, 1.05, "86472f"),
        (0.36, 1.05, "94563a"),
        (0.61, 1.05, "985738"),
        (0.8, 1.05, "a26243"),
        (0.98, 1.05, "a86a4a"),
    ]:
        row = []
        for a in angles(40):
            base = 0.34 - 0.14 * cos(5 * a) - 0.13 * cos(2 * a)
            lat = base + (pi / 2 - base) * t
            p = (X * (67 * sin(a)) - Y * (72 * cos(a))) * cos(lat) + Z * 66 * sin(lat)
            row.append(point(c + p * scale, col, j))
        rows.append(row)
    loft(rows)
    for s, side in SIDES:
        # Golden cheek, curling back underneath the eye
        path = []
        for a, h in [
            (0.26, -9),
            (0.68, -13),
            (1.02, -10),
            (1.29, -9),
            (1.45, -15),
            (1.48, -26),
            (1.43, -38),
        ]:
            path.append(
                c
                + V((s * 69 * sin(a), -74 * cos(a), 0)) * sqrt(1 - (h / 66) ** 2)
                + Z * h
            )
        tube(
            path,
            [(1, 1), (2, 3), (3, 5), (4, 8), (4, 9), (4, 7), (1, 1)],
            "f2b76b",
            j,
            Z,
        )
        v = V((s * 0.58, -0.815, 0))
        u = V((0.815, s * 0.58, 0))
        center = c + V((s * 39, -57, 8))
        axes = (u, v, Z)
        for d, w, h, thick, col in [
            (0, 20, 20, 6, "281a22"),
            (2, 18.6, 18.6, 6, "fff2dc"),
            (5, 16.8, 17.6, 6, "552f20"),
            (8, 15, 15.5, 4.5, "20171e"),
        ]:
            orb(center + v * d, (w, thick, h), col, j, axes, 16, 9)
        for dx, dz, size in [(-4, 6, 4.4), (6, -7, 1.7)]:
            orb(
                center + v * 12 + u * dx + Z * dz,
                (size, 1.7, size),
                "ffffff",
                j,
                axes,
                9,
                6,
            )
    # Beak halves with a dark mouth line
    for sign in [-1, 1]:
        joint = j if sign == 1 else "Beak"
        rows = []
        for y, w, h, z in [
            (-193, 28, 12, 115),
            (-208, 34, 17, 114),
            (-220, 26, 15, 114),
            (-238, 12, 8, 114),
            (-252, 1, 1, 110),
        ]:
            row = []
            for i in range(9):
                a = i * pi / 8
                color = "ffce42" if sign > 0 else "e7942e"
                if i in (0, 8):
                    color = "ad5627"
                row.append(
                    point(
                        (
                            w * cos(a),
                            y,
                            z + sign * (0.6 + h * sin(a) * (0.69 if sign < 0 else 1)),
                        ),
                        color,
                        joint,
                    )
                )
            row.append(point((0, y, z), "542524", joint))
            rows.append(row)
        loft(rows)
    for s in [-1, 1]:
        orb((s * 9, -219, 128), (2.7, 4, 1.6), "975327", j, n=8, m=4)
    for s in [0, -1, 1]:
        h = 66 if not s else 37
        path = [
            (s * 23 * t, -133 + 54 * t, 182 + h * t) for t in (0, 0.23, 0.56, 0.83, 1)
        ]
        tube(
            path,
            [(6, 5), (10, 12), (10, 13), (6, 8), (1, 1)],
            ["213d7f", "3359a2", "4776c5", "5e8cd9", "608dda"],
            "Crest",
            X,
            10,
        )


def wings(s, side):
    joint = "Wing." + side
    tip_joint = "Fan." + side

    def loc(x, y, z):
        return V((s * x, y, z))

    # Projected outer tips and inner fan follow the front elevation.
    tips = [
        (357, 380),
        (368, 333),
        (358, 278),
        (335, 225),
        (307, 181),
        (272, 146),
        (237, 119),
        (221, 94),
        (195, 69),
        (176, 44),
        (155, 22),
        (129, 5),
        (105, -6),
    ]
    for i, (x, z) in enumerate(tips):
        f = i / 12
        end = loc(x, 155 + 49 * sin(pi * f), z)
        base = loc(106 - 47 * f, -50 + 60 * f, 107 - 48 * f)
        axis = end - base
        width = V((s * axis.z, 0, -s * axis.x)).normalized()
        depth = axis.normalized().cross(width)
        rows = []
        for t, k in [
            (0, 0.4),
            (0.39, 1.0),
            (0.70, 0.98),
            (0.89, 0.69),
            (0.98, 0.30),
            (1, 0.08),
        ]:
            row = []
            for a in angles(8):
                w = k * (26 - 5 * f) * cos(a)
                p = base + axis * t + width * w + depth * (8 * k * sin(a))
                col = rgb("69402e").lerp(rgb("aa7351"), 0.22 + 0.64 * t) * (
                    0.73 + 0.27 * abs(sin(a))
                )
                row.append(
                    point(p, col, joint, (t * axis.length / 541, 0.345 + w / 555))
                )
            rows.append(row)
        loft(rows)
    # Blue secondaries and golden wafer vanes on both sides of the primaries.
    for i, (x, z) in enumerate(
        [
            (229, 260),
            (225, 224),
            (212, 185),
            (195, 157),
            (174, 131),
            (166, 111),
            (157, 89),
            (147, 69),
            (140, 52),
            (126, 39),
            (108, 32),
            (92, 35),
        ]
    ):
        f = i / 11
        a = loc(117 - 40 * f, -49 + 85 * f, 126 - 63 * f)
        b = loc(x, 41 + 49 * f, z)
        path = [a.lerp(b, t) for t in (0, 0.45, 0.78, 0.94, 1)]
        tube(
            path,
            [(13, 20), (22, 54), (20, 51), (14, 30), (4, 6)],
            ["37749d", "4d9ac7", "61bfed", "94e3ff", "b4f2ff"],
            joint,
            Y,
        )
    path = [
        loc(x, y, z)
        for x, y, z in [
            (54, -30, 68),
            (90, -25, 73),
            (116, -25, 96),
            (134, -25, 135),
            (147, -22, 173),
            (163, -16, 201),
            (180, -6, 226),
        ]
    ]
    rows = []
    for i, (w, h) in enumerate(
        [(22, 41), (38, 68), (36, 73), (30, 67), (24, 57), (18, 43), (5, 19)]
    ):
        along = path[min(i + 1, 6)] - path[max(0, i - 1)]
        u = Y.cross(along).normalized()
        row = []
        for a in angles(12):
            p = path[i] + u * (w * cos(a)) + Y * (h * sin(a))
            row.append(point(p, "ffcf83", joint, (i * 0.081, 0.6 + w * cos(a) / 438)))
        rows.append(row)
    loft(rows)
    path = [
        loc(x, y, z)
        for x, y, z in [
            (48, -93, 72),
            (77, -97, 86),
            (101, -92, 119),
            (119, -84, 164),
            (138, -72, 203),
            (169, -46, 234),
            (208, 0, 259),
        ]
    ]
    tube(path, [12, 13, 13, 13, 12, 11, 4], "fff6ef", joint, Y, 12, 207)
    # All layers share a continuous shoulder-to-tip blend.
    for k, bone in enumerate(JOINT):
        if bone == joint:
            mix = min(1, max(0, (abs(P[k].x) / UNIT - 119) / 117))
            JOINT[k] = {joint: 1 - mix, tip_joint: mix}


def tail_and_feet(s, side):
    def loc(x, y, z):
        return V((s * x, y, z))

    for x, y, z, w, col in [
        (28, 235, -237, 27, "373344"),
        (120, 367, -380, 14, "363343"),
    ]:
        a = loc(19, 67, -64)
        b = loc(x, y, z)
        tube(
            [a.lerp(b, t) for t in [0, 0.26, 0.57, 0.92, 0.98, 1]],
            [(16, 9), (w, 11), (w, 10), (w * 0.77, 7), (w * 0.56, 5), (2, 2)],
            col,
            "Tail",
            U,
        )
    tube(
        [loc(24, 60, -70), loc(56, 212, -280)], [13, 12], "efbc85", "Tail", X, 10, -187
    )
    path = [
        loc(x, y, z)
        for x, y, z in [
            (39, 86, -86),
            (63, 172, -162),
            (96, 253, -249),
            (123, 306, -307),
            (135, 322, -320),
            (148, 340, -324),
            (154, 350, -320),
            (157, 360, -311),
            (156, 363, -298),
            (151, 362, -284),
            (145, 357, -277),
        ]
    ]
    tube(path, [10, 10, 10, 10, 10, 10, 10, 10, 10, 9, 5], "fff6f1", "Tail", X, 10, 185)
    foot = "Foot." + side
    orb(loc(37, -6, -115), (16, 24, 18), "e9c7a8", "Body", n=10, m=6)
    tube(
        [loc(35, -7, -116), loc(38, -3, -134), loc(39, -21, -148)],
        [8, 6, 6],
        "b86733",
        foot,
    )
    for i in [-1, 0, 1]:
        end = 39 + i * 13
        path = [
            loc(39, -21, -148),
            loc(39 + i * 10, -32, -154),
            loc(end, -39, -168),
            loc(end, -37, -179 + abs(i) * 6),
            loc(end, -32, -184 + abs(i) * 6),
            loc(end, -21, -183 + abs(i) * 6),
        ]
        tube(
            path,
            [5, 5, 4.4, 3.5, 2.7, 0.55],
            ["a95a2d", "de9042", "d17b32", "ad5b29", "512e26", "35222b"],
            foot,
            X,
            7,
        )
    tube(
        [loc(38, -13, -142), loc(30, 0, -152), loc(29, 1, -164), loc(29, -6, -170)],
        [5, 4, 3, 0.5],
        ["c47733", "db873b", "8b4423", "40282a"],
        foot,
    )


def rig():
    def bone(name, parent, p):
        head = (V(p) + ORIGIN) * UNIT
        BONES.append(
            {"name": name, "parent": parent, "head": head, "tail": head + Y * 0.04}
        )

    bone("Root", None, -ORIGIN)
    bone("Body", "Root", (0, 0, 0))
    bone("Head", "Body", (0, -113, 79))
    bone("Beak", "Head", (0, -193, 117))
    bone("Crest", "Head", (0, -133, 186))
    bone("Tail", "Body", (0, 80, -74))
    for s, side in SIDES:
        bone("Wing." + side, "Body", (s * 56, -43, 69))
        bone("Fan." + side, "Wing." + side, (s * 147, 15, 149))
        bone("Foot." + side, "Body", (s * 36, -8, -117))
    arm = create_armature("ChimXanh", BONES)
    mesh = bpy.data.meshes.new("Bluebird")
    mesh.from_pydata(P, [], F)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.set_sharp_from_angle(angle=radians(62))
    mesh.update()
    uv = mesh.uv_layers.new()
    uv.data.foreach_set(
        "uv",
        np.array([UV[l.vertex_index] for l in mesh.loops], dtype=np.float32).ravel(),
    )
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    color = np.array(COLORS, dtype=np.float32)
    mesh.calc_loop_triangles()
    tree = BVHTree.FromPolygons(
        P, [t.vertices[:] for t in mesh.loop_triangles], all_triangles=True
    )
    dirs = [
        V((cos(a) * sqrt(1 - z * z), sin(a) * sqrt(1 - z * z), z))
        for a, z in [(i * 2.4, (i + 0.5) / 12 - 1) for i in range(24)]
    ]
    for i, v in enumerate(mesh.vertices):
        occlusion = 0
        for d in dirs:
            weight = d.dot(v.normal)
            if weight > 0:
                dist = tree.ray_cast(v.co + v.normal * 0.00025, d, 0.05)[3]
                if dist is not None:
                    occlusion += weight * (1 - dist / 0.05)
        color[i] *= max(0.75, 1 - occlusion * 0.043)
    linear = np.where(color < 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)
    attr.data.foreach_set(
        "color", np.column_stack((linear, np.ones(len(P), dtype=np.float32))).ravel()
    )
    mesh.color_attributes.active_color = attr
    mat = bpy.data.materials.new("Glaze")
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = candy_pattern()
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    links.new(paint.outputs[0], mix.inputs[1])
    links.new(tex.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes["Principled BSDF"].inputs[0])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("ChimXanhMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(JOINT):
        for name, value in (w if isinstance(w, dict) else {w: 1}).items():
            if value > 0:
                obj.vertex_groups[name].add([i], value, "REPLACE")
    # Keep the editable cage intact in the .blend, simplify on export only.
    simplify = obj.modifiers.new("Arena detail", "DECIMATE")
    simplify.ratio = 0.48
    simplify.use_collapse_triangulate = True
    obj.parent = arm
    obj.modifiers.new("Bluebird", "ARMATURE").object = arm
    print(len(mesh.loop_triangles), "triangles")
    return obj, arm


def animate(arm):
    # Forward travel is handled by Creature3DHost. Animate anticipation and recovery here.
    ad = arm.animation_data_create()
    for clip, frames in {
        "Idle": 72,
        "Attack": 18,
        "Hit": 12,
        "Summon": 24,
        "Death": 24,
        "Skill": 30,
        "Buff": 22,
    }.items():
        action = bpy.data.actions.new(clip)
        ad.action = action
        for f in range(frames + 1):
            t = f / frames
            phase = tau * t
            pulse = sin(pi * t) ** 2
            rise = 0.5 - 0.5 * cos(pi * t)
            pitch = yaw = bob = tuck = beak = roll = 0
            scale = 1
            flap = 0
            if clip == "Idle":
                flap = 14 * (1 - cos(2 * phase))
                bob = 13 * sin(2 * phase)
                pitch = 2 * sin(phase)
                yaw = 9 * sin(phase)
            elif clip == "Attack":
                pitch = -11 * sin(phase) + 18 * pulse
                flap = 43 * pulse
                beak, tuck, bob = 22 * pulse, 21 * pulse, 24 * sin(phase)
            elif clip == "Hit":
                pitch, flap, roll, tuck = (
                    -14 * pulse,
                    37 * pulse,
                    -12 * pulse,
                    20 * pulse,
                )
            elif clip == "Summon":
                scale = max(0.002, 1 - (1 - t) ** 4 + 0.09 * sin(phase))
                bob, flap, tuck = 140 * (1 - rise), 51 * (1 - rise), 30 * (1 - rise)
            elif clip == "Death":
                scale = max(0.002, 1 - rise**2)
                roll, flap, pitch, tuck = -55 * rise, 63 * rise, 21 * rise, 35 * rise
            else:
                bob = (118 if clip == "Skill" else 64) * pulse
                pitch, flap, beak, tuck = (
                    -11 * pulse,
                    42 * sin(phase) ** 2,
                    23 * pulse,
                    19 * pulse,
                )
                yaw = (28 if clip == "Skill" else 12) * sin(phase)

            def key(name, rot, off=0, sc=1.0, frame=f + 1):
                pb = arm.pose.bones[name]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = tuple(map(radians, rot))
                pb.location = Z * (off * UNIT)
                pb.scale = (sc, sc, sc)
                for prop in ("rotation_euler", "location", "scale"):
                    pb.keyframe_insert(data_path=prop, frame=frame, group=name)

            key("Root", (0, 0, 0), sc=scale)
            key("Body", (pitch, roll, 0), bob + max(0, -pitch * 4.2 + abs(roll) * 1.5))
            key("Head", (-pitch * 0.6, 0, yaw))
            key("Crest", (-flap * 0.45, 0, 0))
            key("Beak", (beak, 0, 0))
            key("Tail", (-pitch * 0.78 + flap * 0.14, 0, -yaw * 0.36))
            for s, side in SIDES:
                key("Wing." + side, (-flap * 0.12, s * flap, -s * flap * 0.24))
                key("Fan." + side, (0, s * (flap * 0.17 - 4 * sin(phase * 2)), 0))
                key("Foot." + side, (tuck, 0, 0))
        ad.action = None
        tr = ad.nla_tracks.new()
        tr.name = clip
        tr.mute = True
        tr.strips.new(clip, 1, action)
    for tr in ad.nla_tracks:
        tr.mute = False


def main(args):
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=str(Path(args[0]).resolve()))
    source = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    torso(source)
    decor()
    collar()
    face()
    for s, side in SIDES:
        wings(s, side)
        tail_and_feet(s, side)
    obj, arm = rig()
    animate(arm)
    bpy.context.scene.frame_end = 73
    bpy.context.scene.frame_set(1)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(Path(OUT_DIR) / "chimxanh.glb"),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animation_mode="NLA_TRACKS",
        export_apply=True,
        export_vertex_color="ACTIVE",
        export_anim_slide_to_zero=True,
        export_force_sampling=True,
    )
    if len(args) > 1:
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        bpy.context.scene.frame_set(1)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(
            filepath=str(Path(args[1]).resolve() / "ChimXanh.blend"), compress=True
        )


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1 :])
