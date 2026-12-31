"""Rebuild Kỷ Jura. Use Python 3.12 with numpy, Pillow and embreex.

--count checks geometry, --draft bakes at reduced resolution. Run normally
for the final pack. The world uses the same axes, vertex packing, and baked
light convention as the other dioramas. Yoshi is built separately.
"""

import random
import sys
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g
import build_mario_world as m
import numpy as np
from build_gpt_candy_world import V, X, Y, Z, lathe, rot, stick, tube
from build_mario_world import (
    GLOSS,
    INK,
    IVORY,
    MATTE,
    batch,
    box,
    orb,
    place,
    tall,
)

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "jurassic"
rng = random.Random(9704)
# Additional surface ids shared with jurassic.gdshader.
EGG, LAVA, SMOKE, AMBER, FROND, WING, RIDGE = range(20, 27)
BONE, CREAM, CORAL, MANGO = "ffe5ab", "fff0ae", "fa4d38", "ffae15"
JADE, MINT, OCEAN = "70d52b", "13c8bb", "128fb2"
MEDIUM = {"Flock", "Cycads", "Trike", "Stego", "Reefs", "Clouds", "Spans"}
HIGH = {"Canopy", "Nursery", "Ferns", "Petals", "Backwoods", "Gems", "Grove", "Nests", "Crests", "Lilies"}


def spike(start, end, radius, color, kind=MATTE, n=8):
    a, b = V(start), V(end)
    stick(a, b, [radius, 0.004], color, kind, n)


def face(x, y, z, skin, size=1, beak=False):
    """A round muzzle with an open grin, separate eyelids and eye highlights."""
    with place(x, y, z, 0, size):
        orb((0, 0.06, -0.01), (0.55, 0.52, 0.53), skin, MATTE, 14, 9)
        for side in [-1, 1]:
            sx = side * 0.203
            orb((sx, 0.303, 0.156), (0.232, 0.364, 0.26), skin, MATTE, 10, 7)
            orb((sx, 0.313, 0.274), (0.191, 0.29, 0.206), "fffdfa", MATTE, 10, 7)
            orb((sx, 0.303, 0.425), (0.118, 0.206, 0.087), "183347", GLOSS, 10, 6)
            orb((sx - 0.018, 0.389, 0.501), (0.043, 0.059, 0.025), "ffffff", MATTE, 7, 4)
            orb((side * 0.45, 0.004, 0.264), (0.12, 0.081, 0.098), "ff9765", MATTE, 8, 5)
        tilt = rot(X, 0.13)
        orb((0, -0.229, 0.415), (0.445, 0.183, 0.447), CREAM, MATTE, 12, 6, tilt)
        orb((0, -0.159, 0.52), (0.448, 0.174, 0.43), "7e2535", MATTE, 14, 7, tilt)
        orb((0, -0.227, 0.796), (0.246, 0.071, 0.156), "ff5561", MATTE, 10, 5, tilt)
        orb((0, 0.035, 0.57), (0.535, 0.305, 0.495), MANGO if beak else skin, MATTE, 16, 9)
        for side in [-1, 1]:
            orb((side * 0.157, 0.209, 0.937), (0.041, 0.046, 0.028), "484029", MATTE, 7, 4)


def feet(skin, length=1.01):
    for side in [-1, 1]:
        for z in [-0.59, 0.64]:
            x = 0.484 * side
            lathe(
                (x, 0, z),
                [
                    (0, 0.274),
                    (0.055, 0.318),
                    (0.24, 0.303),
                    (0.62, 0.286),
                    (0.91, 0.314),
                    (1.08, 0.22),
                    (1.15, 0.076),
                ],
                skin,
                MATTE,
                11,
                (1, length, 1),
            )
            for toe in [-1, 0, 1]:
                orb(
                    (x + toe * 0.153, 0.096, z + 0.263 - 0.041 * abs(toe)),
                    (0.088, 0.091, 0.106),
                    IVORY,
                    MATTE,
                    7,
                    4,
                )


def trunk(skin, dorsal):
    orb((0, 1.07, -0.01), (0.814, 0.799, 1.44), skin, MATTE, 18, 10)
    orb((0, 0.878, 0.078), (0.736, 0.594, 1.325), CREAM, MATTE, 14, 7)
    tube(
        [
            (0, 1.16, -0.7),
            (0, 1.13, -1.25),
            (0, 1.065, -1.63),
            (0.08, 1.056, -2.11),
            (0.18, 1.16, -2.51),
            (0.29, 1.35, -2.81),
        ],
        [0.625, 0.486, 0.352, 0.217, 0.112, 0.009],
        skin,
        MATTE,
        12,
        axis=X,
    )
    for side in [-1, 1]:
        for z, r, y in [
            (-0.86, 0.113, 1.36),
            (-0.48, 0.156, 1.47),
            (-0.16, 0.091, 1.392),
            (0.21, 0.14, 1.468),
            (0.566, 0.079, 1.39),
        ]:
            x = 0.814 * np.sqrt(1 - (z / 1.44) ** 2 - ((y - 1.07) / 0.799) ** 2) - 0.028
            orb((x * side, y, z), (r * 0.667, r, r), dorsal, MATTE, 8, 5)
    feet(skin)


def longneck(skin):
    trunk(skin, "bcf341")
    path = V(
        [
            (0, 0.93, 0.68),
            (0, 1.26, 0.993),
            (0, 1.65, 1.147),
            (-0.035, 2.022, 1.19),
            (-0.153, 2.53, 1.145),
            (-0.23, 2.92, 1.16),
            (-0.224, 3.24, 1.26),
            (-0.17, 3.37, 1.37),
        ]
    )
    radii = V([0.58, 0.475, 0.371, 0.316, 0.277, 0.262, 0.27, 0.261])
    tube(path, radii, skin, MATTE, 16, axis=X)
    tube(path + Z * radii[:, None] * 0.5, radii * 0.585, CREAM, MATTE, 12, axis=X)
    for i in range(1, 7):
        orb(path[i] - Z * radii[i], (0.106, 0.156, 0.146), MANGO, MATTE, 8, 5)
    for i in range(6):
        orb((0, 1.843 - 0.028 * (i - 2.7) ** 2, 0.7 - 0.298 * i), (0.12, 0.195, 0.17), MANGO, MATTE, 8, 5)
    with place(-0.178, 3.47, 1.4, -0.375):
        face(0, 0, 0, skin, 1.04)


def stego():
    trunk(MINT, "047d98")
    # Two alternating rows of thick, ruby-red leaf plates.
    for i, (z, y, h) in enumerate(
        [
            (-2.25, 1.25, 0.29),
            (-1.94, 1.33, 0.42),
            (-1.59, 1.41, 0.514),
            (-1.19, 1.554, 0.64),
            (-0.706, 1.69, 0.879),
            (-0.184, 1.736, 0.964),
            (0.345, 1.762, 0.86),
            (0.8, 1.627, 0.653),
            (1.141, 1.41, 0.451),
        ]
    ):
        s = (-1) ** i
        lathe(
            (0.111 * s, y, z),
            [(0, 0.69), (0.24, 0.968), (0.54, 1), (0.761, 0.666), (0.96, 0.193), (1, 0)],
            CORAL if i % 3 else "ff7822",
            MATTE,
            8,
            (0.15, h, 0.281),
            rot(X, -0.28) @ rot(Z, -s * 0.15),
        )
    for s in [-1, 1]:
        spike((0.18, 1.18, -2.42), (0.21 + s * 0.319, 1.69, -2.78), 0.104, IVORY)
    tube(
        [(0, 1.145, 0.925), (0, 0.972, 1.35), (0, 0.913, 1.71), (0, 0.989, 1.98)],
        [0.478, 0.336, 0.244, 0.22],
        MINT,
        MATTE,
        12,
        axis=X,
    )
    with place(0, 1.091, 2.067, 0.43):
        face(0, 0, 0, MINT, 0.877)


def triceratops():
    skin = "ffa42a"
    trunk(skin, "fb7314")
    with place(0, 1.14, 1.33, -0.44, 1.084):
        orb((0, 0.235, -0.085), (0.905, 0.937, 0.227), "ed691c", MATTE, 16, 9)
        orb((0, 0.26, 0.019), (0.834, 0.875, 0.21), MANGO, MATTE, 16, 8)
        for t in np.linspace(-1.707, 1.707, 9):
            direction = V([sin(t), cos(t), 0])
            base = V([0, 0.252, -0.074]) + direction * 0.837
            spike(base, base + direction * 0.205, 0.105, BONE)
        face(0, 0, 0.295, skin, 1.09)
        for s in [-1, 1]:
            spike((s * 0.405, 0.503, 0.502), (s * 0.606, 1.129, 1.086), 0.183, IVORY, n=10)
        spike((0, 0.254, 1.165), (0, 0.696, 1.455), 0.119, IVORY, n=10)


def swimmer():
    blue = "1fc9de"
    orb((0, 0, -0.2), (0.845, 0.744, 1.546), blue, MATTE, 16, 9)
    for s in [-1, 1]:
        orb((s * 0.79, 0.003, 0.458), (0.558, 0.162, 0.322), OCEAN, MATTE, 11, 6, rot(Y, -s * 0.427))
    path = V(
        [
            (0, -0.23, 0.514),
            (0, 0.184, 0.91),
            (0, 0.57, 1.084),
            (0, 1.038, 1.151),
            (0, 1.49, 1.17),
            (0, 1.759, 1.254),
        ]
    )
    r = V([0.755, 0.538, 0.383, 0.301, 0.263, 0.28])
    tube(path, r, blue, MATTE, 14, axis=X)
    tube(path + Z * r[:, None] * 0.494, r * 0.584, CREAM, MATTE, 12, axis=X)
    with place(0, 1.858, 1.298, 0.401):
        face(0, 0, 0, blue, 1.0)
    for z, y, h in [
        (-1.15, 0.491, 0.22),
        (-0.619, 0.689, 0.297),
        (-0.091, 0.721, 0.314),
        (0.385, 0.646, 0.18),
    ]:
        orb((0, y, z), (h, h * 0.756, h), MANGO, MATTE, 9, 5)


def glider():
    orange = "ff8619"
    orb((0, 0, 0), (0.232, 0.254, 0.681), orange, MATTE, 12, 7)
    orb((0, -0.091, 0.047), (0.196, 0.211, 0.633), CREAM, MATTE, 10, 6)
    spike((0, 0.273, 0.49), (0, 0.821, -0.215), 0.191, CORAL)
    orb((0, 0.224, 0.568), (0.269, 0.254, 0.289), orange, MATTE, 12, 8)
    spike((0, 0.176, 0.634), (0, 0.082, 1.391), 0.195, MANGO, MATTE, 12)
    for s in [-1, 1]:
        orb((s * 0.211, 0.271, 0.681), (0.076, 0.112, 0.122), IVORY, MATTE, 9, 6)
        orb((s * 0.257, 0.274, 0.734), (0.04, 0.077, 0.073), INK, GLOSS, 8, 5)
        stick((0, -0.038, -0.394), (s * 0.187, -0.098, -0.764), [0.062, 0.026], CORAL)
        # Store local span in UV so rotation around the shoulders survives batching.
        stations = V(
            [
                [0.134, 0, 0.312, -0.352],
                [0.51, 0.25, 0.407, -0.233],
                [0.874, 0.352, 0.301, -0.253],
                [1.223, 0.31, 0.047, -0.146],
                [1.536, 0.153, -0.206, -0.277],
                [1.77, -0.127, -0.413, -0.419],
            ]
        )
        for lower in [False, True]:
            rows = []
            for x, y, front, back in stations:
                rows.append(
                    [
                        [
                            s * x,
                            y - 0.11 * t + (0.043 if lower else 0.137) * sin(pi * t),
                            front + (back - front) * t,
                        ]
                        for t in [0, 0.22, 0.58, 1]
                    ]
                )
            p = V(rows)
            uv = np.stack((abs(p[..., 0]), p[..., 2]), -1)
            g.grid(p, "ffcd44" if lower else orange, WING, uv, reverse=(s > 0) != lower)


def fan(base, radius, lift, count, palm=False):
    # Curved ribbed leaves with soft folds and a paler raised vein.
    ox, oy, oz = base
    angle = rng.random() * tau
    for i in range(count):
        a = angle + i * 2.4
        toward = V([sin(a), 0, cos(a)])
        across = V([cos(a), 0, -sin(a)])
        height = lift * rng.uniform(0.69, 1.15)
        reach = radius * rng.uniform(0.82, 1.17)
        shade = rng.choice(["2ea633", "85d919", "60ca20", "36bd39", "149d51"])
        tip = height * (rng.uniform(-0.48, 0.15) if palm else rng.uniform(0.54, 1.09))
        rows = []
        for t in np.linspace(0, 1, 10 if palm else 7):
            y = height * 3.4 * t * (1 - t) + tip * t
            width = reach * (0.22 if palm else 0.18) * max(0.006, sin(t * pi) ** 0.71)
            if palm and len(rows) in [4, 7]:
                width *= 0.765
            center = V([ox, oy + y, oz]) + toward * reach * t
            rows.append([center + width * (across * k - Y * abs(k) * 0.453) for k in [-1, 0, 1]])
        p = V(rows)
        uv = np.zeros((*p.shape[:2], 2))
        uv[..., 0] = [-1, 0, 1]
        uv[..., 1] = np.linspace(0, 1, len(rows))[:, None]
        g.grid(p, shade, FROND, uv, reverse=True)


def palm(x, y, z, h, lean=0.42):
    with tall(x, z), place(x, y, z, rng.uniform(-1, 1), h / 4):
        stem = V([[lean * t * t * 2, t * 4, -0.2 * sin(pi * t)] for t in np.linspace(0, 1, 11)])
        for i in range(10):
            r = 0.277 - 0.012 * i
            stick(stem[i] - Y * 0.041, stem[i + 1], [0.864 * r, r], "a0582a" if i % 2 else "c4783a", MATTE, 8)
        fan(stem[-1], 1.989, 1.066, 8, True)
        for i in range(3):
            a = i * 2.09 + 0.5
            orb(
                stem[-1] + [0.242 * sin(a), -0.14, 0.241 * cos(a)],
                (0.209, 0.258, 0.21),
                "99502a",
                MATTE,
                8,
                5,
            )


def shell(x, y, z, r, color):
    lathe(
        (x, y, z),
        [
            (0, 0),
            (0.048, 0.481),
            (0.16, 0.792),
            (0.336, 0.976),
            (0.557, 1),
            (0.833, 0.953),
            (1.026, 0.871),
            (1.312, 0.697),
            (1.523, 0.437),
            (1.622, 0.223),
            (1.64, 0),
        ],
        color,
        EGG,
        16,
        (r, 1.526 * r, r),
    )


def flowers(x, y, z, size=1):
    with place(x, y, z, 0, size):
        for j in range(3):
            ox, oz = rng.uniform(-0.365, 0.365), rng.uniform(-0.344, 0.344)
            color = rng.choice(["ff5173", "fffef2", "ff5420", "fff512", "ff8ba8"])
            for i in range(5):
                a = i * tau / 5
                orb(
                    [ox + 0.118 * cos(a), 0.167 + 0.068 * sin(a), oz - 0.076 * sin(a)],
                    (0.101, 0.088, 0.075),
                    color,
                    MATTE,
                    5,
                    3,
                )
            orb([ox, 0.202, oz + 0.048], (0.093, 0.087, 0.098), MANGO, MATTE, 6, 4)


def jewel(x, y, z, scale):
    with place(x, y, z, 0.168, scale):
        for i in range(3):
            s = [0, -1, 1][i]
            tilt = rot(Z, -0.548 * s)
            h = [1.64, 0.97, 1.161][i]
            a = np.linspace(0, tau, 6)
            for j in range(5):
                rows = []
                for v, r in [(-0.17, 0.107), (0.16, 0.255), (0.74, 0.285), (1, 0.001)]:
                    rows.append(
                        [
                            V([sin(t) * r, v * h, cos(t) * r]) @ tilt.T + [s * 0.143, 0, s * 0.1]
                            for t in a[j : j + 2]
                        ]
                    )
                g.grid(V(rows), ["ffb509", "ffdf57", "ff8e10", "fff496", "ffa91d"][j], AMBER)


def ribs(x, y, z, turn, size, n=5):
    with tall(x, z), place(x, y, z, turn, size):
        for i in range(n):
            w = 1 - 0.064 * i
            with place(0, 0, -1.138 * i, 0, w):
                for s in [-1, 1]:
                    path = [
                        (0, 2.63, 0),
                        (s * 0.568, 2.581, 0),
                        (s * 1.121, 2.381, 0.046),
                        (s * 1.547, 1.91, 0.165),
                        (s * 1.804, 1.293, 0.28),
                        (s * 1.87, 0.654, 0.326),
                        (s * 1.764, -0.084, 0.321),
                    ]
                    tube(path, [0.226, 0.219, 0.19, 0.161, 0.148, 0.118, 0.06], BONE, MATTE, 9)
                    orb((s * 0.522, 2.575, 0), (0.241, 0.226, 0.233), "ffedc8", MATTE, 8, 5)
                orb((0, 2.675, -0.243), (0.43, 0.299, 0.835), BONE, MATTE, 11, 6, rot(X, -0.158))
                lathe(
                    (0, 2.737, 0),
                    [(0, 0.216), (0.196, 0.225), (0.491, 0.179), (0.694, 0.114), (0.765, 0)],
                    BONE,
                    MATTE,
                    8,
                    (1.2, 1, 1.326),
                    rot(X, -0.284),
                )


def footbridge(x, y, z, yaw, length):
    with place(x, y, z, yaw):

        def deck(t):
            return y + 0.14 + 0.21 * cos(pi * 2 * t)

        for i in range(13):
            t = (i - 6) / 12
            box(
                (0, deck(t), length * t),
                (1.704, 0.116, length / 12 - 0.012),
                ["b9652e", "e29446", "d5803e"][i % 3],
                MATTE,
            )
        for s in [-1, 1]:
            for i in [-6, -2, 2, 6]:
                v = deck(i / 12)
                m.drum((s * 0.824, v - 0.171, i * length / 12), 0.119, 1.12, "994222", MATTE, 8)
                m.drum((s * 0.824, v + 0.688, i * length / 12), 0.153, 0.115, "f4b554", MATTE, 8)
            for i in [-6, -2, 2]:
                points = [
                    (
                        s * 0.824,
                        deck((i + 4 * t) / 12) + 0.811 - 0.232 * sin(t * pi),
                        (i + 4 * t) * length / 12,
                    )
                    for t in np.linspace(0, 1, 8)
                ]
                tube(points, 0.053, "eaa957", MATTE, 6, axis=X)
                for j in [2, 5]:
                    stick(points[j], V(points[j]) - Y * 0.563, 0.028, "d78842", MATTE, 5)


def volcano(x, z, height, radius):
    # Scalloped volcanic cone with incandescent streams following the flanks.
    with tall(x, z), place(x, 0, z):
        profile = V(
            [
                [-0.218, 1.26],
                [0.052, 1.01],
                [0.235, 0.697],
                [0.438, 0.485],
                [0.748, 0.28],
                [0.939, 0.188],
                [1, 0.153],
                [0.991, 0.108],
                [0.943, 0.094],
            ]
        )

        def ridge(a, h, r):
            return h * height + 0.132 * np.sin(5 * a + 0.61) + 0.096 * np.sin(13 * a), radius * r * (
                1 + 0.09 * np.sin(a * 7 + 0.5) + 0.047 * np.sin(a * 19)
            )

        lathe((0, 0, 0), profile, "8b5d52", RIDGE, 72, deform=ridge)
        for i in range(9):
            a = i * tau / 9 - 0.13
            drain = rng.uniform(0.28, 0.66)
            rows = []
            for v in np.linspace(1, drain, 21):
                t = a + 0.157 * sin(19 * v + i) * (0.99 - v)
                b = np.linspace(t - 0.062 * v, t + 0.062 * v, 4)
                r = np.interp(v, profile[:7, 0], profile[:7, 1])
                h, rad = ridge(b, v, r)
                rows.append(np.stack(((rad + 0.045) * np.sin(b), h + 0.067, (rad + 0.045) * np.cos(b)), -1))
            g.grid(V(rows), "ff6010", LAVA, reverse=True)
        lathe(
            (0, 0, 0),
            [(0.907, 0.212), (0.984, 0.18), (1.006, 0.143), (1, 0.0001)],
            "ffaa08",
            LAVA,
            48,
            deform=ridge,
        )
        with batch("Vapor"):
            for i in range(7):
                r = 0.291 + 0.071 * i + 0.142 * (i % 2)
                orb(
                    (0.156 * i**1.51 + 0.182 * sin(5 * i), height + 0.271 + i * 0.298, -0.177 * i),
                    (r * 1.35, r, r),
                    "faede5",
                    SMOKE,
                    10,
                    7,
                )
            for i in range(13):
                r = rng.uniform(0.046, 0.098)
                orb(
                    (rng.uniform(-1.213, 1.16), height + rng.uniform(-0.25, 1.042), 0.65),
                    (r, r, r),
                    "ffad00",
                    LAVA,
                    6,
                    4,
                )


def geography():
    with batch("Banks"):
        m.shore()
        # Three separate river channels between the distant volcano and the arena.
        m.island(-12.575, 1.541, -18.302, 6.688, 5.278)
        m.island(-6.707, 1.535, -18.917, 4.279, 4.447)
        m.island(10.885, 0.41, -18.116, 7.5, 5.684)
        m.island(16.757, 1.944, -18.905, 4.788, 4.88)
        m.island(3.739, 0.04, -27.767, 7.13, 6.251)
        for side in [-1, 1]:
            m.island(18.384 * side, 0.094, -5.57, 5.794, 6.853)
            m.island(19.685 * side, 0.135, 6.432, 6.214, 5.43)
            m.island(13.688 * side, 0.391, 16.259, 6.72, 5.2)
        m.island(-0.255, 1.135, 19.721, 6.831, 5.712)
        m.island(0.813, 0.138, 16.739, 3.366, 2.872)
        for i in range(18):
            a = tau * i / 18
            m.island(
                29.1 * sin(a), 0.068 if 7 <= i <= 11 else 0.258, 29.1 * cos(a), 6.66, 5.86, turf="52c149"
            )
    with batch("Summit"):
        volcano(3.959, -27.2, 4.932, 7.136)
    with batch("Falls"):
        m.falls(-6.585, -14.464, 2.781, 1.565, -0.785)
        m.falls(-9.513, -13.545, 1.071, 1.54, -0.782)
        with place(-1.402, 0, 14.146, pi):
            m.falls(0, 0, 1.31, 1.155, -0.801)
    with batch("Fossils"):
        ribs(-5.811, 1.54, -16.413, 1.041, 1.032, 4)
        ribs(9.687, 0.412, -15.313, -0.926, 1.125, 5)
    with batch("Spans"):
        footbridge(10.374, 0.216, -11.488, 2.332, 5.495)
        footbridge(-12.834, 0.018, -2.603, -1.51, 3.955)
        footbridge(12.896, 0.027, 5.483, 1.64, 3.871)
        footbridge(0.88, 0.022, 12.887, 0, 3.514)
        ribs(-0.493, 1.135, 17.6, pi - 0.295, 1.27)
    with batch("Horizon"):
        for i in range(28):
            a = tau * i / 28
            h = rng.uniform(3.086, 6.062)
            if abs(a - pi) < 0.44:
                h = 2.63
            lathe(
                (34 * sin(a), -1, 34 * cos(a)),
                [(0, 7), (0.34 * h, 4.14), (0.77 * h, 2.146), (h, 0.573), (h + 0.114, 0.034)],
                rng.choice(["41aa94", "218fa6", "73bf7a", "1baaae"]),
                MATTE,
                11,
            )
        for x, z, h, r, c in [
            (-20.1, -22.4, 6.03, 2.49, "86df30"),
            (-16.33, -25, 5.091, 2.59, "37b9ee"),
            (19.675, -21.6, 6.19, 2.63, "57d931"),
            (15.92, -25, 5.16, 2.24, "42caff"),
            (-24, 1.66, 5.785, 3.896, "3bd19f"),
            (25, 6.394, 6.6, 4.288, "7cd737"),
            (12.46, 23.41, 5.788, 3.541, "56cdaa"),
            (-12.861, 23.72, 5.43, 3.2, "59c8e8"),
        ]:
            m.hill(x, z, h, r, c, m.STRIPE if x > 0 else m.DOTS, True)
    with batch("Clouds"):
        for x, y, z, r in [
            (-6.42, 5.891, -22.781, 1),
            (-0.784, 5.46, -24.57, 0.746),
            (11.542, 5.861, -23.5, 0.959),
            (-24, 5.3, -5, 1.092),
            (24.31, 5.737, -5.64, 1),
            (6.78, 6.397, 24.63, 1),
            (-6.7, 5.165, 25, 1.179),
        ]:
            with tall(x, z), place(x, y, z, np.arctan2(-x, -z), r):
                for a, b, w in [(-1.028, -0.21, 0.634), (0.91, -0.146, 0.77), (-0.214, 0.121, 1.084)]:
                    orb((a, b, 0), (w, w * 0.746, w * 0.674), "ffffff", m.CLOUD, 11, 7)
                m.eyes(0, 0.075, 0.741, 1.1, True, m.CLOUD)


def fauna():
    with batch("Sauropod"), tall(-11.417, -16.79), place(-11.417, 1.544, -16.79, 1.261, 1.222):
        longneck(JADE)
    with batch("Trike"), tall(-14.457, -6.348), place(-14.87, 0.094, -6.706, 1.12, 1.143):
        triceratops()
    with batch("Stego"), tall(14.851, -6.29), place(14.851, 0.094, -6.29, -1.127, 1.193):
        stego()
    with batch("Lagoon"), tall(0.687, -14.674), place(0.687, -0.568, -15.494, -1.151, 1.327):
        swimmer()
    with batch("Flock"):
        for x, y, z, yaw, size in [
            (-3.049, 4.334, -16.378, 0.762, 1.061),
            (9.454, 4.372, -18.442, -0.921, 0.843),
            (-4.274, 4.733, 18.922, 2.292, 0.924),
        ]:
            with tall(x, z), place(x, y, z, yaw, size):
                glider()
    with batch("Nursery"), tall(-12.302, 15.17), place(-12.302, 0.392, 15.17, 2.324, 0.845):
        longneck("ff945b")
    with batch("Crests"), tall(11.412, 15.8), place(11.412, 0.393, 15.8, -2.273, 1.072):
        stego()


def jungle():
    with batch("Palms"):
        for x, y, z, h, lean in [
            (-16.771, 1.541, -16.682, 4.436, 0.308),
            (15.166, 1.944, -18.823, 3.919, -0.525),
            (7.612, 0.41, -16.743, 3.61, -0.414),
            (-17.207, 0.1, -7.723, 3.841, 0.47),
            (17.638, 0.1, -7.6, 3.965, -0.813),
            (-6.18, 1.135, 19.021, 4.16, -0.465),
            (7.963, 0.39, 17.471, 3.879, 0.244),
            (16.127, 0.135, 6.39, 4.164, -0.657),
            (-16.018, 0.135, 6.065, 3.917, 0.444),
        ]:
            palm(x, y, z, h, lean)
    with batch("Canopy"):
        for i in range(18):
            a = tau * i / 18 + 0.09
            if 7 <= i <= 11:
                continue
            palm(26.051 * sin(a), 0.306, 26.051 * cos(a), rng.uniform(2.19, 3.882), rng.uniform(-0.81, 0.75))
    with batch("Backwoods"):
        for i in range(52):
            a = tau * i / 52
            d = rng.uniform(23.152, 28.75)
            x, z = d * sin(a), d * cos(a)
            r = rng.uniform(1.013, 2.11)
            orb(
                (x, 0.277 if z < -19 and -4.0 < x < 8.72 else 0.74, z),
                (r * 1.158, r, r),
                rng.choice(["40ba3d", "078e4a", "3cc377", "93cd2c"]),
                m.LEAVES,
                10,
                6,
            )
    with batch("Reefs"):
        for x, y, z, r, c in [
            (4.558, 0.416, -17.33, 1.076, "249df1"),
            (5.574, 0.416, -15.169, 0.977, "ff4549"),
            (6.293, 0.416, -18.86, 0.83, "ffc619"),
            (8.038, 0.416, -14.036, 0.576, "ff9422"),
            (-16.613, 0.135, 4.111, 1.474, "ff3a56"),
            (14.595, 0.135, 5.746, 1.218, "299ff2"),
            (4.169, 1.135, 17.792, 1.396, "ffa509"),
            (-4.153, 1.135, 17.383, 1.267, "8549e9"),
        ]:
            with tall(x, z), place(x, y, z, 0, r):
                lathe((0, 0, 0), [(0, 0.34), (0.656, 0.23), (1.378, 0.204), (1.66, 0.411)], IVORY, MATTE, 10)
                m.cap(1.559, c, 0.54)
        for x, y, z, scale in [
            (-13.718, 1.541, -14.2, 0.647),
            (15.48, 1.944, -16.518, 1.104),
            (13.33, 0.095, -3.791, 0.698),
            (-15.648, 0.098, -4.071, 0.759),
            (-9, 0.39, 16.88, 0.967),
            (14.03, 0.391, 14.627, 1.113),
        ]:
            jewel(x, y, z, scale)
    with batch("Cycads"):
        for side in [-1, 1]:
            for x, y, z, r in [
                (13.81, 0.095, -8.92, 1.52),
                (15.652, 0.094, -3.761, 1.22),
                (14.883, 0.135, 4.153, 1.243),
                (15.08, 0.135, 8.319, 1.501),
                (8.767, 0.391, 14.236, 1.233),
                (2.944, 1.135, 16.41, 1.054),
                (17.269, 0.094, -4.592, 1.674),
            ]:
                fan((x * side, y, z), r, r * 0.682, 8)
    with batch("Grove"):
        for x, y, z in [
            (-15.057, 1.54, -15.718),
            (-9.877, 1.54, -14.956),
            (-4.508, 1.54, -16.886),
            (13.201, 0.41, -14.382),
            (5.842, 0.41, -15.935),
            (-3, 1.135, 16.443),
            (14.685, 0.094, -3.946),
            (-13.356, 0.095, -7.052),
            (17, 0.094, -5.789),
        ]:
            fan((x, y, z), 1.111, 0.777, 9)
            for i in range(3):
                orb(
                    (x + 0.303 * i - 0.361, y + 0.568 + 0.213 * sin(i * 3 - 2), z + 0.251),
                    (0.173, 0.344, 0.188),
                    "fd3145",
                    MATTE,
                    8,
                    6,
                    rot(Z, 0.54 - i * 0.5),
                )
    with batch("Lilies"):
        for x, z in [
            (-13.23, 0.782),
            (12.77, -0.897),
            (-9.052, -12.082),
            (6.045, -12.49),
            (-9.33, 12.007),
            (7.051, 12.433),
            (-2.879, -14.43),
            (-13.002, 4.97),
            (12.91, 3.101),
        ]:
            for i in range(3):
                dx, dz = x + cos(i * 2) * 0.521, z + sin(i * 2) * 0.423
                r = rng.uniform(0.19, 0.443)
                orb((dx, -0.84, dz), (r, 0.047, r), "72cb3d", MATTE, 10, 4)
                if i == 0:
                    for t in np.linspace(0, tau, 6, endpoint=False):
                        orb(
                            (dx + 0.106 * sin(t), -0.732, dz + 0.106 * cos(t)),
                            (0.077, 0.131, 0.077),
                            "ff79a4",
                            MATTE,
                            6,
                            3,
                        )


def rubble():
    # Basalt pebbles soften the bases of the cascades and the banks.
    with batch("Grove"):
        for x, z, scale in [
            (-10.56, -13.338, 0.707),
            (-8.295, -13.93, 0.465),
            (-4.472, -14.621, 0.745),
            (4.298, -14.908, 0.616),
            (7.702, -12.781, 0.515),
            (13.193, -3.872, 0.737),
            (-12.927, -5.023, 0.649),
            (-13.879, 5.603, 0.533),
            (13.53, 7.599, 0.742),
            (-2.835, 14.232, 0.77),
            (3.585, 14.595, 0.693),
        ]:
            for i in range(3):
                r = scale * (1 - 0.24 * i)
                orb(
                    (x + 0.812 * i * r, -0.718, z + 0.206 * i),
                    (r, r * 0.896, r * 0.797),
                    ["857565", "b29975", "d0b88a"][i],
                    MATTE,
                    7,
                    5,
                    rot(Y, 1.37 * i),
                )
    with batch("Cycads"):
        for i in range(12):
            x = -2.44 + i * 0.53
            h = 0.539 + 0.253 * sin(7 * i)
            orb(
                (x, -0.03, -19.725 + 0.221 * sin(i)),
                (0.807, h + 0.453, 1.093),
                ["329a35", "1b9441", "70cf28"][i % 3],
                m.LEAVES,
                9,
                6,
            )
    with batch("Ferns"):
        # Soft tufts on the meadow ledges, outside the fighting surface.
        for i in range(148):
            a = rng.random() * tau
            x, y, z, rx, rz = rng.choice(
                [
                    (-12.575, 1.541, -18.302, 6.688, 5.278),
                    (10.885, 0.41, -18.116, 7.5, 5.684),
                    (-18.384, 0.094, -5.57, 5.794, 6.853),
                    (18.384, 0.094, -5.57, 5.794, 6.853),
                    (0, 1.135, 19.72, 6.831, 5.712),
                ]
            )
            x += rx * sin(a) * rng.uniform(0.62, 0.94)
            z += rz * cos(a) * rng.uniform(0.62, 0.94)
            for j in range(3):
                s = j - 1
                h = rng.uniform(0.117, 0.312)
                spike(
                    (x + 0.057 * s, y, z),
                    (x + 0.206 * s, y + h, z + 0.051),
                    0.057,
                    ["72c71c", "cdee36", "a2eb1f"][j],
                    n=4,
                )
        for side in [-1, 1]:
            for x, y, z, r in [
                (17.387, 0.088, -3.021, 1.072),
                (16.483, 0.095, -0.978, 1.28),
                (15, 0.098, -2.41, 0.614),
                (13.371, 0.095, -5.094, 0.53),
                (14.176, 0.12, 4.437, 0.936),
                (16.751, 0.15, 5.403, 1.412),
                (14.113, 0.391, 13.117, 0.842),
                (8.533, 0, -9.508, 0.598),
                (9.784, 0, 6.295, 0.51),
                (11.18, 0, 1.966, 0.653),
            ]:
                fan((x * side, y, z), r, 0.698 * r, 7)
        for x, y, z, r in [
            (-14.553, 1.541, -14.967, 1.185),
            (-12.727, 1.541, -14.638, 0.578),
            (-8.641, 1.541, -15.251, 0.697),
            (13.453, 1.944, -16.872, 0.813),
            (17.113, 1.944, -16.771, 1.278),
            (11.567, 0.41, -14.518, 0.942),
            (7.113, 0.41, -14.493, 0.789),
        ]:
            fan((x, y, z), r, 0.677 * r, 8)


def rim():
    with batch("Nest"):
        for x, z, r, c in [
            (-10.18, 8.43, 0.574, "ef303b"),
            (-9.476, 7.494, 0.507, "ffae16"),
            (-10.973, 7.298, 0.418, "27ca54"),
            (10.916, 7.111, 0.481, "1dc54a"),
            (9.448, 6.848, 0.417, "17bde1"),
        ]:
            shell(x, 0, z, r, c)
    with batch("Fence"):
        for s in [-1, 1]:
            m.fence(s * 5.863, -9.033, 6)
            m.fence(s * 5.748, 9.111, 6)
            m.fence(s * 9.222, 3.574, 4, pi / 2)
            m.fence(s * 9.157, -4.828, 5, pi / 2)
        for x, z in [(-2.395, -9.5), (2.395, -9.5), (-3.006, 9.477), (3.006, 9.477)]:
            m.drum((x, 0, z), 0.127, 0.687, "83482a", MATTE, 8)
            m.drum((x, 0.462, z), 0.184, 0.141, "f4b243", MATTE, 8)
            orb((x, 0.755, z), (0.217, 0.245, 0.217), "ffdb64", AMBER, 8, 5)
            m.drum((x, 0.911, z), 0.203, 0.104, "964623", MATTE, 8)
    with batch("Tokens"):
        for x, z, h in [
            (-10.597, 3.577, 1.41),
            (10.335, 2.87, 1.135),
            (-9.258, -8.91, 1.133),
            (6.688, -10.126, 1.036),
        ]:
            m.pipe(x, 0, z, 0.572, h)
        m.block(-10.115, 0, -2.084, True, 1.213, 0.367)
        m.block(10.295, 0, -3.351, True, 1.205, -0.346)
        m.block(10.787, 0, -4.512, False, 1.069, -0.316)
        m.mushroom(-10.038, 0, 1.891, 0.696, m.RED, 0.503)
        m.mushroom(9.953, 0, -1.957, 0.656, m.RED, -0.473)
        m.trail(-4.125, 0.336, -12.863, 4, 0.858, -0.294, 0.409, 0.277)
        m.trail(3.27, 0.487, -12.91, 4, 0.857, 0.014, 0.419, 0.298)
        for s in [-1, 1]:
            m.trail(12.21 * s, 0.76, -1.527 if s < 0 else 2.634, 3, 0.414 * s, 0.796, 0.294, 0.303)
    with batch("Nests"):
        for side in [-1, 1]:
            for i, c in enumerate([CORAL, MINT, MANGO]):
                shell(side * (9.817 + 0.656 * i), 0.39, 14.572 + sin(i * 2) * 0.61, 0.453, c)
        shell(3.734, 1.135, 16.046, 0.694, "fb294f")
        m.trail(3.235, 0.872, 11.889, 4, 0.861, 0.119, 0.45, 0.334)
    with batch("Ferns"):
        for s in [-1, 1]:
            for x, z, r in [
                (10.781, 9.718, 0.737),
                (9.087, 9.858, 0.865),
                (10.834, 5.01, 0.791),
                (11.08, -1.377, 0.597),
                (10.261, -7.27, 0.893),
                (7.719, -10.206, 0.917),
                (2.953, -10.244, 0.637),
                (6.661, 10.172, 0.599),
            ]:
                fan((x * s, 0, z), r, 0.678 * r, 8)
    with batch("Petals"):
        for s in [-1, 1]:
            for x, z, r in [
                (8.723, 9.372, 1.114),
                (10.122, 5.618, 0.776),
                (9.793, -5.891, 0.995),
                (5.516, -9.824, 0.971),
                (2.942, -9.469, 0.765),
                (5.141, 9.781, 1.085),
            ]:
                flowers(s * x, 0, z, r)
    with batch("Petals"):
        for x, y, z in [
            (-13.356, 1.541, -13.841),
            (-9.332, 1.541, -15.051),
            (-4.878, 1.535, -15.888),
            (13.983, 1.944, -16.811),
            (14.834, 0.094, -3.437),
            (-15.397, 0.094, -2.46),
            (8.186, 0.415, -13.661),
        ]:
            flowers(x, y, z, 1.129)
    with batch("Gems"):
        jewel(-10.143, 0, -6.714, 0.592)
        jewel(10.367, 0, -6.578, 0.718)
        jewel(-4.081, 0, 10.174, 0.607)
        jewel(4.463, 0, 10.133, 0.553)


def main():
    geography()
    fauna()
    jungle()
    rim()
    rubble()
    world = {name: g.assemble(parts) for name, parts in g.groups.items() if parts}
    g.MEDIUM, g.HIGH = MEDIUM, HIGH
    print({key: len(mesh[5]) for key, mesh in world.items()})
    for tier, hidden in [("Low", MEDIUM | HIGH), ("Medium", HIGH), ("High", set())]:
        print(tier, sum(len(mesh[5]) for k, mesh in world.items() if k not in hidden) + 4416)
    if "--count" in sys.argv:
        return
    with TemporaryDirectory() as tmp:
        g.OUT = Path(tmp)
        airborne = {name: world.pop(name) for name in ["Clouds", "Flock", "Vapor", "Lagoon"]}
        m.bake(world)
        for name, mesh in airborne.items():
            mesh.extend((np.ones_like(mesh[4]), np.ones_like(mesh[4])))
            world[name] = mesh
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
