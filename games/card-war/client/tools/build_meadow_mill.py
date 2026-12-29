"""Build the scenery and three ground shadow masks for Đồi Hoa Đón Gió 3D.

python -B tools/build_meadow_mill.py [--count | --draft]
Run in its own process. The geometry library batches under the active group.
"""

import random
import sys
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "meadow_mill"
rng = random.Random(4207)
LEAF, LIME, PINE, TEAL = "53c56a", "b6ed45", "169c76", "2caec1"
PEACH, RUBY, SUN, SNOW = "ff986b", "f94762", "ffbe28", "fff9ed"
WOOD, OAK, BLUE, IRIS = "8f4a35", "e5934b", "53b7ed", "9f7ced"
PINK, LEMON = "ff83bb", "ffed55"
g.MEDIUM = {"Orchard", "Fence"}
g.HIGH = {"Petals", "Flowers"}


def horizon():
    g.group = "Horizon"
    for i in range(26):
        a = tau * i / 26
        r = rng.uniform(32, 41)
        h = 3.8 if cos(a) > 0.78 else rng.uniform(5.6, 9.8)
        g.ball(
            (r * sin(a), -2, -r * cos(a)),
            (6.9, h, 6.9),
            rng.choice(["79dcee", "73ced1", "81c6f2", "7de5ba"]),
            g.SUGAR,
            14,
            7,
        )
    for i in range(9):
        a = tau * (i + 0.6) / 9
        g.cloud(39 * sin(a), rng.uniform(4, 9), -39 * cos(a), rng.uniform(1.2, 2.2))
    g.group = "Hills"
    for i in range(18):
        a = tau * (i + 0.45) / 18
        g.ball(
            (22 * sin(a), -1.8, -22 * cos(a)),
            (6.3, (1.25 if cos(a) > 0.91 else rng.uniform(3.45, 5.8)), 6.4),
            rng.choice([LEAF, "97e942", "56ca85", "35d884"]),
            g.SUGAR,
            14,
            7,
        )


def mill(x, z):
    g.group = "Landmark"
    g.ball((x, -1.55, z), (5.4, 2.38, 4.1), LIME, g.SUGAR, 22, 8)
    g.lathe((x, 0, z), [(0, 1.72), (0.85, 1.62), (3.62, 1.21), (3.69, 1.18)], SNOW, seg=24)
    g.barrel((x, 3.44, z), 1.38, 0.27, WOOD, g.SUGAR, 24)
    g.lathe(
        (x, 3.65, z),
        [(0, 1.67), (0.12, 1.7), (0.23, 1.66), (0.92, 1.07), (1.5, 0.22), (1.63, 0.02)],
        RUBY,
        g.GLAZE,
        24,
    )
    g.ball((x, 5.31, z), 0.195, SUN)
    for k in [-1, 1]:
        g.ball((x + k * 0.93, 2.12, z + 1.01), (0.31, 0.47, 0.22), BLUE)
    g.barrel((x, 0.65, z + 1.56), 0.47, 0.77, OAK)
    g.ball((x, 1.39, z + 1.56), 0.47, OAK, g.SUGAR)
    center = g.V((x, 3.89, z + 1.92))
    for k in range(4):
        a = k * pi / 2 + 0.47
        b = g.rot(g.Z, a)
        along, side = b @ g.Y, b @ g.X
        g.stick(center, center + along * 2.54, 0.085, WOOD)
        for j in range(5):
            p = center + along * (1.02 + j * 0.325) + side * 0.28
            g.ball(p, (0.34, 0.22, 0.075), SNOW if j < 4 else SUN, g.SUGAR, 8, 4, b)
        g.stick(center + along * 0.92 + side * 0.58, center + along * 2.45 + side * 0.58, 0.036, WOOD)
    g.ball(center, (0.36, 0.36, 0.22), SUN)
    g.ball(center + g.Z * 0.15, 0.19, RUBY)

    # Keep the tallest sail under the HUD in the opening view.
    for p, normals, *_ in g.groups["Landmark"][1:]:
        p[:] = (p - [x, 0.72, z]) * 0.865 + [x, 0.72, z]


def balloon(x, y, z, r, tint):
    g.group = "Horizon"
    for i in range(10):
        a = tau * i / 10
        g.ball(
            (x + r * 0.58 * cos(a), y, z + r * 0.58 * sin(a)),
            (0.48 * r, 1.18 * r, 0.48 * r),
            tint if i % 2 else SNOW,
            g.SUGAR,
            9,
            6,
        )
    g.ball((x, y + 0.75 * r, z), r * 0.46, tint)
    g.barrel((x, y - 1.77 * r, z), 0.33 * r, 0.42 * r, OAK, seg=9)
    for s in [-1, 1]:
        g.stick([x + s * 0.26 * r, y - 1.42 * r, z], [x + s * 0.55 * r, y - 0.75 * r, z], 0.03 * r, WOOD)


def tree(x, z, h, col):
    g.stick([x, 0, z], [x, h * 0.81, z], h * 0.063, WOOD)
    for dx, dy, r in [(0, 0.82, 0.3), (-0.22, 0.58, 0.235), (0.19, 0.62, 0.267)]:
        g.ball((x + h * dx, h * dy, z), (r * h, h * r * 1.18, r * h), col, g.SUGAR, 11, 6)
    for a in [0.64, 1.78, 2.68, 3.53, 4.93]:
        g.ball((x + h * 0.345 * cos(a), h * (0.642 + 0.154 * cos(a * 3)), z + h * 0.286 * sin(a)), h * 0.067, RUBY)


def toadstool(x, z, h, col):
    g.lathe((x, 0, z), [(0, 0.26), (0.1, 0.32), (0.44, 0.24), (0.7, 0.16)], SNOW, seg=12, axes=(h, h, h))
    g.lathe(
        (x, 0, z),
        [(0.53, 0), (0.52, 0.43), (0.58, 0.59), (0.67, 0.61), (0.89, 0.48), (1.03, 0.26), (1.09, 0)],
        col,
        g.GLAZE,
        16,
        axes=(h, h, h),
    )
    for j in range(6):
        a = tau * j / 6
        g.ball((x + h * 0.52 * sin(a), 0.789 * h, z + h * 0.52 * cos(a)), h * 0.105, SNOW, g.SUGAR, 8, 4)


def daisy(x, z, h, col):
    g.stick([x, 0, z], [x, h, z], 0.055 * h, PINE, seg=6)
    for s in [-1, 1]:
        g.ball(
            (x + s * h * 0.163, 0.32 * h, z),
            (0.096 * h, 0.27 * h, 0.11 * h),
            LIME,
            g.SUGAR,
            7,
            4,
            g.rot(g.Z, -s * 0.97),
        )
    for j in range(7):
        a = tau * j / 7
        g.ball(
            (x - sin(a) * h * 0.31, h + cos(a) * h * 0.31, z),
            (0.139 * h, 0.227 * h, 0.129 * h),
            col,
            g.SUGAR,
            8,
            4,
            g.rot(g.Z, a),
        )
    g.ball((x, h, z), h * 0.217, SUN)


def frame():
    for s in (-1, 1):
        g.group = "Grove"
        for x, z, h, col in [
            (12, -6.3, 3.85, PINK),
            (10.9, 4.9, 2.9, LEAF),
            (6.9, -13, 3.1, LEAF),
            (14, 11, 4.9, LIME),
            (8, 15, 2.36, PINK),
        ]:
            tree(s * x, z, h, col)
        for x, z, h, col in [
            (10.9, -3, 2.04, RUBY),
            (9.75, -2.3, 1.11, PEACH),
            (9.8, 2.45, 1.53, IRIS),
            (8.85, -8.9, 1.35, PEACH),
            (4.5, 12.1, 1.6, RUBY),
        ]:
            toadstool(s * x, z, h, col if s > 0 else {RUBY: IRIS, IRIS: RUBY}.get(col, col))
        g.group = "Border"
        for x, z, h in [(8.3, 6.5, 1.04), (7.2, 7.38, 0.82), (9.3, 5.83, 0.75)]:
            toadstool(x * s, z, h, RUBY if s > 0 else PEACH)
        g.group = "Orchard"
        for x, z in [(5.4, -14), (11.6, 11), (14, 1), (14, -11), (18, 8), (8.5, 18)]:
            tree(x * s, z, rng.uniform(2.4, 3.45) if z < 8 else 2.0, rng.choice([PEACH, PINK, LIME]))
        g.group = "Fence"
        for k in [1, -1]:
            for i in range(10):
                px = (3.3 + 0.62 * i) * s
                g.barrel((px, 0, 10.1 * k), 0.117, 0.93, SNOW, seg=7)
                g.ball((px, 0.92, 10.1 * k), 0.143, SUN, g.GLAZE, 7, 4)
            for y in [0.33, 0.67]:
                g.stick([s * 3.12, y, 10.1 * k], [s * 9.08, y, 10.1 * k], 0.092, SNOW)
        g.group = "Flowers"
        for x, z in [(6.3, 8.2), (7.4, 7.88), (8.98, 3.5), (8.9, -5.4), (4.5, -10.8), (3.8, -11.38)]:
            daisy(x * s, z, rng.uniform(0.43, 0.68), rng.choice([SNOW, LEMON, PINK]))
        for x, z, h in [
            (9.6, -4, 1.55),
            (10.52, 0.02, 1.34),
            (6.3, -8.89, 0.94),
            (11.6, 3.16, 1.62),
            (4.9, -9.33, 0.65),
            (8.6, 5.4, 0.82),
            (9.6, 0.46, 0.77),
        ]:
            daisy(x * s, z, h, rng.choice([SNOW, PINK, LEMON, IRIS]))
        g.group = "Petals"
        for i in range(48):
            a = rng.random() * pi
            x, z = s * 11.67 * sin(a), 10.04 * cos(a)
            h = rng.uniform(0.1, 0.34)
            for k in [-1, 0, 1]:
                g.ball(
                    (x + k * h * 0.51, h * 0.49, z),
                    (0.31 * h, h, 0.37 * h),
                    rng.choice([LIME, PINE, LEAF]),
                    g.SUGAR,
                    6,
                    3,
                    g.rot(g.Z, -k * 0.72),
                )
        for _ in range(95):
            a = rng.random() * pi
            r = rng.uniform(10.45, 13.55)
            g.ball(
                (s * r * sin(a), 0.041, r * 0.85 * cos(a)),
                (0.117, 0.087, 0.107),
                rng.choice([LEMON, SNOW, PINK, IRIS]),
                g.SUGAR,
                6,
                3,
            )


def main():
    horizon()
    mill(1.15, -14.45)
    frame()
    balloon(-8.1, 4.44, -16, 1.08, TEAL)
    balloon(10.75, 3.94, -18, 0.83, PEACH)
    world = {key: g.assemble(parts) for key, parts in g.groups.items()}
    for tier, hidden in [("LOW", g.HIGH | g.MEDIUM), ("MEDIUM", g.HIGH), ("HIGH", set())]:
        print(tier, sum(len(mesh[5]) for key, mesh in world.items() if key not in hidden), "triangles")
    if "--count" in sys.argv:
        return
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        g.OUT = Path(tmp)
        g.bake(world)
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
