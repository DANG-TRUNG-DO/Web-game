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
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "meadow_mill"
rng = random.Random(4207)
LEAF, PINE, TEAL = "53c56a", "169c76", "2caec1"
PEACH, RUBY, SUN, SNOW = "ff986b", "f94762", "ffbe28", "fff9ed"
WOOD, OAK, BLUE, IRIS = "8f4a35", "e5934b", "53b7ed", "9f7ced"
LEMON = "ffed55"
g.MEDIUM = {"Orchard", "Fence", "Border"}
g.HIGH = {"Petals", "Flowers"}


# Surface IDs shared with scenery.gdshader, in addition to the library's cloud.
GRASS, BLOOM, CANOPY, HILL, MIST, SAIL, BALLOON, WING, DRIFT = range(11, 20)


def cloud(x, y, z, size, low=False):
    # A broad base with smaller lobes and detached wisps at the downwind end.
    for dx, dy, w, h in [
        (0, 0, 1.22, 0.34),
        (-0.72, 0.15, 0.51, 0.44),
        (-0.23, 0.34, 0.59, 0.62),
        (0.4, 0.22, 0.53, 0.46),
        (0.86, 0.08, 0.43, 0.31),
        (1.53, 0.03, 0.14, 0.11),
        (-0.37, 0.01, 0.47, 0.34),
        (0.24, 0.01, 0.41, 0.29),
    ]:
        depth = 0.38 if w == 0.47 or w == 0.41 else 0
        g.ball(
            (x + dx * size, y + dy * size, z + depth * size),
            (size * w, size * h, size * min(0.62, w)),
            SNOW,
            MIST if low else g.CLOUD,
            12 if low else 10,
            6,
        )


def horizon():
    g.group = "Horizon"
    for i in range(23):
        a = tau * i / 23
        r = rng.uniform(32, 40)
        g.ball(
            (r * sin(a), -2, -r * cos(a)),
            (9, rng.uniform(3.5, 6.1), 8),
            rng.choice(["62bad2", "7dd6c5", "71b5dd"]),
            g.SUGAR,
            13,
            6,
        )
    for i in range(10):
        a = tau * (i + 0.5) / 10
        cloud(31 * sin(a), rng.uniform(2.3, 3.8), -31 * cos(a), rng.uniform(2.8, 4.4))
    for x, y, z, r in [
        (-14, 2.2, -24, 3.25),
        (14, 2.4, -23, 3.15),
        (-20, 1.8, 5, 2.2),
        (20, 1.7, -4, 2.9),
        (7, 1.8, 22, 3),
    ]:
        cloud(x, y, z, r)
    g.group = "Hills"
    for i in range(19):
        a = tau * (i + 0.55) / 19
        r = rng.uniform(21, 26)
        g.ball(
            (r * sin(a), -2.7, -r * cos(a)),
            (rng.uniform(6, 9), rng.uniform(3.3, 5.45), 7),
            rng.choice(["66c990", "97da60", "48bd86"]),
            g.SUGAR,
            15,
            7,
        )
    # An undulating treeline in the valley between hill layers.
    for i in range(105):
        a = tau * i / 105
        r = rng.uniform(17, 20)
        g.ball(
            (r * sin(a), 0.3, r * cos(a)),
            (1.2, rng.uniform(0.58, 1.66), 1.3),
            rng.choice(["36ac80", "68c965", "399e72"]),
            g.SUGAR,
            8,
            5,
        )


def hill_height(x, z):
    d = ((x - 1.65) / 8.4) ** 2 + ((z + 15.6) / 6.7) ** 2
    return 1.78 * np.maximum(0, 1 - d) ** 1.45 - 0.025


def hillside():
    g.group = "Hills"
    x, z = np.meshgrid(np.linspace(-7, 10.2, 48), np.linspace(-8.7, -22.5, 40))
    g.grid(np.stack([x, hill_height(x, z), z], -1), "a8db4c", HILL)


def mill(x, z):
    hillside()
    g.group = "Landmark"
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
    rotor = len(g.groups["Landmark"])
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
    for index, (p, _, _, uv, style, _) in enumerate(g.groups["Landmark"]):
        p[:] = (p - [x, 0.72, z]) * 0.73 + [x, 1.56, z]
        if index >= rotor:
            style[:] = SAIL
            uv[:] = p[:, :2] - [x, 1.56 + (3.89 - 0.72) * 0.73]


def balloon(x, y, z, r, tint):
    g.group = "Horizon"
    start = len(g.groups[g.group])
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

    for _, _, _, _, style, _ in g.groups[g.group][start:]:
        style[:] = BALLOON


def tree(x, z, h, col):
    g.tube(
        [[x, 0, z], [x - 0.046 * h, h * 0.27, z], [x + 0.035 * h, h * 0.52, z], [x, h * 0.81, z]],
        [0.084 * h, 0.064 * h, 0.05 * h, 0.035 * h],
        WOOD,
        g.SUGAR,
        8,
    )
    for side in [-1, 1]:
        g.stick([x, h * 0.41, z], [x + side * h * 0.29, h * 0.64, z], h * 0.038, WOOD)
    for i in range(54):
        a = tau * i / 54
        center = g.V([x + 0.461 * h * cos(a), h * (0.73 + 0.15 * sin(3 * a)), z + 0.41 * h * sin(a)])
        b = g.rot(g.Y, -a + 0.67) @ g.rot(g.X, -0.69) @ g.rot(g.Z, rng.uniform(-0.8, 1.1))
        leaf = g.V([[-0.12, 0, 0], [0, 0.059, 0], [0.083, 0.035, 0.017], [0, -0.042, 0]])
        g.add(
            center + h * leaf @ b.T,
            g.V([g.Y] * 4),
            g.V([[0, 1, 2], [0, 2, 3]]),
            rng.choice(["bce952", "75ce43", "6dc333"]),
            CANOPY,
        )
    for dx, dy, r in [(0, 0.82, 0.3), (-0.22, 0.58, 0.235), (0.19, 0.62, 0.267)]:
        g.ball((x + h * dx, h * dy, z), (r * h, h * r * 1.18, r * h), col, CANOPY, 11, 6)
    for i in range(13):
        a = tau * i / 13
        g.ball(
            (x + 0.347 * h * cos(a), h * (0.705 + 0.14 * sin(3 * a)), z + 0.27 * h * sin(a)),
            (h * 0.166, h * 0.176, h * 0.184),
            rng.choice([col, "82d542", "46bd64", "95d949"]),
            CANOPY,
            8,
            4,
        )
    for a in [0.64, 1.78, 2.68, 3.53, 4.93]:
        g.ball(
            (x + h * 0.345 * cos(a), h * (0.642 + 0.154 * cos(a * 3)), z + h * 0.286 * sin(a)),
            h * 0.039,
            RUBY,
            CANOPY,
            7,
            4,
        )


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


def tuft(x, y, z, h):
    for i in range(6):
        a = tau * i / 6 + rng.uniform(-0.3, 0.3)
        outward = g.V([sin(a), 0, cos(a)]) * h
        w = g.V([cos(a), 0, -sin(a)]) * h * 0.105
        root = g.V([x, y, z]) + outward * 0.12
        mid = root + outward * 0.16 + g.Y * h * 0.45
        tip = root + outward * rng.uniform(0.24, 0.8) + g.Y * h * rng.uniform(0.6, 1.22)
        g.add(
            g.V([root - w, root + w, mid - w, mid + w, tip]),
            g.unit(g.V([g.Y + outward] * 5)),
            g.V([[0, 1, 2], [1, 3, 2], [2, 3, 4]]),
            rng.choice(["48ad55", "78ce43", "bfdc46", "91d745"]),
            GRASS,
            g.V([[0, 0], [0, 0], [0.4, 0], [0.4, 0], [1, 0]]),
        )


def daisy(x, y, z, h, col):
    root = g.V([x, y, z])
    top = root + g.V([rng.uniform(-0.23, 0.23), 1, rng.uniform(-0.18, 0.18)]) * h
    g.stick(root, top, 0.022 * h, PINE, GRASS, seg=3)
    p, _, _, uv, *_ = g.groups[g.group][-1]
    uv[:, 0] = (p[:, 1] - y) / h
    facing = g.rot(g.Y, rng.uniform(-1.2, 1.2)) @ g.rot(g.X, rng.uniform(-1.15, -0.36))
    for k in range(8):
        b = facing @ g.rot(g.Z, k * pi / 4)
        pts = g.V(
            [
                [-0.033, 0.054, 0],
                [0.033, 0.054, 0],
                [-0.082, 0.208, 0.033],
                [0.082, 0.208, 0.033],
                [0, 0.29, 0.065],
            ]
        )
        g.add(top + h * pts @ b.T, g.V([b @ g.Z] * 5), g.V([[0, 1, 2], [1, 3, 2], [2, 3, 4]]), col, BLOOM)
    g.ball(top + facing @ g.Z * h * 0.028, (0.114 * h, 0.114 * h, 0.074 * h), SUN, BLOOM, 7, 3, facing)


def patch(x, z, n, radius, height, slope=False):
    for _ in range(n):
        a, r = rng.random() * tau, radius * rng.random() ** 0.5
        px, pz = x + r * sin(a), z + r * cos(a)
        y = max(0, hill_height(px, pz)) if slope else 0
        h = height * rng.uniform(0.48, 1.16)
        tuft(px, y, pz, h * 0.73)
        if rng.random() < 0.62:
            col = rng.choices([SNOW, LEMON, BLUE, RUBY, IRIS], [45, 20, 15, 10, 10])[0]
            daisy(px, y, pz, h, col)


def fence(x, z, dx, dz, count):
    g.group = "Fence"
    for i in range(count):
        px, pz = x + dx * i, z + dz * i
        g.stick([px, 0, pz], [px + 0.052 * sin(i), rng.uniform(0.83, 1.03), pz], 0.104, "ba7441", seg=6)
    for y in [0.32, 0.65]:
        g.stick([x, y, z], [x + dx * (count - 1), y + 0.05, z + dz * (count - 1)], 0.086, "ffd495", seg=6)
    for i in range(14):
        a = i * 0.69
        g.ball((x + 0.13 * cos(a), 0.058 * i, z + 0.13 * sin(a)), (0.11, 0.054, 0.093), LEAF, CANOPY, 6, 3)


def frame():
    g.group = "Cloudlets"
    for args in [
        (-9.92, 0.54, -0.55, 1.14),
        (9.77, 0.69, 2.9, 1.02),
        (-6, 0.32, -10.5, 0.94),
        (8.5, 0.48, -8.6, 0.93),
        (-4.4, 0.38, 10.8, 0.86),
        (11, 0.47, 9.8, 1.22),
    ]:
        cloud(*args, low=True)
    g.group = "Grove"
    for x, z, h in [
        (-12.4, -6.6, 5.3),
        (12.9, -7.6, 4.45),
        (-7.75, -13.1, 3.3),
        (8.6, -13.4, 3.1),
        (-13, 5.4, 3.7),
        (13, 7.8, 4.3),
        (-7, 15, 3.4),
        (6, 14, 3.8),
    ]:
        tree(x, z, h, rng.choice(["57bf51", "87cf42", "4dc063"]))
    for x, z, h, c in [
        (-9.7, -4.7, 1.2, PEACH),
        (9.6, -2.8, 0.91, RUBY),
        (-8.7, 6.4, 0.71, PEACH),
        (8.57, 6.7, 0.86, RUBY),
        (9.18, 6.3, 0.51, PEACH),
        (-10, 8.4, 1.04, RUBY),
    ]:
        toadstool(x, z, h, c)
    for s in [-1, 1]:
        for x, z in [(10, -6), (10.6, 1.3), (10.3, 5.7), (5, 10.6), (6.5, -11.8), (12, 9)]:
            for _ in range(6):
                g.ball(
                    (s * x + rng.uniform(-1, 1), 0.22, z + rng.uniform(-0.8, 0.8)),
                    (0.62, rng.uniform(0.43, 0.88), 0.65),
                    rng.choice([LEAF, "8ed643", "38ab5e"]),
                    CANOPY,
                    8,
                    4,
                )
        g.group = "Border"
        for x, z in [(9.01, -3.6), (8.93, 3.94), (4.8, 9.3), (6, -9.5), (9.6, -7)]:
            for _ in range(4):
                r = rng.uniform(0.16, 0.49)
                p = g.V([s * x + rng.uniform(-0.6, 0.6), 0.07, z + rng.uniform(-0.48, 0.48)])
                g.ball(p, (r, 0.72 * r, r * 0.83), "99a5a0", g.SUGAR, 7, 4)
                g.ball(p + g.Y * r * 0.42, (r * 0.87, r * 0.37, r * 0.7), "85bd46", g.SUGAR, 7, 3)
        for z in [-7, -4, -1, 2, 5, 7]:
            patch(8.93 * s, z, 7, 0.61, 0.62)
        g.group = "Orchard"
        for x, z in [(12, 11), (15, 1), (14, -12), (16, 7), (1, 16)]:
            tree(x * s, z, rng.uniform(2, 3.8), rng.choice(["83cb47", "4ec163"]))
        fence(s * 3.4, -9.92, s * 0.89, -0.08, 7)
        fence(s * 2.4, 10.6, s * 0.94, 0.14, 6)
        g.group = "Flowers"
        for z in [-7.7, -5.4, -2.3, 0.1, 2.75, 5.4, 7.6]:
            patch(s * 9.08, z, 23, 0.96, 0.82)
        for x, z in [(7.2, 8.6), (4.2, 9.53), (3.5, -9.6), (6.7, -9.4), (11.8, 0), (11, -5.7)]:
            patch(x * s, z, 15, 1, 0.7)
        g.group = "Grove"
    fence(9.36, -1, 0.08, 0.83, 5)
    fence(-10.5, 3, -0.16, 0.87, 4)
    g.group = "Petals"
    for x, z in [(-3, -12), (-1.7, -11.5), (4.87, -12.9), (5.7, -11), (3.4, -11.4), (-4, -14)]:
        patch(x, z, 23, 1.12, 0.43, True)
    for i in range(22):
        x, y, z = rng.choice([-1, 1]) * rng.uniform(9.3, 11.6), rng.uniform(0.86, 2.1), rng.uniform(-8, 8)
        if i < 7:
            for s in [-1, 1]:
                for dy, r in [(0.076, 0.115), (-0.045, 0.078)]:
                    g.ball((x + s * r, y + dy, z), (r, r, 0.032), BLUE if i % 2 else LEMON, WING, 7, 3)
                    p, _, _, uv, *_ = g.groups[g.group][-1]
                    uv[:, 0] = p[:, 0] - x
                    uv[:, 1] = i
        else:
            g.ball((x, y, z), (0.076, 0.024, 0.04), rng.choice([SNOW, LEMON, LEAF]), DRIFT, 6, 3)


def main():
    horizon()
    mill(1.15, -14.45)
    frame()
    balloon(-8.1, 4.44, -16, 1.08, TEAL)
    balloon(10.75, 3.94, -18, 0.83, PEACH)
    # Softer secondary plantings around the trunks and beyond the side beds.
    g.group = "Orchard"
    for s in [-1, 1]:
        for x, z in [(12, -6), (12.4, -7.4), (11, -3.4), (12, 4.6), (12.3, 8.6), (9, -11)]:
            patch(x * s, z, 20, 1.16, 0.54)
    g.group = "Flowers"
    for s in [-1, 1]:
        for i in range(165):
            tuft(s * rng.uniform(9.3, 13.3), 0, rng.uniform(-8.4, 8.7), rng.uniform(0.12, 0.42))
        for x, z in [(1.6, 9.6), (5.8, 9.4), (8.1, 9.27)]:
            patch(x * s, z, 20, 0.87, 0.54)
    world = {key: g.assemble(parts) for key, parts in g.groups.items()}
    for tier, hidden in [("LOW", g.HIGH | g.MEDIUM), ("MEDIUM", g.HIGH), ("HIGH", set())]:
        print(tier, sum(len(mesh[5]) for key, mesh in world.items() if key not in hidden), "triangles")
    if "--count" in sys.argv:
        return
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        g.OUT = Path(tmp)
        # The hill is visible on every tier. Do not bake the optional
        # wildflowers into its permanent vertex lighting.
        petals = world.pop("Petals")
        g.bake(world)
        petals.extend((np.ones_like(petals[4]), np.ones_like(petals[4])))
        world["Petals"] = petals
        g.export(world)
        (g.OUT / "sugar_valley.glb").replace(OUT / "landscape.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
