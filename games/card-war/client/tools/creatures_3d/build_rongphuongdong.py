"""Rồng Phương Đông, the long confectionery dragon.

blender -b -t 6 --python-exit-code 1 -P build_rongphuongdong.py -- <source directory>
The profile is drawn at the scale of the turnaround. X is measured from the
front midline, depth and height from the top left of the side panel.
"""

import sys
from bisect import bisect_right
from math import atan2, cos, degrees, pi, sin
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from candy_sculpt import (
    FRONT,
    SIDES,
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
    weights,
)

PINK = "ff94ac"
LIGHT = "ffd2de"
BISCUIT = "edaa63"
DOUGH = "bf6a3e"
FUDGE = "713632"
MARSHMALLOW = ("ffe6ae", "ffafc8", "fff6db", "ffdca0", "ffafc8", "a9e6f3", "ffecc1")
HEAD = "Head"
JAW = "Jaw"


def pt(x, depth, down):
    return V((x, depth - 503, 592 - down))


def stroke(g, points, *args, **kwargs):
    g.tube([pt(*p) for p in points], *args, **kwargs)


class Dragon(Candy):
    def _material(self, mesh):
        super()._material(mesh)
        # Paint a free strip of this model's atlas. Keeping the banding
        # in UVs lets the game simplify even very thin curved limbs.
        nodes = mesh.materials[0].node_tree.nodes
        image = next(node.image for node in nodes if node.type == "TEX_IMAGE")
        w, h = image.size
        pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
        pixels[: int(h * 0.044), :, :3] = 1
        pixels[: int(h * 0.044), np.arange(w) * 8 % w < w * 0.43, :3] = [0.57, 0.46, 0.44]
        image.pixels.foreach_set(pixels.ravel())
        image.pack()

    def wafer_stick(self, path, radii, bone):
        first = len(self.pts)
        self.tube(path, radii, "edb374", bone, 10, 3, stripe=19)
        for i in range(first, len(self.pts)):
            self.uv[i] = (self.uv[i][0], 0.021)


class Spine:
    """Arc length keeps the side tiles spaced evenly around both tight bends."""

    def __init__(self, g):
        profile = [
            (443, 239, 25),
            (493, 231, 27),
            (530, 251, 29),
            (550, 292, 28),
            (537, 346, 27),
            (500, 376, 27),
            (450, 406, 28),
            (424, 445, 29),
            (426, 485, 29),
            (447, 509, 29),
            (485, 513, 27),
            (519, 493, 24),
            (552, 460, 23),
            (583, 451, 22),
            (605, 471, 21),
            (620, 503, 19),
            (647, 517, 16),
            (673, 502, 14),
            (682, 472, 11),
            (676, 435, 9),
            (685, 406, 6),
        ]
        self.centers = spline([pt(0, d, v) for d, v, r in profile], 12)
        self.radii = spline([r for d, v, r in profile], 12)
        self.dist = [0]
        for a, b in zip(self.centers, self.centers[1:]):
            self.dist.append(self.dist[-1] + (a - b).length)
        self.length = self.dist[-1]
        # Parent the neck towards the head and the tail towards its tip.
        self.joints = [
            (0, HEAD),
            (78, "Nape"),
            (169, "Neck"),
            (247, "Breast"),
            (334, "Body"),
            (420, "Belly"),
            (526, "Hip"),
            (601, "Tail"),
            (690, "Curl"),
            (self.length - 25, "Tassel"),
        ]
        for i in (4, 3, 2, 1, 0, 5, 6, 7, 8, 9):
            d, name = self.joints[i]
            if i == 4:
                g.bone(name, "Root", self.frame(d)[0])
            else:
                prev, parent = self.joints[i + (1 if i < 4 else -1)]
                g.bone(name, parent, self.frame(0.48 * d + 0.52 * prev)[0])

    def frame(self, d):
        i = min(len(self.centers) - 2, max(0, bisect_right(self.dist, d) - 1))
        a, b = self.centers[i : i + 2]
        u = (d - self.dist[i]) / (self.dist[i + 1] - self.dist[i])
        t = (b - a).normalized()
        n = V((0, -t.z, t.y))
        return a.lerp(b, u), t, n, self.radii[i] * (1 - u) + self.radii[i + 1] * u

    def skin(self, d):
        for (a, first), (b, second) in zip(self.joints, self.joints[1:]):
            if d <= b:
                return weights(first, second, (d - a) / (b - a))
        return "Tassel"

    def coils(self, g):
        # Marshmallow ribs share loops along the entire length of the dragon.
        rows = []
        bands = 44
        for i in range(bands):
            for u, bulge in [(0, 0.91), (0.18, 0.99), (0.51, 1.026), (0.82, 0.99)]:
                dist = self.length * (1 - (1 - (i + u) / bands) ** 1.2)
                p, _, n, r = self.frame(dist)
                row = []
                for a in angles(14):
                    side, up = cos(a), sin(a)
                    c = tint(MARSHMALLOW[i % 7], "f57ea4", smooth((up + 0.25) * 1.5))
                    c = tint(c, "a64b41", 0.26 if not u else 0.0)
                    row.append(g.point(p + (side * X + up * n) * (r * bulge), c, self.skin(dist)))
                rows.append(row)
        g.loft(rows)

    def armor(self, g):
        # The broad faces are almost parallel to the sagittal plane.
        tiles = [73, 125, 178, 232, 284, 335, 388, 438, 481, 525, 566, 607, 645, 680, 711, 736, 757, 775]
        for i, d in enumerate(tiles):
            if d > self.length - 12:
                break
            p, t, n, r = self.frame(d)
            size = min(40, r * 1.52)
            wafer = i in (1, 4, 6, 9, 12)
            bone = self.skin(d)
            turn = rotation(x=degrees(atan2(t.z, t.y)))
            for s, _ in SIDES:
                outward = s * X
                center = p + n * r * 0.08 + outward * (r - 0.65)
                rot = turn @ rotation(y=s * 90)
                # Vanilla wafer or stepped, glossy milk chocolate.
                if wafer:
                    g.box(center, (size * 1.12, size, 0.43 * r), 3.3, DOUGH, bone, rot)
                    g.box(
                        center + outward * (0.19 * r),
                        (size * 1.07, 0.96 * size, 0.22 * r),
                        2.6,
                        "ffca76",
                        bone,
                        rot,
                        lambda q, size=size: pastry(q.x, q.y, size * 0.31),
                    )
                else:
                    g.box(center, (size * 1.10, size, 0.49 * r), 3, FUDGE, bone, rot)
                    g.box(
                        center + outward * (0.21 * r),
                        (0.90 * size, 0.83 * size, 0.28 * r),
                        2.9,
                        "a5593c",
                        bone,
                        rot,
                    )
        # Cookie clasp and the central wafer stick.
        stroke(
            g,
            [(0, 406, 418), (0, 393, 440), (0, 394, 480), (0, 406, 506)],
            [2.8, 3.8, 3.8, 3],
            DOUGH,
            "Body",
            8,
            2,
        )
        g.box(pt(0, 399, 464), (67, 27, 50), 6, FUDGE, "Body")
        # Scalloped butter biscuit, with four rows of pressed dots.
        rows = []
        for scale, depth, paint in [
            (0.95, 389, DOUGH),
            (1, 383, "e8a557"),
            (0.96, 379, "ffce80"),
            (0.78, 378, "ffd088"),
        ]:
            row = []
            for k in range(4):
                for i in range(16):
                    u = i / 16
                    p = 23.2 - 1.25 * cos(u * 16 * pi)
                    q = rotation(y=90 * k) @ V(((2 * u - 1) * 22, 0, p))
                    row.append(
                        g.point(pt(0, depth, 464) + q * scale, paint, "Body", pastry(q.x, q.z, 11, True))
                    )
            rows.append(row)
        g.loft(rows)


# Tilt the ring back a little, so the chin leads the forehead in profile.
FACE = rotation(x=-22)
CENTER = pt(0, 421, 252)


def face_point(x, d, h):
    return CENTER + FACE @ V((x, d, h))


def doughnut(g):
    # A real annulus, with a toasted inside, golden edge and scalloped icing.
    rings = [
        (16, -12, "2d1424"),
        (17, -25, "50222d"),
        (19, -29, DOUGH),
        (21, -31, "cb495a"),
        (24, -31, PINK),
        (39, -31, "ffadc1"),
        (53, -28, PINK),
        (62, -21, "ff8ba5"),
        (66, -11, "f26288"),
        (65, -8, "be4556"),
        (65, -6, "ffbe6a"),
        (64, 9, "e89446"),
        (56, 20, DOUGH),
        (35, 23, "a24c30"),
        (19, 15, "71302c"),
        (16, 8, "42202b"),
    ]
    rows = []
    for i, (r, d, col) in enumerate(rings):
        row = []
        for a in angles(48):
            wave = 2.6 * sin(9 * a + 0.8) + 1.9 * cos(15 * a + 0.45)
            f = 1 if 7 <= i <= 10 else 0.28
            radius = r + (0.34 if i < 5 else 0.66) * wave * f
            c = tint(col, "ffd6dd", 0.34 * max(0, sin(a))) if 4 <= i <= 7 else col
            row.append(g.point(face_point(cos(a) * radius, d + wave * f, 1.055 * sin(a) * radius), c, HEAD))
        rows.append(row)
    g.loft(rows, loop=True)
    for radius, depth, c in [(17.5, -26, "a05a39"), (65, -11, "ed688a")]:
        path = []
        for a in angles(48):
            r = radius + 0.65 * sin(9 * a + 0.8) + 0.47 * cos(15 * a + 0.45)
            d = depth + (2.6 * sin(9 * a + 0.8) + 1.9 * cos(15 * a + 0.45)) * (1 if radius > 50 else 0.19)
            path.append(face_point(cos(a) * r, d, sin(a) * r * 1.055))
        g.tube(path, 2.25, c, HEAD, 6, loop=True)
    g.egg(face_point(0, -12, 0), (18, 3, 20), "20101e", HEAD, 16, 6, FACE)


def eyes(g):
    for s, side in SIDES:
        # The blue eye belongs on the viewer's left, the amber on the right.
        center = face_point(41 * s, -28, 12)
        eye = g.bone("Eye." + side, HEAD, center, 10)
        rot = rotation(x=-7, z=s * 17)

        def pupil(x, d, h, center=center, rot=rot):
            return center + rot @ V((x, -d, h))

        g.egg(center, (18, 8.6, 18.5), "753242", eye, 20, 12, rot)
        g.egg(pupil(0, 1.7, 0), (16.8, 10.7, 17.2), "fffaff", eye, 22, 13, rot)
        iris, edge = ("43caff", "215585") if s < 0 else ("ffbd21", "bf5815")
        g.egg(pupil(3 * s, 12, 2), (6.15, 1.95, 6.6), edge, eye, 14, 8, rot)
        g.egg(pupil(3 * s, 12.9, 2), (5.2, 1.7, 5.55), iris, eye, 14, 8, rot)
        g.egg(pupil(3 * s - 1.4, 14.4, 4.1), 2.35, "ffffff", eye, 9, 6, rot)
        brow = [
            face_point(s * x, d, h)
            for x, d, h in [(21, -29, 34), (28, -31, 40), (41, -28, 41), (53, -22, 35), (56, -17, 29)]
        ]
        g.tube(brow, [1, 5.1, 5, 3.1, 0.45], LIGHT, HEAD, 9, 3)
        g.tube([brow[1], brow[2] + Z * 5, brow[3] + Z * 4], [3, 3.4, 0.4], LIGHT, HEAD, 7, 3)
        # Candy corn ears.
        start = pt(55 * s, 429, 210)
        delta = V((25 * s, 29, 26))
        g.tube(
            [start + delta * t for t in (0, 0.18, 0.42, 0.55, 0.82, 0.95, 1)],
            [12, 15, 13, 11, 6, 3, 0.8],
            lambda t, a: "ffbd1b" if t < 0.4 else ("ff761d" if t < 0.73 else "fff8e0"),
            HEAD,
            13,
        )
    for x, h, dx, dz, c in [
        (-13, 30, 8, 3, "ffab1e"),
        (9, 34, 6, 7, "64dcd6"),
        (-45, -17, 6, 8, "53d0fd"),
        (31, -13, 3, 9, "44c7ef"),
        (45, -15, 9, 4, "5ee9cd"),
        (-57, -9, 6, 5, "ff9c32"),
        (54, -9, 6, 4, "ffde49"),
        (-27, -15, -5, 6, "c63458"),
    ]:
        g.sprinkle(face_point(x, -30 if abs(x) < 51 else -25, h), FACE @ V((dx, 0, dz)), c, HEAD, 2.2)


def snout(g):
    # Cheeks flow out into the two lobes of the snout.
    stroke(
        g,
        [(0, 410, 278), (0, 390, 277), (0, 364, 280), (0, 346, 281)],
        [(47, 27), (43, 22), (34, 18), (27, 14)],
        lambda t, a: tint("f57697", "ffafbf", t),
        HEAD,
        18,
        3,
        normal=Z,
    )
    g.egg(pt(0, 349, 275), (24, 17, 17), lambda q: tint(PINK, LIGHT, 0.51 + 0.51 * q.z), HEAD, 19, 12)
    g.egg(pt(-4, 335, 266), (5.2, 1.5, 2.5), "ffe5e2", HEAD, 10, 6, rotation(x=-28))
    for s, _ in SIDES:
        g.egg(pt(s * 21, 351, 281), (18, 15, 16), "ff9bb0", HEAD, 16, 9)
        g.egg(pt(s * 21, 338, 278), (7, 3, 5.6), "863546", HEAD, 13, 8, rotation(y=-24 * s, z=22 * s))
        g.egg(pt(s * 21, 337, 280), (5.5, 2.4, 3.8), "421727", HEAD, 12, 7, rotation(y=-24 * s, z=22 * s))
        stroke(
            g,
            [
                (s * 2, 339, 289),
                (s * 12, 340, 293),
                (s * 26, 342, 292),
                (s * 38, 349, 285),
                (s * 44, 354, 278),
            ],
            [3.8, 6.8, 5.8, 3.5, 0.5],
            LIGHT,
            HEAD,
            9,
            3,
        )
        # Big front fangs with a slight inward hook.
        stroke(
            g,
            [(s * 19, 352, 293), (s * 19, 353, 300), (s * 18, 355, 309), (s * 17, 358, 312)],
            [5.8, 6.2, 4.2, 1.6],
            WHITE,
            HEAD,
            11,
            2,
        )
    g.bone(JAW, HEAD, pt(0, 427, 282))
    # Sweeping lower jaw, a dark mouth lining, and short sugar teeth.
    stroke(
        g,
        [(0, 430, 283), (0, 416, 293), (0, 398, 312), (0, 382, 333), (0, 369, 338), (0, 361, 336)],
        [(12, 34), (11, 34), (7, 28), (6, 26), (5, 24), (4, 18)],
        BISCUIT,
        JAW,
        16,
        3,
        normal=X,
    )
    stroke(
        g,
        [(0, 424, 277), (0, 406, 286), (0, 390, 302), (0, 380, 321), (0, 365, 331)],
        [(14, 30), (12, 30), (9, 26), (8, 24), (4, 20)],
        "682335",
        JAW,
        14,
        3,
        normal=X,
    )
    for i in [-1, 0, 1]:
        g.egg(pt(8 * i, 365, 329), (4, 4.5, 4), "fff7d3", JAW, 9, 6)
    for s, _ in SIDES:
        stroke(g, [(s * 17, 366, 333), (s * 17, 364, 327), (s * 17, 363, 321)], [5, 4, 1.8], WHITE, JAW, 9, 2)
    # Tongue hangs to the character's left.
    g.bone("Tongue", JAW, pt(14, 389, 310))
    stroke(
        g,
        [
            (0, 400, 304),
            (12, 390, 309),
            (23, 381, 311),
            (31, 379, 318),
            (34, 383, 330),
            (34, 385, 334),
            (34, 386, 336),
        ],
        [(7, 8), (10, 8), (11, 8), (10, 8), (8, 6), (5, 4), (1, 1)],
        lambda t, a: tint("b7274e", "ff7374", t + 0.24),
        "Tongue",
        12,
        3,
        normal=Y,
    )
    stroke(
        g,
        [(15, 383, 308), (25, 373, 310), (31, 372, 318), (34, 377, 327)],
        [1, 1.4, 1, 0.4],
        "cb3951",
        "Tongue",
        6,
        2,
    )


def candy_canes(g):
    for s, side in SIDES:
        # Branching peppermint sticks. A rounded cap ends each stripe.
        for branch in (False, True):
            path = (
                [(37, 449, 174), (39, 458, 161), (36, 469, 150), (36, 474, 140), (36, 475, 137)]
                if branch
                else [
                    (34, 426, 202),
                    (36, 435, 183),
                    (43, 449, 168),
                    (54, 475, 157),
                    (57, 489, 140),
                    (56, 491, 129),
                    (55, 491, 124),
                ]
            )
            r = 4.4 if branch else 6.1
            stroke(
                g,
                [(s * x, y, z) for x, y, z in path],
                [r] * (len(path) - 2) + [r * 0.91, 0.8],
                WHITE,
                HEAD,
                10,
                3,
                stripe=16,
            )
        g.egg(pt(37 * s, 369, 278), (6, 7, 6), "ab4050", HEAD, 10, 7)
        joint = g.bone("Whisker." + side, HEAD, pt(37 * s, 366, 278))
        stroke(
            g,
            [
                (35 * s, 367, 278),
                (50 * s, 374, 279),
                (69 * s, 389, 292),
                (88 * s, 405, 301),
                (108 * s, 426, 296),
                (115 * s, 441, 282),
                (101 * s, 447, 261),
                (101 * s, 440, 249),
                (110 * s, 431, 246),
                (116 * s, 427, 249),
            ],
            [4.4, 4.1, 3.6, 3.4, 3.15, 3, 2.75, 2.6, 2.35, 0.7],
            WHITE,
            joint,
            8,
            3,
            stripe=21,
        )


def legs(g):
    claws = ["ec6d98", "51c6f3", "ff9541", "98cf4b"]
    for s, side in SIDES:
        # One forepaw reaches out as in the reference. Three feet bear weight.
        for front in (True, False):
            shoulder = pt(30 * s, 444 if front else 601, 501 if front else 481)
            raised = front and s < 0
            if raised:
                bend, wrist, palm = (
                    pt(s * x, d, v) for x, d, v in [(57, 416, 508), (58, 381, 494), (69, 368, 489)]
                )
            elif front:
                bend, wrist, palm = (
                    pt(s * x, d, v) for x, d, v in [(58, 440, 544), (58, 409, 550), (59, 391, 566)]
                )
            else:
                # The knee leads the hip, the hock trails it, and the foot
                # comes forward again. Stagger the pair without reversing either.
                stride = 8 * s
                bend = pt(50 * s, 574 + stride, 519)
                wrist = pt(53 * s, 627 + stride, 544)
                palm = pt(54 * s, 596 + stride, 569)
            leg = ("Arm." if front else "Leg.") + side
            forearm = g.bone(leg, "Body" if front else "Hip", shoulder, 24)
            paw = g.bone(("Paw." if front else "Foot.") + side, forearm if raised else "Root", wrist, 16)

            def skin(p, forearm=forearm, paw=paw, shoulder=shoulder):
                return weights(forearm, paw, ((p - shoulder).length - 22) / 23)

            g.egg(shoulder, (12, 15, 15), "ffcd83", forearm, 12, 7, uv=lambda q: pastry(q.y, q.z, 11))
            if front:
                g.wafer_stick(
                    [shoulder, bend.lerp(shoulder, 0.21), bend, bend.lerp(wrist, 0.19), wrist, palm],
                    [8, 6.5, 7.2, 6.6, 6.2, 8.2],
                    skin,
                )
            else:
                g.wafer_stick(
                    [
                        shoulder,
                        shoulder.lerp(bend, 0.74),
                        bend,
                        bend.lerp(wrist, 0.2),
                        bend.lerp(wrist, 0.8),
                        wrist,
                        wrist.lerp(palm, 0.32),
                        palm,
                    ],
                    [9, 8, 8.3, 7.5, 6.8, 7.2, 6.3, 8.8],
                    skin,
                )
            g.egg(palm, (14, 13, 10.8), BISCUIT, paw, 12, 7)
            for i in [-1, 0, 1, 2]:
                if raised:
                    d = V((s * (18 + 5 * i), -20 + 3 * i * i, 18 * i)) if i != 2 else V((-s * 2, -4, 23))
                    end = d + V((s * 2, -10, -8))
                else:
                    # Mirror only across X. All three load-bearing toes point
                    # towards the snout (-Y); only the small dewclaw faces back.
                    d = V((s * i * 14, -20 + 4 * abs(i), -7)) if i != 2 else V((s * 12, 10, -5))
                    end = d + V((s * 3, -8 if i != 2 else 4, -10))
                    if front:
                        d += FRONT * 4 - Z * 5
                        end += FRONT * 6 - Z * 8
                    end.z = -palm.z + 0.6
                nail = 0.84 * d + 0.16 * end
                g.tube(
                    [palm, palm + d * 0.55 + Z * 4, palm + d, palm + nail],
                    [6, 5.8, 5, 4.4],
                    BISCUIT,
                    paw,
                    8,
                    2,
                )
                g.tube(
                    [palm + nail, palm + (nail + end) * 0.5 + Z * 2.6, palm + end],
                    [4.4, 3.4, 0.55],
                    claws[(i + (0 if s < 0 else 1)) % 4],
                    paw,
                    8,
                    2,
                )


def floss(g, path, radii, bone, steps=3, normal=X):
    """Soft wisps with a darker root and cream-tipped trailing edge."""
    g.tube(
        path,
        radii,
        lambda t, a: tint("ef6595", "ffd3df", 0.23 + 0.75 * t + 0.17 * cos(a)),
        bone,
        9,
        steps,
        normal=normal,
    )


def mane(g, spine):
    # The two side fans spread across the back of the doughnut.
    for s, side in SIDES:
        for i, (z, reach, rise, width) in enumerate(
            [
                (192, 509, 13, 18),
                (210, 516, 11, 19),
                (231, 509, 7, 18),
                (250, 501, 5, 18),
                (269, 493, 1, 15),
                (283, 484, 4, 12),
            ]
        ):
            depth = 448 - abs(2 - i) * 4
            x = 42 + min(i, 3) * 4
            path = [
                pt(s * (x - 10), depth - 13, z + 7),
                pt(s * (x + 2), depth + 4, z - 2),
                pt(s * (x + 4), 0.54 * depth + 0.46 * reach, z - 6),
                pt(s * (x + 3), reach - 12, z - rise + 2),
                pt(s * (x + 5), reach, z - rise - 5),
            ]
            floss(g, path, [width * 0.67, width, width * 0.80, width * 0.38, 0.45], HEAD)
            g.egg(
                pt(s * (x - 11), depth + 4, z),
                (22, 24, 21),
                lambda q: tint(PINK, LIGHT, 0.4 + q.z * 0.55),
                HEAD,
                13,
                9,
            )
    # Raised central crest, two broad locks swept back from the forehead.
    for s in (-1, 1):
        floss(
            g,
            [
                pt(s * x, y, v)
                for x, y, v in [
                    (7, 409, 192),
                    (12, 416, 174),
                    (16, 437, 166),
                    (17, 455, 167),
                    (13, 467, 157),
                    (10, 464, 151),
                ]
            ],
            [7, 13, 15, 10, 4, 0.4],
            HEAD,
        )
    floss(
        g,
        [
            pt(*p)
            for p in [
                (0, 400, 195),
                (-5, 405, 180),
                (-3, 418, 167),
                (8, 435, 157),
                (11, 442, 150),
                (7, 441, 144),
            ]
        ],
        [4, 12, 13, 8, 4, 0.5],
        HEAD,
    )
    # Chin tassels follow the jaw rather than the head.
    g.bone("Beard", JAW, pt(0, 376, 335))
    for i in (-1, 0, 1):
        k = abs(i)
        floss(
            g,
            [
                pt(i * 9, 380, 334),
                pt(i * 13, 373, 345),
                pt(i * 12, 376, 357 - k * 4),
                pt(i * 8 + 4, 385, 365 - k * 7),
                pt(i * 5 + 1, 382, 375 - k * 13),
            ],
            [7, 11, 10, 5, 0.4],
            "Beard",
            normal=Y,
        )
    # Flow down the outside of the neck and up the smaller tail arch.
    for d in [
        25,
        48,
        73,
        98,
        122,
        148,
        173,
        195,
        219,
        241,
        263,
        285,
        304,
        386,
        408,
        430,
        451,
        475,
        497,
        521,
        542,
        563,
        587,
        608,
        629,
        652,
    ]:
        p, t, n, r = spine.frame(d)
        base = p + n * (r * 0.88)
        f = r / 28
        path = [
            base - t * 15 * f,
            base + n * 9 * f,
            base + (n * 16 + t * 16) * f,
            base + (n * 16 + t * 30) * f,
            base + (n * 25 + t * 37) * f,
        ]
        floss(g, path, [f * w for w in (9, 16, 12, 5, 0.45)], spine.skin(d), 2)
    # A plume of pulled sugar mounted on the final section of the tail.
    for s in [-1, 0, 1]:
        for i in range(2):
            reach = 731 + 12 * i - abs(s) * 3
            z = 402 - 23 * i + s * 7
            path = [
                pt(0, 676, 422),
                pt(s * 9, 681 + i * 5, 408 - i * 7),
                pt(s * 15, 701, z - 4),
                pt(s * 16, reach - 19, z - 2),
                pt(s * 11, reach - 9, z - 19),
                pt(s * 9 + 7, reach + 1, z - 22),
                pt(s * 9 + 10, reach + 6, z - 20),
            ]
            floss(g, path, [7, 15, 16, 11, 5, 2, 0.4], "Tassel")
    floss(
        g,
        [pt(*p) for p in [(0, 680, 418), (0, 665, 395), (0, 671, 378), (0, 687, 363), (0, 686, 351)]],
        [8, 13, 11, 6, 0.4],
        "Tassel",
    )


def ribbon(g, path, bone, width=6):
    """A single folded ribbon, with rounded edges and four longitudinal bands."""
    points = spline([pt(*p) for p in path], 4)
    rows = []
    for i, p in enumerate(points):
        t = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        twist = 0.53 * sin(i * 0.49) + 0.14
        across = V((sin(twist), 0, cos(twist)))
        normal = t.cross(across).normalized()
        across = normal.cross(t).normalized()
        row = []
        for side in [-1, 1]:
            bands = [
                (-1, "568ee2"),
                (-0.61, "47cded"),
                (-0.25, "73edb0"),
                (0.15, "ffe566"),
                (0.52, "ffb353"),
                (0.93, "ff6182"),
            ]
            for k, color in bands if side == 1 else reversed(bands):
                row.append(g.point(p + across * (k * width) + normal * (side * (1.9 - k * k)), color, bone))
        rows.append(row)
    g.loft(rows)


def streamers(g):
    ribbon(
        g,
        [
            (8, 476, 207),
            (13, 511, 202),
            (21, 536, 173),
            (13, 551, 174),
            (9, 570, 186),
            (16, 587, 182),
            (24, 599, 173),
        ],
        HEAD,
    )
    ribbon(g, [(-5, 492, 227), (6, 533, 216), (14, 562, 231), (20, 605, 211), (24, 626, 223)], "Nape", 7.7)
    ribbon(g, [(0, 570, 286), (18, 587, 291), (25, 611, 320), (31, 634, 321)], "Neck", 7)
    ribbon(g, [(0, 528, 463), (-9, 530, 421), (-11, 544, 409), (-4, 558, 411)], "Hip", 6)
    ribbon(g, [(0, 584, 437), (4, 604, 408), (12, 620, 411), (14, 638, 402)], "Hip")
    ribbon(g, [(0, 680, 425), (25, 699, 411), (31, 724, 410), (31, 748, 389), (29, 763, 389)], "Tassel", 5.5)
    for i, c in enumerate(["c03451", "da545d"]):
        stroke(
            g,
            [
                (0, 675, 423),
                (19, 692, 416),
                (29, 720, 426 + 9 * i),
                (31, 739, 421 + 16 * i),
                (35, 749 - 13 * i, 424 + 8 * i),
            ],
            [3, 3, 2.8, 2, 0.5],
            c,
            "Tassel",
            7,
            3,
        )


def pose(m):
    # Work down both chains from the sternum. The three planted paws are
    # parented to Root; skin weights absorb movement at the wrist and elbow.
    rear = m.skill + m.buff
    thrust = m.strike - 0.55 * m.wind
    wave = m.wave
    sway = m.sway
    m.body(117, (1.2 * wave + 4 * thrust - 3 * rear, 1.6 * sway, 0))
    m.key("Breast", (1.6 * wave + 10 * thrust - 6 * rear - 9 * m.hit + 13 * m.fade, 2 * sway, 0))
    m.key("Neck", (-1.8 * wave + 6 * thrust - 5 * rear + 4 * m.land, -2 * sway, 3 * sway + 9 * m.strike))
    m.key("Nape", (3 * m.breath + 4 * thrust + 5 * m.hit - 4 * m.skill, 2 * wave, 4 * sway + 14 * m.strike))
    m.key(
        HEAD,
        (
            -2 * wave - 13 * thrust + 11 * m.hit + 7 * m.fade - 13 * rear,
            4 * sway + 9 * m.hit,
            4 * sway + 10 * m.skill - 8 * m.hit + 20 * m.strike,
        ),
    )
    m.key(
        JAW,
        (3 * wave + 10 * m.wind - 17 * m.strike + 15 * m.skill + 9 * m.buff - 8 * m.hit - 14 * m.fade, 0, 0),
    )
    m.key("Beard", (-7 * wave - 12 * m.lift + 17 * m.land, 8 * sway, 0))
    m.key("Tongue", (6 * wave + 12 * m.strike - 11 * m.hit, 6 * sway, 0))
    m.key("Belly", (-1.3 * wave - 3 * thrust + 3 * rear, -1.4 * sway, 0))
    m.key("Hip", (2 * m.breath, 0, 0))
    m.key("Tail", (3 * wave + 8 * thrust + 7 * m.buff - 12 * m.hit, 0, 6 * sway + 8 * m.skill))
    m.key("Curl", (-6 * sway + 8 * m.strike - 9 * rear, 0, 9 * wave + 17 * m.skill - 15 * m.hit))
    m.key("Tassel", (9 * wave + 9 * m.wind - 10 * m.strike - 12 * m.land, 11 * sway, 9 * sway - 15 * m.skill))
    for s, side in SIDES:
        m.key(
            "Whisker." + side,
            (4 * wave - 9 * thrust, s * (4 * wave - 9 * m.land), s * (4 * sway + 15 * thrust)),
        )
    m.key("Arm.R", (-6 * wave - 22 * thrust - 17 * rear + 15 * m.hit, 2 * sway, 10 * m.wind))
    m.key("Paw.R", (-9 * wave - 13 * thrust + 10 * m.hit, 6 * wave, 9 * sway))


def build():
    g = Dragon("rongphuongdong", 0.00225, triangle_budget=12000)
    spine = Spine(g)
    spine.coils(g)
    spine.armor(g)
    doughnut(g)
    eyes(g)
    snout(g)
    candy_canes(g)
    legs(g)
    mane(g, spine)
    streamers(g)
    g.finish(pose)


if __name__ == "__main__":
    build()
