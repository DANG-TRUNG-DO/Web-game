"""Làng Đêm Noel. Build with python -B tools/build_noel.py [--count | --draft].
Uses the Card War mesh helpers (numpy, embreex and Pillow). Units are metres.
Each landmark has a base mesh, optional Medium/High details and additive lights.
All its parts share the same camera fade, even across changes in quality.
"""

import random
import sys
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import build_gpt_candy_world as g
import numpy as np
from build_gpt_candy_world import V, X, Y, Z, rot
from build_non_song_gam_voc import ball, batch, box, circle, panel, pipe, place, rod

OUT = Path(__file__).resolve().parents[1] / "arena3d" / "noel"
rng = random.Random(2512)
rnd = rng.uniform
SNOW, ICE, INK, CREAM = "fbfcff", "b1dcff", "201a38", "fff2cf"
RED, WINE, GOLD, HONEY = "ff2349", "af1037", "ffb32c", "ffda62"
PINE, JADE, MINT = "066859", "07976a", "32dca0"
WOOD, DARK, NAVY = "b45931", "572238", "193465"
LIGHTS = ["ffbf36", "ff3755", "ffe262", "4cfada", "ffa531", "f788ff"]
WRAPS = [
    (RED, HONEY),
    (JADE, RED),
    (HONEY, WINE),
    ("16bfd1", CREAM),
    (WINE, GOLD),
    ("9361fb", HONEY),
    (MINT, RED),
    (CREAM, RED),
]
# UV2.x in scenery.gdshader
MATTE, SATIN, TIMBER, CANE, WINDOW, BULB, FROST, METAL, FLIGHT, LEAF, BRICK = range(11)


def detail(level="High"):
    if g.group.endswith("_High"):
        level = "High"
    return batch(g.group.split("_")[0] + "_" + level)


def sprite(p, radius, tint, kind=0):
    """Tiny carrier quad for the view-facing glow, star, snow and smoke shader."""
    with batch("Fx" + g.group):
        uv = V([[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]])
        verts = np.column_stack((uv * 0.006, np.zeros(4))) + p
        g.add(verts, V([Z] * 4), V([[0, 1, 2], [0, 2, 3]]), tint, kind, uv * radius)


def bulb(p, r, tint, halo=5):
    ball(p, r, tint, BULB, 5, 3)
    sprite(p, r * halo, tint)


def drift(p, r, seg=10):
    g.lathe(p, [(-0.4, 0.97), (0.04, 1), (0.58, 0.86), (0.9, 0.52), (1, 0.001)], SNOW, FROST, seg, r)


def mountains():
    with batch("Horizon"):
        for j in range(32):
            a = (j + rnd(-0.32, 0.32)) * tau / 32
            h, w = rnd(1.9, 5.45), rnd(5.4, 9)
            o = rnd(36, 44) * (X * sin(a) + Z * cos(a))

            def peaks(t, y, r, w=w):
                return y + (0.58 * np.sin(t * 5) + 0.32 * np.sin(t * 3)) * r / w, r * (
                    1 + 0.1 * np.cos(t * 4)
                )

            g.lathe(
                o,
                [(-1, w), (h * 0.5, w * 0.58), (h * 0.85, w * 0.23), (h, 0.1)],
                rng.choice(["4051a7", "535dc2", "5560bc"]),
                MATTE,
                11,
                deform=peaks,
            )
            g.lathe(
                o,
                [(h * 0.49, w * 0.63), (h * 0.67, w * 0.5), (h * 0.88, w * 0.26), (h + 0.15, 0.07)],
                "b1beff",
                MATTE,
                11,
                deform=peaks,
            )
        for i in range(25):
            a = i * tau / 25
            drift((28 * sin(a), -1, 28 * cos(a)), (8, rnd(2.2, 4.5), 7), 12)
    for j in range(108):
        a = j * 2.4
        with batch("Woodland" if j < 44 else "Woodland_Medium"):
            o = (X * sin(a) + Z * cos(a)) * rnd(21.8, 31)
            h = rnd(2.9, 5.55)
            rod(o, o + Y * h * 0.19, 0.106, NAVY, seg=4)
            for k in range(3):
                r = h * (0.26 - 0.041 * k)
                g.lathe(
                    o + Y * h * (0.07 + 0.253 * k),
                    [(0, r), (0.22, r * 0.93), (h * 0.43, 0.02)],
                    rng.choice(["225289", "194479", "216782"]),
                    MATTE,
                    7,
                )
                g.lathe(o + Y * h * (0.15 + 0.253 * k), [(0, r * 0.88), (h * 0.37, 0.02)], "c8eaff", FROST, 7)
    for j in range(26):
        a = (j + rnd(-0.4, 0.4)) * tau / 26
        with batch("Banks"):
            drift((20.76 * sin(a), -0.25, 20.76 * cos(a)), (rnd(2, 3.9), rnd(0.75, 1.64), rnd(2, 3.9)))


def bough(y, r, h, n, tint, seg):
    # Plump tiers with a fluted skirt and scalloped snow on the top.
    def flutes(a, v, d):
        fold = np.cos(n * a + y * 4)
        return v + (0.041 - 0.063 * fold) * d, d * (1 + 0.039 * fold)

    g.lathe(
        Y * y,
        [(0.05, 0.06), (0, 0.87), (0.087, 1), (0.205, 0.96), (0.55, 0.49), (1, 0.01)],
        tint,
        LEAF,
        seg,
        (r, h, r),
        deform=flutes,
    )
    g.lathe(
        Y * y,
        [(0.34, 0.69), (0.364, 0.802), (0.44, 0.757), (0.65, 0.437), (1.025, 0.012)],
        SNOW,
        FROST,
        seg,
        (r, h, r),
        deform=flutes,
    )


def fir(x, z, h, lit=False):
    with place(x, 0, z, rnd(0, tau), h):
        rod(Y * 0, Y * 0.39, 0.06, WOOD)
        for j in range(3):
            y, r = 0.105 + j * 0.209, 0.332 - j * 0.059
            bough(y, r, 0.49, 5, "087767" if j != 1 else PINE, 15)
            if lit:
                for i in range(8 - j):
                    a = i * tau / (8 - j) + 0.44 * j
                    bulb((sin(a) * r, y + 0.059, cos(a) * r), 0.016, LIGHTS[(i + j) % 6])


def bow(o, r, c):
    for s in [-1, 1]:
        tilt = rot(Z, s * 0.38)
        ball(o + r * V([s * 0.54, 0.14, 0]), r * V([0.65, 0.42, 0.215]), c, SATIN, 7, 4, tilt)
        box(o + r * V([s * 0.38, -0.48, 0.02]), r * V([0.38, 1.05, 0.18]), c, SATIN, rot(Z, s * 0.53))
    ball(o + Z * r * 0.19, r * 0.32, c, SATIN, 7, 4)


def gift(x, y, z, w, i, yaw=0):
    c, ribbon = WRAPS[i % len(WRAPS)]
    h = [0.88, 1.21, 0.73, 1][i % 4]
    with place(x, y, z, yaw, w):
        box((0, h * 0.5, 0), (1, h, 1), c, SATIN)
        box((0, h - 0.068, 0), (1.066, 0.166, 1.066), c, SATIN)
        for a in [0, pi * 0.5]:
            box((0, h * 0.51, 0), (0.18, h + 0.035, 1.014), ribbon, METAL, rot(Y, a))
            box((0, h - 0.047, 0), (0.18, 0.168, 1.08), ribbon, METAL, rot(Y, a))
        for s in [-1, 1]:
            path = [(0.045, 0.36), (0.24, 0.68), (0.34, 0.6), (0.33, 0.41), (0.17, 0.28), (0.045, 0.36)]
            pts = [V([s * px, h + py * 0.41 - 0.094, 0]) for px, py in path]
            g.grid(V([pts - Z * 0.082, pts + Z * 0.082]), ribbon, METAL)
        ball((0, h + 0.085, 0), (0.105, 0.076, 0.11), ribbon, METAL, 6, 3)


def centerpiece():
    with batch("Tree"), place(0.25, 0, -13.08):
        g.barrel([0, 0, 0], 2.24, 0.38, WINE, seg=24)
        g.barrel([0, 0.27, 0], 2.31, 0.13, GOLD, METAL, 24)
        g.barrel([0, 0.388, 0], 2.33, 0.17, SNOW, FROST, 24)
        rod(Y * 0.44, Y * 1.88, 0.45, DARK, seg=10)
        for j, (y, r, h, n) in enumerate(
            [(0.84, 2.77, 2.03, 11), (1.83, 2.22, 1.92, 9), (2.71, 1.68, 1.68, 8), (3.48, 1.16, 1.53, 6)]
        ):
            bough(y, r, h, n, [PINE, JADE, "00845a", "0dad72"][j], n * 8)

            # Gold chains hang in swags from the red glass baubles.
            def swag(t, n=n, y=y, r=r):
                a = (t + 0.5) * tau / n
                d = r * (1.035 - 0.025 * cos(t * tau))
                return V([sin(a) * d, y + 0.29 + 0.16 * cos(t * tau), cos(a) * d])

            pts = [swag(t) for t in np.linspace(0, n, n * 6 + 1)]
            pipe(pts, 0.04, HONEY, METAL, Y, 5)
            for i in range(n):
                p = swag(i)
                ball(p, 0.179 - j * 0.011, [RED, GOLD, "14baff", WINE, HONEY][(i + j) % 5], METAL, 9, 6)
                with detail("Medium"):
                    rod(p + Y * 0.1, p + Y * 0.18, 0.049, GOLD, METAL)
                for k in [1, 2, 3]:
                    bulb(swag(i + k * 0.25), 0.059, LIGHTS[(3 * i + k + j) % 6], 5)
            with detail("High"):
                for i in range(n):
                    a = i * tau / n
                    p = V([sin(a) * r * 0.80, y + h * 0.39, cos(a) * r * 0.80])
                    ball(p, 0.10, RED if i % 2 else GOLD, METAL, 8, 4)
        rod(Y * 4.86, Y * 5.34, 0.055, GOLD, METAL)
        g.star(Y * 5.35, 0.738, "ff9518", METAL)
        g.star(Y * 5.35 + Z * 0.106, 0.567, "ffe54b", BULB)
        sprite(Y * 5.35 + Z * 0.31, 1.67, "ff9c27", 1)
        for i in range(14):
            a = i * tau / 14
            gift(sin(a) * 2.58, 0, cos(a) * 2.58, rnd(0.53, 0.94), i, a + 0.18)
        with detail("Medium"):
            for i in range(7):
                a = i * tau / 7 + 0.29
                gift(sin(a) * 3.13, 0, cos(a) * 3.13, rnd(0.36, 0.56), i + 3, a - 0.36)


def wreath(o, r):
    circle(o, r * 0.78, r * 0.248, PINE, LEAF, 16)
    for j in range(10):
        a = tau * j / 10
        ball(o + r * V([0.77 * sin(a), 0.77 * cos(a), 0.216]), r * 0.125, RED if j % 2 else GOLD, METAL, 5, 3)
    bow(o + r * V([0, 0.693, 0.31]), r * 0.49, RED)


def window(p, w, h):
    box(p, (w + 0.18, h + 0.18, 0.13), DARK)
    box(p + Z * 0.076, (w, h, 0.1), "ffac30", WINDOW)
    box(p + Z * 0.14, (0.067, h, 0.065), WOOD)
    box(p + Z * 0.14, (w, 0.068, 0.065), WOOD)
    box(p - Y * (h * 0.5 + 0.033) + Z * 0.09, (w + 0.28, 0.127, 0.37), CREAM)
    sprite(p + 0.19 * Z, h, "ff8322")
    with detail("High"):
        for s in [-1, 1]:
            box(p + X * s * (w * 0.5 + 0.195), (0.23, h + 0.04, 0.106), JADE, TIMBER)
            box(p + X * s * (w * 0.5 + 0.195) + Z * 0.081, (0.18, 0.053, 0.08), GOLD, METAL)
        drift(p - Y * (h * 0.5) + Z * 0.23, (w * 0.63, 0.098, 0.14), 7)


def dial(p, r, clock):
    # Round attic window or clock showing five minutes to midnight.
    for d, z, tint, k in [(1.16, 0, DARK, MATTE), (1.06, 0.06, GOLD, METAL), (0.92, 0.124, CREAM, WINDOW)]:
        g.lathe(
            p + Z * z, [(-0.067, r * d), (0, r * d), (0.005, 0.001)], tint, k, 20, rotation=rot(X, pi / 2)
        )
    p = p + Z * 0.156
    if clock:
        for j in range(12):
            a = j * pi / 6
            box(p + r * 0.76 * (sin(a) * X + cos(a) * Y), (0.043, 0.105, 0.05), DARK, b=rot(Z, -a))
        for a, l in [(0.51, 0.64), (-0.02, 0.43)]:
            rod(p, p + r * l * (cos(a) * Y - sin(a) * X), 0.045, NAVY)
        ball(p, 0.083, WINE, SATIN)
    else:
        for axis in [X, Y]:
            rod(p - axis * r, p + axis * r, 0.051, WOOD)
    sprite(p, r * 2, "ff963b")


def cabin(color, clock=False):
    box((0, 1.3, 0), (5.2, 2.6, 3.7), color, TIMBER)
    box((0, 0.19, 0), (5.48, 0.38, 3.89), DARK)
    for side in [-1, 1]:
        panel(
            [(-side * 2.6, 2.595, side * 1.85), (side * 2.6, 2.595, side * 1.85), (0, 4.91, side * 1.85)],
            color,
            TIMBER,
        )
        with place(side * 2.61, 0, 0, side * pi * 0.5):
            for x in [-0.85, 0.85]:
                window(V([x, 1.45, 0]), 0.77, 1.08)
        for z in [-1.86, 1.86]:
            box((side * 2.54, 1.31, z), (0.21, 2.61, 0.18), DARK)
        # Layered snowy gables. The fascia and hanging lights follow the roof pitch.
        b = rot(Z, -side * 0.723)
        for dy, t, c in [(0, 0.39, WINE), (0.26, 0.32, SNOW)]:
            box((side * 1.53, 3.545 + dy, 0), (4.19, t, 4.69), c, FROST if dy else MATTE, b)
        rod((0, 5.19, 2.32), (side * 3.12, 2.45, 2.32), 0.145, SNOW, FROST, 8)
        rod((0, 4.85, 2.36), (side * 3.08, 2.13, 2.36), 0.086, GOLD, METAL, 6)
        for j in range(7):
            x = 0.22 + j * 0.441
            bulb((side * x, 4.647 - 0.88 * x, 2.364), 0.098, LIGHTS[j % 6])
        window(V([side * 1.65, 1.345, 1.86]), 1.05, 1.22)
        with detail("Medium"):
            for i in range(7):
                x = 0.25 + i * 0.463
                ball((side * x, 5.07 - x * 0.88, 2.36), (0.376, rnd(0.18, 0.34), 0.2), SNOW, FROST, 7, 4, b)
            for i in range(7):
                ball(
                    (side * 3.071, 2.35, -2.14 + 0.69 * i), (0.27, rnd(0.19, 0.38), 0.445), SNOW, FROST, 6, 4
                )
        with detail("High"):
            for i in range(10):
                x = rnd(0.23, 3)
                rod(
                    (side * x, 5.03 - x * 0.88, 2.48),
                    (side * x, 4.54 - 0.88 * x - rnd(0, 0.26), 2.48),
                    [0.086, 0.005],
                    ICE,
                    FROST,
                    5,
                )
    box((0, 1.12, 1.97), (1.39, 2.24, 0.34), DARK)
    box((0, 1.085, 2.158), (1.136, 2.105, 0.11), WINE if clock else PINE, TIMBER)
    ball((0.387, 0.89, 2.25), 0.092, HONEY, METAL)
    for i in range(2):
        box((0, 0.08 + 0.16 * i, 2.48 - 0.24 * i), (1.75 - 0.12 * i, 0.166, 0.58), WOOD)
    dial(V([0, 3.38, 1.864]), 0.602, clock)
    box((1.66, 4.17, -0.41), (0.77, 1.95, 0.77), WINE, BRICK)
    box((1.66, 5.09, -0.41), (0.945, 0.259, 0.945), DARK)
    drift((1.66, 5.19, -0.41), (0.712, 0.24, 0.67))
    with detail("Medium"):
        wreath(V([0, 1.545, 2.263]), 0.405)
        for j in range(6):
            sprite((1.66, 5.26 + j * 0.008, -0.41), 0.58, "a1b8fa", 3)
    with detail("High"):
        for s in [-1, 1]:
            rod((0.65 * s, 0, 2.18), (0.65 * s, 2.34, 2.18), 0.085, RED, CANE, 7)
            for i in range(3):
                ball((s * 1.65 + 0.36 * (i - 1), 0.65, 2.04), (0.25, 0.152, 0.235), JADE, LEAF, 6, 4)
                ball((s * 1.65 + 0.36 * (i - 1), 0.65, 2.25), 0.089, RED, METAL, 5, 3)
        box((0, 2.43, 2.23), (1.654, 0.19, 0.67), SNOW, FROST)
        bow(V([0, 2.557, 2.56]), 0.31, RED)


def festoon(a, b, sag, n):
    points = []
    for j in range(n + 1):
        t = j / n
        p = a * (1 - t) + b * t - Y * (4 * t * (1 - t) * sag)
        points.append(p)
        if 0 < j < n:
            rod(p, p - Y * 0.17, 0.034, NAVY, seg=4)
            bulb(p - Y * 0.213, 0.114, LIGHTS[j % 6], 6)
    pipe(points, 0.029, NAVY, seg=4)


def village():
    for name, x, z, angle, scale, col in [
        ("ClockHouse", -9.64, -15, 0.38, 1.055, "ca4a32"),
        ("Bakery", 9.48, -14.92, -0.46, 0.94, "cf6b32"),
        ("PostOffice", 4, 16, pi + 0.35, 1, "b83130"),
        ("Lodge", -17.92, 2, 1.41, 0.96, "a84036"),
        ("Workshop", 17.34, -0.71, -1.15, 1.08, "965037"),
        ("Inn", -8.42, 16.48, 2.94, 0.72, "d36538"),
    ]:
        with batch(name + ("" if z < -8 else "_Medium" if x > 0 else "_High")), place(x, 0, z, angle, scale):
            cabin(col, x < 0)
    for side, title in [(-1, "West"), (1, "East")]:
        with batch(title + "Pines"):
            fir(side * 14.34, -10.82, 5.68, True)
            fir(side * 5.27, -15.15, 4.34)
            with detail("Medium"):
                fir(side * 16.34, -15.76, 6.73)
                fir(side * 6.5, -12.82, 2.98)
        with batch(title + "Fair"):
            festoon(V([side * 0.25, 3.99, -13.22]), V([side * 8.53, 4.31, -14.21]), 1.62, 16)
            festoon(V([side * 10.46, 3.93, -12.97]), V([side * 14.38, 4.39, -10.82]), 1.12, 9)
        with batch(title + "Copse_Medium"):
            fir(side * 13.75, 5.37, 5.33, True)
            fir(side * 15.36, 8.94, 4.82)
            fir(side * 13.89, -4.12, 3.62)
        with batch(title + "Spruce_High"):
            fir(side * 10.18, 13.52, 5.38, True)
            fir(side * 7.47, 14.94, 3.8)
            fir(side * 18.16, 12.04, 5.13)
    with batch("NorthFir"):
        fir(-2.36, 14.47, 5.63, True)
        fir(0, 16.22, 4.76)


def snowman():
    ball((0, 0.88, 0), (0.987, 1.004, 0.94), SNOW, FROST, 16, 10)
    ball((0, 2.185, 0), (0.753, 0.706, 0.729), SNOW, FROST, 16, 10)
    for side in [-1, 1]:
        ball((side * 0.254, 2.309, 0.684), (0.09, 0.134, 0.06), INK, SATIN)
        ball((side * 0.254 - 0.019, 2.368, 0.736), 0.03, CREAM, BULB, 5, 3)
        ball((side * 0.426, 2.14, 0.591), (0.136, 0.063, 0.066), "ff8490", SATIN)
        rod((side * 0.69, 1.1, 0), (side * 1.44, 1.78, 0), [0.084, 0.051], WOOD)
        rod((side * 1.195, 1.54, 0), (side * 1.24, 1.89, 0), 0.053, WOOD)
        rod((side * 1.195, 1.54, 0), (side * 1.55, 1.526, 0), 0.056, WOOD)
    rod((0, 2.165, 0.662), (0.098, 2.185, 1.148), [0.139, 0.014], "ff7414", SATIN, 10)
    for i in range(-2, 3):
        ball((i * 0.107, 1.943 + 0.024 * i * i, 0.692), 0.045, INK, MATTE, 6, 4)
    for y in [0.52, 0.872, 1.188]:
        ball((0.093, y, 0.944 - abs(y - 0.87) * 0.2), 0.095, INK, SATIN)
    g.lathe(
        Y * 1.635, [(-0.19, 0.53), (-0.14, 0.736), (0, 0.786), (0.14, 0.703), (0.18, 0.51)], RED, SATIN, 16
    )
    pipe(
        [
            (-0.293, 1.658, 0.65),
            (-0.41, 1.52, 0.66),
            (-0.37, 1.22, 0.842),
            (-0.47, 1.02, 0.863),
            (-0.602, 0.97, 0.813),
        ],
        0.147,
        RED,
        seg=8,
    )
    rod((-0.368, 1.31, 0.79), (-0.39, 1.24, 0.828), 0.154, HONEY, SATIN, 8)
    g.lathe(
        Y * 2.764,
        [(0, 0.06), (0, 0.875), (0.096, 0.884), (0.113, 0.56), (0.746, 0.612), (0.79, 0.53), (0.79, 0)],
        NAVY,
        SATIN,
        16,
        rotation=rot(Z, 0.123),
    )
    g.lathe(Y * 2.764, [(0.119, 0.582), (0.316, 0.598)], RED, SATIN, 16, rotation=rot(Z, 0.123))
    with detail("Medium"):
        drift((-0.095, 3.51, 0), (0.61, 0.148, 0.596))
        holly(V([0.31, 3.012, 0.496]), 0.31)


def holly(p, r):
    for s in [-1, 1]:
        ball(p + V([s * 0.697, 0.41, 0]) * r, V([0.99, 0.369, 0.18]) * r, PINE, LEAF, 7, 4, rot(Z, s * 0.574))
    for offset in [(-0.28, 0.04, 0.24), (0.236, 0.08, 0.24), (-0.013, -0.26, 0.29)]:
        ball(p + V(offset) * r, 0.289 * r, RED, METAL, 6, 4)


def reindeer():
    for s in [-1, 1]:
        for t in [-1, 1]:
            p = V([s * 0.321, 0, t * 0.397])
            rod(p + Y * 0.18, p + Y * 1.19, [0.114, 0.171], "a74c26", seg=8)
            ball(p + Y * 0.167 + Z * 0.048, (0.166, 0.189, 0.209), DARK, SATIN)
        ball((s * 0.41, 1.28, 0), (0.16, 0.32, 0.49), "bf6134", MATTE)
    ball((0, 1.22, 0), (0.58, 0.57, 0.895), "c06731", MATTE, 12, 7)
    ball((0, 1.329, -0.815), (0.186, 0.178, 0.263), CREAM, FROST)
    rod((0, 1.31, 0.43), (0, 2.07, 0.629), [0.412, 0.319], WOOD, seg=11)
    ball((0, 1.365, 0.709), (0.342, 0.493, 0.279), CREAM, MATTE)
    g.lathe((0, 1.62, 0.537), [(0, 0.43), (0.17, 0.428)], RED, SATIN, 12)
    ball((0, 1.572, 0.962), 0.167, GOLD, METAL)
    ball((0, 2.22, 0.672), (0.69, 0.663, 0.613), "db7535", MATTE, 14, 9)
    ball((0, 2.054, 1.054), (0.479, 0.344, 0.39), CREAM, MATTE, 12, 7)
    ball((0, 2.195, 1.349), (0.207, 0.171, 0.174), RED, METAL, 11, 7)
    sprite((0, 2.219, 1.512), 0.413, "ff3631")
    for s in [-1, 1]:
        b = rot(Z, s * 0.55)
        ball((s * 0.71, 2.48, 0.633), (0.361, 0.175, 0.135), "cc6432", MATTE, b=b)
        ball((s * 0.721, 2.48, 0.709), (0.267, 0.104, 0.086), "ffb67d", MATTE, b=b)
        ball((s * 0.319, 2.309, 1.167), (0.087, 0.142, 0.059), INK, SATIN)
        ball((s * 0.318 - 0.022, 2.36, 1.216), 0.031, SNOW, BULB, 6, 3)
        ball((s * 0.493, 2.186, 1.077), (0.094, 0.055, 0.053), "ff866d")
        horn = V([s * 0.314, 2.659, 0.556])
        for start, end, r in [
            ((0, 0), (0.139, 0.472), 0.102),
            ((0.139, 0.472), (0.06, 0.757), 0.085),
            ((0.111, 0.318), (0.526, 0.52), 0.079),
            ((0.526, 0.52), (0.591, 0.753), 0.065),
        ]:
            q = horn + V([end[0] * s, end[1], 0])
            rod(horn + V([start[0] * s, start[1], 0]), q, r, DARK)
            ball(q, r, DARK, MATTE, 6, 3)
    with detail("High"):
        holly(V([-0.46, 2.746, 0.742]), 0.219)
        pipe([(-0.13, 1.981, 1.427), (0, 1.937, 1.423), (0.13, 1.981, 1.427)], 0.019, DARK)
        for s in [-1, 1]:
            for j in range(3):
                ball((s * 0.548, 1.47, -0.32 + j * 0.19), 0.059, CREAM)


def sleigh():
    for s in [-1, 1]:
        x = s * 0.678
        for t in [-1, 1]:
            rod((x, 0.163, t * 0.756), (x, 0.71, t * 0.53), 0.072, GOLD, METAL)
        pts = [(x, 0.306, -1.684), (x, 0.163, -1.339), (x, 0.149, 1.161)]
        pts.extend((x, 0.567 - 0.416 * cos(a), 1.17 + 0.528 * sin(a)) for a in np.linspace(0, pi * 1.55, 12))
        pipe(pts, 0.084, HONEY, METAL, X, 7)
        # Raised rear, lowered seat, rolled toe.
        rim = V(
            [
                (x, 2.11, -1.451),
                (x, 1.96, -1.011),
                (x, 1.413, -0.601),
                (x, 1.237, -0.226),
                (x, 1.16, 0.48),
                (x, 1.485, 1.027),
                (x, 1.552, 1.28),
            ]
        )
        bottom = V([(x, 0.59, p[2] * 0.85) for p in rim])
        g.grid(V([bottom, rim]), RED, SATIN)
        pipe(rim, 0.082, GOLD, METAL, X, 7)
        pipe(bottom, 0.068, GOLD, METAL, X, 6)
        for j in range(3):
            g.star((x + s * 0.029, 0.88, -0.65 + 0.546 * j), 0.143, GOLD, METAL)
    box((0, 0.713, 0), (1.38, 0.256, 2.16), WINE)
    box((0, 1.337, -1.302), (1.34, 1.48, 0.132), WINE, SATIN, rot(X, -0.194))
    box((0, 1.069, 1.145), (1.343, 0.982, 0.172), RED, SATIN, rot(X, 0.19))
    rod((-0.739, 1.553, 1.246), (0.739, 1.553, 1.246), 0.105, GOLD, METAL, 8)
    bow(V([0, 1.29, 1.376]), 0.31, HONEY)
    gift(0.19, 0.8, -0.49, 1.051, 3)
    gift(-0.282, 1.92, -0.58, 0.63, 0, 0.36)
    gift(0.352, 1.63, -0.72, 0.64, 2, -0.26)
    gift(-0.137, 0.824, 0.525, 0.786, 1, 0.22)


def cane(x, z, h, yaw):
    with place(x, 0, z, yaw, h):
        pts = [(0, 0, 0)] + [
            (0.171 - 0.171 * cos(a), 0.85 + 0.171 * sin(a), 0) for a in np.linspace(0, pi * 1.08, 14)
        ]
        g.tube(pts, 0.067, RED, CANE, 9, 6.5)
        ball(pts[-1], 0.066, CREAM, SATIN, 7, 4)
        with detail("Medium"):
            bow(V([0, 0.619, 0.083]), 0.151, RED)


def lantern():
    g.lathe(
        [0, 0, 0],
        [
            (0, 0.296),
            (0.09, 0.318),
            (0.265, 0.215),
            (0.451, 0.195),
            (0.529, 0.105),
            (2.1, 0.085),
            (2.187, 0.239),
            (2.244, 0.322),
        ],
        NAVY,
        METAL,
        8,
    )
    for y, r in [(0.49, 0.212), (1.89, 0.127), (2.192, 0.29)]:
        g.lathe([0, y, 0], [(0, r), (0.096, r)], GOLD, METAL, 9)
    g.lathe([0, 2.236, 0], [(0, 0.292), (0.662, 0.41)], HONEY, WINDOW, 6)
    for a in np.arange(6) * tau / 6:
        d = sin(a) * X + cos(a) * Z
        rod(d * 0.296 + Y * 2.236, d * 0.421 + Y * 2.913, 0.036, NAVY, seg=4)
    g.lathe([0, 2.883, 0], [(0, 0.473), (0.082, 0.511), (0.331, 0.123)], NAVY, METAL, 8)
    drift((0, 3.08, 0), (0.414, 0.158, 0.414), 8)
    ball((0, 3.234, 0), 0.12, GOLD, METAL)
    sprite((0, 2.582, 0), 1.49, "ff982e")
    with detail("Medium"):
        bow(Y * 1.87 + Z * 0.148, 0.317, RED)


def foreground():
    with batch("Frosty"), place(-10.84, 0, -1.865, 0.54, 1.092):
        snowman()
    with batch("Dasher"), place(10.441, 0, -0.073, -0.716, 1.049):
        reindeer()
    with batch("Sleigh"), place(12.332, 0, -3.38, -0.966, 1.21):
        sleigh()
    for s, side in [(-1, "West"), (1, "East")]:
        with batch(side + "Gate"):
            with place(s * 9.95, 0, -7.96, -s * 0.44, 1.153):
                lantern()
            cane(s * 12.207, -6.944, 3.683, 0.38 if s < 0 else pi - 0.34)
        with batch(side + "Corner"):
            cane(s * 10.27, 3.464, 2.66, 0.278 if s < 0 else pi - 0.34)
            with detail("Medium"), place(s * 11.39, 0, 1.696, -s * 0.45, 0.873):
                lantern()
        with batch(side + "Parcels"):
            for j, (x, z, w) in enumerate(
                [
                    (9.93, -5.88, 0.9),
                    (10.89, -5.62, 0.7),
                    (10.3, 2.223, 0.96),
                    (9.974, 4.804, 0.825),
                    (9.963, 6.449, 1.17),
                    (8.845, 9.676, 1.24),
                    (6.539, 9.959, 0.94),
                    (5.487, 9.854, 0.669),
                    (6.77, -10.285, 0.791),
                ]
            ):
                gift(x * s, 0, z, w, j + (3 if s < 0 else 0), rnd(-0.55, 0.55))
            with detail("Medium"):
                for j, (x, z, w) in enumerate(
                    [
                        (10.195, 1.243, 0.642),
                        (10.901, 4.484, 0.78),
                        (10.986, 5.919, 1.32),
                        (9.865, 7.585, 0.593),
                        (7.778, 9.68, 0.753),
                        (5.932, -10.538, 0.614),
                    ]
                ):
                    gift(x * s, 0, z, w, j, rnd(-0.6, 0.6))
        with batch(side + "Drifts"):
            for i in range(12):
                drift(
                    (s * rnd(12.12, 13.26), -0.193, i * 1.67 - 8.5),
                    (rnd(1, 1.86), rnd(0.39, 0.91), rnd(1.3, 2.31)),
                )
            for i in range(8):
                drift((s * i * 1.34, -0.22, rnd(11.05, 11.86)), (1.61, rnd(0.54, 0.91), 1.04))
            with detail("High"):
                for i in range(27):
                    z = rnd(-9.89, 9.3)
                    w = rnd(0.13, 0.56)
                    drift((s * (9.506 + w + rnd(0, 0.38)), -0.029, z), (w, w * rnd(0.51, 0.91), w * 0.989), 7)


def bells(o):
    for side in [-1, 1]:
        p = o + side * 0.192 * X - Y * 0.294
        g.lathe(
            p,
            [(-0.155, 0.18), (-0.122, 0.221), (-0.08, 0.165), (0.126, 0.127), (0.176, 0.072), (0.187, 0.002)],
            GOLD,
            METAL,
            10,
            rotation=rot(Z, 0.34 * side),
        )
        ball(p - Y * 0.154 + X * side * 0.041, 0.081, WINE, METAL, 6, 4)
    bow(o, 0.383, RED)


def garland():
    # Fir rope on the snowy rail. Bells and bows are visible from both teams.
    def swag(x):
        return V([x, 0.981 + 0.164 * cos(1.64 * x), 10.28 + 0.116 * sin(x * 1.64)])

    with batch("Garland"):
        path = [swag(x) for x in np.linspace(-6.02, 6.02, 48)]
        pipe(path, 0.196, PINE, LEAF, Z, 7)
        for x in [-5.9, -3.83, 0, 3.83, 5.9]:
            rod((x, 0, 10.29), swag(x), 0.137, DARK)
            bow(swag(x) + Y * 0.139 + Z * 0.129, 0.391, RED)
        for j, x in enumerate(np.linspace(-5.74, 5.74, 33)):
            p = swag(x) + Z * 0.167
            ball(p, 0.113 if j % 2 else 0.159, RED if j % 2 else GOLD, METAL, 6, 4)
            bulb(p + X * 0.135 + Y * 0.133, 0.065, HONEY)
    with batch("Garland_Medium"):
        for j, x in enumerate(np.linspace(-5.88, 5.88, 41)):
            ball(
                swag(x) + Y * 0.05,
                (0.296, 0.17, 0.211),
                JADE if j % 2 else PINE,
                LEAF,
                7,
                4,
                rot(Z, 0.72 * sin(x * 1.64)),
            )
        for x in [-3.83, 0, 3.83]:
            bells(swag(x) + Y * 0.139 - Z * 0.2)
    with batch("Garland_High"):
        for j, x in enumerate(np.linspace(-5.88, 5.88, 23)):
            holly(swag(x) + Y * 0.17, 0.226)
            if j % 3 == 0:
                drift(swag(x) + Y * 0.214, (0.286, 0.113, 0.191), 7)


def letterbox():
    g.lathe(
        Y * 0.01,
        [
            (0, 0.53),
            (0.16, 0.52),
            (0.27, 0.436),
            (1.679, 0.436),
            (1.71, 0.5),
            (1.83, 0.5),
            (2.017, 0.311),
            (2.036, 0.05),
        ],
        RED,
        SATIN,
        16,
    )
    for y, r in [(0.226, 0.47), (1.679, 0.52)]:
        g.lathe(Y * y, [(0, r), (0.081, r)], GOLD, METAL, 16)
    drift(Y * 1.951, (0.476, 0.16, 0.49))
    box((0, 1.365, 0.417), (0.651, 0.148, 0.058), DARK)
    box((0, 1.47, 0.461), (0.715, 0.083, 0.158), GOLD, METAL)
    box((0, 0.874, 0.427), (0.56, 0.36, 0.069), CREAM)
    for s in [-1, 1]:
        rod((0, 0.854, 0.47), (s * 0.277, 1.061, 0.47), 0.019, WINE)
    ball((0, 0.854, 0.48), 0.061, RED, SATIN, 6, 4)
    holly(V([0, 1.856, 0.43]), 0.173)


def soldier():
    # Hand-painted wooden guard, with epaulettes, moustache, teeth and a drum.
    g.barrel([0, 0, 0], 0.563, 0.15, GOLD, METAL, 12)
    for s in [-1, 1]:
        rod((s * 0.163, 0.17, 0), (s * 0.163, 0.967, 0), 0.139, NAVY, seg=8)
        ball((s * 0.163, 0.26, 0.078), (0.156, 0.195, 0.219), INK, SATIN)
        rod((s * 0.399, 1.435, 0), (s * 0.474, 1.034, 0.28), 0.118, RED, SATIN, 8)
        rod((s * 0.38, 1.386, 0), (s * 0.38, 1.515, 0), 0.174, GOLD, METAL, 9)
        ball((s * 0.456, 1.043, 0.334), 0.141, CREAM)
        rod((s * 0.45, 1.018, 0.4), (s * 0.122, 1.309, 0.536), 0.029, WOOD)
        ball((s * 0.111, 1.317, 0.541), 0.049, HONEY)
    g.lathe(Y * 0.723, [(0, 0.369), (0.234, 0.292), (0.749, 0.368), (0.804, 0.231)], RED, SATIN, 12)
    g.lathe(Y * 1.462, [(0, 0.303), (0.068, 0.374), (0.642, 0.374), (0.708, 0.253)], "ffbc81", SATIN, 14)
    for s in [-1, 1]:
        ball((s * 0.135, 1.911, 0.348), (0.045, 0.073, 0.045), INK, SATIN)
        ball((s * 0.114, 1.733, 0.36), (0.155, 0.049, 0.062), DARK, SATIN, 8, 4, rot(Z, 0.133 * s))
        ball((s * 0.317, 1.697, 0.02), (0.128, 0.286, 0.176), CREAM, FROST)
    box((0, 1.645, 0.381), (0.236, 0.113, 0.027), CREAM)
    ball((0, 1.798, 0.391), (0.063, 0.089, 0.089), "ef7858")
    g.lathe(
        Y * 2.043,
        [(0, 0.516), (0.073, 0.518), (0.093, 0.411), (0.565, 0.451), (0.624, 0.43), (0.636, 0)],
        NAVY,
        SATIN,
        16,
    )
    g.lathe(Y * 2.134, [(0, 0.418), (0.086, 0.424)], GOLD, METAL, 16)
    g.star((0, 2.389, 0.448), 0.161, GOLD, METAL)
    drift(Y * 2.659, (0.439, 0.107, 0.429))
    ball(Y * 2.849, 0.164, RED, SATIN)
    for y in [1.21, 1.362]:
        rod((-0.183, y, 0.305), (0.183, y, 0.305), 0.032, GOLD, METAL)
    g.lathe((0, 0.726, 0.496), [(0, 0.377), (0.394, 0.377)], WINE, SATIN, 14)
    for y in [0.696, 1.086]:
        g.lathe((0, y, 0.496), [(0, 0.4), (0.058, 0.4), (0.074, 0)], GOLD, METAL, 14)
    pts = [
        (0.39 * sin(a), 0.776 + 0.285 * (i % 2), 0.496 + 0.39 * cos(a))
        for i, a in enumerate(np.linspace(0, tau, 17))
    ]
    pipe(pts, 0.019, CREAM, axis=Y, seg=4)


def finishing():
    garland()
    with batch("Letters_High"), place(12.92, 0, 1.56, -0.74, 1.154):
        letterbox()
    with batch("Guard_High"), place(-12.94, 0, 1.065, 0.534, 1.063):
        soldier()
    with batch("NorthFair_High"):
        festoon(V([-9.36, 3.38, 15.23]), V([-2.26, 4.25, 14.37]), 1.24, 14)
        festoon(V([-2.26, 4.25, 14.37]), V([4, 4.18, 15.25]), 1.283, 13)
    for s, name in [(-1, "West"), (1, "East")]:
        with batch(name + "Post_Medium"), place(7.256 * s, 0, 11.489, -s * 0.42 + pi, 0.874):
            lantern()
        with batch(name + "Grove_High"):
            fir(16.164 * s, 10.619, 4.11)
            fir(17.732 * s, -6.484, 4.381)
            for i in range(6):
                x = s * rnd(5.586, 11.13)
                z = rnd(-11.67, -9.91)
                drift((x, 0, z), (0.536, 0.267, 0.42), 8)
                holly(V([x, 0.259, z]), 0.241)
        with batch(name + "Baubles_High"):
            for j in range(21):
                z = rnd(-6.975, 8.484)
                x = rnd(9.881, 10.716) * s
                r = rnd(0.109, 0.231)
                ball((x, r * 0.89, z), r, [GOLD, JADE, RED][j % 3], METAL, 8, 5)
                rod((x, r * 1.69, z), (x, r * 2.085, z), r * 0.263, HONEY, METAL)
            for x, z in [(9.912, 4.067), (10.62, 7.964), (9.925, -4.92), (9.907, -1.494), (8.114, 9.984)]:
                holly(V([s * x, 0.317, z]), 0.345)
                drift((s * x, 0, z), (0.418, 0.287, 0.427))


def delivery():
    """A second sleigh in the sky. Local +X is the direction of travel."""
    with batch("Delivery_High"), place(0, 5.92, -32):
        for s in [-1, 1]:
            z = s * 0.365
            for x in [-0.62, 0.55]:
                rod((x, 0, z), (x, 0.369, z), 0.044, GOLD, FLIGHT)
            pipe(
                [
                    (-1.08, 0.129, z),
                    (-0.869, 0, z),
                    (0.91, 0, z),
                    (1.124, 0.085, z),
                    (1.186, 0.282, z),
                    (1.056, 0.338, z),
                ],
                0.048,
                HONEY,
                FLIGHT,
            )
        ball((0.129, 0.886, 0), (0.472, 0.574, 0.432), RED, FLIGHT)
        ball((-0.629, 0.818, 0), (0.466, 0.541, 0.499), WOOD, FLIGHT)
        ball((-0.677, 1.318, 0), (0.16, 0.154, 0.15), WOOD, FLIGHT)
        ball((0.234, 1.52, 0), 0.357, "ffb87b", FLIGHT)
        ball((0.452, 1.373, 0), (0.24, 0.354, 0.35), CREAM, FLIGHT)
        ball((0.557, 1.569, 0), 0.122, "ff9162", FLIGHT)
        g.lathe((0.222, 1.695, 0), [(0, 0.418), (0.048, 0.439), (0.133, 0.413)], CREAM, FLIGHT, 10)
        pipe(
            [(0.22, 1.795, 0), (0.09, 2.029, 0), (-0.206, 2.063, 0), (-0.47, 1.837, 0)],
            [0.361, 0.248, 0.15, 0.022],
            RED,
            FLIGHT,
            seg=9,
        )
        ball((-0.47, 1.802, 0), 0.134, CREAM, FLIGHT)
        for s in [-1, 1]:
            z = s * 0.461
            rod((0.272, 0.839, s * 0.311), (0.721, 1.037, z), 0.127, RED, FLIGHT)
            ball((0.74, 1.061, z), 0.141, PINE, FLIGHT)
            pts = V(
                [
                    (-1.151, 1.101, z),
                    (-0.856, 0.868, z),
                    (-0.363, 0.696, z),
                    (0.617, 0.642, z),
                    (0.89, 0.935, z),
                ]
            )
            g.grid(V([pts * V([0.82, 0, 1]) + Y * 0.278, pts]), RED, FLIGHT)
            pipe(pts, 0.06, GOLD, FLIGHT)
            pipe(
                [
                    (0.725, 1.046, z),
                    (1.413, 0.777, z),
                    (2.413, 0.862, z),
                    (3.14, 1.324, z * 0.71),
                    (4.01, 1.106, z * 0.7),
                    (5.361, 1.578, z * 0.6),
                ],
                0.022,
                HONEY,
                FLIGHT,
                seg=4,
            )
        for j in range(2):
            with place(2.676 + j * 2.169, 0.94 + j * 0.27, 0):
                ball((0, 0, 0), (0.682, 0.303, 0.336), "c37442", FLIGHT)
                ball((-0.633, 0.17, 0), (0.214, 0.125, 0.158), CREAM, FLIGHT)
                rod((0.456, 0, 0), (0.631, 0.557, 0), [0.216, 0.133], WOOD, FLIGHT)
                ball((0.69, 0.591, 0), (0.301, 0.244, 0.249), "c37442", FLIGHT)
                ball((0.987, 0.54, 0), 0.092, "ff6437", BULB, 6, 4)
                for s in [-1, 1]:
                    z = s * 0.136
                    pipe(
                        [(0.568, 0.722, z), (0.431, 1.018, z), (0.171, 1.127, z), (0.085, 1.309, z)],
                        0.048,
                        DARK,
                        FLIGHT,
                    )
                    rod((0.34, 1.042, z), (0.353, 1.257, z), 0.041, DARK, FLIGHT)
                    for t in [-1, 1]:
                        p = V([t * 0.413, -0.109, z])
                        ankle = p + V([t * (0.264 + 0.169 * s), -0.26, 0])
                        pipe([p, ankle, ankle + V([t * 0.211, -0.119, 0])], 0.079, WOOD, FLIGHT)
        for j in range(36):
            t = j / 36
            g.star(
                (-1.214 - 4.2 * t, 0.45 + 0.32 * sin(t * 4.7) + rnd(-0.354, 0.354), rnd(-0.452, 0.452)),
                rnd(0.041, 0.099) * (1 - t * 0.8),
                HONEY,
                BULB,
                4,
            )


def weather():
    for j in range(1320):
        with batch("Snow" if j < 280 else "Snow_Medium" if j < 660 else "Snow_High"):
            sprite((rnd(-23, 23), rnd(0, 12), rnd(-23, 23)), rnd(0.017, 0.064), SNOW, 2)


def main():
    mountains()
    centerpiece()
    village()
    foreground()
    finishing()
    delivery()
    weather()
    world = {k: g.assemble(parts) for k, parts in g.groups.items() if parts}
    g.HIGH = {k for k in world if k.endswith("_High")}
    g.MEDIUM = {k for k in world if k.endswith("_Medium")}
    for hidden in [g.HIGH | g.MEDIUM, g.HIGH, set()]:
        print(sum(len(m[5]) for k, m in world.items() if k not in hidden), "triangles")
    if "--count" in sys.argv:
        print({k: len(m[5]) for k, m in world.items() if len(m[5]) > 200})
        return
    with TemporaryDirectory(dir=OUT.parent) as tmp:
        g.OUT = Path(tmp)
        # Never bake smoke, particles or flares into the contact shadows.
        fx = {k: world.pop(k) for k in list(world) if k.startswith("Fx")}
        airborne = world.pop("Delivery_High")
        airborne.extend((np.ones_like(airborne[4]), np.ones_like(airborne[4])))
        g.bake(world)
        for m in fx.values():
            m.extend((np.ones_like(m[4]), np.abs(m[3][:, 0])))
        g.export({**world, "Delivery_High": airborne, **fx})
        (g.OUT / "sugar_valley.glb").replace(OUT / "village.glb")
        (g.OUT / "visibility.png").replace(OUT / "visibility.png")


if __name__ == "__main__":
    main()
