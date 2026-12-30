"""Card War's mushroom kingdom diorama. Run with numpy, Pillow and embreex.

Use --count for mesh budgets, --draft for a quick light bake. Geometry is
in metres, +Z towards the player. UV2.x selects scenery.gdshader surfaces.
"""

import random
import sys
from contextlib import contextmanager
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g
import numpy as np
from build_gpt_candy_world import V, X, Y, Z, lathe, rot, stick, tube
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "mario_world"
rng = random.Random(3261)
(
    MATTE,
    GLOSS,
    DIRT,
    TURF,
    CAP,
    TILES,
    CLOUD,
    STRIPE,
    FLAG,
    COIN,
    FALL,
    QUESTION,
    BRICK,
    LEAVES,
    BALLOON,
    GLASS,
    PENNANT,
    WALL,
    DOTS,
    FOAM,
) = range(20)
RED, GOLD, YELLOW, IVORY, BLUE = "f12539", "ffb414", "ffdc20", "fff5db", "1575f6"
GREEN, LIME, GRASS, WOOD, INK = "0eb447", "8fdb22", "77ce35", "b46736", "302233"
MEDIUM = {"Village", "Pipes", "Groves", "Bridges", "Garden", "Balloons", "Rails"}
DETAILS = {"Blossoms", "Foliage", "Trim", "Gardens", "Islets", "Lanterns", "Meadows"}


@contextmanager
def batch(name):
    old = g.group
    g.group = name
    yield
    g.group = old


@contextmanager
def place(x, y, z, yaw=0, scale=1):
    start = {name: len(items) for name, items in g.groups.items()}
    yield
    b = rot(Y, yaw)
    for name, parts in g.groups.items():
        for p, n, *_ in parts[start.get(name, 0) :]:
            p[:] = p @ b.T * scale + [x, y, z]
            n[:] = n @ b.T


@contextmanager
def tall(x, z):
    # Store the object's bearing above the five material bits of UV2.x.
    # This keeps all its parts together during the near-camera fade.
    start = {name: len(items) for name, items in g.groups.items()}
    sector = 1 + round(np.arctan2(x, z) * 48 / tau) % 48
    yield
    for name, parts in g.groups.items():
        for _, _, _, _, kinds, _ in parts[start.get(name, 0) :]:
            kinds[:] += 32 * sector


def orb(p, r, c, kind=MATTE, n=8, m=5, turn=None):
    g.ball(p, r, c, kind, n, m, turn)


def box(center, size, color, kind=MATTE, bevel=0):
    # Face-local UVs, bevelled edges with shared normals at the corners.
    half = V(size) * 0.5
    for i in range(3):
        for sign in (-1, 1):
            w, u, v = np.eye(3)[[i, (i + 1) % 3, (i + 2) % 3]]
            w, u = w * sign, u * sign
            steps = [-1, 1] if not bevel else [-1, -0.85, 0.85, 1]
            a, b = np.meshgrid(steps, steps)
            vec = w + a[..., None] * u + b[..., None] * v
            pos = vec * half
            if bevel:
                norm = g.unit(np.where(abs(vec) > 0.9, vec, 0))
                pos = np.sign(vec) * (half - bevel) + norm * bevel
            else:
                norm = np.broadcast_to(w, pos.shape).copy()
            uv = np.stack((pos @ u / (half @ abs(u)), pos @ v / (half @ abs(v))), -1)
            g.grid(pos + center, color, kind, uv, norm)


def drum(p, r, h, color, kind=MATTE, seg=12):
    lathe(p, [(0, r), (h - 0.028, r), (h, r - 0.026), (h, 0)], color, kind, seg)


def block(x, y, z, special=True, size=1.0, yaw=0):
    with place(x, y, z, yaw, size):
        box(
            (0, 0.5, 0),
            [1] * 3,
            "ffbf0c" if special else "c35d31",
            QUESTION if special else BRICK,
            0.058 if special else 0.032,
        )


def coin(x, y, z, turn=0, r=0.34):
    # A recessed face, rolled rim and raised vertical bar. Store the pivot for spin.
    idx = len(g.groups[g.group])
    profile = [
        (-0.12, 0),
        (-0.12, 0.72),
        (-0.2, 0.79),
        (-0.2, 0.93),
        (-0.115, 1),
        (0.115, 1),
        (0.2, 0.93),
        (0.2, 0.79),
        (0.12, 0.72),
        (0.12, 0),
    ]
    with place(x, y, z, turn, r):
        lathe((0, 0, 0), profile, "ffc20b", COIN, 12, rotation=rot(X, pi / 2))
        box((0, 0, 0), (0.27, 1.11, 0.46), "ffe43f", COIN)
    for p, _, _, uv, *_ in g.groups[g.group][idx:]:
        uv[:] = p[:, [0, 2]] - [x, z]


def trail(x, y, z, count=4, dx=1.0, dz=0, lift=0.36, r=0.32):
    for j in range(count):
        coin(x + j * dx, y + lift * sin(pi * j / (count - 1)), z + j * dz, j * 0.24 - 0.18, r)


def pipe(x, y, z, r=0.6, h=1.6):
    lip = h - 0.56 * r
    profile = [
        (-0.06, 0.98 * r),
        (lip - 0.04, 0.98 * r),
        (lip, r),
        (lip, 1.13 * r),
        (lip + 0.048, 1.16 * r),
        (h - 0.056, 1.16 * r),
        (h, 1.11 * r),
        (h, 0.86 * r),
        (h - 0.045, 0.82 * r),
        (h - 0.61 * r, 0.82 * r),
    ]
    lathe((x, y, z), profile, GREEN, GLOSS, 18)
    lathe((x, y, z), [(h - 0.64 * r, 0.84 * r), (h - 0.61 * r, 0)], "06452c", MATTE, 18)


def eyes(x, y, z, size=1, smile=False, kind=GLOSS):
    with place(x, y, z, 0, size):
        for s in [-1, 1]:
            orb((s * 0.157, 0, 0), (0.061, 0.145, 0.045), INK, kind, 7, 4)
            orb((s * 0.158 - 0.011, 0.065, 0.04), (0.019, 0.031, 0.009), "ffffff", kind, 5, 3)
        if smile:
            tube(
                [(t, -0.13 - 0.08 * cos(t * 8), 0.02) for t in np.linspace(-0.18, 0.18, 9)],
                0.014,
                INK,
                kind,
                4,
            )


def cap(y, color, dome=1):
    lathe(
        (0, y, 0),
        [
            (0, 0),
            (0, 0.8),
            (0.05, 0.96),
            (0.125, 1.0),
            (0.31, 0.994),
            (0.54, 0.926),
            (0.75, 0.795),
            (0.91, 0.59),
            (1.01, 0.32),
            (1.05, 0),
        ],
        color,
        CAP,
        20,
        axes=(1, dome, 1),
    )


def mushroom(x, y, z, scale=0.62, color=RED, yaw=0):
    with place(x, y, z, yaw, scale):
        lathe((0, 0, 0), [(0, 0.41), (0.08, 0.54), (0.27, 0.6), (0.61, 0.59), (0.76, 0.46)], IVORY, MATTE, 12)
        cap(0.65, color)
        eyes(0, 0.38, 0.595)


def star(x, y, z, scale, yaw=0):
    with place(x, y, z, yaw, scale):
        g.star((0, 0, 0), 1.0, "ffda13", GLOSS)
        eyes(0, 0.052, 0.335)


def island(x, y, z, rx, rz, bottom=-1.35, turf=GRASS, rocky=False):
    # Grass lip curves over the checkerboard walls. Elliptical terraces.
    steps = 16 if max(rx, rz) > 6.53 and min(rx, rz) > 5.8 else 32
    h = bottom - y
    profile = [(h, 0.24 if rocky else 0.94), (h * 0.45 - 0.14, 0.88 if rocky else 0.96), (-0.18, 0.98)]
    lathe((x, y, z), profile, "df974c", DIRT, steps, (rx, 1, rz))
    lathe(
        (x, y, z),
        [(-0.35, 0.97), (-0.29, 0.996), (-0.17, 1), (-0.052, 0.989), (0, 0.953), (0, 0.82), (0, 0.001)],
        turf,
        TURF,
        steps,
        (rx, 1, rz),
    )


def shore():
    # Match the round-rect cutout of the central island in court.gdshader.
    rows = []
    for y, radius in [(-1.2, 2.84), (-0.24, 2.95), (-0.18, 3.02), (-0.089, 3.04), (-0.003, 2.94)]:
        row = []
        for j in range(4):
            a = j * pi / 2
            for t in np.linspace(a, a + pi / 2, 11):
                row.append(
                    (
                        8.8 * np.sign(sin(a + 0.3)) + radius * sin(t),
                        y,
                        8.42 * np.sign(cos(a + 0.3)) + radius * cos(t),
                    )
                )
        rows.append(row + row[:1])
    g.grid(V(rows[:2]), "df974c", DIRT, loop=True)
    g.grid(V(rows[1:]), GRASS, TURF, loop=True)


def flag(x, y, z, w, big=False):
    stick((x, y, z), (x, y + w * 1.08, z), 0.039 * w, IVORY, GLOSS)
    orb((x, y + w * 1.09, z), 0.114 * w, GOLD, GLOSS)
    u, v = np.meshgrid(np.linspace(0, 1, 12), [0.0, 1.0])
    xy = np.stack([x + w * u, y + w * (0.68 + (v - 0.5) * 0.64 * (1 - u)), z + u * 0], -1)
    g.grid(xy, RED, PENNANT if big else FLAG, np.stack((u, (v - 0.5) * (1 - u)), -1))


def entrance(x, y, z, r, h, trim="edc287", color="7f3940", window=False):
    # Inset arched door or mullioned window, standing on the XY plane.
    for i, (size, c) in enumerate([(1.18, trim), (1, color)]):
        points = [[x - r * size, y], [x + r * size, y]] + [
            [x + r * size * cos(t), y + h + r * size * sin(t)] for t in np.linspace(0, pi, 11)
        ]
        p = np.column_stack((points, np.full(len(points), z + 0.016 * i)))
        g.add(
            p,
            np.tile(Z, (len(p), 1)),
            V([[0, j, j + 1] for j in range(1, len(p) - 1)]),
            c,
            GLASS if window and i else MATTE,
        )
    if window:
        box((x, y + h * 0.55, z + 0.03), (1.96 * r, 0.12 * r, 0.04), trim)
        box((x, y + (h + r) * 0.49, z + 0.03), (0.13 * r, h + r, 0.04), trim)
        box((x, y, z + 0.035), (2.52 * r, 0.24 * r, 0.095), trim)
    else:
        box((x, y + (h + r) * 0.48, z + 0.03), (0.052 * r, (h + r) * 0.94, 0.03), "572739")
        for s in [-1, 1]:
            orb((x + s * 0.26 * r, y + h * 0.55, z + 0.069), 0.097 * r, GOLD, GLOSS, 6, 4)


def turret(x, y, z, r, height, pennant=True):
    with place(x, y, z):
        lathe(
            (0, 0, 0),
            [(0, 1), (0.18, 1), (0.24, 0.89), (height - 0.29, 0.89), (height - 0.17, 1), (height, 1)],
            "fff8e7",
            WALL,
            14,
            (r, 1, r),
        )
        for level in [0.18, height - 0.25, height - 0.085]:
            drum((0, level, 0), r * 1.05, 0.086, "edc289", MATTE, 14)
        lathe(
            (0, height, 0),
            [(0, 1.29), (0.099, 1.26), (0.32, 1.012), (0.68, 0.78), (1.88, 0.09), (2, 0.012)],
            "e62143",
            TILES,
            16,
            (r, r, r),
        )
        top = height + 1.96 * r
        orb((0, top, 0), 0.081, GOLD, GLOSS)
        if pennant:
            flag(0, top - 0.04, 0, r * 1.04)
        for angle in [0, pi / 2, -pi / 2]:
            with place(0, 0, 0, angle):
                entrance(0, height - 0.38 - 1.04 * r, 0.91 * r, 0.242 * r, 0.55 * r, "d19969", "3267a6", True)


def castle():
    with tall(0, -20), batch("Castle"), place(0, 1.19, -20.62, 0, 0.996):
        box((0, 0.94, 0), (6.16, 1.88, 1.82), "fff5d8", WALL)
        box((0, 0.165, 0), (6.32, 0.33, 2), "ffcf9b")
        box((0, 1.8, 0), (6.4, 0.18, 1.96), "ffdeab")
        for side in (-1, 1):
            g.grid(
                V(
                    [
                        [(-3.22, 1.89, 1.18 * side), (3.22, 1.89, 1.18 * side)],
                        [(-2.73, 2.71, 0), (2.73, 2.71, 0)],
                    ]
                ),
                "ec2544",
                TILES,
                reverse=side < 0,
            )
            turret(side * 2.83, 0, 0.83, 0.58, 2.35)
            turret(side * 2.04, 0.64, -0.87, 0.435, 2.12)
            for k in range(2):
                entrance(side * (1.29 + 0.58 * k), 0.74, 0.93, 0.176, 0.54, "d5976a", "4181be", True)
        turret(0, 2.02, -0.44, 0.696, 1.57)
        box((0, 1.12, 1.12), (1.97, 2.24, 0.88), "fff7df", WALL)
        for s in [-1, 1]:
            box((s * 0.915, 0.99, 1.56), (0.206, 2.03, 0.19), IVORY)
            box((s * 0.915, 0.16, 1.56), (0.33, 0.32, 0.31), "fed89a")
            stick((0, 2.99, 1.61), (s * 1.13, 2.15, 1.61), 0.108, RED, TILES)
            stick((0, 2.85, 1.61), (s * 1.08, 2.07, 1.61), 0.061, GOLD)
        g.add(
            V([[-1, 2.2, 1.56], [1, 2.2, 1.56], [0, 3, 1.56]]), np.tile(Z, (3, 1)), V([[0, 1, 2]]), "fff4db"
        )
        entrance(0, 0.08, 1.586, 0.568, 0.832, "d59771", "952f34")
        for depth, r, c in [(1.598, 0.478, GOLD), (1.644, 0.408, "317fcb")]:
            orb((0, 2.118, depth), (r, r, 0.076), c, GLOSS, 18, 8)
        g.star((0, 2.129, 1.738), 0.351, YELLOW)
        for j in range(3):
            box((0, 0.04 - j * 0.028, 1.84 + j * 0.185), (1.53 + j * 0.24, 0.216 - j * 0.049, 0.27), IVORY)
        with batch("Trim"):
            for x in [-2.81, 2.81]:
                for j in range(3):
                    box((x - 0.27 + 0.27 * j, 2.326, 1.376), (0.149, 0.198, 0.122), IVORY)
            for x in [-1.23, 1.23]:
                for j in range(5):
                    box((x * 0.687, 0.54 + 0.26 * j, 1.67), (0.12, 0.115, 0.077), "eab275")


def falls(x, z, w, top, bottom):
    flow = [
        (top, z - 1.54),
        (top + 0.02, z - 0.2),
        (top, z),
        (top - 0.083, z + 0.156),
        (top - 0.26, z + 0.219),
        (bottom, z + 0.29),
    ]
    u, v = np.meshgrid(np.linspace(0, 1, 18), np.arange(len(flow)))
    ys, zs = V(flow).T
    p = np.stack((x + (u - 0.5) * w * (1 + 0.14 * (v == 5)), ys[v], zs[v] + 0.041 * np.sin(u * 31)), -1)
    g.grid(p, "58d6fb", FALL, np.stack((u, ys[v] - zs[v]), -1), reverse=True)
    for i in range(9):
        orb(
            (x + w * (i / 8 - 0.5), bottom + 0.032, z + 0.32 + rng.uniform(-0.08, 0.13)),
            (w * 0.155, rng.uniform(0.128, 0.264), 0.27),
            "ffffff",
            FOAM,
            7,
            4,
        )


def cottage(x, y, z, radius, color, yaw):
    with tall(x, z), place(x, y, z, yaw, radius):
        lathe((0, 0, 0), [(0, 0.78), (0.14, 0.79), (0.19, 0.735), (1.07, 0.714)], "fff2bf", MATTE, 16)
        drum((0, 0.044, 0), 0.81, 0.127, "c57b3f")
        cap(1, color, 0.96)
        entrance(0, 0.02, 0.755, 0.238, 0.442, "bc6b33", "873f25")
        for side in [-1, 1]:
            with place(0, 0, 0, 1.14 * side):
                entrance(0, 0.36, 0.742, 0.18, 0.194, "c47734", "55bcec", True)
        box((0, 0.06, 0.89), (0.81, 0.127, 0.28), IVORY)
        box((0, 0.025, 1.09), (0.92, 0.069, 0.19), "e3ab6d")
        drum((0.53, 1.54, -0.22), 0.135, 0.54, "b15a32", BRICK, 9)
        drum((0.53, 2.04, -0.22), 0.18, 0.11, IVORY, MATTE, 9)


def tree(x, y, z, height, dense=False):
    with place(x, y, z, 0, height):
        lathe((0, 0, 0), [(0, 0.103), (0.108, 0.068), (0.575, 0.048)], "9e5431", MATTE, 7)
        color = rng.choice(["32a938", "36b347", "6bc733", "25ae5a"])
        orb((0, 0.64, 0), (0.337, 0.371, 0.34), color, LEAVES, 10, 7)
        if dense:
            with batch("Foliage"):
                for j in range(7):
                    t = tau * j / 7
                    orb(
                        (0.235 * cos(t), 0.53 + 0.045 * cos(3 * t), 0.235 * sin(t)),
                        (0.153, 0.186, 0.149),
                        color,
                        LEAVES,
                        7,
                        4,
                    )
                orb((0.015, 0.854, 0), (0.246, 0.209, 0.254), "76ce21", LEAVES)


def bean(x, y, z, h):
    with tall(x, z), place(x, y, z, 0, h):
        points = [(0.055 * sin(t * 12), t, 0.055 * cos(t * 12)) for t in np.linspace(0, 1, 35)]
        tube(points, np.linspace(0.029, 0.011, 35), "479715", GLOSS, 7)
        for j in range(11):
            s = (-1) ** j
            t = 0.095 + j * 0.089
            a = V([0.055 * sin(t * 12), t, 0.055 * cos(t * 12)])
            b = a + [0.09 * s, 0.061, 0.02]
            stick(a, b, 0.009, "5fb319", GLOSS, 5)
            orb(b, (0.077, 0.031, 0.048), LIME, GLOSS, 7, 4, rot(Z, 0.455 * s))


def bridge(x, y, z, length, yaw, colorful=True):
    with place(x, y, z, yaw):
        for j in range(13):
            a = j / 12 - 0.5
            level = 0.455 * (1 - 4 * a * a)
            with place(0, level, length * a):
                box((0, -0.181, 0), (1.94, 0.36, length / 12 + 0.016), "ca7544")
                for side in [-1, 1]:
                    color = [RED, "ffcd56", "48acec", "f37c59", IVORY][j % 5] if colorful else IVORY
                    box((side * 0.96, 0.107, 0), (0.264, 0.26, length / 12 + 0.01), color)
                if j % 6 == 0:
                    for side in [-1, 1]:
                        box((side * 0.96, 0.15, 0), (0.294, 0.485, 0.28), "ffd295")
                        box((side * 0.96, 0.41, 0), (0.32, 0.081, 0.314), IVORY)
                box((0, 0.024, 0), (1.64, 0.061, length / 12 - 0.01), "ffae68" if j % 2 else "ffdb8e", WALL)


def valley():
    with batch("Banks"):
        shore()
        island(0, 1.19, -21.86, 5.92, 4.55)
        island(0.23, 0.256, -17.44, 2.34, 1.53)
        island(-11.9, 0.08, -17.69, 6.5, 5.33)
        island(12.9, 0.18, -16.48, 6.59, 4.68)
        island(15.18, 1.64, -17.76, 4.74, 3.37)
        island(18.38, 2.79, -18.56, 3.38, 3.21)
        for s in [-1, 1]:
            island(18.52 * s, 0.135, -5.71, 5.72, 6.415)
            island(19.22 * s, 0.1, 5.91, 5.3, 5.53)
            island(12.2 * s, 0.22, 17.1, 6.73, 4.52)
        island(0, 0.29, 18.62, 6.02, 4.9)
        for j in range(16):
            a = tau * j / 16
            island(26.9 * sin(a), rng.uniform(0.22, 1.08), 26.9 * cos(a), 6.55, 5.86)
    castle()
    with batch("Cascade"):
        for s in [-1, 1]:
            falls(2.925 * s, -17.476, 1.504, 1.236, -0.84)
        falls(0.23, -15.87, 1.644, 0.288, -0.82)
    with batch("Cottages"):
        cottage(-11.16, 0.08, -15.43, 1.67, RED, 0.435)
        cottage(-8.14, 0.08, -16.92, 1.265, BLUE, 0.07)
        cottage(-14.12, 0.08, -18.11, 1.37, "ffb30e", 0.36)
        cottage(1.9, 0.29, 18.04, 1.8, "ffb514", pi + 0.5)
        cottage(-17.5, 0.135, -4.71, 1.43, "26bc63", 1.48)
    with batch("Village"):
        cottage(-2.3, 0.29, 18.54, 1.42, BLUE, pi - 0.68)
        cottage(-11.6, 0.22, 16.14, 1.48, RED, 2.5)
        cottage(11.6, 0.22, 16.14, 1.18, "ee438e", -2.5)
        cottage(17.2, 0.1, 5.21, 1.42, RED, -1.93)
        for x, z, r, c in [
            (7.7, -16.33, 0.926, "ffae19"),
            (9.38, -18.16, 1.3, RED),
            (6.88, -17.42, 0.72, BLUE),
            (14.43, -4.2, 1.26, RED),
            (-14.41, 4.75, 1.38, BLUE),
            (-16.24, 4.1, 1.01, RED),
        ]:
            with tall(x, z), place(x, 0.17 if z < 0 else 0.1, z, 0, r):
                lathe((0, 0, 0), [(0, 0.36), (0.18, 0.25), (1.27, 0.172), (1.576, 0.36)], IVORY, MATTE, 12)
                cap(1.53, c, 0.51)
    with batch("Crossing"):
        bridge(-7.33, 0.05, -12.46, 4.37, 0.825)
        bridge(0, 0.135, 12.73, 3.8, 0, False)
    with batch("Bridges"):
        bridge(12.96, 0.1, 5.2, 4.33, 1.43)
        bridge(-12.74, 0.076, -3.49, 4.16, -1.51)
    with batch("Plumbing"):
        pipe(8.89, 0.18, -13.89, 0.59, 2.27)
        pipe(14.69, 0.135, -6.73, 0.807, 1.89)
        path = [(8.9, 1, -13.89), (10.754, 1, -13.89)] + [
            (10.76 + 0.72 * sin(t), 0.28 + 0.72 * cos(t), -13.89) for t in np.linspace(0.2, pi / 2, 6)
        ]
        tube(path + [(11.48, 0.15, -13.89)], 0.42, GREEN, GLOSS, 14)
        stick((9.84, 1, -13.89), (10.051, 1, -13.89), 0.482, "0e9e3c", GLOSS, 14)
        bean(8.89, 2.28, -13.89, 3.43)
        with tall(13.9, -16.7):
            for i in range(4):
                block(12.41 + i * 1.035, 2.45, -16.7, i == 1)
            trail(12.6, 3.94, -16.71, 4)
        trail(4.22, 0.62, -12.334, 4, 0.845)
        trail(-6.074, 0.62, -15.762, 4, 0.704, 0.91, 0.81)
        with tall(-16, 3.3):
            for i in range(5):
                block(-16, 1.53, 1.29 + i, i == 2, 1, 1.57)
            trail(-16, 2.96, 1.31, 5, 0, 1)
        trail(8.23, 1.09, 13.89, 4)
    with batch("Pipes"):
        for x, z, y, h in [
            (15.4, 1.61, 0.1, 1.54),
            (16.873, 1.43, 0.1, 2.54),
            (-9, 16.2, 0.22, 2.38),
            (-14.9, -7.44, 0.135, 1.84),
            (5.56, 18.56, 0.29, 3.1),
            (-5.02, 18.35, 0.29, 1.48),
        ]:
            pipe(x, y, z, 0.705, h)
        bean(-9, 2.36, 16.2, 3.24)
        with tall(15.22, -9.893):
            for j in range(4):
                block(15.22, 2.22, -10.89 + j * 1.03, j == 1, 0.99, pi / 2)
            star(15.22, 4.12, -9.893, 0.67, -1.15)
        star(-1.45, 1.81, 15.02, 0.57, 3.14)
        trail(-12.74, 1.23, -3.43, 4, 0.874, 0, 0.59)


def hill(x, z, h, r, color, kind, happy):
    with place(x, -1, z, np.arctan2(-x, -z)):
        lathe(
            (0, 0, 0),
            [
                (0, r),
                (h * 0.4, r),
                (h - r * 0.78, r),
                (h - r * 0.424, r * 0.9),
                (h - r * 0.178, r * 0.69),
                (h - r * 0.047, r * 0.39),
                (h, 0),
            ],
            color,
            kind,
            14,
        )
        if happy:
            eyes(0, h - r * 0.797, r * 0.99, r * 0.958, True)


def skyline():
    with batch("Horizon"):
        for j in range(27):
            t = j * tau / 27
            d = rng.uniform(31.6, 38.7)
            h = rng.uniform(2.2, 5.1) if abs(t - pi) > 0.4 else 1.83
            hill(
                d * sin(t),
                d * cos(t),
                h,
                rng.uniform(2.45, 4.35),
                rng.choice(["3fc89e", "61c9f2", "b0db36", "ffa499", "ffd74f", "29cb71"]),
                STRIPE if j % 2 else DOTS,
                j % 3 == 0,
            )
        for x, z, h, r, color, kind in [
            (-22.2, -20, 5.97, 2.64, "37c3ec", DOTS),
            (-18.46, -22, 5.25, 2.17, "ffcb3d", STRIPE),
            (21.61, -19.8, 6.46, 2.78, "78de37", STRIPE),
            (17.86, -23.5, 5.9, 2.17, "2bbdfe", DOTS),
            (-8.14, -27, 4.31, 1.94, "f38996", DOTS),
        ]:
            hill(x, z, h, r, color, kind, True)
    with batch("Clouds"):
        for x, y, z, size in [
            (-15.56, 5.54, -21.26, 1.08),
            (-6.62, 4.92, -24.6, 0.875),
            (4.67, 5.29, -23.65, 0.831),
            (14.845, 5.86, -20.33, 1.12),
            (-24, 5.69, -6.71, 1),
            (24, 6.12, -4.55, 1),
            (20, 5.5, 12, 1),
            (9.8, 5.48, 24.48, 1.1),
            (-6.14, 6, 26, 0.85),
            (-22, 6.45, 15.9, 1.2),
        ]:
            with tall(x, z), place(x, y, z, np.arctan2(-x, -z), size):
                for a, b, r in [
                    (-1.08, -0.27, 0.64),
                    (1.08, -0.24, 0.69),
                    (-0.56, 0.11, 0.791),
                    (0.32, 0.19, 0.99),
                    (0, -0.31, 0.934),
                ]:
                    orb((a, b, 0), (r, r * 0.87, r * 0.695), "fffefa", CLOUD, 10, 6)
                eyes(0.058, 0.107, 0.775, 1.044, True, CLOUD)
    with batch("Balloons"):
        for x, y, z, color in [
            (-11.78, 4.34, -23, "f56182"),
            (9.16, 4.29, -22.78, "ff904e"),
            (19.21, 5.05, 6.96, RED),
            (-17.91, 5, 10, BLUE),
            (1, 5.21, 22, "ed6990"),
        ]:
            with tall(x, z):
                lathe(
                    (x, y, z),
                    [
                        (-0.72, 0.16),
                        (-0.336, 0.455),
                        (0.032, 0.526),
                        (0.382, 0.419),
                        (0.532, 0.246),
                        (0.6, 0),
                    ],
                    color,
                    BALLOON,
                    16,
                )
                for s in [-0.121, 0.121]:
                    stick((x + s, y - 0.73, z), (x + s, y - 1.07, z), 0.015, WOOD, BALLOON, 4)
                box((x, y - 1.133, z), (0.351, 0.25, 0.352), WOOD, BALLOON)
    with batch("Islets"):
        # Blue foothills lead toward the orange rim of the distant crater.
        with tall(8.32, -30), place(8.32, -0.55, -30.0):
            for x, z, h, r in [(-2.12, 0.3, 3.19, 2.59), (2.93, -1, 3.534, 2.43), (0, 0, 4.986, 3.27)]:
                lathe(
                    (x, 0, z),
                    [(0, r), (0.514 * h, 0.544 * r), (0.913 * h, 0.222 * r), (h, 0.182 * r)],
                    "55688e",
                    MATTE,
                    13,
                )
            lathe(
                (0, 0, 0), [(4.39, 0.839), (4.73, 0.712), (4.996, 0.593), (4.964, 0.384)], "ff792f", GLOSS, 13
            )
            for x, y, r in [
                (0.093, 5.17, 0.275),
                (0.269, 5.535, 0.429),
                (0.629, 5.924, 0.511),
                (0.874, 6.23, 0.394),
            ]:
                orb((x, y, 0), r, "93acc1", MATTE, 8, 5)
        for x, z, h in [
            (-15.65, -15.6, 4.18),
            (22.91, -7.93, 3.97),
            (14.24, 16.2, 4.32),
            (-11.39, 21, 4.11),
            (-20.79, 3.95, 3.91),
        ]:
            with tall(x, z):
                island(x, h, z, 1.615, 1.384, h - 1.728, rocky=True)
                tree(x - 0.37, h, z, 1.48)
                block(x + 0.544, h, z + 0.189, True, 0.495)


def fence(x, z, count, yaw=0, spacing=0.87, y=0):
    with place(x, y, z, yaw):
        length = (count - 1) * spacing
        for j in range(count):
            drum((spacing * j - length * 0.5, 0, 0), 0.116, 0.71 + 0.034 * sin(j * 5), "bc7135", MATTE, 8)
        for h in [0.23, 0.491]:
            box((0, h, -0.062), (length, 0.121, 0.131), "ad5827")


def border():
    with batch("Tokens"):
        pipe(-10.35, 0, -4.53, 0.644, 1.496)
        pipe(10.71, 0, -1.62, 0.65, 1.493)
        pipe(-9.64, 0, 8.67, 0.54, 1.04)
        pipe(9.62, 0, 8.73, 0.548, 1.1)
        pipe(8.33, 0, -9.944, 0.51, 1.126)
        block(9.915, 0, -6.927, True, 1.217, -0.23)
        block(11.079, 0, -7.61, False, 1.069, -0.23)
        mushroom(10.79, 0, -5.47, 0.664, RED, -0.47)
        block(-10.174, 0, 3.36, True, 1.23, 0.29)
        mushroom(-10.056, 0, 1.406, 0.651, RED, 0.22)
        block(10.447, 0, 3.32, False, 1.065, -0.27)
        block(10.17, 0, 2.201, True, 1.069, -0.27)
        with place(9.894, 0, 4.923, -0.37, 0.535):
            # Domed shell with raised cream edging.
            orb((0, 0.233, 0), (0.748, 0.285, 0.911), "e9b34f", MATTE, 12, 5)
            lathe(
                (0, 0.378, 0),
                [(0, 0.813), (0.426, 0.746), (0.719, 0.521), (0.855, 0.247), (0.87, 0)],
                "14bd48",
                GLOSS,
                16,
                (1, 1, 1.18),
            )
            lathe(
                (0, 0.344, 0),
                [(-0.112, 0.784), (0, 0.967), (0.148, 0.912), (0.201, 0.778)],
                IVORY,
                GLOSS,
                16,
                (1, 1, 1.13),
            )
            orb((0, 0.294, 0.856), (0.568, 0.179, 0.106), INK, MATTE, 10, 5)
            for j in range(6):
                with place(0, 0, 0, j * tau / 6):
                    v = 1 + 0.15 * abs(cos(j * tau / 6))
                    tube(
                        [(0, 0.52, 0.816 * v), (0, 0.789, 0.756 * v), (0, 1.091, 0.532 * v)],
                        0.034,
                        "106b33",
                        MATTE,
                        5,
                        axis=X,
                    )
        block(-4.39, 0, -9.85, True, 0.925, 0.11)
        block(-3.39, 0, -9.96, False, 0.919, 0.11)
        with tall(10.448, -1.63):
            star(10.448, 2.276, -1.63, 0.588, -0.468)
        trail(-10.48, 1.23, -9.92, 3, 0.31, 1.041, 0.425)
        with tall(10.37, 3.12):
            trail(10.37, 1.68, 1.84, 3, 0.142, 1.28, 0.556)
        trail(-5.83, 0.84, 10.1, 4, 0.897)
    x, z = -10.984, -0.695
    with batch("Tokens"):
        drum((x, 0, z), 0.783, 0.222, "a04b29", MATTE, 18)
        drum((x, 0.16, z), 0.695, 0.682, "be5a2d", BRICK, 18)
        for i in range(8):
            t = tau * i / 8
            with place(x + 0.6 * sin(t), 0.873, z + 0.6 * cos(t), t):
                box((0, 0, 0), (0.273, 0.28, 0.189), "c05a31")
    with batch("Goal"):
        stick((x, 0.84, z), (x, 3.79, z), 0.079, IVORY, GLOSS, 10)
        flag(x, 3.78, z, 1.94, True)
    with batch("Fence"):
        for s in [-1, 1]:
            fence(s * 5.17, 9.326, 6)
            fence(s * 6.71, -9.29, 4)
            fence(s * 9.422, -4.15, 4, pi / 2)
            fence(s * 9.379, 6.44, 3, pi / 2)
        fence(3.68, -9.431, 4)
    with batch("Rails"):
        fence(-12.99, -13.076, 6, -0.337, 0.68, 0.08)
        fence(12.08, -12.417, 6, -0.134, 0.68, 0.18)
        fence(3.88, 14.9, 5, -0.43, 0.61, 0.29)
        fence(-5.35, 16, 5, 0.66, 0.69, 0.29)
    with batch("Lanterns"):
        for x, z in [(-1.835, -9.423), (1.67, -9.423), (-2.38, 9.546), (2.38, 9.546)]:
            drum((x, 0, z), 0.238, 0.127, "585974", MATTE, 6)
            drum((x, 0.114, z), 0.096, 0.241, "495268", MATTE, 6)
            drum((x, 0.327, z), 0.237, 0.344, "fff6ac", MATTE, 6)
            lathe((x, 0.647, z), [(0, 0.315), (0.071, 0.315), (0.274, 0.097), (0.285, 0)], "515068", MATTE, 6)
            for a in np.arange(6) * tau / 6:
                drum((x + 0.232 * sin(a), 0.309, z + 0.232 * cos(a)), 0.023, 0.384, "515068", MATTE, 4)
            orb((x, 0.969, z), 0.07, GOLD, GLOSS, 6, 4)


def garden():
    with batch("Groves"):
        for x, y, z, h in [
            (-14.44, 0.08, -14.99, 2.7),
            (-6.9, 0.08, -18.86, 2.12),
            (-9.6, 0.08, -19.36, 3.24),
            (-4.16, 1.19, -20.69, 1.74),
            (4.43, 1.19, -20.34, 2.14),
            (11.06, 0.18, -14.35, 1.79),
            (17.33, 2.79, -17.97, 2.23),
            (13.417, 0.135, -7.92, 2.51),
            (-14.21, 0.135, -5.69, 2.76),
            (-13.02, 0.135, -3.31, 1.53),
            (-18.44, 0.1, 6.48, 3.58),
            (15.41, 0.1, 6.6, 2.455),
            (6.74, 0.22, 17.89, 2.814),
            (13.747, 0.22, 15.2, 3.134),
            (-3.897, 0.29, 17, 2.106),
            (3.76, 0.29, 16.45, 2.87),
            (-8.12, 0.22, 15.74, 2.65),
            (-14.52, 0.22, 15.1, 2.6),
        ]:
            tree(x, y, z, h, True)
        for j in range(32):
            t = j * tau / 32
            tree(25.22 * sin(t), 0.277, 25.22 * cos(t), rng.uniform(2.1, 3.8))
    with batch("Garden"):
        for s in [-1, 1]:
            for x, z in [
                (9.86, -8.67),
                (10.49, 6.84),
                (7.88, 9.92),
                (10.98, 0.54),
                (2.99, 10.41),
                (6.52, -10.32),
                (11.02, -3.314),
                (9.88, 9.91),
            ]:
                for k in range(3):
                    r = rng.uniform(0.283, 0.532)
                    orb(
                        (s * (x + 0.355 * k), r * 0.371, z + 0.079 * k),
                        (r, r, r),
                        ["239642", "53bd26", "86d621"][k],
                        LEAVES,
                        8,
                        5,
                    )
    with batch("Blossoms"):
        for s in [-1, 1]:
            for x, z in [
                (9.79, -8.821),
                (10.634, -2.43),
                (9.708, -0.07),
                (9.92, 4.4),
                (8.724, 9.59),
                (7.143, 9.73),
                (6.627, -9.69),
                (1.48, 9.68),
                (4.709, -10.31),
                (1.54, -9.81),
                (10.321, 7.52),
                (10.96, -4.06),
                (10.95, 1.317),
                (8.75, -10.31),
            ]:
                for j in range(2):
                    with place(
                        x * s + j * 0.415, 0, z + j * 0.312, rng.uniform(-0.76, 0.76), rng.uniform(0.68, 1.32)
                    ):
                        c = rng.choice(["fffdee", "fffceb", "ff4772", "ffce02", "4596ff"])
                        stick((0, 0, 0), (0, 0.279, 0), 0.023, "329020", MATTE, 4)
                        for k in range(5):
                            a = tau * k / 5
                            orb(
                                (0.109 * cos(a), 0.29 + 0.104 * sin(a), -0.046 * sin(a)),
                                0.083,
                                c,
                                MATTE,
                                6,
                                3,
                            )
                        orb((0, 0.307, 0.048), 0.077, "ffc115", GLOSS, 6, 4)
                        for k in [-1, 1]:
                            orb(
                                (k * 0.097, 0.093, 0.012),
                                (0.147, 0.053, 0.081),
                                "47ab0c",
                                MATTE,
                                6,
                                3,
                                rot(Z, k * 0.474),
                            )
    with batch("Meadows"):
        # Small clusters of flowering bushes on the far side of the channel.
        for x, y, z in [
            (-14.32, 0.08, -14.65),
            (-7.29, 0.08, -15.66),
            (-10.12, 0.08, -13.722),
            (-4.39, 1.19, -19.32),
            (4.15, 1.19, -19.2),
            (1.27, 0.256, -16.6),
            (12.35, 0.18, -13.35),
            (7.344, 0.18, -15.752),
            (16.32, 1.64, -15.124),
            (14.53, 0.135, -6.526),
            (14.29, 0.135, -2.2),
            (-14.61, 0.135, -1.71),
            (-17, 0.1, 1.31),
            (-14.51, 0.22, 15.52),
            (11.1, 0.22, 14.826),
            (3.76, 0.29, 15.74),
        ]:
            for j in range(4):
                r = rng.uniform(0.22, 0.491)
                orb(
                    (x + 0.35 * j, y + r * 0.32, z - 0.129 * j),
                    r,
                    "5cbd19" if j % 2 else "249332",
                    LEAVES,
                    8,
                    5,
                )
                for k in range(3):
                    orb(
                        (x + 0.35 * j + rng.uniform(-0.16, 0.16), y + 0.876 * r, z - 0.132 * j + r * 0.77),
                        0.057,
                        rng.choice([IVORY, RED, YELLOW]),
                        MATTE,
                        5,
                        3,
                    )
    with batch("Gardens"):
        # Scallops under the grass rim and a scattering of river stones.
        for x, y, z, rx, rz in [
            (0, 1.19, -21.86, 5.92, 4.55),
            (-11.9, 0.08, -17.69, 6.5, 5.33),
            (12.9, 0.18, -16.48, 6.59, 4.68),
            (15.18, 1.64, -17.76, 4.74, 3.37),
            (18.52, 0.135, -5.71, 5.72, 6.415),
            (-18.52, 0.135, -5.71, 5.72, 6.415),
            (0.23, 0.256, -17.44, 2.34, 1.53),
            (0, 0.29, 18.62, 6.02, 4.9),
        ]:
            front = np.arctan2(-x, -z)
            for t in np.linspace(front - 1.47, front + 1.47, int(19 * rx)):
                a = V([x + rx * sin(t), y - 0.146, z + rz * cos(t)])
                h = rng.uniform(0.123, 0.271)
                p = V([a + rot(Y, t) @ v for v in [(-0.131, 0.02, 0), (0.131, 0.02, 0), (0, -h, -0.014)]])
                g.add(
                    p,
                    np.tile([sin(t), 0.046, cos(t)], (3, 1)),
                    V([[0, 1, 2]]),
                    rng.choice(["70b927", "68b035", "76c134"]),
                )
        for x, z in [
            (-3.87, -16.24),
            (1.99, -15.87),
            (4.49, -17.6),
            (-6.56, -13.89),
            (7.07, -13.12),
            (12.57, -5.11),
            (-12.49, 0.31),
            (5.81, 16.51),
            (-8.16, 13.35),
            (12.45, 1.93),
        ]:
            for j in range(4):
                r = rng.uniform(0.084, 0.33)
                orb(
                    (x + 0.225 * j, -0.819, z + rng.uniform(-0.16, 0.23)),
                    (r * 1.17, r * 0.745, r),
                    "ad9273",
                    MATTE,
                    7,
                    4,
                )
        for x, y, z, yaw in [
            (-9.36, 0.08, -13.86, -1.05),
            (-8.117, 0.08, -14.63, 0.06),
            (-15.38, 0.135, -4.36, 1.189),
            (1.09, 0.29, 15.39, -2.46),
        ]:
            with place(x, y + 0.013, z, yaw):
                for j in range(3):
                    orb(
                        (0.037 * cos(j * 2), 0, j * 0.326),
                        (0.464, 0.042, 0.253),
                        "edb569" if j % 2 else "ffd688",
                        MATTE,
                        9,
                        4,
                    )
        for x, z, yaw in [(-10.51, -13.1, 0.39), (13.611, -4.61, -1.16), (-1.91, 15.22, 2.72)]:
            with place(x, 0.1 if z < 0 else 0.29, z, yaw):
                box((0, 0.48, 0), (0.13, 0.96, 0.139), WOOD)
                box((0, 0.829, 0), (0.937, 0.462, 0.169), "ac5a31", MATTE, 0.033)
                box((0, 0.829, 0.093), (0.585, 0.096, 0.016), IVORY)
                for s in [-1, 1]:
                    stick((0.294, 0.829, 0.113), (0.097, 0.829 + s * 0.143, 0.113), 0.049, IVORY, MATTE, 6)
        for x, z in [(-10.673, 7.15), (10.661, 7.294), (-10.751, -5.73), (11.127, -8.50)]:
            for i in range(3):
                for j in range(11 - i):
                    angle = j * tau / (11 - i) + i * 0.288
                    d = 0.724 - 0.241 * i
                    orb(
                        (x + d * sin(angle), 0.394 + i * 0.274, z + d * cos(angle)),
                        (0.226, 0.208, 0.426),
                        ["289b26", "56c21b", "89da24"][i],
                        MATTE,
                        7,
                        4,
                        rot(Y, angle) @ rot(X, 0.451),
                    )

        for j in range(285):
            x = rng.uniform(-10.91, 10.91)
            z = rng.uniform(9.325, 10.981) * rng.choice([-1, 1])
            if j % 2:
                x, z = z, x
            if abs(x) < 1.55 or abs(z) < 0.93:
                continue
            for s in [-1, 0, 1]:
                top = rng.uniform(0.115, 0.327)
                g.add(
                    V([[x - 0.051, 0.002, z], [x + 0.051, 0.002, z], [x + s * 0.164, top, z - 0.069]]),
                    np.tile(g.unit(Y + Z), (3, 1)),
                    V([[0, 1, 2]]),
                    rng.choice(["65bd22", "b0dd32", "45b029"]),
                )


def bake(world):
    # Project the actual terraces from above, so a single lookup can shade
    # the islands, the court and the surface of the water at different heights.
    size = 448 if g.FAST else 1280
    coord = ((np.arange(size) + 0.5) / size - 0.5) * 54
    x, z = np.meshgrid(coord, coord)
    p = np.stack((x.ravel(), np.full(x.size, 5.0), z.ravel()), -1).astype("f")
    terrain = g.EmbreeScene()
    banks = world["Banks"]
    land = g.TriangleMesh(terrain, banks[0], banks[5])
    p[:, 1] = np.maximum(-0.86, 5 - terrain.run(p, np.tile(-Y, (len(p), 1)).astype("f"), query="DISTANCE"))
    court = np.linalg.norm(np.maximum(abs(p[:, [0, 2]]) - [8.8, 8.42], 0), axis=1) < 3
    p[court, 1] = 0
    del land, terrain
    water = (p[:, 1] < -0.84).reshape(size, size).astype("f")
    mask = np.ones((len(p), 3))
    ids = np.flatnonzero(np.abs(p[:, [0, 2]]).max(axis=1) > 8.18)
    for tier, hidden in enumerate([g.MEDIUM | g.HIGH, g.HIGH, set()]):
        scene = g.EmbreeScene()
        surfaces = [
            g.TriangleMesh(scene, m[0], m[5])
            for k, m in world.items()
            if k not in hidden and k not in ("Horizon", "Islets")
        ]
        if tier == 2:
            for mesh in world.values():
                mesh.extend(g.visibility(scene, mesh[0], mesh[1], 8 if g.FAST else 72))
        for chunk in np.array_split(ids, 14):
            ao, sun = g.visibility(scene, p[chunk], Y[None, :], 8 if g.FAST else 32, True)
            mask[chunk, tier] = (0.48 + 0.52 * ao) * (0.72 + 0.28 * sun)
        del surfaces, scene
    mask = mask.reshape(size, size, 3)
    for axis in (0, 1):
        mask = (np.roll(mask, 1, axis) + 2 * mask + np.roll(mask, -1, axis)) * 0.25
    # Soft proximity to land for the whitewater at the bank.
    for _ in range(3):
        for axis in (0, 1):
            water = sum(np.roll(water, i, axis) for i in range(-4, 5)) / 9
    data = np.dstack((mask, 0.15 + 0.85 * water))
    Image.fromarray(np.rint(data * 255).astype("u1")).save(g.OUT / "visibility.png")


def main():
    valley()
    skyline()
    border()
    garden()
    world = {name: g.assemble(parts) for name, parts in g.groups.items() if parts}
    g.MEDIUM, g.HIGH = MEDIUM, DETAILS
    print({k: len(m[5]) for k, m in world.items()})
    for tier, hidden in [("Low", g.MEDIUM | g.HIGH), ("Medium", g.HIGH), ("High", set())]:
        print(tier, sum(len(m[5]) for k, m in world.items() if k not in hidden))
    if "--count" in sys.argv:
        return
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        g.OUT = Path(tmp)
        airborne = {name: world.pop(name) for name in ["Clouds", "Balloons", "Goal"]}
        bake(world)
        for name, mesh in airborne.items():
            mesh.extend((np.ones_like(mesh[4]), np.ones_like(mesh[4])))
            world[name] = mesh
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
