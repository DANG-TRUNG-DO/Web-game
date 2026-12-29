"""Non Sông Gấm Vóc. Generate editable, batched scenery using the arena mesh library.

python -B tools/build_non_song_gam_voc.py [--count | --draft]
Requires numpy, embreex and Pillow. Coordinates are world metres, +Z towards player.
UV2.x is the material / movement code in village.gdshader. UV stores local
coordinates, pivot offsets or wind weights. Static sunlight and AO use UV2.y and alpha.
"""

import random
import sys
from contextlib import contextmanager
from itertools import pairwise
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g
import numpy as np
from build_gpt_candy_world import V, X, Y, Z, rot, unit
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "non_song_gam_voc"
rng = random.Random(1945)
uniform = rng.uniform
choose = rng.choice
GOLD = "ffbc42"
WOOD = "833822"
DARK = "50251c"
RED = "b73520"
BRICK = "be6240"
STONE = "c3b299"
WHITE = "fff5d6"
INK = "281b26"
LEAF = "72ae37"
JADE = "31874a"
# Keep these codes synchronized with village.gdshader.
(
    PLAIN,
    TILE,
    BRICKS,
    THATCH,
    FLAG,
    FESTIVAL,
    CLOUD,
    FOLIAGE,
    BAMBOO,
    RICE,
    LOTUS,
    WHEEL,
    BOAT,
    DROP,
    KITE,
    STREAMER,
    CRANE,
    WING,
    SMOKE,
    FISH,
    FLY,
    EAR,
    TAIL,
    HEAD,
    TERRACE,
    KARST,
    REED,
    RESERVED,
    LAMP,
    FIN,
    HEAD_EAR,
) = range(31)
g.MEDIUM = {"Hamlet", "Orchard", "Banks", "Bamboo", "Farmland", "Wharf"}
g.HIGH = {"Petals", "Harvest", "Filigree", "Meadow", "Canopy", "Wildlife", "Market"}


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


def mark(start, style, pivot=(0, 0, 0), axes=(0, 1)):
    for p, _, _, uv, k, _ in g.groups[g.group][start:]:
        k[:] = style
        uv[:] = (p - pivot)[:, axes]


def index():
    return len(g.groups[g.group])


def ball(p, r, c, kind=0, n=8, m=4, b=None):
    g.ball(p, r, c, kind, n, m, b)


def rod(a, b, r, c, kind=0, seg=6):
    g.stick(a, b, r, c, kind, seg)


def pipe(points, r, c, kind=0, axis=Z, seg=5):
    g.tube(points, r, c, kind, seg, axis=axis)


def box(p, size, col, kind=0, b=None):
    # Separate face normals keep masonry edges crisp at low resolution.
    corners = (
        V([[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]])
        * size
        * 0.5
    )
    faces = V([[0, 3, 2, 1], [4, 5, 6, 7], [1, 2, 6, 5], [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4]])
    pts = corners[faces]
    normals = np.repeat(unit(np.cross(pts[:, 1] - pts[:, 0], pts[:, 2] - pts[:, 0])), 4, axis=0)
    if b is not None:
        pts = pts @ b.T
        normals = normals @ b.T
    tris = V([[0, 1, 2], [0, 2, 3]])[None, :, :] + np.arange(6)[:, None, None] * 4
    g.add(pts + p, normals, tris.reshape(-1, 3), col, kind)


def panel(pts, c, kind=0, uv=None):
    pts = V(pts, dtype=float)
    normal = unit(np.cross(pts[1] - pts[0], pts[2] - pts[0]))
    g.add(pts, np.tile(normal, (len(pts), 1)), V([[0, i, i + 1] for i in range(1, len(pts) - 1)]), c, kind, uv)


def circle(o, r, w, c, kind=0, n=22):
    pipe([o + r * (cos(a) * X + sin(a) * Y) for a in np.linspace(0, tau, n + 1)], w, c, kind)


def stairs(z, h, w, n):
    for j in range(n):
        box((0, h * (1 - j / n) * 0.5, z + 0.14 + j * 0.245), (w, h * (1 - j / n), 0.26), STONE)
    for s in [-1, 1]:
        rod((s * w * 0.52, h + 0.08, z), (s * w * 0.52, 0.09, z + n * 0.245), 0.09, "e4d1ae")


def roof(y, w, d, h, kind=TILE):
    # Four swept tiled faces, raised corners and plastered dragon-tail ridges.
    ridge = max(0.08, w - d * 0.74)
    clay = "d85b29" if kind == TILE else "e8b056"
    ivory = "ffe1ac" if kind == TILE else "af702d"
    for side in range(4):
        b = rot(Y, side * pi * 0.5)
        front = side % 2 == 0
        length = w if front else d
        depth = d if front else w
        u, v = np.meshgrid(np.linspace(-1, 1, 15 if front else 9), np.linspace(0, 1, 5))
        x = u * (length * v + (ridge if front else 0) * (1 - v))
        z = depth * v + (0 if front else ridge) * (1 - v)
        elevation = y + h * ((1 - v) ** 1.62 + 0.34 * v * abs(u) ** 4)
        pts = np.stack((x, elevation, z), -1) @ b.T
        tex = np.stack((x * 7, v * 8), -1)
        g.grid(pts, clay, kind, tex, reverse=True)
        lip = pts[-1]
        g.grid(V([lip - Y * 0.129, lip]), WOOD, PLAIN)
        pipe(lip, 0.047, ivory, axis=b @ Z, seg=4)
        if kind == TILE:
            with batch("Filigree"):
                for j in range(1, len(lip) - 1):
                    mid = lip[j] - Y * 0.077
                    rod(mid - b @ Z * 0.128, mid + b @ Z * 0.017, 0.038, "ffaf4e", seg=4)
            tip = lip[-1]
            ext = unit(b @ (X + Z))
            pipe(
                list(pts[:, -1])
                + [tip + ext * 0.13 + Y * 0.13, tip + ext * 0.15 + Y * 0.26, tip + ext * 0.095 + Y * 0.285],
                [0.055, 0.069, 0.073, 0.08, 0.088, 0.069, 0.045, 0.012],
                ivory,
                axis=b @ (X - Z),
                seg=5,
            )
    rod((-ridge - 0.08, y + h, 0), (ridge + 0.08, y + h, 0), 0.088, ivory)
    if kind == TILE:
        for s in [-1, 1]:
            pipe(
                [
                    (s * ridge, y + h, 0),
                    (s * (ridge + 0.12), y + h + 0.12, 0),
                    (s * (ridge + 0.09), y + h + 0.21, 0),
                ],
                [0.09, 0.066, 0.022],
                ivory,
            )
        ball((0, y + h + 0.12, 0), (0.089, 0.16, 0.089), GOLD)


def balustrade(w, z, y, n, wood=WOOD):
    for h in [0, 0.32]:
        box((0, y + h, z), (2 * w, 0.064, 0.072), wood)
    for x in np.linspace(-w, w, n):
        box((x, y + 0.16, z), (0.052, 0.38, 0.052), wood)
    for s in [-1, 1]:
        ball((s * w, y + 0.4, z), 0.06, GOLD, 0, 6, 3)


def landmark(fn):
    """Keep branches, leaves and architectural inlays with their parent during orbit."""

    def build(*args, **kwargs):
        start = {key: len(parts) for key, parts in g.groups.items()}
        fn(*args, **kwargs)
        for key, parts in list(g.groups.items()):
            i = start.get(key, 0)
            if "Unit" in key or len(parts) == i:
                continue
            name = key + "Unit" + str(landmark.serial)
            for tier in (g.HIGH, g.MEDIUM):
                if key in tier:
                    tier.add(name)
            g.groups[name].extend(parts[i:])
            del parts[i:]
        landmark.serial += 1

    return build


landmark.serial = 0


@landmark
def pavilion():
    with batch("KhueVanCac"), place(0, 0, -15.5, 0, 0.99):
        box((0, 0.13, 0), (3.94, 0.26, 3.34), STONE)
        stairs(1.67, 0.26, 1.66, 3)
        for x in [-1.28, 1.28]:
            for z in [-1.12, 1.12]:
                box((x, 1.05, z), (0.42, 1.76, 0.42), "ddd3bc")
                for h in [0.33, 1.85]:
                    box((x, h, z), (0.58, 0.2, 0.58), STONE)
                with batch("Filigree"):
                    for s in [-1, 1]:
                        box((x, 1.07, z + s * 0.216), (0.266, 1.14, 0.028), "a69176")
                        box((x, 1.07, z + s * 0.234), (0.218, 1.05, 0.02), "f0dcb9")
                        box((x, 1.09, z + s * 0.253), (0.128, 0.128, 0.02), GOLD, 0, rot(Z, pi / 4))
        for y, w, h, c in [(1.97, 3.6, 0.17, WOOD), (2.085, 3.75, 0.078, GOLD), (2.18, 3.62, 0.15, RED)]:
            box((0, y, 0), (w, h, w), c)
        for i in range(4):
            with place(0, 0, 0, i * pi / 2):
                balustrade(1.72, 1.72, 2.28, 15, RED)
                for s in [-1, 1]:
                    box((s * 0.99, 3.08, 1.23), (0.56, 1.68, 0.16), WOOD)
                    rod((s * 1.26, 2.2, 1.26), (s * 1.26, 3.99, 1.26), 0.096, RED)
                    for h in [2.39, 3.78]:
                        box((s * 1.26, h, 1.26), (0.24, 0.093, 0.24), GOLD)
                for h in [2.4, 3.79]:
                    box((0, h, 1.23), (2.7, 0.19, 0.21), RED)
                center = V([0, 3.095, 1.29])
                circle(center, 0.555, 0.077, DARK)
                circle(center + Z * 0.07, 0.537, 0.021, GOLD)
                for a in np.arange(12) * pi / 6:
                    radial = cos(a) * X + sin(a) * Y
                    rod(
                        center + 0.595 * radial,
                        center + radial * 0.737 / max(abs(sin(a)), abs(cos(a))),
                        0.035,
                        WOOD,
                    )
        roof(3.93, 1.96, 1.96, 0.61)
        box((0, 4.47, 0), (2.32, 0.42, 2.32), RED)
        roof(4.62, 1.68, 1.68, 0.78)


def flag(x, y, z, w, kind):
    h = w * 2 / 3 if kind == FLAG else w
    u, v = np.meshgrid(np.linspace(0, 1, 17 if kind == FLAG else 6), np.linspace(0, 1, 6))
    g.grid(np.stack([x + w * u, y + h * v, z + u * 0], -1), "f21c17", kind, np.stack([u, v], -1))


@landmark
def tower():
    with batch("FlagTower"), place(-12.26, 0, -7.44, 0.33, 0.87):
        for y, w, h in [(0, 4.13, 0.8), (0.84, 3.38, 0.72), (1.59, 2.35, 0.52)]:
            box((0, y + h * 0.5, 0), (w, h, w), BRICK, BRICKS)
            box((0, y + h, 0), (w + 0.14, 0.105, w + 0.14), "eabc8c")
            box((0, y + h - 0.145, 0), (w + 0.06, 0.068, w + 0.06), "8c4835")
            for j in range(4):
                with place(0, 0, 0, j * pi / 2):
                    for x in np.linspace(-w * 0.48, w * 0.48, 10):
                        box((x, y + h + 0.135, w * 0.49), (0.17, 0.165, 0.105), "cc7958")
        stairs(2.13, 0.54, 1.09, 4)
        for i in range(4):
            with place(0, 0, 0, i * pi / 2):
                box((0, 0.39, 2.083), (0.63, 0.47, 0.053), INK)
                ball((0, 0.605, 2.087), (0.315, 0.266, 0.036), INK)
                g.arch((0, 0.17, 2.13), 0.318, 0.417, 0.052, "ffd1a0", PLAIN, seg=4)
                with place(1.35, 1.5, 1.35, 0.38 - i * pi / 2):
                    rod((0, 0, 0), (0, 1.28, 0), 0.026, WOOD)
                    flag(0, 0.66, 0, 0.55, FESTIVAL)
        g.lathe(
            (0, 2.06, 0),
            [
                (0, 0.88),
                (0.18, 0.86),
                (0.24, 0.74),
                (2.98, 0.56),
                (3.03, 0.75),
                (3.16, 0.75),
                (3.22, 0.64),
                (3.69, 0.64),
                (3.71, 0),
            ],
            BRICK,
            BRICKS,
            8,
            rotation=rot(Y, pi / 8),
        )
        for i in range(8):
            with place(0, 0, 0, i * pi / 4):
                box((0, 5.49, 0.6), (0.25, 0.29, 0.031), DARK)
                for j in range(4):
                    z = 0.674 - j * 0.036
                    ball((0, 2.64 + 0.59 * j, z), (0.09, 0.119, 0.044), INK, 0, 6, 3)
                    with batch("Filigree"):
                        circle(V([0, 2.64 + 0.59 * j, z + 0.03]), 0.113, 0.021, "f7be7c", n=8)
        for h in [5.17, 5.78]:
            g.lathe((0, h, 0), [(0, 0.73), (0.1, 0.73), (0.11, 0)], "ffd095", PLAIN, 8)
        rod((0, 5.83, 0), (0, 8.17, 0), 0.04, "64372a")
        ball((0, 8.19, 0), 0.087, GOLD)
        flag(0, 6.49, 0, 2.32, FLAG)


@landmark
def one_pillar():
    with batch("OnePillar"), place(11.85, 0, -3.55, -0.59, 0.93):
        g.lathe(
            (0, 0, 0), [(0, 0.53), (0.18, 0.48), (0.21, 0.34), (1.33, 0.34), (1.52, 0.55)], STONE, PLAIN, 12
        )
        for i in range(4):
            with place(0, 0, 0, i * pi / 2):
                for x in [-0.84, 0.84]:
                    rod((x * 0.27, 0.8, 0.23), (x, 1.61, 0.94), 0.073, WOOD)
                    rod((x, 1.62, 0.88), (x, 2.96, 0.88), 0.073, RED)
                box((0, 1.59, 1.03), (2.23, 0.145, 0.11), WOOD)
                balustrade(1.06, 1.03, 1.74, 9)
                for x in [-0.645, 0.645]:
                    box((x, 2.4, 0.82), (0.36, 1.17, 0.086), WOOD)
                    for j in range(3):
                        box((x - 0.12 + j * 0.12, 2.39, 0.87), (0.034, 0.92, 0.022), "eb9a4e")
                box((0, 2.85, 0.93), (2, 0.139, 0.16), RED)
        box((0, 1.69, 0), (2.23, 0.096, 2.23), "a25326")
        box((0, 2.18, -0.31), (1, 0.88, 0.84), DARK)
        ball((0, 2.32, 0.127), (0.18, 0.25, 0.11), GOLD)
        with batch("Filigree"):
            for sign in [-1, 1]:
                lantern(sign * 0.66, 2.55, 1.15)
        roof(2.97, 1.53, 1.53, 1.05)
        with place(0, 0, 0, pi):
            stairs(1.05, 1.67, 1, 9)
            with batch("Filigree"):
                for sign in [-1, 1]:
                    rod((sign * 0.54, 2.13, 1.05), (sign * 0.54, 0.48, 3.3), 0.041, WOOD)
                    for k in range(5):
                        base = V([sign * 0.54, 1.67 - 0.41 * k, 1.05 + k * 0.56])
                        rod(base, base + Y * 0.51, 0.045, WOOD)


@landmark
def cottage(x, z, yaw, size, straw=False):
    with place(x, 0, z, yaw, size):
        box((0, 0.13, 0), (3.9, 0.26, 2.68), STONE)
        box((0, 1.04, -0.21), (3.44, 1.72, 1.87), "eca452" if straw else "f7cf88")
        box((0, 1.03, 0.735), (2.83, 1.59, 0.07), DARK)
        for i in [-1, 0, 1]:
            for s in [-1, 1]:
                x0 = i * 0.93 + s * 0.195
                box((x0, 1.03, 0.81), (0.32, 1.5, 0.093), "a96132")
                box((x0, 1.27, 0.862), (0.245, 0.74, 0.023), DARK)
                if not straw:
                    for offset in [-0.076, 0, 0.076]:
                        box((x0 + offset, 1.27, 0.89), (0.026, 0.79, 0.058), "d6975f")
        for x0 in [-1.62, -0.56, 0.56, 1.62]:
            rod((x0, 0.21, 1.15), (x0, 2.09, 1.15), 0.086, WOOD)
            box((x0, 0.3, 1.15), (0.25, 0.23, 0.25), STONE)
        box((0, 1.876, 1.11), (3.91, 0.187, 0.24), WOOD)
        stairs(1.38, 0.26, 1.22, 2)
        roof(1.99, 2.28, 1.56, 1.2, THATCH if straw else TILE)
        if not straw:
            for s in [-1, 1]:
                lantern(s * 1.21, 1.6, 1.41)
        else:
            for j in range(4):
                ball(
                    (1.43 + 0.115 * j, 2.94 + 0.394 * j, -0.31),
                    (0.22 + 0.069 * j, 0.233, 0.25 + 0.052 * j),
                    "fff2e5",
                    SMOKE,
                    7,
                    4,
                )


def lantern(x, y, z):
    g.lathe(
        (x, y, z),
        [(-0.22, 0.064), (-0.15, 0.156), (0, 0.215), (0.15, 0.156), (0.22, 0.064)],
        "fc4423",
        PLAIN,
        9,
    )
    for h in [-0.218, 0.218]:
        box((x, y + h, z), (0.145, 0.05, 0.145), GOLD)
    rod((x, y - 0.2, z), (x, y - 0.39, z), 0.032, GOLD, seg=4)


@landmark
def gate():
    with batch("VillageGate"), place(12.63, 0, -12.88, -0.49, 0.95):
        for x in [-1.88, -0.82, 0.82, 1.88]:
            h = 3.14 if abs(x) < 1 else 2.48
            box((x, h / 2, 0), (0.36, h, 0.74), "e3d7be")
            for y in [0.22, h - 0.2, h]:
                box((x, y, 0), (0.5, 0.165, 0.865), STONE)
            box((x, 1.22, 0.381), (0.207, 1.52, 0.032), "978770")
            ball((x, h + 0.2, 0), (0.135, 0.25, 0.135), "ffebad")
        for s in [-1, 0, 1]:
            with place(s * 1.34, 0, 0, 0, 1 if s == 0 else 0.75):
                pts = V([[0.65 * cos(a), 1.42 + 0.65 * sin(a), 0] for a in np.linspace(0, pi, 15)])
                top = pts.copy()
                top[:, 1] = 2.66
                for z in [-0.31, 0.31]:
                    g.grid(V([pts + Z * z, top + Z * z]), "dfd4bd", PLAIN)
                    pipe(pts + Z * z, 0.064, "af9173")
                g.grid(V([pts - Z * 0.31, pts + Z * 0.31]), STONE, PLAIN)
                box((0, 2.42, 0), (1.56, 0.55, 0.61), "e1c9a5")
                box((0, 2.38, 0.328), (0.94, 0.3, 0.047), WOOD)
                roof(2.74, 1.07, 0.59, 0.43)


def hamlet():
    with batch("Hamlet"):
        cottage(7.1, -12.79, -0.32, 0.91)
        cottage(-12.64, -16.6, 0.53, 0.69, True)
        cottage(17, -8.7, -1.04, 0.71, True)
        cottage(-14, 11.6, 2.05, 0.76, True)
        cottage(5.34, 17.6, -2.78, 1.02)
        cottage(-13.51, 3.76, 1.58, 0.78)
        cottage(15.27, 8.12, -1.89, 0.83, True)
    belltower()


@landmark
def belltower():
    with batch("BellTower"), place(-10.21, 0, 14.6, 2.56):
        box((0, 0.215, 0), (3.12, 0.43, 3.12), STONE)
        stairs(1.56, 0.43, 1.58, 3)
        for i in range(3):
            with place(0, 1.38 * i + 0.42, 0, 0, 1 - 0.15 * i):
                box((0, 0.81, 0), (2.04, 1.69, 2.06), RED)
                for j in range(4):
                    with place(0, 0, 0, j * pi / 2):
                        box((0, 0.75, 1.052), (0.84, 1.19, 0.06), DARK)
                        for s in [-1, 1]:
                            rod((s * 0.71, 0, 1.13), (s * 0.71, 1.54, 1.13), 0.081, GOLD)
                            lantern(0.76 * s, 0.98, 1.35)
                roof(1.5, 1.72, 1.72, 1.02)
        rod((0, 4.6, 0), (0, 5.56, 0), 0.06, GOLD)
        for h in [4.95, 5.17, 5.36]:
            ball((0, h, 0), (0.14, 0.066, 0.14), GOLD, 0, 7, 3)


def bridge(x, z, yaw, scale, red=False):
    with place(x, 0, z, yaw, scale):
        wood = RED if red else STONE
        for t in np.linspace(-1, 1, 23):
            box(
                (3 * t, 0.83 * (1 - t * t), 0),
                (0.294, 0.192, 1.42),
                "b67038" if red else "e4ceb5",
                0,
                rot(Z, -0.508 * t),
            )
        for s in [-1, 1]:
            edge = V([[3 * t, 0.83 * (1 - t * t), s * 0.66] for t in np.linspace(-1, 1, 11)])
            for p in edge:
                rod(p - Y * 0.14, p + Y * 0.74, 0.068, wood)
                ball(p + Y * 0.74, 0.092, GOLD if red else "f3dfbf", PLAIN, 6, 3)
            for h in [-0.07, 0.3, 0.62]:
                pipe(edge + Y * h, 0.073, wood)
        for s in [-1, 1]:
            box((s * 1.64, 0.24, 0), (0.31, 0.56, 1.31), DARK)


@landmark
def wheel():
    with batch("Waterwheel"), place(-8.35, 0.0, -12.62, 0.58):
        c = Y * 1.31
        for s in [-1, 1]:
            for i in [-1, 1]:
                rod((i * 0.79, 0, s * 0.52), c + Z * s * 0.52, 0.07, WOOD)
        start = index()
        for s in [-1, 1]:
            for r in [1.39, 1.21]:
                circle(c + Z * s * 0.27, r, 0.054, "b76727", n=32)
            for a in np.arange(12) * pi / 6:
                radial = cos(a) * X + sin(a) * Y
                rod(c + Z * s * 0.266, c + radial * 1.36 + Z * s * 0.266, 0.034, "efa649", seg=4)
                if s > 0:
                    box(c + radial * 1.276, (0.24, 0.076, 0.62), "c68238", 0, rot(Z, a))
        rod(c - Z * 0.69, c + Z * 0.69, 0.137, DARK, seg=9)
        mark(start, WHEEL, c)
        for i in range(32):
            ball((uniform(0.65, 1.32), 0, uniform(-0.32, 0.39)), (0.026, 0.065, 0.026), "dbffff", DROP, 5, 3)
            g.groups[g.group][-1][3][:] = [rng.random(), rng.random()]


def sampan(x, z, yaw, scale):
    with place(x, 0, z, yaw, scale):
        start = index()
        t = np.linspace(-1, 1, 17)
        for s in [-1, 1]:
            gunwale = V([[a * 1.66, 0.264 + 0.406 * a**4, s * 0.48 * (1 - a * a)] for a in t])
            g.grid(
                V([gunwale * [0.89, 0, 0.74] - Y * 0.04, gunwale - Y * 0.114, gunwale]),
                "8d3917",
                PLAIN,
                reverse=s > 0,
            )
            pipe(gunwale, 0.043, "ffc66c", axis=Z)
            g.grid(V([gunwale, gunwale * [1, 1, 0]]), WOOD, PLAIN, reverse=s < 0)
        for k in [-0.77, 1]:
            box((k, 0.32, 0), (0.24, 0.065, 0.61), "fcc883")
        arc = V([[0, 0.25 + 0.584 * sin(a), 0.49 * cos(a)] for a in np.linspace(0, pi, 13)])
        g.grid(V([arc - 0.67 * X, arc + 0.47 * X]), "eda855", THATCH)
        for k in [-0.67, -0.29, 0.11, 0.47]:
            pipe(arc + k * X, 0.032, DARK, axis=X, seg=4)
        mark(start, BOAT)


def riverside():
    with batch("Waterworks"):
        sampan(-5.32, -11.99, -0.26, 0.87)
        bridge(-6.1, -18.97, -0.04, 0.96)
        bridge(-2.28, 13.65, pi / 2, 1.02, True)
    with batch("Wharf"):
        sampan(2.6, 13.58, 2.94, 0.88)
        sampan(-16.67, -2.65, 1.37, 0.97)
        for x, z, yaw in [(16, 2, -1.5), (-15, 1, 1.4), (-6.84, 12.46, 0)]:
            with place(x, 0, z, yaw):
                for a in np.linspace(-1.24, 1.24, 13):
                    box((a, 0.243, 0), (0.18, 0.098, 1.56), "ba7737")
                for s in [-1, 1]:
                    for sign in [-1, 1]:
                        rod((s * 1.15, -0.1, sign * 0.6), (s * 1.15, 0.65, sign * 0.6), 0.093, DARK)
    wheel()


def buffalo(x, z, yaw, rest=False):
    # Local +X is the muzzle. Skin the ear tips separately from the head.
    with batch("Buffalo"), place(x, 0, z, yaw, 1.07):
        hide = "615454"
        h = 0.47 if rest else 0.975
        ball((-0.07, h, 0), (0.92, 0.49, 0.46), hide, 0, 14, 8)
        ball((0.49, h + 0.069, 0), (0.51, 0.442, 0.416), "514751", 0, 10, 6)
        for s in [-1, 1]:
            for k in [-1, 1]:
                if rest:
                    ball((s * 0.54, 0.139, k * 0.318), (0.399, 0.146, 0.165), "493d41")
                    ball((s * 0.54 + 0.281, 0.117, k * 0.326), (0.171, 0.1, 0.118), INK)
                else:
                    a = s * 0.61 + k * 0.082
                    pipe(
                        [
                            (a, h, k * 0.27),
                            (a + 0.06 * s, 0.65, k * 0.29),
                            (a - 0.04, 0.36, k * 0.32),
                            (a + 0.043, 0.078, k * 0.31),
                        ],
                        [0.194, 0.137, 0.095, 0.07],
                        hide,
                        axis=Z,
                        seg=7,
                    )
                    ball((a + 0.082, 0.091, k * 0.31), (0.133, 0.092, 0.092), INK)
        start = index()
        pipe(
            [(-0.82, h + 0.15, 0), (-1.017, h, 0.084), (-1.073, h - 0.26, 0.22), (-1.13, h - 0.36, 0.32)],
            0.032,
            hide,
            seg=5,
        )
        ball((-1.14, h - 0.38, 0.36), (0.063, 0.112, 0.081), INK)
        mark(start, TAIL, (-0.8, h + 0.15, 0))
        pivot = V([0.6, h + 0.11, 0])
        start = index()
        with place(*pivot):
            head_rot = rot(Z, 0.07 if rest else -0.636)
            ball((0.25, 0, 0), (0.47, 0.345, 0.34), hide)
            ball((0.573, 0.003, 0), (0.413, 0.378, 0.347), "645958", 0, 12, 6)
            ball((0.85, -0.126, 0), (0.283, 0.236, 0.304), hide)
            ball((1.008, -0.17, 0), (0.185, 0.157, 0.266), "a68476", 0, 10, 5)
            pipe([[1.15, -0.21, -0.14], [1.18, -0.225, 0], [1.15, -0.21, 0.14]], 0.012, INK, axis=X, seg=4)
            for s in [-1, 1]:
                ball((1.145, -0.118, 0.118 * s), (0.039, 0.043, 0.04), INK, 0, 6, 3)
                ball((0.758, 0.056, s * 0.298), (0.082, 0.087, 0.045), INK)
                ball((0.794, 0.092, s * 0.331), 0.026, WHITE, 0, 6, 3)
                pipe(
                    [
                        (0.53, 0.212, s * 0.186),
                        (0.45, 0.237, s * 0.434),
                        (0.332, 0.318, s * 0.613),
                        (0.208, 0.456, s * 0.687),
                        (0.17, 0.598, s * 0.665),
                        (0.224, 0.71, s * 0.614),
                    ],
                    [0.117, 0.101, 0.09, 0.061, 0.031, 0.004],
                    "ddd0b0",
                    axis=X,
                    seg=8,
                )
                start_ear = index()
                ball((0.397, 0.053, 0.426 * s), (0.118, 0.078, 0.234), hide, 0, 8, 4, rot(X, -0.22 * s))
                ball((0.44, 0.077, 0.463 * s), (0.088, 0.055, 0.157), "b37262", 0, 7, 3, rot(X, -0.22 * s))
                mark(start_ear, EAR, (0.4, 0.05, 0.251 * s), (2, 1))
            for a in np.linspace(-0.53, 0.53, 5):
                ball((0.603, 0.326, 0.29 * a), (0.147, 0.103, 0.078), "382f37", 0, 6, 3, rot(Y, -a))
        for p, n, _, uv, style, _ in g.groups[g.group][start:]:
            p[:] = (p - pivot) @ head_rot.T + pivot
            n[:] = n @ head_rot.T
            ear = style[0] == EAR
            style[:] = HEAD_EAR if ear else HEAD
            uv[:] = (p - pivot)[:, :2]
            if ear:
                uv[:, 1] += 4
        if rest:
            egret(-0.28, h + 0.484, 0, 0, 0.64, True)


def egret(x, y, z, yaw, size, perched=False):
    with place(x, y, z, yaw, size):
        start = index()
        ball((0, 0.32, 0), (0.31, 0.119, 0.108), "fcffff", 0, 8, 4)
        if perched:
            for s in [-1, 1]:
                rod((0, 0.3, s * 0.052), (-0.03, 0, s * 0.053), 0.017, DARK, seg=4)
            pipe([(0.165, 0.35, 0), (0.128, 0.55, 0), (0.066, 0.635, 0), (0.15, 0.723, 0)], 0.049, WHITE)
            y0 = 0.72
            x0 = 0.18
        else:
            for s in [-1, 1]:
                rod((-0.16, 0.32, s * 0.04), (-0.559, 0.273, s * 0.052), 0.012, DARK, seg=4)
            pipe([(0.12, 0.31, 0), (0.257, 0.341, 0), (0.326, 0.399, 0)], 0.052, WHITE)
            y0 = 0.397
            x0 = 0.35
        ball((x0, y0, 0), (0.096, 0.083, 0.071), WHITE, 0, 7, 4)
        rod((x0 + 0.062, y0, 0), (x0 + 0.26, y0 - 0.021, 0), 0.023, GOLD, seg=4)
        for s in [-1, 1]:
            ball((x0 + 0.034, y0 + 0.028, s * 0.062), 0.017, INK, 0, 5, 3)
        if not perched:
            mark(start, CRANE)
            for s in [-1, 1]:
                start = index()
                for k in range(6):
                    edge = 0.372 + 0.052 * k
                    panel(
                        [
                            [0.18 - 0.043 * k, 0.32, 0],
                            [0.24 - 0.065 * k, 0.415, s * 0.28],
                            [0.127 - 0.074 * k, 0.366, s * edge],
                            [-0.17, 0.316, 0],
                        ],
                        "374254" if k > 3 else "ffffff",
                    )
                mark(start, WING, (0, 0.32, 0), (2, 1))
                for _, _, _, uv, _, _ in g.groups[g.group][start:]:
                    uv[:, 1] = x * 0.64


def kite(x, y, z, size, fish=False):
    with place(x, y, z, 0, size):
        start = index()
        if not fish:
            t = np.linspace(-1, 1, 21)
            top = V([[1.62 * a, 0.57 * a * a, 0] for a in t])
            bottom = V([[1.62 * a, -0.68 + 1.25 * a * a, 0.11 * (1 - a * a)] for a in t])
            g.grid(V([bottom, top]), "ffcc62", PLAIN)
            for line in [top, bottom]:
                pipe(line, 0.027, "993514", seg=4)
            for j in range(1, 20, 2):
                rod(bottom[j], top[j], 0.014, WOOD, seg=4)
            for i in [0, 16]:
                g.grid(V([bottom[i : i + 5] + Z * 0.026, top[i : i + 5] + Z * 0.026]), "ef3b1e", PLAIN)
            rod((0, -0.68, 0), (0, 0.57, 0), 0.023, WOOD)
            for i in range(3):
                w = 0.38 - 0.088 * i
                rod((-w, 0.11 + i * 0.144, 0), (w, 0.11 + i * 0.144, 0), 0.057, "dd6b17")
        else:
            ball((0, 0, 0), (0.94, 0.382, 0.176), "fc6326")
            panel([[-0.64, 0, 0], [-1.25, 0.478, 0], [-1.05, 0, 0.03], [-1.26, -0.47, 0]], "ffb930")
            for i in range(4):
                ball((-0.54 + 0.176 * i, 0, 0.137), (0.088, 0.228, 0.064), GOLD if i % 2 else "18abe2")
            ball((0.542, 0.103, 0.146), 0.096, WHITE)
            ball((0.558, 0.125, 0.219), 0.049, INK)
        mark(start, KITE)
        for j, c in enumerate(["ef301e", "ffbb1d", "27b3e5"]):
            t = np.linspace(0, 1, 14)
            ribbon = V([[-0.9 - 1.71 * a, -0.22 - 0.83 * a + 0.134 * sin(a * 8 + j * 2), 0.02 * j] for a in t])
            g.grid(
                V([ribbon, ribbon + Y * 0.082]), c, STREAMER, np.tile(np.stack([t, t * 0 + j], -1), (2, 1, 1))
            )


def air():
    with batch("SkyLife"):
        kite(-6.7, 5.96, -17.2, 1.17)
        kite(-3.67, 5.52, -17.2, 0.8, True)
        for j in range(6):
            egret(j * 1.09, 4.51 + abs(j - 3) * 0.275, -19 + abs(j - 3) * 0.9, 0.19, 0.94)
        with place(0, 0, 0, pi):
            kite(6, 4.6, -19, 0.91)
            kite(2, 4.91, -17, 0.71, True)
        for s in [-1, 1]:
            with place(0, 0, 0, s * pi / 2):
                kite(-4, 4.35, -18, 0.92)
                for j in range(4):
                    egret(j, 3.84 + j * 0.248, -18 + 0.45 * j, 0, 1.06)


def lotus(x, z, size, bloom):
    with place(x, 0.069, z, uniform(0, tau), size):
        a = np.linspace(0.17, tau - 0.17, 13)
        edge = V([[cos(t) * 0.376, 0.044 + 0.022 * sin(t * 4), sin(t) * 0.376] for t in a])
        g.grid(V([edge * 0.021, edge]), choose(["4bac64", "99ce45", "65b94e"]), LOTUS, reverse=True)
        if not bloom:
            return
        rod((0, 0, 0), (0, 0.272, 0), 0.017, JADE, LOTUS, 4)
        ball((0, 0.305, 0), (0.087, 0.072, 0.087), GOLD, LOTUS, 7, 3)
        for i in range(14):
            b = rot(Y, i * 2.4) @ rot(X, 0.49 if i < 7 else 0.98)
            pts = V(
                [[0, -0.07, 0], [-0.086, 0.067, 0], [0, 0.24, 0.048], [0.086, 0.067, 0], [0, 0.076, -0.047]]
            )
            g.add(
                pts @ b.T * 1.21 + Y * 0.293,
                V([b @ Y] * 5),
                V([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]]),
                choose(["ffa4bf", "ff6294", "ffb9d4"] if i >= 7 else ["ffd6cd", "ffadc7"]),
                LOTUS,
            )


def koi(x, z, phase):
    start = index()
    ball((x, 0.046, z), (0.29, 0.071, 0.102), "fff6ce")
    for j in [-0.121, 0.049, 0.201]:
        ball((x + j, 0.081, z), (0.064, 0.055, 0.081), "ff4614", 0, 6, 3)
    mark(start, FISH)
    start_tail = index()
    panel(
        [
            [x - 0.19, 0.064, z],
            [x - 0.412, 0.065, z - 0.132],
            [x - 0.352, 0.065, z],
            [x - 0.412, 0.065, z + 0.13],
        ],
        "ff6b23",
    )
    mark(start_tail, FIN)
    for p, _, _, uv, _, _ in g.groups[g.group][start:]:
        uv[:] = [phase, 0]
        uv[:, 1] = p[:, 0] - x


def ponds():
    with batch("Banks"):
        for j in range(21):
            a = tau * j / 21
            lotus(11.85 + 2.21 * cos(a), -3.55 + 2.245 * sin(a), uniform(0.94, 1.37), j % 2 == 0)
        for x, z in [
            (-16.55, 1.95),
            (15.66, 1.99),
            (-5.78, 14.1),
            (5.2, 13.6),
            (-2.6, -11.97),
            (-7.26, -14.32),
        ]:
            for i in range(5):
                lotus(x + uniform(-0.65, 0.65), z + uniform(-0.63, 0.68), 0.92, i % 3 == 0)
    with batch("Wildlife"):
        for j in range(3):
            koi(10.67 + j * 0.86, -2.32, 0.84 + 2.03 * j)
        for j in range(7):
            x = 10.77 + rng.random() * 2.41
            z = -2.39 + rng.random() * 1.15
            start = index()
            rod((x - 0.164, 0.644, z), (x + 0.071, 0.644, z), 0.019, "02aaaa", seg=4)
            for s in [-1, 1]:
                for side in [-1, 1]:
                    ball(
                        (x + 0.053 * side, 0.644, z + 0.092 * s),
                        (0.024, 0.009, 0.096),
                        "9ecbce",
                        0,
                        5,
                        3,
                        rot(Y, s * side * 0.48),
                    )
            mark(start, FLY)
            for _, _, _, uv, _, _ in g.groups[g.group][start:]:
                uv[:] = [j, 0]


def mountains():
    with batch("Horizon"):
        for i in range(35):
            a = tau * i / 35
            r = uniform(31, 40)
            h = uniform(1.58, 4.48)
            w = uniform(2.21, 4.57)
            pts = []
            for key, (height, radius) in enumerate(
                [(-2, 1.27), (0.25, 1.04), (0.68, 0.708), (0.896, 0.493), (1, 0.198), (1.01, 0)]
            ):
                ring = []
                for theta in np.linspace(0, tau, 12):
                    rad = radius * w * (1 + 0.148 * sin(theta * 4 + i) + 0.102 * sin(theta * 7 + key))
                    ring.append(
                        [
                            r * sin(a) + rad * sin(theta) + height * sin(i) * 0.32,
                            h * height + min(radius, 0.28) * cos(theta * 4 + key + i),
                            -r * cos(a) + rad * cos(theta),
                        ]
                    )
                pts.append(ring)
            g.grid(V(pts), choose(["80b69b", "719e9f", "609e94", "79a7a0"]), KARST, loop=True)
        for i in range(16):
            a = tau * i / 16
            for j in [-1, 0, 1]:
                ball(
                    (32 * sin(a) + j * 1.85, uniform(0.51, 1.2), 32 * cos(a)),
                    (3.46, 0.35, 2.24),
                    "eeeeff",
                    CLOUD,
                    8,
                    4,
                )
    with batch("Terraces"):
        for i in range(14):
            a = tau * (i + 0.51) / 14
            radius = uniform(27, 30)
            h = uniform(1.25, 2.72) if i not in [0, 13] else uniform(1.1, 1.82)
            w = uniform(6.72, 9.68)
            # Terrace profile includes a narrow shaded riser and a sunlit paddy.
            for k in range(5):
                pts = []
                for height, r in [
                    (k, 1 - 0.152 * k),
                    (k + 1, 0.969 - 0.152 * k),
                    (k + 1, 0.848 - 0.152 * k if k < 4 else 0.001),
                ]:
                    pts.append(
                        [
                            [
                                radius * sin(a) + w * r * cos(t) * (1 + 0.18 * cos(3 * t + i)),
                                -0.17 + height * h / 5 + 0.118 * sin(3 * t + i),
                                -radius * cos(a) + r * w * sin(t) * (1 + 0.127 * cos(2 * t + i)),
                            ]
                            for t in np.linspace(0, tau, 17)
                        ]
                    )
                g.grid(
                    V(pts),
                    choose(["e4bd32", "facc3b", "b4ca37", "99c342"]),
                    TERRACE,
                    np.stack(np.meshgrid(np.linspace(0, 1, 17), [0, 0.55, 1]), -1),
                    loop=True,
                    reverse=True,
                )


@landmark
def broadleaf(x, z, h, banyan=False):
    with place(x, 0, z, uniform(-0.35, 0.35), h):
        pipe(
            [[0, 0, 0], [-0.032, 0.23, 0], [0.05, 0.48, 0], [0, 0.89, 0]],
            [0.127, 0.081, 0.071, 0.034],
            "83512f",
            axis=Z,
            seg=7,
        )
        for j in range(5):
            a = tau * j / 5
            ray = cos(a) * X + sin(a) * Z
            pipe(
                [ray * 0.239, ray * 0.095 + Y * 0.054, Y * 0.219],
                [0.014, 0.053, 0.074],
                WOOD,
                axis=Y + X,
                seg=4,
            )
            pipe(
                [Y * 0.342, ray * 0.183 + Y * 0.503, ray * 0.38 + Y * 0.68],
                [0.055, 0.043, 0.016],
                "96552e",
                axis=Y,
                seg=5,
            )
            if banyan:
                for k in range(3):
                    p = ray * (0.283 + 0.059 * k)
                    pipe(
                        [p + Y * 0.79, p + 0.01 * X + Y * 0.39, p + uniform(0.028, 0.35) * Y],
                        [0.014, 0.01, 0.002],
                        "87522b",
                        axis=X,
                        seg=4,
                    )
        for j in range(9):
            a = j * tau / 7
            r = 0.346 if j < 7 else 0.119
            pos = V([r * cos(a), 0.685 + 0.16 * (j >= 7) + 0.059 * sin(4 * a), r * sin(a)])
            col = choose(["7eb936", "9dc737", "56ab44", "6ab336"])
            ball(pos, (0.266, 0.211, 0.25), col, FOLIAGE, 9, 5)
            with batch("Canopy"):
                for t in np.linspace(0, tau, 6, endpoint=False):
                    c = pos + V([0.24 * cos(t), 0.031 * sin(3 * t) + 0.06, 0.228 * sin(t)])
                    ball(c, (0.109, 0.088, 0.118), col, FOLIAGE, 6, 3)
                    for k in range(2):
                        b = rot(Y, -t) @ rot(Z, -0.87 + 0.52 * k)
                        pts = V([[-0.03, 0, 0], [0.046, 0.05, 0.04], [0.14, 0, 0.016], [0.064, 0.014, -0.032]])
                        panel(pts @ b.T + c + Y * 0.05, choose(["bbdc46", "e5e571", "86c33a"]), FOLIAGE)


@landmark
def thicket(x, z, h):
    for j in range(5):
        root = V([x + uniform(-0.3, 0.3), 0, z + uniform(-0.29, 0.29)])
        d = V([uniform(-0.31, 0.31), 1, uniform(-0.16, 0.16)]) * h * uniform(0.64, 1.1)
        rod(root, root + d, 0.046, "85942e", BAMBOO, 5)
        for k in range(3, 8):
            p = root + d * k / 7
            rod(p, p + d * 0.017, 0.057, "e0cd5b", BAMBOO, 4)
            vec = V([(-1) ** k * 0.39, 0.23, 0.17 * sin(j + k)])
            rod(p, p + vec, 0.017, LEAF, BAMBOO, 3)
            for a in range(5):
                b = rot(Y, a * 2.39) @ rot(Z, uniform(-1.3, 0.68))
                panel(
                    V([[0, 0, 0], [0.18, 0.09, 0], [0.41, -0.054, 0.013], [0.183, -0.017, 0]]) @ b.T + p + vec,
                    choose([JADE, "a6c829", "5eac34"]),
                    BAMBOO,
                )


def garden():
    with batch("Ancients"):
        broadleaf(16.86, -13.43, 6.42, True)
        broadleaf(-3.26, -16.21, 3.19)
        broadleaf(3.51, -16.49, 3.48)
        broadleaf(-12.46, 6.84, 4.6)
        broadleaf(-6.04, 17.82, 4.28, True)
        broadleaf(12.22, 10.79, 4.85)
    with batch("Orchard"):
        for x, z in [
            (-14.16, -10.21),
            (-17.71, -15),
            (13.77, 2.46),
            (10.62, 17.76),
            (-13.33, 9.33),
            (0.83, 18.23),
        ]:
            broadleaf(x, z, uniform(3.54, 5.2))
        for j in range(65):
            a = j * 2.4
            r = uniform(20.35, 23.52)
            if abs(r * cos(a) + 16.8) < 3.8 or abs(r * cos(a) + 6.1) < 2.55:
                continue
            ball(
                (r * cos(a), 0.47, r * sin(a)),
                (1.43, uniform(0.54, 1.31), 1.42),
                choose([JADE, LEAF, "adca39"]),
                FOLIAGE,
                7,
                4,
            )
    with batch("Bamboo"):
        for x, z in [
            (-14.44, -6.5),
            (10.1, -13.62),
            (14.6, -5.9),
            (-11.1, 10.44),
            (8.3, 14.6),
            (-10.1, -16.89),
        ]:
            thicket(x, z, uniform(2.8, 4.4))


def lantern_post(x, z):
    with place(x, 0, z, 0, 0.84):
        for h, w, height in [(0.09, 0.69, 0.18), (0.21, 0.54, 0.105), (0.52, 0.27, 0.56), (0.84, 0.57, 0.136)]:
            box((0, h, 0), (w, height, w), "9c9582")
        box((0, 1.083, 0), (0.327, 0.29, 0.327), "ffbb39", LAMP)
        for s in [-1, 1]:
            for k in [-1, 1]:
                box((s * 0.19, 1.068, k * 0.19), (0.064, 0.397, 0.064), "6f685c")
        g.lathe(
            (0, 1.22, 0),
            [(0, 0.52), (0.076, 0.438), (0.26, 0.105)],
            "837b71",
            PLAIN,
            4,
            rotation=rot(Y, pi / 4),
        )
        ball((0, 1.55, 0), 0.106, GOLD, 0, 6, 3)


def fence(x, z, yaw, length):
    with place(x, 0, z, yaw):
        for t in np.linspace(-length / 2, length / 2, int(2 * length) + 1):
            rod((t, 0, 0), (t + 0.039 * sin(t * 8), uniform(0.57, 0.82), 0), 0.054, "a9672f", seg=5)
            for h in [0.21, 0.5]:
                rod((t, h - 0.046, 0), (t, h + 0.046, 0), 0.073, "ffe078", seg=4)
        for h in [0.21, 0.5]:
            rod((-length * 0.545, h, 0.054), (length * 0.545, h, 0.054), 0.048, "d99736", seg=6)


def grass(p, h, flower=False):
    for j in range(5):
        b = rot(Y, j * 2.38) @ rot(Z, uniform(-0.92, 0.16))
        pts = V([[-0.119, 0, 0], [0.117, 0, 0], [0.22, 0.66, 0], [0.58, 1.1, 0.1]])
        g.add(
            p + h * pts @ b.T,
            V([Y] * 4),
            V([[0, 1, 2], [0, 2, 3]]),
            choose([LEAF, "98bd2b", "b7cf48", "4c9628"]),
            REED,
            V([[0, 0], [0, 0], [0.55, 0], [1, 0]]),
        )
    if flower:
        top = p + Y * h * 1.34
        rod(p, top, 0.012, JADE, REED, 3)
        col = choose(["fffdeb", "fffce2", "ffcd19", "ff7690"])
        for j in range(5):
            b = rot(X, -0.65) @ rot(Z, j * tau / 5)
            panel(
                top
                + V([[-0.018, 0, 0], [-0.056, 0.072, 0.016], [0, 0.131, 0.026], [0.058, 0.072, 0.016]]) @ b.T,
                col,
                REED,
            )
        ball(top + Z * 0.03, 0.041, GOLD, REED, 5, 3)


def grain(x, z, h):
    p = V([x, 0, z])
    s = choose([-1, 1])
    for j in range(3):
        b = rot(Y, 2.4 * j)
        pts = V(
            [[-0.021, 0, 0], [0.02, 0, 0], [0.159, 0.689, 0.01], [0.421, 0.851, 0.014], [0.534, 0.748, 0.019]]
        )
        g.add(
            p + h * pts @ b.T,
            V([Y] * 5),
            V([[0, 1, 2], [0, 2, 3], [2, 3, 4]]),
            choose(["d6bd22", "aab516", "8aaf1e"]),
            RICE,
        )
    pipe(
        [p, p + Y * h * 0.67, p + (Y + X * s * 0.15) * h, p + (Y * 0.966 + X * s * 0.342) * h],
        [0.014, 0.019, 0.075, 0.009],
        choose(["ffcd29", "fee372", "e79119"]),
        RICE,
        seg=4,
    )


def border():
    with batch("Boundary"):
        for s in [-1, 1]:
            for sign in [-1, 1]:
                lantern_post(9.29 * s, 9.05 * sign)
                fence(6.78 * s, sign * 9.69, sign * s * 0.031, 2.56)
        for x, z in [(9.49, 3.88), (-9.82, -4.07), (-9.83, 5.41), (10.17, -8.04)]:
            fence(x, z, 1.58, 2.46)
    with batch("Farmland"):
        for x, z in [
            (-11.16, 3.61),
            (10.85, 7.2),
            (-9.3, 12.47),
            (-10.81, -13.67),
            (5.9, -17.6),
            (12.13, 13.3),
        ]:
            for _ in range(43):
                grain(x + uniform(-1.12, 1.15), z + uniform(-1.05, 1.06), uniform(0.56, 1.03))
    with batch("Meadow"):
        for s in [-1, 1]:
            for j in range(105):
                a = uniform(-8.9, 8.91)
                grass(V([s * uniform(9.19, 10.04), 0, a]), uniform(0.13, 0.41), j % 4 == 0)
                if abs(a) > 1.4:
                    grass(V([a, 0, s * uniform(9.18, 10.03)]), uniform(0.15, 0.35), j % 5 == 0)
            for _ in range(29):
                a = uniform(-9.1, 9.1)
                ball(
                    (a, 0.021, s * uniform(8.82, 9.46)),
                    (0.142, 0.083, 0.104),
                    choose([STONE, "ad815a", "ded28b"]),
                    PLAIN,
                    6,
                    3,
                )
    with batch("Petals"):
        for x, z in [
            (9.84, -1.56),
            (10.01, -5.52),
            (-3.87, -10.52),
            (-6.77, -10.81),
            (-3.46, 11.92),
            (3.81, 12.67),
        ]:
            for j in range(6):
                lotus(x + uniform(-0.34, 0.34), z + uniform(-0.37, 0.37), uniform(0.69, 0.96), j % 2 == 0)
    with batch("Harvest"):
        for x, z in [(-10.12, 3.34), (-11.24, 4.66), (10.02, 6.29), (11.08, 5.69)]:
            for _ in range(32):
                grain(x + uniform(-0.784, 0.77), z + uniform(-0.89, 0.87), uniform(0.74, 1.26))
        # Stone revetment at the pond and small lotus gardens beside the pier.
        for a in np.linspace(0, tau, 45, endpoint=False):
            box(
                (11.85 + 2.734 * cos(a), 0.083, -3.55 + 2.734 * sin(a)),
                (0.183, 0.21, 0.372),
                choose(["b8ad98", "c9beab", "aba48f"]),
                0,
                rot(Y, -a),
            )
        for s in [-1, 1]:
            for a in [-7.32, -4.5, -1.34, 2, 4.48, 6.87]:
                for _ in range(7):
                    grass(V([s * uniform(9.41, 10.7), 0, a + uniform(-0.54, 0.54)]), uniform(0.24, 0.55), True)
    with batch("Petals"):
        # Empty banks of the western stream and eastern dock, seen on orbit.
        for x, z in [(-13.28, -2.47), (14.1, 1.62), (-6.21, 11.2), (3.74, 11.01)]:
            for j in range(9):
                grass(
                    V([x + uniform(-0.64, 0.64), 0, z + uniform(-0.45, 0.43)]), uniform(0.28, 0.52), j % 2 == 0
                )
    with batch("Market"):
        for x, z in [(5.47, -11.31), (-12.13, 10.54), (4.72, 16.025), (-13.82, 2.16), (13.73, 7.44)]:
            for k in range(3):
                p = V([x + 0.34 * k, 0, z + 0.18 * sin(4 * k)])
                g.lathe(
                    p,
                    [
                        (0, 0.135),
                        (0.22, 0.194),
                        (0.34, 0.139),
                        (0.38, 0.096),
                        (0.424, 0.126),
                        (0.43, 0.099),
                        (0.33, 0.095),
                    ],
                    choose(["c2692f", "558468", "8e4c37"]),
                    PLAIN,
                    9,
                )
                for j in range(5):
                    ball(
                        p + V([0.085 * cos(j * 1.26), 0.405, 0.083 * sin(j * 1.26)]),
                        0.063,
                        choose([GOLD, RED, LEAF]),
                        0,
                        6,
                        3,
                    )
        for j in range(4):
            with place(0, 0, 0, j * pi / 2):
                for x in [-9.1, 9.1]:
                    if j == 1 or j == 3:
                        continue
                    fence(x, 17.56, 0.2, 3.22)
                    for k in range(3):
                        ball((x + 0.34 * k, 0.32, 16.8), (0.324, 0.524, 0.346), "f7bf3f", THATCH, 8, 5)
                        rod((x + 0.34 * k, 0.43, 16.8), (x + 0.34 * k, 0.55, 16.8), 0.31, "af681f")


def main():
    pavilion()
    tower()
    one_pillar()
    gate()
    hamlet()
    riverside()
    buffalo(-10.93, -0.24, -0.39)
    buffalo(10.17, -8.32, pi + 0.38, True)
    ponds()
    air()
    mountains()
    garden()
    border()
    world = {k: g.assemble(parts) for k, parts in g.groups.items() if parts}

    for tier, hidden in [("LOW", g.HIGH | g.MEDIUM), ("MEDIUM", g.HIGH), ("HIGH", set())]:
        print(tier, sum(len(m[5]) for k, m in world.items() if k not in hidden))
    if "--count" in sys.argv:
        return
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        g.OUT = Path(tmp)
        # Flying silhouettes have no permanent occlusion on the court.
        sky = world.pop("SkyLife")
        g.bake(world)
        sky.extend((np.ones_like(sky[4]), np.ones_like(sky[4])))
        world["SkyLife"] = sky
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


def mapping():
    """Encode distances to water, worn paths and planted paddies, excluding the playable area."""
    n = 1024
    q = (np.arange(n, dtype="f") + 0.5) * 48 / n - 24
    x, z = np.meshgrid(q, q)
    pond = np.hypot(x - 11.85, z + 3.55) - 2.74
    north = np.abs(x + 6.1 + 1.22 * np.sin((z + 19.41) * 0.64)) - 2.21
    north = np.maximum(north, z + 11.72)
    north = np.minimum(north, np.hypot((x + 5.71) * 0.636, z + 12.76) - 2.635)
    south = np.hypot(np.maximum(abs(x) - 5.17, 0), z - 13.73 + 0.31 * np.sin(0.53 * x)) - 2.13
    west = abs(x + 16.81 + 1.06 * np.sin(z * 0.77)) - 2.02
    east = np.hypot(x - 16.99 + 0.68 * np.sin(0.48 * z), np.maximum(abs(z - 1.84) - 2.81, 0)) - 2.22
    water = np.minimum.reduce([pond, north, south, east, west])
    # A small cove for the lotus clumps next to the bridge.
    water = np.minimum(water, np.hypot(x + 3.46, z - 12.2) - 0.95)
    road = abs(x + 0.53 * np.sin(0.82 * z)) - 1.13
    road = np.maximum(road, z)
    for line in [
        [(0, -10), (3, -10.53), (6.94, -10.14), (12.2, -12.83), (13, -18)],
        [(-11, -6), (-10, -3), (-9, 1)],
        [(9.44, 0), (11.1, 2.51), (15, 6)],
        [(0, 8), (-1.2, 10.6), (-2.31, 11.2), (-2.23, 16.73), (-6, 20)],
        [(-2, 10), (3, 10), (6, 12.23), (8, 15.5)],
        [(-10, 5), (-11, 8.2), (-9, 12.25)],
    ]:
        for (a, b), (c, d) in pairwise(line):
            dx, dz = c - a, d - b
            t = np.clip(((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz), 0, 1)
            road = np.minimum(road, np.hypot(x - a - t * dx, z - b - t * dz) - 0.65)
    crops = np.full_like(x, 6)
    for a, b in [(-11.16, 3.61), (10.85, 7.2), (-9.3, 12.47), (-10.81, -13.67), (5.9, -17.6), (12.13, 13.3)]:
        crops = np.minimum(crops, np.maximum(abs(x - a), abs(z - b)) - 1.25)
    fields = np.stack([water, road, crops], axis=-1)
    Image.fromarray(np.clip(128 - fields * 49, 0, 255).astype("uint8")).save(OUT / "fields.png")


def drum():
    """Circular relief mask. Long-beaked birds, concentric braid, dot and sun bands."""
    img = Image.new("L", (1024, 1024))
    draw = ImageDraw.Draw(img)

    def point(a, r):
        return (512 + cos(a) * r, 512 + sin(a) * r)

    for r, w in [
        (178, 5),
        (190, 5),
        (211, 4),
        (245, 7),
        (260, 4),
        (391, 7),
        (400, 3),
        (436, 5),
        (448, 3),
        (476, 7),
        (494, 4),
    ]:
        draw.ellipse((512 - r, 512 - r, 512 + r, 512 + r), outline=255, width=w)
    draw.polygon([point(j * pi / 14, 173 if j % 2 == 0 else 87) for j in range(28)], 255)
    for j in range(70):
        a = j * tau / 70
        x, y = point(a, 458)
        draw.ellipse((x - 8, y - 8, x + 8, y + 8), outline=255, width=4)
        draw.line([point(a, 401), point(a + 0.045, 432), point(a + 0.09, 401)], 255, 5)
        draw.line([point(a, 213), point(a + 0.06, 242)], 255, 4)
    for j in range(10):
        a = j * tau / 10

        def bird(u, v, a=a):
            return point(a + u / 330, 325 + v)

        draw.polygon(
            [
                bird(u, v)
                for u, v in [
                    (-89, 24),
                    (-28, 12),
                    (-58, 59),
                    (-6, 30),
                    (8, 20),
                    (24, 35),
                    (95, 27),
                    (28, 20),
                    (19, 3),
                    (4, -6),
                    (-52, -51),
                    (-30, -7),
                    (-81, -1),
                ]
            ],
            255,
        )
        draw.line([bird(-4, -2), bird(4, -35), bird(26, -44)], 255, 5)
    img.save(OUT / "drum.png")


if __name__ == "__main__":
    main()
    if "--count" not in sys.argv:
        mapping()
        drum()
