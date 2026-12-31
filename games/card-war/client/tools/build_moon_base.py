"""Build Moon Base's orbitable set and the three-tier ground light map.

Run with numpy, embreex and Pillow. --count checks the mesh budgets, --draft
uses fewer rays. Units, vertex lighting and GLB format follow the Candy World
builder. +Z faces the player. Material ids are shared with scenery.gdshader.
"""

import random
import sys
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g
import numpy as np
from build_gpt_candy_world import V, X, Y, Z, ball, lathe, rot, stick, tube
from build_mario_world import batch, box, place, tall
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "moon_base"
rng = random.Random(1969)
(
    MATTE,
    ENAMEL,
    STEEL,
    LIGHT,
    PORT,
    SOLAR,
    CHECK,
    STONE,
    GEM,
    HAZARD,
    HOVER,
    THRUST,
    STAR,
    DOME,
    BEACON,
    FLAGS,
    DUST,
    HULL,
) = range(18)
SNOW, PEARL, RED, GOLD = "fff9eb", "d9e5fa", "fa3440", "ffae19"
LAMP, ICE, NIGHT, SILVER = "fff098", "65fcff", "374065", "94a6cb"
RIM, ROCK, LAVA = "e4dff0", "b4b0ce", "eb8842"


def ring(c, r, w, color=SILVER, kind=STEEL, n=20, axis=Y):
    path = [V(c) + r * (X * cos(a) + (Z if axis is Y else Y) * sin(a)) for a in np.linspace(0, tau, n + 1)]
    tube(path, w, color, kind, 6, axis=axis)


def disc(c, r, h, color, kind=STEEL, n=16):
    # Closed top, a chamfer and a skirt. The underside is buried.
    b = min(0.055, h * 0.42)
    lathe(c, [(0, r), (h - b, r), (h, r - b), (h, 0)], color, kind, n)


def port(x, y, z, radius, lit=True):
    with place(x, y, z, scale=radius):
        lathe(
            [0, 0, 0],
            [(-0.24, 1), (0.04, 1), (0.23, 0.88), (0.23, 0.66), (0.14, 0.66)],
            NIGHT,
            STEEL,
            14,
            rotation=rot(X, pi / 2),
        )
        ring([0, 0, 0.22], 0.855, 0.105, GOLD if lit else PEARL, ENAMEL, 14, Z)
        ball([0, 0, 0.14], [0.72, 0.72, 0.32], LAMP if lit else "0c8adc", LIGHT if lit else PORT, 14, 7)


def aerial(x, y, z, h):
    stick([x, y, z], [x, y + h, z], 0.052, NIGHT, STEEL)
    disc([x, y, z], 0.14, 0.2, SILVER)
    ball([x, y + h, z], 0.125, RED, BEACON)


def dish(x, y, z, r, yaw):
    with place(x, y, z, yaw, r):
        disc([0, 0, 0], 0.5, 0.14, NIGHT)
        stick([0, 0, 0], [0, 0.63, 0], 0.18, SILVER, STEEL)
        ball([0, 0.56, 0], 0.29, RED)
        turn = rot(X, 0.92)
        lathe(
            [0, 0.78, 0],
            [
                (-0.16, 0.02),
                (-0.14, 0.36),
                (0.12, 0.85),
                (0.28, 1),
                (0.36, 0.99),
                (0.3, 0.87),
                (0.08, 0.49),
                (0.01, 0),
            ],
            PEARL,
            STEEL,
            18,
            rotation=turn,
        )
        p = V([0, 0.78, 0]) + turn @ (Y * 0.95)
        for a in [0, 2.094, 4.189]:
            stick(V([0, 0.78, 0]) + turn @ V([0.8 * cos(a), 0.27, 0.8 * sin(a)]), p, 0.032, NIGHT)
        ball(p, 0.115, RED, BEACON)


def station():
    with batch("Observatory"), tall(-14, -11), place(-14, 0, -11, 0.82):
        # Stacked porcelain habitat with a segmented aluminium observatory.
        disc([0, 0, 0], 2.88, 0.34, NIGHT, n=32)
        disc([0, 0.31, 0], 2.76, 0.4, RED, ENAMEL, 32)
        lathe([0, 0, 0], [(0.63, 2.7), (0.81, 2.7), (2.08, 2.59), (2.34, 2.48), (2.5, 2.29)], SNOW, HULL, 32)
        lathe([0, 0, 0], [(2.34, 2.53), (2.51, 2.49), (2.83, 2.06), (2.95, 1.6), (2.95, 0)], RED, ENAMEL, 32)
        disc([0, 2.91, 0], 1.62, 0.26, SILVER, n=24)
        disc([0, 3.14, 0], 1.51, 1.33, SNOW, HULL, 24)
        disc([0, 4.4, 0], 1.61, 0.25, NIGHT, n=24)
        disc([0, 4.64, 0], 1.63, 0.23, RED, ENAMEL, 24)
        lathe(
            [0, 4.87, 0],
            [(1.51 * sin(a), 1.55 * cos(a)) for a in np.linspace(0, pi / 2, 11)],
            PEARL,
            HULL,
            32,
        )
        for j in range(10):
            with place(0, 0, 0, j * tau / 10):
                port(0, 3.82, 1.5, 0.34)
                if j != 0:
                    port(0, 1.59, 2.64, 0.46)
        with place(0, 0, 0, 0.17):
            tube(
                [[0, 4.9 + 1.53 * sin(a), 1.56 * cos(a)] for a in np.linspace(0, pi, 17)],
                0.34,
                NIGHT,
                STEEL,
                10,
                axis=X,
            )
            port(0, 5.64, 1.66, 0.37)
        aerial(-1.12, 5.55, 0, 1.3)
        # Airlock with a raised arch, split door and stair treads.
        for r, z, col in [(0.82, 2.55, RED), (0.675, 2.78, GOLD), (0.58, 2.87, NIGHT)]:
            box([0, 0.69, z], [2 * r, 1.33, 0.29], col, ENAMEL, 0.075)
            ball([0, 1.32, z], [r, r, 0.16], col, ENAMEL, 16, 8)
        box([0, 0.87, 3.04], [0.97, 1.22, 0.08], PEARL, STEEL)
        port(0, 1.29, 3.11, 0.325, False)
        for i in range(4):
            box([0, 0.095 + i * 0.119, 3.83 - 0.22 * i], [1.41, 0.18, 0.32], SILVER, STEEL, 0.042)
        for sign in [-1, 1]:
            with place(sign * 2.64, 0, 0):
                disc([0, 0, 0], 1.19, 0.35, NIGHT)
                disc([0, 0.35, 0], 1.12, 1.52, PEARL, HULL)
                lathe(
                    [0, 1.87, 0],
                    [(0, 1.16), (0.14, 1.17), (0.41, 0.98), (0.66, 0.61), (0.72, 0)],
                    RED,
                    ENAMEL,
                    18,
                )
                port(0, 1.15, 1.11, 0.39)
                dish(0, 2.49, 0, 0.79, sign * 0.86)


def launch(x, z, yaw, scale=1):
    with batch("Launch"), tall(x, z), place(x, 0, z, yaw, scale):
        disc([0, 0, 0], 1.93, 0.18, NIGHT, n=32)
        disc([0, 0.17, 0], 1.79, 0.065, GOLD, HAZARD, 32)
        disc([0, 0.22, 0], 1.42, 0.071, SILVER, n=32)
        disc([0, 0.28, 0], 0.67, 0.46, NIGHT)
        disc([0, 0.37, 0], 0.68, 0.16, GOLD)
        lathe(
            [0, 0, 0],
            [(0.7, 0.55), (0.8, 0.66), (1.35, 0.81), (2.55, 0.94), (3.09, 0.9), (3.54, 0.82), (3.8, 0.73)],
            SNOW,
            HULL,
            28,
        )
        lathe(
            [0, 3.75, 0],
            [(0, 0.755), (0.1, 0.76), (0.34, 0.654), (0.7, 0.434), (1.01, 0.163), (1.1, 0)],
            RED,
            ENAMEL,
            28,
        )
        ring([0, 3.77, 0], 0.747, 0.041, GOLD)
        ring([0, 1.04, 0], 0.745, 0.082, RED, ENAMEL)
        for a in [0, pi]:
            with place(0, 0, 0, a):
                port(0, 2.76, 0.933, 0.465, False)
                for y in [1.39, 1.72]:
                    for sign in [-1, 1]:
                        with place(0, y, 0.836):
                            stick([sign * 0.213, 0, 0], [0, 0.19, 0.024], 0.073, RED, ENAMEL)
        for i in range(4):
            with place(0, 0, 0, pi * 0.25 + i * pi * 0.5):
                profile = [
                    (0, 0.17, 1.24),
                    (0.11, 0.24, 1.25),
                    (0.81, 0.37, 1.08),
                    (1.32, 0.29, 0.93),
                    (1.68, 0.145, 0.815),
                    (1.79, 0, 0.75),
                ]
                points = [
                    [[r * 0.48 * sin(a), y + 0.3, c + r * cos(a)] for a in np.linspace(0, tau, 13)]
                    for y, r, c in profile
                ]
                g.grid(V(points), RED, ENAMEL, loop=True)
        with batch("Launch_High"):
            for a in np.arange(8) * pi / 4:
                ball([1.84 * cos(a), 0.215, 1.84 * sin(a)], [0.093, 0.076, 0.093], LAMP, LIGHT, 8, 4)
            for a in np.arange(14) * tau / 14:
                ball([0.787 * cos(a), 3.88, 0.787 * sin(a)], 0.035, PEARL, STEEL, 6, 4)


def rover(x, z, yaw):
    with batch("Rover_Medium"), place(x, 0, z, yaw):
        box([0, 0.56, 0], [1.48, 0.49, 2.17], NIGHT, STEEL, 0.11)
        box([0, 0.84, 0.12], [1.51, 0.41, 2.03], SNOW, ENAMEL, 0.1)
        box([0, 0.99, 0.12], [1.53, 0.127, 1.97], GOLD, ENAMEL, 0.052)
        box([0, 1.39, -0.17], [1.25, 0.79, 1.17], PEARL, ENAMEL, 0.14)
        box([0, 1.43, 0.385], [1.05, 0.49, 0.13], "177ccb", PORT, 0.053)
        for side in [-1, 1]:
            box([side * 0.61, 1.43, -0.19], [0.09, 0.49, 0.84], "177ccb", PORT, 0.042)
            ball([side * 0.49, 0.83, 1.156], 0.163, LAMP, LIGHT)
            for w in [-0.76, 0.74]:
                with place(side * 0.9, 0.45, w, side * pi / 2):
                    lathe(
                        [0, 0, 0],
                        [(-0.26, 0.02), (-0.25, 0.36), (-0.18, 0.46), (0.18, 0.46), (0.24, 0.36), (0.24, 0)],
                        "2b2945",
                        MATTE,
                        16,
                        rotation=rot(X, pi / 2),
                    )
                    for sz, col, depth in [(0.302, SILVER, 0.25), (0.175, NIGHT, 0.29), (0.112, GOLD, 0.33)]:
                        ball([0, 0, depth], [sz, sz, 0.069], col, STEEL, 10, 6)
                    with batch("Treads_High"):
                        for a in np.arange(12) * pi / 6:
                            stick(
                                [0.45 * cos(a), 0.45 * sin(a), -0.15],
                                [0.45 * cos(a), 0.45 * sin(a), 0.15],
                                0.026,
                                NIGHT,
                                MATTE,
                                5,
                            )
        aerial(-0.52, 1.71, -0.42, 0.83)
        dish(0.2, 1.72, 0, 0.43, 0.5)


def greenhouse():
    with batch("Garden_Medium"), tall(-8, -13), place(-8.16, 0, -13.6, 0.25):
        disc([0, 0, 0], 2.31, 0.28, NIGHT, n=24)
        disc([0, 0.26, 0], 2.24, 0.17, GOLD, n=24)
        disc([0, 0.4, 0], 2.18, 0.4, "33bf96", n=24)
        lathe(
            [0, 0.8, 0],
            [(2.17 * sin(a), 2.17 * cos(a)) for a in np.linspace(0, pi / 2, 12)],
            "23d9c5",
            DOME,
            32,
        )
        for a in np.arange(6) * pi / 6:
            with place(0, 0, 0, a):
                tube(
                    [[2.19 * cos(t), 0.8 + 2.19 * sin(t), 0] for t in np.linspace(0, pi, 17)],
                    0.055,
                    PEARL,
                    STEEL,
                    5,
                )
        for a in [0, 0.49, 0.96]:
            ring([0, 0.8 + 2.19 * sin(a), 0], 2.19 * cos(a), 0.052, PEARL, STEEL, 24)
        disc([0, 2.91, 0], 0.285, 0.17, PEARL)
        for x in [-2, 0, 2]:
            with place(x, 0, 3):
                for i in [-0.7, 0.7]:
                    stick([i, 0, 0], [i, 0.74, 0], 0.061, NIGHT)
                # Tilt panel and its metallic frame together.
                parts = g.groups[g.group]
                start = len(parts)
                box([0, 0, 0], [1.92, 1.24, 0.114], PEARL, STEEL, 0.025)
                box([0, 0, 0.067], [1.78, 1.1, 0.034], "2265b6", SOLAR)
                tilt = rot(X, -0.72)
                for p, n, *_ in parts[start:]:
                    p[:] = p @ tilt.T + 0.76 * Y
                    n[:] = n @ tilt.T


def crystal(x, y, z, r):
    # Flat faces with alternating cyan tips, cut like rock candy.
    with place(x, y, z, rng.random() * tau, r):
        for i in range(6):
            t = tau * i / 6
            axis = V([cos(t), 0, sin(t)])
            h = 1.66 if i == 0 else rng.uniform(0.6, 1.25)
            b = 0.32 if i == 0 else 0.2
            tilt = rot(np.cross(Y, axis), 0.08 if i == 0 else rng.uniform(0.44, 0.91))
            for j in range(5):
                edge = V([b * (cos(a) * X + sin(a) * Z) for a in [j * tau / 5, (j + 1) * tau / 5]])
                p = V(
                    [edge * 0.48, edge + 0.27 * h * Y, edge + 0.73 * h * Y, edge * 0 + h * Y]
                ) @ tilt.T + axis * (0 if i == 0 else 0.32)
                g.grid(
                    p,
                    ["238eff", "2abfff", "5eeaff", "7df4ff", "3983ff"][j],
                    GEM,
                    uv=np.stack((np.zeros((4, 2)), p[:, :, 1] / h), -1),
                    reverse=True,
                )


def crater(x, z, r, y=0):
    with place(x, y, z, rng.random() * tau, r):
        profile = [
            (-0.026, 1.08),
            (0.042, 0.953),
            (0.206, 0.746),
            (0.252, 0.69),
            (0.245, 0.612),
            (0.068, 0.535),
            (0.035, 0.406),
            (0.035, 0.16),
            (0.035, 0),
        ]
        a = np.linspace(0, tau, 23)
        rough = 1 + 0.056 * np.cos(5 * a) + 0.047 * np.sin(3 * a) + 0.025 * np.cos(9 * a)
        points = V(
            [
                np.stack(
                    (np.sin(a) * w * rough, h * (1 + 0.11 * w * np.sin(a * 7)), np.cos(a) * w * rough), -1
                )
                for h, w in profile
            ]
        )
        g.grid(points, ROCK, STONE, loop=True)
        g.groups[g.group][-1][1][-2 * len(a) :] = Y


def mesa(x, z, y, r, h):
    with place(x, y, z, 0.14):
        # Soft square cross sections, with a scalloped icing-like lip.
        a = np.linspace(0, tau, 41)
        v = np.stack((np.sin(a), 0 * a, np.cos(a)), -1)
        v /= (np.sum(v**6, axis=-1, keepdims=True)) ** (1 / 6)
        v *= r * (1 + 0.04 * np.sin(3 * a) + 0.018 * np.cos(7 * a))[:, None]

        def course(profile, color, kind):
            p = V([v * rad + Y * (level + 0.052 * np.sin(9 * a)[:, None]) for level, rad in profile])
            g.grid(p, color, kind, loop=True)

        course([(-0.2, 0.97), (0.07, 1), (h - 0.47, 0.992), (h - 0.28, 0.96)], LAVA, CHECK)
        course([(h - 0.59, 0.999), (h - 0.52, 1.013), (h - 0.32, 1.01), (h - 0.29, 0.993)], "ffc16b", MATTE)
        course(
            [
                (h - 0.32, 0.991),
                (h - 0.28, 1.035),
                (h - 0.1, 1.046),
                (h, 1.012),
                (h + 0.03, 0.94),
                (h + 0.04, 0.74),
                (h + 0.04, 0.31),
                (h + 0.04, 0.001),
            ],
            RIM,
            STONE,
        )


def lift(x, y, z, r):
    with place(x, y, z, scale=r):
        lathe([0, 0, 0], [(-0.5, 0.28), (-0.39, 0.55), (-0.16, 0.76), (0, 0.94), (0.04, 0)], NIGHT, HOVER, 16)
        lathe([0, 0, 0], [(-0.4, 0.53), (-0.32, 0.66), (-0.27, 0.691)], LAMP, THRUST, 16)
        lathe(
            [0, 0, 0],
            [(-0.1, 0.95), (-0.025, 1.01), (0.177, 1.02), (0.246, 0.925), (0.257, 0)],
            "afaaca",
            HOVER,
            12,
        )
        lathe([0, 0, 0], [(-0.9, 0), (-0.75, 0.19), (-0.493, 0.33)], ICE, THRUST, 12)
        with batch("Lights_High"):
            for h in [-0.91, -1.11]:
                ring([0, h, 0], 0.26 + (h + 0.91) * 0.52, 0.026, ICE, THRUST, 12)


def canyon():
    with batch("Terraces"), tall(15, -10):
        mesa(15.7, -10, 0, 4.45, 1.84)
        mesa(16.55, -10.95, 1.85, 3.24, 1.66)
        mesa(15.42, -12.27, 3.52, 1.86, 1.41)
        crystal(12.33, 1.92, -6.68, 1.01)
        crystal(15.04, 4.98, -12, 1.04)
        crater(16.3, -8.39, 1.03, 3.52)
    with batch("Lifts"), tall(9, -11):
        for i in range(4):
            lift(10.72 - i * 1.44, 1.06 + i * 0.545, -5.44 - i * 2.4, 1.11)
        for i in range(3):
            x, y, z = 8.18 + i * 1.32, 3.64 + 0.72 * sin(i * 1.57), -14.7 - i * 0.36
            with place(x, y, z, -0.27):
                g.star([0, 0, 0], 0.475, "ffcb18", STAR)
    with batch("Crossing"):
        crater(1.84, -14.9, 4.27)
        crystal(3.76, 0.65, -13, 1.12)
        with place(1.24, 0, -14.68, -0.82):
            t = np.linspace(-1, 1, 25)
            deck = np.stack((t * 0, 0.23 + 1.47 * (1 - t * t), t * 4.5), -1)
            g.grid(np.stack((deck - 1.23 * X, deck + 1.23 * X), 1), PEARL, STEEL, reverse=True)
            for p in deck[::2]:
                stick(p - X * 1.21, p + X * 1.21, 0.028, SILVER, STEEL, 6)
            for side in [-1, 1]:
                tube(deck + side * 1.24 * X, 0.174, SILVER, STEEL, axis=X)
                tube(deck + side * 1.24 * X + 0.164 * Y, 0.043, PEARL, STEEL, axis=X)
                for z in (-4.52, 4.52):
                    disc([side * 1.27, 0, z], 0.225, 0.42, GOLD)
                    ball([side * 1.27, 0.47, z], 0.17, LAMP, LIGHT)


def fence():
    with batch("GuardRails"):
        for side in [-1, 1]:
            for end in [-1, 1]:
                with place(8.89 * side, 0, 8.64 * end):
                    disc([0, 0, 0], 0.465, 0.145, NIGHT)
                    disc([0, 0.14, 0], 0.406, 0.136, GOLD)
                    ball([0, 0.287, 0], [0.28, 0.322, 0.28], RED if end < 0 else ICE, BEACON, 12, 6)
                for x, z, a in [(side * 9.065, end * 5.64, pi / 2), (side * 5.47, end * 8.855, 0)]:
                    with place(x, 0, z, a):
                        for i in [-1.74, 0, 1.74]:
                            disc([i, 0, 0], 0.156, 0.137, GOLD, n=10)
                            stick([i, 0, 0], [i, 0.524, 0], 0.079, NIGHT, STEEL, 6)
                        tube(
                            [
                                [-1.74, 0.15, 0],
                                [-1.74, 0.455, 0],
                                [-1.684, 0.578, 0],
                                [-1.58, 0.615, 0],
                                [1.58, 0.615, 0],
                                [1.684, 0.578, 0],
                                [1.74, 0.455, 0],
                                [1.74, 0.15, 0],
                            ],
                            0.089,
                            PEARL,
                            STEEL,
                        )
                        for i in [-1.625, 1.625]:
                            ball([i, 0.568, 0], 0.129, GOLD, ENAMEL, 8, 4)
                x, z = side * 2.64, end * 8.926
                disc([x, 0, z], 0.321, 0.138, NIGHT)
                ball([x, 0.176, z], 0.225, LAMP, LIGHT, 12, 6)


def terrain():
    # A rolling lunar horizon, continuous through the full camera orbit.
    with batch("Horizon"):
        a = np.linspace(0, tau, 181)
        wave = 0.46 * np.sin(8 * a) + 0.24 * np.sin(15 * a) + 0.17 * np.cos(33 * a) + 0.095 * np.sin(48 * a)
        p = []
        for r, y, f in [
            (18.9, -0.14, 0),
            (20.8, -0.01, 0.1),
            (22, 0.29, 0.37),
            (23, 0.49, 0.63),
            (24, 0.26, 1),
            (25, -0.27, 0.68),
            (27, -1.17, 0.43),
            (31, -4.1, 0),
        ]:
            d = r + f * np.sin(a * 11)
            p.append(np.stack((np.sin(a) * d, y + f * wave, np.cos(a) * d), -1))
        g.grid(V(p), ROCK, DUST, loop=True, reverse=True)
    with batch("Craters"):
        for x, z, r in [
            (-4.48, -11.8, 1.47),
            (-5.6, -17.8, 2.68),
            (7.58, -17.83, 1.74),
            (11.95, 2.24, 1.82),
            (-12.18, 6.72, 1.31),
            (1.18, 14.59, 2.78),
            (-14.96, 9.58, 2.86),
            (-16.58, -2.99, 1.95),
            (8.48, 12.17, 1.58),
        ]:
            crater(x, z, r)
    with batch("Quartz"):
        for x, z, r in [
            (13.01, -0.32, 1.49),
            (-5.84, -17.88, 1.29),
            (-10.18, 4.7, 0.65),
            (10.84, 8.14, 0.67),
            (-15, 9.47, 1.57),
            (1.66, 14.81, 1.31),
            (8.03, 11.8, 0.96),
            (-17, -3.2, 0.77),
        ]:
            crystal(x, 0.02, z, r)
    with batch("Stones_High"):
        for _ in range(540):
            t = rng.uniform(0, tau)
            d = rng.uniform(9.56, 21)
            x, z = d * sin(t), d * cos(t)
            if (abs(x) < 9.4 and abs(z) < 9.28) or abs(x) < 1.6 or abs(z) < 1.18:
                continue
            r = 0.046 + rng.random() ** 3 * 0.256
            ball(
                [x, 0.012, z],
                [r, r * rng.uniform(0.39, 0.95), r * 0.87],
                rng.choice([ROCK, PEARL, RIM, "8f90b8"]),
                STONE,
                6,
                4,
                rot(Z, rng.uniform(-0.43, 0.43)),
            )


def robot(x, z, yaw):
    with batch("Crew_Medium"), place(x, 0, z, yaw):
        for s in [-1, 1]:
            ball([s * 0.2, 0.118, 0], [0.19, 0.143, 0.29], NIGHT)
            stick([s * 0.17, 0.13, 0], [s * 0.17, 0.42, 0], 0.108, SILVER, STEEL)
            hand = [s * 0.624, 0.57 + s * 0.235, 0]
            stick([s * 0.28, 0.59, 0], hand, 0.094, NIGHT, STEEL)
            ball(hand, 0.15, GOLD)
            ball([s * 0.533, 1.14, 0], [0.118, 0.241, 0.22], RED)
        ball([0, 0.58, 0], [0.399, 0.385, 0.326], SNOW)
        ball([0, 1.175, 0], [0.568, 0.514, 0.493], SNOW, ENAMEL, 18, 12)
        ball([0, 1.181, 0.23], [0.503, 0.384, 0.33], "102451", ENAMEL, 18, 10)
        for s in [-1, 1]:
            ball([s * 0.141, 1.184, 0.538], [0.055, 0.108, 0.037], ICE, LIGHT)
        aerial(0.15, 1.55, 0, 0.435)
        disc([0, 0.779, 0], 0.326, 0.111, RED)
        ball([0, 0.575, 0.312], 0.103, ICE, LIGHT)


def far_side():
    # The other side of the landing field comes into view during a drag.
    with batch("Relay"), tall(-7, 14), place(-7, 0, 14, 2.57):
        disc([0, 0, 0], 2.71, 0.24, NIGHT, n=24)
        disc([0, 0.24, 0], 2.46, 0.18, GOLD, HAZARD, 24)
        lathe(
            [0, 0.419, 0], [(0, 2.22), (0.218, 2.16), (0.85, 1.55), (0.94, 1.37), (0.94, 0)], PEARL, HULL, 24
        )
        disc([0, 1.35, 0], 1.44, 0.241, RED, n=24)
        dish(0, 1.54, 0, 2.95, -0.69)
        for i in range(10):
            with place(0, 0, 0, i * tau / 10):
                ball([0, 0.921, 1.946], [0.154, 0.114, 0.137], ICE, LIGHT)
    with batch("Hangar"), tall(14, 10), place(14.36, 0, 10.84, -2.36):
        box([0, 0.25, 0], [5.53, 0.5, 4.07], NIGHT, STEEL, 0.15)
        box([0, 1.29, 0], [5.2, 2.22, 3.76], SNOW, ENAMEL, 0.219)
        box([0, 2.485, 0], [5.44, 0.446, 4], RED, ENAMEL, 0.174)
        box([0, 2.778, 0], [4.81, 0.22, 3.61], PEARL, STEEL, 0.106)
        box([0, 1.04, 1.89], [3.33, 2.09, 0.2], NIGHT, STEEL, 0.1)
        for i in range(6):
            box([0, 0.19 + i * 0.294, 2.014], [3.03, 0.29, 0.109], SILVER, STEEL, 0.04)
        for s in [-1, 1]:
            port(s * 2.11, 1.36, 1.934, 0.323)
            for j in [-1, 0, 1]:
                with place(s * 2.6, 1.36, j * 1.08, s * pi / 2):
                    port(0, 0, 0, 0.315)
        dish(1.13, 2.88, 0.28, 0.854, 0.35)
        aerial(-1.88, 2.86, 0, 1.14)
    with batch("Fuel_Medium"), tall(7, 16), place(6.1, 0, 16, -2.5):
        for i in range(3):
            with place(1.74 * i, 0, 0):
                h = 2.32 - 0.36 * i
                disc([0, 0, 0], 0.884, 0.271, NIGHT)
                disc([0, 0.27, 0], 0.797, h, PEARL, HULL)
                disc([0, h - 0.29, 0], 0.82, 0.269, GOLD, ENAMEL)
                ball([0, h + 0.21, 0], [0.792, 0.5, 0.792], RED)
                port(0, 1, 0.81, 0.228, False)
    with batch("Survey_Medium"), tall(11, 6), place(10.45, 0, 6.17, 2.94):
        disc([0, 0, 0], 0.43, 0.24, NIGHT)
        stick([0, 0, 0], [0, 3.37, 0], 0.064, SILVER, STEEL)
        ball([0, 3.37, 0], 0.136, GOLD)
        u, v = np.meshgrid(np.linspace(0, 1, 16), np.linspace(0, 1, 8))
        points = np.stack((-u * 1.66, 2.13 + v - 0.21 * u, 0.133 * np.sin(6 * u)), -1)
        g.grid(points, "ff3249", FLAGS, np.stack((u, v), -1))
    with batch("Ridge_Medium"), tall(-17, 4):
        mesa(-18.42, 4.42, 0, 2.45, 1.68)
        crystal(-18.18, 1.68, 4.12, 1.28)
    robot(-3.58, 14.33, 2.62)


def ground_light(meshes, points):
    scene = g.EmbreeScene()
    objects = [g.TriangleMesh(scene, m[0], m[5]) for m in meshes]
    light = np.ones(len(points))
    for start in range(0, len(points), 90000):
        q = points[start : start + 90000]
        ao, sun = g.visibility(scene, q, Y[None, :], 8 if g.FAST else 32, True)
        light[start : start + len(q)] = (0.38 + 0.62 * ao) * (0.73 + 0.27 * sun)
    del objects
    return light


def bake(world):
    # Objects use vertex lighting. Both halves of the ground atlas store
    # RGB visibility for Low, Medium, High. Keep shadows of tall assemblies
    # separate so the small objects under them retain their contact shadows.
    scene = g.EmbreeScene()
    casters = [g.TriangleMesh(scene, m[0], m[5]) for k, m in world.items() if k != "Horizon"]
    for m in world.values():
        m.extend(g.visibility(scene, m[0], m[1], 8 if g.FAST else 72))
    del casters, scene
    size = 384 if g.FAST else 1024
    coords = ((np.arange(size) + 0.5) / size - 0.5) * 42
    x, z = np.meshgrid(coords, coords)
    points = np.stack([x.ravel(), np.zeros(x.size), z.ravel()], -1)
    tiles = np.flatnonzero(np.maximum(abs(x), abs(z)) > 8.0)
    fixed = np.ones((len(points), 4))
    moving = np.ones_like(fixed)
    tiers = [g.MEDIUM | g.HIGH, g.HIGH, set()]
    groups = {}
    for name, m in world.items():
        sector = int(m[4][0]) // 32
        if name != "Horizon":
            groups.setdefault(sector, {})[name] = m
    for tier, hidden in enumerate(tiers):
        meshes = [m for k, m in groups[0].items() if k not in hidden]
        fixed[tiles, tier] = ground_light(meshes, points[tiles])
    for sector, parts in groups.items():
        if sector == 0:
            continue
        pos = np.vstack([m[0] for m in parts.values()])
        # Bound both the footprint and the soft shadow in the sun direction.
        projected = pos - pos[:, 1:2] * V([-0.48, 0.83, 0.31]) / 0.83
        lo, hi = np.minimum(pos, projected).min(0) - 1.3, np.maximum(pos, projected).max(0) + 1.3
        ids = np.flatnonzero(((points > lo) & (points < hi)).all(axis=1))
        shadow = ground_light(parts.values(), points[ids])
        chosen = shadow < moving[ids, 2]
        ids = ids[chosen]
        for tier, hidden in enumerate(tiers):
            if parts.keys() - hidden:
                moving[ids, tier] = shadow[chosen]
        moving[ids, 3] = sector + 1
    moving[:, 3] /= 255
    atlas = np.hstack([a.reshape(size, size, 4) for a in (fixed, moving)])
    for axis in (0, 1):
        rgb = atlas[:, :, :3]
        rgb[:] = (np.roll(rgb, 1, axis) + 2 * rgb + np.roll(rgb, -1, axis)) * 0.25
    Image.fromarray(np.rint(atlas * 255).astype("u1")).save(g.OUT / "visibility.png")


def halos():
    # Put one camera-facing quad on each lamp, jet and quartz cluster.
    # Use the same bearing as the source, even when the surrounding mesh
    # groups several different props into one draw call.
    bulbs = []
    for parts in g.groups.values():
        for p, _, colors, _, codes, _ in parts:
            kind = codes[0] % 32
            if kind not in (LIGHT, BEACON, THRUST, GEM):
                continue
            if kind == GEM and (colors[0, 0] > 0.15 or np.ptp(p[:, 1]) < 0.91):
                continue
            center = (p.min(0) + p.max(0)) * 0.5
            radius = np.ptp(p, axis=0).max()
            if kind == GEM:
                center[1] += radius * 0.21
                radius *= 0.77
            elif kind == THRUST:
                if colors[0, 0] > 0.7 or radius < 0.65:
                    continue
                radius *= 1.51
            else:
                radius *= 1.55
            bulbs.append((center, radius, colors[0], codes[0]))
    with batch("Glow_High"):
        corners = V([[-1, -1], [1, -1], [1, 1], [-1, 1]])
        for center, radius, color, code in bulbs:
            p = center + np.column_stack([corners * 0.004, np.zeros(4)])
            g.add(
                p,
                np.tile(Z, (4, 1)),
                V([[0, 1, 2], [0, 2, 3]]),
                bytes(np.rint(255 * color).astype("u1")).hex(),
                code,
                corners,
            )
        mesh = g.assemble(g.groups.pop("Glow_High"))
        mesh.extend((np.ones_like(mesh[4]), np.repeat([b[1] for b in bulbs], 4).astype("f")))
        return mesh


def main():
    station()
    launch(-12.48, 1.34, 0.54)
    rover(-11.39, -3.36, 0.93)
    robot(11.01, -1.16, -0.6)
    greenhouse()
    canyon()
    terrain()
    fence()
    far_side()
    world = {name: g.assemble(parts) for name, parts in g.groups.items() if parts}
    glow = halos()
    world["Glow_High"] = glow
    g.MEDIUM = {k for k in world if k.endswith("_Medium")}
    g.HIGH = {k for k in world if k.endswith("_High")}
    print({k: len(m[5]) for k, m in world.items()})
    for level, hidden in [("Low", g.MEDIUM | g.HIGH), ("Medium", g.HIGH), ("High", set())]:
        print(level, sum(len(m[5]) for k, m in world.items() if k not in hidden))
    if "--count" in sys.argv:
        return
    with TemporaryDirectory() as tmp:
        g.OUT = Path(tmp)
        world.pop("Glow_High")
        bake(world)
        world["Glow_High"] = glow
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
