"""Build the original meshes and shadow data for GPT candy world 3D.

Run with Python 3.11+ and numpy, embreex. Only needed when changing the art.
Axes are Godot world coordinates, +Z toward the player. Each group becomes
one indexed glTF mesh, with the material type and sunlight packed in UV2,
and ambient visibility in vertex alpha. All assets are generated locally.
"""

import json
import random
import struct
import sys
import zlib
from collections import defaultdict
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "gpt_candy_world"
FAST = "--draft" in sys.argv
rng = random.Random(179)
V = np.array
Y = V([0.0, 1.0, 0.0])
X = V([1.0, 0.0, 0.0])
Z = V([0.0, 0.0, 1.0])
VANILLA, MILK, LEMON, GOLD = "fff0bd", "fffcf5", "ffe347", "ffac25"
PINK, ROSE, BERRY = "ff98bf", "fc508c", "f52758"
MINT, AQUA, LILAC = "73efbc", "26d7e2", "b68bff"
TOAST, CAKE, COCOA, FUDGE = "e5924a", "ffbc6d", "9d4b38", "632e38"
DROPS = [BERRY, GOLD, LEMON, MINT, AQUA, LILAC, ROSE, MILK]
# Material numbers shared with confection.gdshader
SUGAR, GLAZE, WAFFLE, STRIPE, SWIRL, SYRUP, CLOUD, RAINBOW, FLAG, LIGHT, CRUMB = range(11)
MEDIUM = {"Orchard", "Patisserie", "Sunshine", "Piping"}
HIGH = {"Pralines", "Marshmallow", "HundredsAndThousands"}
groups = defaultdict(list)
group = "Horizon"


def unit(a):
    return a / np.maximum(1e-9, np.linalg.norm(a, axis=-1, keepdims=True))


def rot(axis, a):
    x, y, z = axis
    k = V([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + k * sin(a) + (k @ k) * (1 - cos(a))


def add(p, n, f, color, style=SUGAR, uv=None):
    p = p.reshape(-1, 3)
    n = n.reshape(-1, 3)
    uv = np.zeros((len(p), 2)) if uv is None else uv.reshape(-1, 2)
    rgb = V(list(bytes.fromhex(color))) / 255.0
    groups[group].append((p, n, np.repeat(rgb[None, :], len(p), 0), uv, np.full(len(p), style), f))


def grid(p, color, style, uv=None, normals=None, loop=False, reverse=False):
    rows, cols = p.shape[:2]
    # u runs across each strip, v follows the profile
    if normals is None:
        du = np.gradient(p, axis=1)
        if loop:
            du[:, 0] = du[:, -1] = p[:, 1] - p[:, -2]
        normals = unit(np.cross(du, np.gradient(p, axis=0)))
    a = np.arange(rows * cols).reshape(rows, cols)[:-1, :-1].ravel()
    f = np.column_stack((a, a + 1, a + cols, a + cols, a + 1, a + cols + 1)).reshape(-1, 3)
    if reverse:
        f = f[:, ::-1]
        normals = -normals
    add(p, normals, f, color, style, uv)


def lathe(
    center, profile, color, style=SUGAR, seg=16, axes=(1, 1, 1), rotation=None, deform=None, tiling=(1, 1)
):
    """Round profiles are (height, radius), bottom to top. Start at front."""
    u = np.linspace(0, 1, seg + 1)[None, :]
    h, r = V(profile).T[:, :, None]
    angle = u * tau
    y, rad = np.broadcast_arrays(h, r + angle * 0)
    if deform:
        y, rad = deform(angle, y, rad)
    p = np.stack((rad * np.sin(angle), y, rad * np.cos(angle)), -1) * axes
    dh, dr = np.gradient(h, axis=0), np.gradient(r, axis=0)
    n = unit(np.stack(np.broadcast_arrays(dh * np.sin(angle), -dr, dh * np.cos(angle)), -1) / axes)
    if rotation is not None:
        p, n = p @ rotation.T, n @ rotation.T
    v = (h - h[0]) / max(0.01, h[-1, 0] - h[0, 0])
    uv = np.stack(np.broadcast_arrays(u * tiling[0], v * tiling[1]), -1)
    grid(p + center, color, style, uv, n if deform is None else None, True)


def ball(c, r, color, style=GLAZE, seg=10, rings=6, rotation=None):
    profile = [(sin(t), cos(t)) for t in np.linspace(-pi / 2, pi / 2, rings + 1)]
    lathe(c, profile, color, style, seg, r, rotation)


def barrel(c, r, h, color, style=SUGAR, seg=14, bevel=0.05, **kwargs):
    b = min(bevel, r * 0.6, h * 0.45)
    lathe(
        c,
        [
            (0, 0),
            (0, r - b),
            (b * 0.35, r - b * 0.25),
            (b, r),
            (h * 0.5, r),
            (h - b, r),
            (h - 0.28 * b, r - 0.24 * b),
            (h, r - b),
            (h, 0),
        ],
        color,
        style,
        seg,
        **kwargs,
    )


def tube(points, radius, color, style=GLAZE, seg=8, repeat=1, axis=Z):
    """Sweep a circular section along a planar curve, with continuous stripe UVs."""
    path = V(points)
    tangent = unit(np.gradient(path, axis=0))
    across = unit(np.cross(tangent, axis))
    normal = np.cross(across, tangent)
    a = np.linspace(0, tau, seg + 1)[None, :, None]
    n = np.cos(a) * normal[:, None] + np.sin(a) * across[:, None]
    centers = path[:, None]
    p = centers + n * np.broadcast_to(radius, (len(path),))[:, None, None]
    dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(a[:, :, 0] / tau, dist[:, None] * repeat), -1)
    grid(p, color, style, uv, n)


def stick(a, b, radius, color, style=SUGAR, seg=8, repeat=1):
    direction = unit(V(b) - a)
    tube([a, b], radius, color, style, seg, repeat, X if abs(direction[2]) > 0.96 else Z)


def arch(c, r, h, width, color, style=GLAZE, seg=8, repeat=1):
    pts = (
        [V(c) - X * r]
        + [V(c) + Y * h + r * (X * cos(t) + Y * sin(t)) for t in np.linspace(pi, 0, 17)]
        + [V(c) + X * r]
    )
    tube(pts, width, color, style, seg, repeat=repeat)


def star(c, r, color, style=GLAZE, points=5, turn=0, stretch=1.0):
    a = np.arange(points * 2) * pi / points + turn
    d = np.where(np.arange(points * 2) % 2, 0.58, 1.0)
    ring = np.stack((d * np.sin(a), d * np.cos(a) * stretch, d * 0), -1)
    ring = np.vstack((ring, ring[0]))
    p = V(
        [ring * 0.001 + Z * 0.37, ring * 0.82 + Z * 0.2, ring, ring * 0.82 - Z * 0.2, ring * 0.001 - Z * 0.37]
    )
    grid(p * r + c, color, style, loop=True)


def twist(c, r, h, color, style=STRIPE, seg=18):
    profile = [
        (-0.06, 0.03),
        (0.0, 0.83),
        (0.08, 0.98),
        (0.21, 0.94),
        (0.26, 0.79),
        (0.32, 0.87),
        (0.45, 0.78),
        (0.5, 0.61),
        (0.56, 0.68),
        (0.68, 0.54),
        (0.72, 0.38),
        (0.78, 0.42),
        (0.89, 0.27),
        (0.98, 0.1),
        (1.08, 0.006),
    ]

    def swirl(a, y, radius):
        w = 1 + 0.065 * np.cos(5 * a - 18 * y)
        return y, radius * w

    lathe(c, profile, color, style, seg, (r, h, r), deform=swirl, tiling=(4, -4.2))


def frosting(c, r, depth, color, seg=48, waves=10, style=GLAZE):
    def drip(a, y, radius):
        drops = (0.5 + 0.5 * np.cos(waves * a + np.sin(a * 3))) ** 1.6
        drops *= 0.25 + 0.31 * (0.5 + 0.5 * np.cos(3 * a))
        return y - drops * np.clip(0.8 - y * 2, 0, 1), radius

    lathe(
        c,
        [
            (-0.14, 0.89),
            (-0.26, 0.98),
            (-0.23, 1.034),
            (-0.13, 1.052),
            (0.17, 1.04),
            (0.38, 0.98),
            (0.45, 0.87),
            (0.49, 0.002),
        ],
        color,
        style,
        seg,
        (r, depth, r),
        deform=drip,
    )


def cloud(x, y, z, scale):
    for dx, dy, radius in [
        (-1.1, 0.1, 0.67),
        (-0.48, 0.36, 0.74),
        (0.15, 0.63, 0.96),
        (0.96, 0.1, 0.74),
        (0, -0.04, 0.89),
    ]:
        ball(
            (x + scale * dx, y + scale * dy, z),
            (scale * radius, scale * radius * 0.84, scale * radius),
            MILK,
            CLOUD,
            9,
            5,
        )


def waffle_peak(x, z, h, r, icing):
    lathe(
        (x, -1.5, z),
        [(0, 1), (0.14, 0.99), (0.63, 0.52), (0.91, 0.25), (1, 0.02)],
        CAKE,
        WAFFLE,
        22,
        (r, h, r),
        tiling=(11, 6),
    )

    def ice(a, y, rad):
        wave = (0.5 + 0.5 * np.cos(a * 8 + 0.6 * np.cos(a * 2))) ** 1.4 * (1 + 0.4 * np.sin(a * 3))
        off = wave * np.clip((0.87 - y) * 0.86, 0, 1)
        return y - off, rad + off

    lathe(
        (x, -1.5, z),
        [(0.71, 0.37), (0.68, 0.49), (0.71, 0.51), (0.8, 0.40), (0.92, 0.27), (0.982, 0.17), (1, 0.004)],
        icing,
        SUGAR,
        36,
        (r, h, r),
        deform=ice,
    )


def tower(x, z, y, r, h, roof, flag=False):
    base = V([x, y, z])
    top = base + Y * h
    barrel(base, r, h, VANILLA, CRUMB, 16, 0.07)
    barrel(base, r * 1.12, 0.2, CAKE, GLAZE, 14, 0.07)
    lathe(
        top,
        [(-0.45, 0.96), (-0.37, 1.03), (-0.28, 1.12), (-0.2, 1.2), (-0.12, 1.21), (0, 1.2), (0.06, 1.09)],
        roof,
        GLAZE,
        16,
        (r, 1, r),
    )
    frosting(top, r * 1.15, r * 0.26, MILK, 32, 8)
    twist(top + Y * 0.09, r * 1.26, r * 1.82, roof)
    peak = top + Y * r * 1.99
    ball(peak, r * 0.16, GOLD, GLAZE, 8, 4)
    # Deep jam windows and piped icing over each lintel.
    for t in [-0.88, 0, 0.88] if r > 0.68 else [0]:
        pos = top - Y * 0.81 + (Z * cos(t) + X * sin(t)) * r
        rot_y = rot(Y, t)
        ball(pos, (0.17, 0.31, 0.052), TOAST, SUGAR, 10, 5, rot_y)
        ball(pos + rot_y @ Z * 0.036, (0.118, 0.247, 0.049), FUDGE, GLAZE, 10, 5, rot_y)
        ball(pos + rot_y @ Z * 0.077 + Y * 0.06, (0.055, 0.105, 0.024), LEMON, LIGHT, 6, 4, rot_y)
    if flag:
        stick(peak, peak + Y * 0.64, 0.028, GOLD, GLAZE)
        ball(peak + Y * 0.65, 0.064, LEMON)
        p = V(
            [
                [
                    peak + [u * 0.76, 0.59 - v * 0.36 + 0.18 * u * v - 0.04 * u, 0.1 * sin(tau * u)]
                    for u in np.linspace(0, 1, 9)
                ]
                for v in (1, 0)
            ]
        )
        grid(
            p,
            BERRY if roof != AQUA else AQUA,
            FLAG,
            np.dstack((np.tile(np.linspace(0, 1, 9), (2, 1)), np.zeros((2, 9)))),
        )


def palace():
    global group
    group = "Palace"
    x, z = 1.65, -18.2
    barrel((x, -0.5, z), 3.41, 1.07, TOAST, CRUMB, 36, 0.18)
    frosting((x, 0.62, z), 3.34, 0.56, PINK, 66, 13)
    # Tiered biscuit keep with a striped sugar arch.
    barrel((x, 0.66, z), 2.0, 1.64, CAKE, CRUMB, 30, 0.14, axes=(1, 1, 0.68))
    barrel((x, 2.08, z), 2.12, 0.25, ROSE, GLAZE, 32, 0.08, axes=(1, 1, 0.68))
    barrel((x, 2.27, z), 2.16, 0.14, MILK, GLAZE, 32, 0.06, axes=(1, 1, 0.68))
    tower(x, z + 0.08, 2.35, 0.78, 1.36, ROSE, True)
    for s in [-1, 1]:
        tower(x + 1.47 * s, z - 0.63, 0.82, 0.52, 2.4, AQUA, True)
        tower(x + 1.87 * s, z + 0.74, 0.82, 0.57, 1.57, BERRY)
    gate = V([x, 0.85, z + 1.39])
    ball(gate + Y * 0.43, (0.51, 0.79, 0.14), FUDGE, SUGAR, 14, 9)
    arch(gate + Z * 0.066, 0.54, 0.63, 0.117, BERRY, STRIPE, 10, 2.7)
    for s in [-1, 1]:
        ball(gate + [s * 0.095, 0.42, 0.15], 0.062, GOLD)
    star(gate + [0, 1.6, 0.04], 0.32, GOLD)
    for i in range(11):
        a = -1.35 + 0.27 * i
        ball((x + 2.02 * sin(a), 2.43, z + 1.35 * cos(a)), 0.146, [ROSE, LEMON, AQUA][i % 3], GLAZE, 8, 4)
    for j in range(5):
        barrel(
            (x, 0.68 - j * 0.176, z + 1.75 + j * 0.56),
            0.97,
            0.2,
            VANILLA if j % 2 == 0 else PINK,
            SUGAR,
            14,
            0.06,
            axes=(1, 1, 0.48),
        )

    group = "Prism"
    # A broad ellipse behind the keep leaves sky visible at the default pitch.
    a = np.linspace(0, pi, 49)
    for i, tint in enumerate(["ff6e98", "ffad54", "ffea62", "67efb8", "52ceff", "af92fa"]):
        r = 8.9 - 0.24 * i
        p = V(
            [
                [(x + cos(t) * (r + d), -0.32 + sin(t) * (5.9 - 0.202 * i + d), -25.5) for t in a]
                for d in [0.0, 0.26]
            ]
        )
        grid(p, tint, RAINBOW)
    for s in [-1, 1]:
        cloud(x + s * 8.05, 0.33, -25.25, 1.45)
        star((x + s * 7.52, 2.0, -25.1), 0.49, LEMON, GLAZE, 5, s * 0.17)
        star((x + s * 6.93, 2.77, -25.1), 0.26, MILK, LIGHT, 4, 0, 1.3)


def landscape():
    global group
    group = "Horizon"
    # The entire horizon is modelled so the right mouse drag works through 360 degrees.
    for i in range(24):
        a = tau * i / 24
        r = rng.uniform(31, 44)
        x, z = sin(a) * r, -cos(a) * r
        h = rng.uniform(3.8, 8.5)
        if abs(x) < 12 and z < 0:
            h = 2.4
        ball((x, -2.0, z), (7.8, h * 0.82, 7.8), rng.choice([PINK, "ffb597", "efa6da", "ffcee0"]), SUGAR, 14, 6)
    for i in range(8):
        a = (i + 0.67) * tau / 8
        cloud(44 * sin(a), rng.uniform(3.8, 8.0), -44 * cos(a), rng.uniform(1.2, 2.1))
    for x, z, h, r, tint in [
        (-20, -26, 7.4, 5.4, MILK),
        (-15.9, -26, 6.7, 4.1, PINK),
        (17.9, -23, 6.95, 5.05, MILK),
        (23, -23, 7.62, 6, PINK),
        (11.5, -26, 5.75, 3.5, VANILLA),
        (26, 3, 11.0, 6.0, MILK),
        (-25, 11, 9.0, 5.7, PINK),
        (-10, 29, 10.0, 6.0, MILK),
        (16, 26, 9.0, 5.0, PINK),
    ]:
        waffle_peak(x, z, h, r, tint)
    group = "Foothills"
    for i in range(22):
        a = (i + 0.44) * tau / 22
        x, z = 20 * sin(a), -20 * cos(a)
        if z < 0 and abs(x) < 10:
            continue
        r = rng.uniform(3.6, 5.5)
        ball(
            (x, -1.55, z),
            (r, rng.uniform(2.5, 4.6), r),
            rng.choice(["ff94ba", "ffafbf", "ffd5ce"]),
            SUGAR,
            16,
            8,
        )


def cascade():
    global group
    group = "Cascade"
    for i in range(3):
        x, y, z = -9.6, -0.42 + 1.34 * i, -17.65
        r = 3.82 - i * 0.95
        for offset, h, col in [(0, 0.62, CAKE), (0.61, 0.23, VANILLA), (0.85, 0.52, TOAST)]:
            lathe((x, y + offset, z), [(0, r), (0.09, r + 0.03), (h - 0.06, r + 0.03), (h, r)], col, CRUMB, 32)
        frosting((x, y + 1.33, z), r, 0.84, COCOA, 64, 15)
    # Animated chocolate over three terraces.
    points = [
        (-16.8, 4.03),
        (-15.9, 4.02),
        (-15.53, 3.85),
        (-15.39, 3.52),
        (-15.38, 2.76),
        (-14.91, 2.67),
        (-14.56, 2.53),
        (-14.45, 2.22),
        (-14.41, 1.42),
        (-13.9, 1.35),
        (-13.54, 1.11),
        (-13.47, 0.79),
        (-13.4, 0.23),
        (-13.2, 0.08),
    ]
    points += [(z, 0.026) for z in np.linspace(-12.8, -0.82, 60)]
    strips = []
    for z, y in points:
        t = max(0, z + 13)
        dx = 1.1 * sin(t * 1.06) - 0.67 * max(0, t - 3)
        width = 0.58 + 0.08 * (4 - y) + 0.03 * t
        strips.append([(-9.6 + dx + u * width, y - 0.021 * u * u, z) for u in np.linspace(-1, 1, 14)])
    uv = np.stack(np.meshgrid(np.linspace(0, 1, 14), np.arange(len(strips)) * 0.41), -1)
    grid(V(strips), COCOA, SYRUP, uv, reverse=True)
    for i in range(9):
        ball(
            (-9.6 + 0.24 * (i - 4), 0.075, -13.18 + rng.uniform(-0.16, 0.16)),
            rng.uniform(0.09, 0.26),
            "c66a43",
            GLAZE,
            8,
            4,
        )
    for j, offset in enumerate([-0.98, 0.09, 1.0]):
        ball((-9.6 + offset, 4.15, -17.48), 0.59, [ROSE, VANILLA, AQUA][j], GLAZE, 14, 8)
    for dx in [-1, 1]:
        stick((-9.6 + dx * 0.6, 4.0, -17.6), (-9.6 + dx * 1.31, 5.51, -17.7), 0.14, COCOA, STRIPE, 10, 1.6)


def lollipop(x, z, r, tint, lean, yaw, height=2.52):
    base = V([x, -0.12, z])
    frame = rot(Y, yaw) @ rot(Z, lean)
    tip = base + frame @ Y * height * r
    stick(base, tip, 0.075 * r, MILK, GLAZE, 10)
    ball(tip, V([1.0, 1.0, 0.31]) * r, tint, SWIRL, 32, 14, frame)
    for s in [-1, 1]:
        ball(
            tip - frame @ Y * (1.07 * r) + frame @ X * (s * 0.16 * r),
            V([0.19, 0.12, 0.09]) * r,
            GOLD,
            GLAZE,
            8,
            4,
            frame @ rot(Z, s * 0.36),
        )
    ball(tip - frame @ Y * (1.1 * r), 0.105 * r, ROSE, GLAZE, 8, 4)


def cane(x, z, h, sign=1, tint=BERRY, angle=0.0):
    frame = rot(Y, angle) @ rot(Z, -sign * 0.14)
    path = [V([0, -0.065, 0])] + [
        V([sign * 0.2 * (1 - cos(a)), 0.8 + 0.2 * sin(a), 0]) for a in np.linspace(0, pi, 18)
    ]
    path.append(V([sign * 0.4, 0.737, 0]))
    tube(V(path) @ frame.T * h + [x, 0, z], 0.074 * h, tint, STRIPE, 12, 5 / h)
    ball(V([x, 0, z]) + frame @ path[-1] * h, 0.074 * h, MILK, GLAZE, 10, 4)


def macaron(x, y, z, r, tint, angle=0):
    axis = rot(Z, angle)
    for s in [-1, 1]:
        profile = [(0.11, 0.92), (0.18, 1), (0.24, 0.94), (0.31, 1), (0.46, 0.91), (0.55, 0.72), (0.58, 0.01)]
        lathe((x, y, z), [(a * s, b) for a, b in profile[::s]], tint, CRUMB, 16, r, axis)
    barrel(V([x, y, z]) - axis @ Y * 0.15 * r, 0.93 * r, 0.3 * r, MILK, GLAZE, 16, r * 0.09, rotation=axis)


def cupcake(x, z, r, wrapper, icing):
    def paper(a, y, rad):
        return y, rad * (1 + 0.052 * np.cos(16 * a))

    lathe(
        (x, -0.08, z),
        [(0, 0.63), (0.16, 0.685), (0.94, 0.96), (1.0, 0.95)],
        wrapper,
        SUGAR,
        48,
        r,
        deform=paper,
    )
    ball((x, r * 0.96, z), (r, r * 0.45, r), TOAST, CRUMB, 16, 7)
    frosting((x, r * 1.17, z), r, 0.8 * r, icing, 52, 10)
    twist((x, 1.37 * r, z), 0.83 * r, 1.05 * r, MILK)
    cherry = V([x, 2.46 * r, z])
    ball(cherry, 0.26 * r, BERRY, GLAZE, 12, 7)
    tube(V([[0, 0.17, 0], [0.02, 0.42, 0], [0.18, 0.59, 0], [0.32, 0.64, 0]]) * r + cherry, 0.026 * r, COCOA)
    for j in range(13):
        t = tau * j / 13.0
        ball(
            V([x, 0, z]) + V([0.97 * sin(t), 1.42, 0.97 * cos(t)]) * r,
            V([0.095, 0.04, 0.048]) * r,
            rng.choice(DROPS),
            GLAZE,
            6,
            3,
            rot(Y, t) @ rot(Z, cos(j * 3.75)),
        )


def fir(x, z, r, tint):
    stick([x, -0.12, z], [x, 1.1 * r, z], 0.135 * r, TOAST)
    for i in range(3):
        rad = (0.95 - 0.18 * i) * r
        lathe(
            (x, (0.54 + i * 0.59) * r, z),
            [(0, 0.12), (0.03, 0.86), (0.12, 1), (0.26, 0.96), (0.66, 0.62), (1.39, 0.02)],
            [tint, MILK, tint][i],
            SUGAR,
            11,
            (rad, r, rad),
        )
    ball((x, 3 * r, z), 0.145 * r, GOLD, GLAZE, 8, 4)


def props():
    global group
    group = "Garden"
    for x, z, r, col, lean, yaw in [
        (-11.84, -3, 1.24, BERRY, 0.11, 0.33),
        (-10.05, -4.7, 0.86, AQUA, 0.03, 0.44),
        (11.68, -3.75, 1.25, AQUA, -0.10, -0.41),
        (10.25, -4.5, 0.77, ROSE, 0.12, -0.25),
        (-6.15, -10.3, 0.61, ROSE, 0.22, 0.28),
        (7.22, -10.05, 0.63, LILAC, -0.18, -0.26),
        (12.11, 3.4, 0.85, ROSE, 0.18, -0.78),
        (-11.65, 3.6, 0.83, GOLD, -0.14, 0.8),
        (-5.8, 13.1, 1.03, AQUA, 0.13, 2.66),
        (6.7, 13.5, 1.12, ROSE, -0.18, -2.56),
    ]:
        lollipop(x, z, r, col, lean, yaw)
    for x, z, h, s, a in [
        (-9.86, -1.54, 2.16, -1, 0.36),
        (9.63, -1.26, 1.93, -1, -0.27),
        (8.55, -8.8, 2.4, 1, -0.65),
        (-4.15, -11.64, 1.82, 1, 0.2),
        (-9.86, 6.22, 1.98, 1, 0.42),
        (9.84, 6.36, 2.15, -1, -0.43),
        (-3.6, 13.2, 2.48, -1, 3.1),
        (8.31, 11.73, 2.5, 1, 2.8),
    ]:
        cane(x, z, h, s, angle=a)
    group = "Patisserie"
    cupcake(-12.68, -8.81, 1.42, AQUA, ROSE)
    cupcake(11.85, -9.7, 1.62, ROSE, LEMON)
    cupcake(1.9, 16.5, 1.53, LILAC, ROSE)
    cupcake(-14.98, 6.9, 1.84, GOLD, LILAC)
    for i in range(3):
        macaron(9.9 + i * 0.06, 0.43 + 0.82 * i, 0.4, 0.84, [BERRY, LEMON, MINT][i], 0.05 * (i - 1))
        macaron(-10.52 + 0.15 * i, 0.38 + 0.72 * i, 1.4, 0.73, [AQUA, LILAC][i % 2], -0.08 * i)
    macaron(9.03, 0.47, 1.48, 0.64, ROSE, -0.65)
    macaron(-9.51, 0.49, 2.13, 0.66, LEMON, -0.88)
    group = "Orchard"
    for x, z, r, t in [
        (-15, -14, 1.62, MINT),
        (-6.13, -14, 0.87, MINT),
        (-4.74, -17, 1.06, LILAC),
        (6.17, -15.0, 1.25, MINT),
        (7.85, -13.67, 0.92, AQUA),
        (8.78, -17.02, 1.36, ROSE),
        (14, 11, 1.5, ROSE),
        (-11, 14, 1.25, MINT),
        (-9.6, 15, 0.91, AQUA),
        (15, -6, 1.63, MINT),
        (-16, 2, 1.65, LILAC),
        (9, 15, 1.8, AQUA),
    ]:
        fir(x, z, r, t)
    for x, z, r, t in [
        (-16.9, -10, 1.47, PINK),
        (13.1, -15.88, 1.76, ROSE),
        (17, 2, 1.89, LILAC),
        (-6.33, 17, 1.79, AQUA),
    ]:
        lathe((x, -0.44, z), [(0, 0.23), (1.94, 0.87), (2.0, 0.74)], CAKE, WAFFLE, 20, r, tiling=(9, 5))
        twist((x, r * 1.68, z), r * 1.12, r * 1.67, t, seg=30)
        stick((x, 2 * r, z), (x + 0.88 * r, r * 3.33, z), r * 0.116, COCOA, STRIPE, 10, 2 / r)
    group = "Bonbons"
    for x, z in [
        (-8.94, -3.3),
        (9.38, -2.8),
        (-9.41, 0.2),
        (9.35, 2.62),
        (-9.36, 4.26),
        (9.26, 4.39),
        (7.2, -9.4),
        (-6.1, -9.63),
        (-2.52, -11.24),
        (4.96, -11.1),
        (-5.0, 10.0),
        (4.24, 10.81),
    ]:
        for j in range(6):
            dx, dz = rng.uniform(-0.72, 0.72), rng.uniform(-0.71, 0.71)
            r = rng.uniform(0.16, 0.47)
            ball((x + dx, 0.074, z + dz), (r, r * rng.uniform(0.9, 1.6), r), rng.choice(DROPS), GLAZE, 9, 5)
    group = "HundredsAndThousands"
    for j in range(325):
        a = rng.random() * tau
        radius = rng.uniform(1.01, 1.26)
        x, z = 8.7 * sin(a) * radius, 7.53 * cos(a) * radius
        if abs(x) < 7.93 and abs(z) < 7.64:
            continue
        s = rng.uniform(0.09, 0.19)
        ball((x, 0.043, z), (s, 0.048, 0.057), rng.choice(DROPS), GLAZE, 6, 3, rot(Y, j * 2.36))


def donut(x, y, z, r, tint, roll):
    frame = rot(Y, roll) @ rot(X, -0.4)
    # The dough and glossy glaze share a toroidal profile.
    for coat in [False, True]:
        u = np.linspace(0, tau, 33)[None, :]
        v = np.linspace(0.08, pi - 0.1, 9)[:, None] if coat else np.linspace(-pi, pi, 13)[:, None]
        if coat:
            v = v - 0.48 * (0.5 + 0.5 * np.sin(9 * u + np.cos(4 * u))) ** 2 * np.maximum(0, 1 - v)
        radius = 0.367 if coat else 0.341
        d = 0.68 + radius * np.cos(v)
        p = np.stack(np.broadcast_arrays(d * np.sin(u), d * np.cos(u), radius * np.sin(v)), -1)
        grid(
            (p * r) @ frame.T + [x, y, z],
            tint if coat else CAKE,
            GLAZE if coat else CRUMB,
            loop=True,
            reverse=True,
        )
    for j in range(30):
        t = 2.4 * j
        a = rng.uniform(0.53, 0.84)
        pos = V([x, y, z]) + frame @ V([a * sin(t), a * cos(t), 0.355]) * r
        ball(pos, V([0.099, 0.034, 0.034]) * r, rng.choice(DROPS), GLAZE, 6, 3, frame @ rot(Z, cos(j) * 1.8))


def details():
    global group
    group = "Sunshine"
    # Sun with a smiling face over the chocolate cascade.
    c = V([-8.48, 4.08, -26.2])
    ball(c, 0.915, "ffdf4d", LIGHT, 28, 12)
    for i in range(12):
        t = i * pi / 6
        ball(c + V([cos(t), sin(t), 0]) * 1.26, (0.202, 0.064, 0.065), "ffdc53", LIGHT, 8, 4, rot(Z, t))
    for s in [-1, 1]:
        ball(c + [s * 0.41, -0.061, 0.82], (0.126, 0.066, 0.05), "ffa348", LIGHT, 10, 5)
        tube(
            [c + [s * 0.261 + 0.095 * cos(t), 0.109 + 0.116 * sin(t), 0.891] for t in np.linspace(0, pi, 10)],
            0.032,
            COCOA,
            LIGHT,
        )
    tube(
        [c + [0.151 * cos(t), -0.088 - 0.127 * sin(t), 0.897] for t in np.linspace(0, pi, 10)],
        0.033,
        COCOA,
        LIGHT,
    )
    cloud(9.42, 3.61, -27.3, 1.24)
    cloud(-13.88, 3.38, -30.8, 1.36)
    group = "Pralines"
    donut(-8.57, 0.62, 7.67, 0.935, ROSE, 0.55)
    donut(8.43, 0.61, 7.82, 0.91, AQUA, -0.53)
    donut(-14.4, 0.84, -0.36, 1.37, LILAC, 1.11)
    donut(14.9, 0.66, -0.14, 1.26, ROSE, -1.08)
    donut(-2.53, 0.68, 14.86, 1.55, LEMON, 2.97)
    # Bubblegum and marshmallow banks bridge the space between landmarks.
    group = "Marshmallow"
    sites = [
        (-14.96, 3.9, 1.48),
        (14.28, 5.14, 1.54),
        (-11.66, 9.73, 1.13),
        (11.52, 9.26, 1.15),
        (-4.21, -16.1, 1.25),
        (7.94, -17.51, 1.38),
        (-13.72, -8.4, 1.24),
        (-8.1, 16.36, 1.25),
        (12.12, -9.49, 1.26),
        (6.76, 16.5, 1.64),
        (-15.33, -3.75, 1.4),
        (15.63, -4.0, 1.54),
    ]
    for x, z, r in sites:
        for j in range(7):
            a = j * 2.4
            d = sqrt(j) * 0.83 * r
            radius = r * (1.0 - j * 0.093)
            ball(
                (x + d * sin(a), -0.16, z + d * cos(a)),
                (radius, radius * rng.uniform(0.86, 1.55), radius),
                rng.choice(["ffbfd6", "ff96b7", "ffdcd2", "f8c1f3", MILK]),
                SUGAR,
                12,
                7,
            )

    group = "Piping"
    # Icing and fruit drops around the path, cake tiers and castle gate.
    for i in range(13):
        z = -9.3 - i * 0.4
        center = 0.9 + 1.18 * sin(-z * 0.83 + 0.3)
        for side in [-1, 1]:
            ball((center + 1.11 * side, 0.045, z), (0.146, 0.116, 0.146), rng.choice(DROPS), GLAZE, 8, 4)
    for i in range(24):
        a = tau * i / 24
        if abs(sin(a)) > 0.33:
            ball(
                (1.65 + 3.02 * sin(a), 0.898, -18.2 + 3.02 * cos(a)),
                0.172,
                [GOLD, MILK, BERRY][i % 3],
                GLAZE,
                8,
                5,
            )
    for x, z in [(-9.14, -7.38), (9.37, -6.38), (-12.73, 0.52), (11.78, 1.56), (-6.7, 9.4), (6.92, 9.96)]:
        for i in range(5):
            ball(
                (x + cos(i * 2.4) * 0.61, 0.12, z + sin(i * 2.4) * 0.52),
                (0.36, 0.25, 0.34),
                rng.choice(DROPS),
                GLAZE,
                9,
                5,
            )


def assemble(items):
    p, n, col, uv, style, f = zip(*items)
    faces = np.vstack([fi + off for fi, off in zip(f, np.cumsum([0] + list(map(len, p))))])
    a, b, c = np.vstack(p)[faces].transpose(1, 0, 2)
    faces = faces[np.linalg.norm(np.cross(b - a, c - a), axis=-1) > 1e-8]
    return [np.concatenate(arr).astype("f") for arr in (p, n, col, uv, style)] + [faces.astype("i")]


def main():
    landscape()
    palace()
    cascade()
    props()
    details()
    world = {name: assemble(items) for name, items in groups.items()}
    print({name: len(mesh[-1]) for name, mesh in world.items()})
    print(sum(len(mesh[-1]) for mesh in world.values()), "triangles")
    if "--count" not in sys.argv:
        bake(world)
        export(world)


def visibility(scene, p, n, samples, ground=False):
    # Cosine-weighted sky visibility plus soft sunlight. A small bias is
    # especially important on the icing, which sits close to the sponge.
    p = np.ascontiguousarray(p + n * 0.013, dtype="f")
    ao, weights, sunlight = np.zeros((3, len(p)), "f")
    for i in range(samples):
        y = (i + 0.5) / samples * (1 if ground else 2) - (0 if ground else 1)
        a = i * 2.39996
        v = V([sin(a) * sqrt(1 - y * y), y, cos(a) * sqrt(1 - y * y)], "f")
        cosine = np.maximum(0, np.sum(n * v, axis=1))
        d = scene.run(p, np.tile(v, (len(p), 1)), query="DISTANCE")
        if y < 0:
            d = np.minimum(d, abs(p[:, 1] / y))
        ao += cosine / (1 + d * 2.75)
        weights += cosine
    for i in range(samples // 2):
        a = i * 2.39996
        r = 0.135 * sqrt((i + 0.5) * 2 / samples)
        v = unit(V([-0.48 + r * sin(a), 0.83, 0.31 + r * cos(a)], "f"))
        d = scene.run(p, np.tile(v, (len(p), 1)), query="DISTANCE")
        sunlight += (d > 21) / (samples // 2)
    return np.clip(1 - ao / np.maximum(weights, 0.001), 0, 1), np.minimum(sunlight, 1.0)


def bake(world):
    scene = EmbreeScene()
    _occluders = [
        TriangleMesh(scene, mesh[0], mesh[-1])
        for key, mesh in world.items()
        if key not in ("Prism", "Horizon", "HundredsAndThousands")
    ]
    for mesh in world.values():
        ao, sun = visibility(scene, mesh[0], mesh[1], 8 if FAST else 80)
        mesh.extend((ao, sun))
    # One linear ground visibility channel per quality tier. Optional props
    # must never leave a floating shadow when a lower tier hides them.
    size = 384 if FAST else 1024
    axis = ((np.arange(size) + 0.5) / size - 0.5) * 42
    x, z = np.meshgrid(axis, axis)
    points = np.stack((x.ravel(), np.zeros(x.size), z.ravel()), -1)
    mask = np.ones((len(points), 3))
    ids = np.where(np.linalg.norm(points, axis=-1) > 5.5)[0]
    for tier, hidden in enumerate([MEDIUM | HIGH, HIGH, set()]):
        scene = EmbreeScene()
        _occluders = [
            TriangleMesh(scene, mesh[0], mesh[5])
            for key, mesh in world.items()
            if key not in hidden and key not in ("Prism", "Horizon", "HundredsAndThousands")
        ]
        for chunk in np.array_split(ids, 10):
            ao, sun = visibility(scene, points[chunk], Y[None, :], 8 if FAST else 40, True)
            mask[chunk, tier] = (0.38 + 0.62 * ao) * (0.73 + 0.27 * sun)
    mask = mask.reshape(size, size, 3)
    for i in [0, 1]:
        mask = (np.roll(mask, 1, i) + 2 * mask + np.roll(mask, -1, i)) * 0.25

    def block(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    rows = b"".join(b"\x00" + row.tobytes() for row in np.rint(mask * 255).astype("u1"))
    (OUT / "visibility.png").write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + block(b"IHDR", header)
        + block(b"IDAT", zlib.compress(rows, 9))
        + block(b"IEND", b"")
    )


def export(world):
    """Store ordinary, editable GLB geometry. No game-side generator required."""
    binary = bytearray()
    model = {
        "asset": {"version": "2.0", "generator": "Card War confectionery"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(world)))}],
        "nodes": [],
        "meshes": [],
        "accessors": [],
        "bufferViews": [],
    }

    def accessor(data):
        data = np.ascontiguousarray(data)
        index = len(model["accessors"])
        attrib = {
            "bufferView": index,
            "count": len(data),
            "type": "SCALAR" if data.ndim == 1 else f"VEC{data.shape[1]}",
            "componentType": {"f": 5126, "I": 5125, "B": 5121}[data.dtype.char],
        }
        if data.ndim == 2 and data.shape[1] == 3:
            attrib.update(min=data.min(0).tolist(), max=data.max(0).tolist())
        if data.dtype.char == "B":
            attrib["normalized"] = True
        model["accessors"].append(attrib)
        model["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": data.nbytes})
        binary.extend(data.tobytes())
        return index

    for name, (p, n, rgb, uv, style, faces, ao, sun) in world.items():
        rgba = np.column_stack((rgb, ao))
        attributes = {
            "POSITION": accessor(p),
            "NORMAL": accessor(n),
            "COLOR_0": accessor(np.rint(rgba * 255).astype("u1")),
            "TEXCOORD_0": accessor(uv),
            "TEXCOORD_1": accessor(np.column_stack((style, sun))),
        }
        primitive = {"attributes": attributes, "indices": accessor(faces.flatten().astype("I"))}
        model["nodes"].append({"name": name, "mesh": len(model["meshes"])})
        model["meshes"].append({"name": name, "primitives": [primitive]})
    model["buffers"] = [{"byteLength": len(binary)}]
    desc = json.dumps(model, separators=(",", ":")).encode()
    desc += b" " * (-len(desc) % 4)
    (OUT / "sugar_valley.glb").write_bytes(
        struct.pack("<4sIII4s", b"glTF", 2, 28 + len(desc) + len(binary), len(desc), b"JSON")
        + desc
        + struct.pack("<I4s", len(binary), b"BIN\0")
        + binary
    )


if __name__ == "__main__":
    main()
