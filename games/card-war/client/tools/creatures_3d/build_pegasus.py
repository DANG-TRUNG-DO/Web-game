"""Build Thiên Mã Kẹo / Candy Pegasus for Card War.

Blender 5.3 -b --factory-startup --python build_pegasus.py [-- output_dir]
The model is authored in small confectionery units, +Z up, front toward -Y.
The optional output directory receives the editable rig. The game only needs
the GLB. Optional embreex for Blender's Python adds baked contact shading.
For a local wheel directory, add this before --python on the command line:
    --python-expr "import sys; sys.path.insert(0, '/path/to/wheels')"
"""

import itertools
import math
import random
import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rig_utils import OUT_DIR, create_armature, reset_scene

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
UNIT = 0.00269
RNG = random.Random(521)
MILK, CREAM = "fffbf3", "ffefce"
ROSE, STRAWBERRY, CANDY = "ff91ae", "ef486a", "db3545"
MINT, BLUE, LEMON = "6fc578", "46aee2", "ffd13c"
FUDGE, INK = "703223", "51252a"
PALETTE = [STRAWBERRY, LEMON, MINT, BLUE, "ff78ae"]
P, F, COLORS, WEIGHTS = [], [], [], []
BONES = []
BODY = V((0, 0, 214))
HEAD = V((-250, -88, 490))
# A tilted, three-quarter face with the eyes looking back at the viewer.
FACE = Matrix.Rotation(-0.18, 3, "Z") @ Matrix.Rotation(-0.235, 3, "X") @ Matrix.Rotation(0.158, 3, "Y")
CACHE = {}


def bone(name, parent, pivot, length=28):
    start = V(pivot) * UNIT
    BONES.append({"name": name, "parent": parent, "head": start, "tail": start + Y * length * UNIT})
    return name


def color(value):
    if isinstance(value, str):
        if value not in CACHE:
            CACHE[value] = V([c / 255 for c in bytes.fromhex(value)])
        return CACHE[value]
    return value


def tint(a, b, t):
    return color(a).lerp(color(b), max(0, min(1, t)))


def vertex(point, col, joint):
    point = V(point)
    i = len(P)
    P.append(tuple(point))
    COLORS.append(tuple(color(col)))
    WEIGHTS.append(joint(point) if callable(joint) else joint)
    return i


def connect(a, b):
    for i in range(len(a)):
        F.append((a[i - 1], a[i], b[i], b[i - 1]))


def cap(ring):
    F.append(tuple(ring))


def rings(rows, closed=True):
    for a, b in itertools.pairwise(rows):
        connect(a, b)
    if closed:
        cap(rows[0][::-1])
        cap(rows[-1])


def basis(axis, normal=Y):
    w = V(axis).normalized()
    if abs(w.dot(normal)) > 0.995:
        normal = X if abs(w.x) < 0.98 else Z
    u = normal.cross(w).normalized()
    return u, w.cross(u), w


def orb(c, size, col, joint, n=12, m=7, frame=None, shape=None):
    dims = size if hasattr(size, "__len__") else (size,) * 3
    c = V(c)
    rows = []
    for j in range(1, m):
        lat = -pi / 2 + j * pi / m
        row = []
        for k in range(n):
            a = tau * k / n
            q = V((cos(a) * cos(lat), sin(a) * cos(lat), sin(lat)))
            off = V([q[i] * dims[i] for i in range(3)])
            if shape:
                off = shape(off, q)
            p = c + (frame @ off if frame else off)
            row.append(vertex(p, col(q) if callable(col) else col, joint))
        rows.append(row)
    rings(rows, False)
    for sign, row in ((-1, rows[0]), (1, rows[-1])):
        q = Z * sign
        off = q * dims[2]
        if shape:
            off = shape(off, q)
        v = vertex(c + (frame @ off if frame else off), col(q) if callable(col) else col, joint)
        for i in range(n):
            F.append((v, row[i - 1], row[i]) if sign > 0 else (v, row[i], row[i - 1]))


def spline(points, steps):
    pts = [V(p) for p in points]
    result = []
    for i, (b, c) in enumerate(itertools.pairwise(pts)):
        a = pts[max(i - 1, 0)]
        d = pts[min(i + 2, len(pts) - 1)]
        for k in range(steps):
            t = k / steps
            result.append(b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))))
    return result + [pts[-1]]


def tube(points, radius, col, joint, n=10, steps=4, normal=Y, squash=1.0, twist=0.0):
    """Parallel-transport the section so stripes and highlights stay continuous."""
    path = spline(points, steps)
    dist = 0.0
    rows = []
    for j, p in enumerate(path):
        if j:
            dist += (p - path[j - 1]).length
        t = j / (len(path) - 1)
        u, v, _w = basis(path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)], normal)
        normal = v
        r = radius(t) if callable(radius) else radius
        row = []
        for i in range(n):
            a = tau * i / n
            theta = a + twist * dist
            pt = p + r * (u * cos(theta) + v * sin(theta) * squash)
            row.append(vertex(pt, col(t, a, dist) if callable(col) else col, joint))
        # Match the nearest radial samples between rings. A fast helical
        # stripe should not twist the actual surface into saw teeth.
        if twist:
            skip = round(twist * dist * n / tau) % n
            row = row[-skip:] + row[:-skip]
        rows.append(row)
    rings(rows)


def shaped(values):
    def radius(t):
        x = t * (len(values) - 1)
        k = min(len(values) - 2, int(x))
        return values[k] + (x - k) * (values[k + 1] - values[k])

    return radius


def strand(points, radii, col, joint, **kwargs):
    tube(points, shaped(radii), col, joint, **kwargs)


def band(center, axis, profile, col, joint, n=24):
    u, v, w = basis(axis)
    rows = []
    for z, r in profile:
        rows.append(
            [
                vertex(
                    V(center) + w * z + r * (u * cos(a) + v * sin(a)),
                    col(z, r) if callable(col) else col,
                    joint,
                )
                for a in [tau * i / n for i in range(n)]
            ]
        )
    rings(rows)


def sprinkle(center, direction, length, r, col, joint):
    delta = V(direction).normalized() * 0.5 * length
    c = V(center)
    strand(
        [c - delta, c - 0.73 * delta, c + 0.73 * delta, c + delta],
        [r * 0.26, r, r, r * 0.26],
        col,
        joint,
        n=6,
        steps=1,
    )


def candy_shell():
    # Melted chocolate, a thick scalloped vanilla filling and a glazed base.
    def biscuit(profile, base, layer):
        rows = []
        for h, r in profile:
            row = []
            for i in range(112):
                a = tau * i / 112
                drip = (0.5 + 0.5 * cos(11 * a + 1.01 * sin(4 * a))) ** 2 * (15 + 9 * sin(5 * a + 0.3))
                edge = r * (1 + 0.009 * sin(7 * a) + 0.007 * sin(13 * a + 0.42))
                if layer == "ganache":
                    dz = -drip * max(0, min(1, (48 - h) / 26))
                else:
                    dz = sin(6 * a + layer) * 1.8 + 1.3 * sin(13 * a + 0.3)
                p = BODY + V((177 * edge * cos(a), 145 * edge * sin(a), h + dz))
                row.append(vertex(p, tint(base, "fff2cd", 0.052 * sin(9 * a + h * 0.08) ** 2), "Biscuit"))
            rows.append(row)
        rings(rows)

    biscuit(
        [
            (-64, 0.03),
            (-64, 0.45),
            (-62, 0.77),
            (-57, 0.94),
            (-51, 0.99),
            (-42, 1.01),
            (-32, 1.008),
            (-26, 0.975),
            (-25, 0.82),
        ],
        "90432b",
        1,
    )
    biscuit(
        [(-35, 0.84), (-31, 0.955), (-26, 0.991), (-16, 1.004), (1, 1.006), (18, 1), (28, 0.968), (36, 0.92)],
        "ffe7bd",
        2,
    )
    biscuit(
        [
            (19, 0.946),
            (14, 0.994),
            (16, 1.016),
            (21, 1.03),
            (31, 1.028),
            (44, 0.987),
            (53, 0.89),
            (59, 0.68),
            (63, 0.49),
            (65, 0.28),
            (66, 0.01),
        ],
        "9e5137",
        "ganache",
    )
    for x, y, r, tint_ in [
        (-41, -78, 15, "f7673c"),
        (49, -92, 15, "70cb52"),
        (-10, -33, 15, LEMON),
        (82, -29, 14, BLUE),
        (131, -21, 14, "ff75af"),
        (-34, 55, 15, "f9693c"),
        (16, 93, 14, "8cd637"),
        (103, 45, 13, "ff9239"),
    ]:
        h = 65 - 15 * ((x / 177) ** 2 + (y / 145) ** 2)
        c = BODY + V((x, y, h))
        orb(c, (r + 1.2, r + 1.2, 11.4), tint_, "Biscuit", 16, 8)
        orb(c + V((-4, -3, 10.65)), (3.8, 2.5, 1.2), MILK, "Biscuit", 8, 4)
    for x, y in [
        (-73, -65),
        (-16, 22),
        (27, -71),
        (96, -82),
        (123, 10),
        (-6, -101),
        (53, 80),
        (-95, 22),
        (5, 47),
    ]:
        orb(BODY + V((x, y, 66 - 15 * ((x / 177) ** 2 + (y / 145) ** 2))), (3, 3, 2), CREAM, "Biscuit", 7, 4)
    for i in range(46):
        a = RNG.random() * tau
        orb(
            BODY + V((177 * cos(a), 145 * sin(a), RNG.uniform(-24, 12))),
            RNG.uniform(0.95, 2.65),
            RNG.choice(["e9b785", "f2cd96", MILK]),
            "Biscuit",
            6,
            3,
        )


def neck():
    # Twist six marshmallow ropes around the spine of the bent neck.
    start = V((-107, -41, 252))
    end = HEAD + V((63, 31, -62))
    bone("Neck", "Biscuit", start, 51)
    bone("Face", "Neck", HEAD, 75)

    def skin(p):
        t = max(0, min(1, (p.z - 248) / 67))
        return {"Biscuit": 1 - t, "Neck": t}

    u, v, _w = basis(end - start)
    for i, col in enumerate(["ff93ae", MILK, "ffc0c8", "bbe6f6", "ff93ae", "fff1c4"]):
        path = []
        for k in range(9):
            t = k / 8
            a = tau * i / 6 + t * 3.86
            path.append(start.lerp(end, t) + (u * cos(a) + v * sin(a)) * (34.0 + 2.0 * cos(t * pi)))
        tube(path, 23.0, col, skin, n=10, steps=2)


def face(p):
    return HEAD + FACE @ V(p)


def expression():
    def blush(q):
        blush_amt = (
            math.exp(-((abs(q.x) - 0.605) ** 2 / 0.027 + (q.z + 0.235) ** 2 / 0.011)) if q.y < 0 else 0
        )
        return tint("fff4dc", "ff898a", blush_amt * 0.82)

    def cheeks(off, q):
        return V(
            (
                off.x * (1.0 - 0.097 * q.z + 0.074 * math.exp(-(((q.z + 0.34) / 0.3) ** 2))),
                off.y - 10 * math.exp(-(((q.z + 0.34) / 0.39) ** 2)),
                off.z,
            )
        )

    orb(HEAD, (130, 108, 119), blush, "Face", 80, 48, FACE, cheeks)
    # Offset pupils, a cocoa rim and a pair of catchlights on each eye.
    for i, (x, dx, dz, iris, edge) in enumerate(
        [(-71, -8, 9, "419fd8", "20496a"), (73, 10, -1, "ffbf16", "a05424")]
    ):
        c = V((x, -85, 19))
        eye = bone("Blink." + str(i), "Face", face(c), 14)

        def eyeball(off, dims, col, n=22, m=12, *, c=c, eye=eye):
            orb(face(c + V(off)), dims, col, eye, n, m, FACE)

        eyeball((0, -2.0, 0.6), (33.2, 30, 33.2), lambda q: tint("c8e6f6", "fffef7", q.z + 0.84), 32, 20)
        # A fine piped rim around the sclera and a curved lid that is
        # exposed as the eyeball retracts, also readable in profile.
        line = [
            face(c + V((33.6 * cos(a), -6 + 5.4 * cos(a) + 1.6 * sin(a), 0.6 + 33.6 * sin(a))))
            for a in [tau * i / 40 for i in range(41)]
        ]
        tube(line, 1.58, "773d36", eye, n=8, steps=1, normal=FACE @ Y)
        lid = bone("Lid." + str(i), "Face", face(c), 10)
        strand(
            [face(c + V((k, -17 + abs(k) * 0.25, 6 - k * k * 0.008))) for k in range(-30, 31, 10)],
            [0.6, 2.6, 3, 3.2, 3, 2.6, 0.6],
            INK,
            lid,
            n=8,
            steps=2,
        )
        eyeball((dx, -30, dz), (13.45, 5.1, 13.45), edge)
        eyeball(
            (dx, -31.5, dz + 0.12),
            (11.8, 5.6, 11.8),
            lambda q, iris=iris: tint(iris, MILK, 0.35 * max(0, -q.z)),
        )
        eyeball((dx - 3.7, -36.5, dz + 4), (4.1, 1.8, 4.1), MILK, 10, 6)
        eyeball((dx + 4.3, -36.9, dz - 2.8), (1.65, 1.0, 1.65), MILK, 8, 5)
        sign = -1 if not i else 1
        brow = bone("Brow." + str(i), "Face", face((sign * 69, -65, 67)), 10)
        strand(
            [
                face((sign * 56, -80, 64)),
                face((sign * 66, -78, 67)),
                face((sign * 77, -69, 64)),
                face((sign * 83, -61, 60)),
            ],
            [1.4, 5.9, 5.1, 0.75],
            FUDGE,
            brow,
            n=10,
        )
        for k in range(2):
            xx = sign * (76 + k * 7)
            zz = -30 + k * 2
            yy = -10 - 108 * sqrt(1 - (xx / 136) ** 2 - (zz / 121) ** 2)
            orb(face((xx, yy, zz)), (2.7, 1.6, 1.65), MILK, "Face", 9, 5, FACE)
    orb(face((-2, -114, -28)), (27.0, 12.0, 16.0), "bd505c", "Face", 26, 14, FACE)
    orb(face((-2, -117, -26)), (25.0, 13.3, 14.0), "ff7b8e", "Face", 26, 14, FACE)
    orb(face((-9, -129, -21)), (8, 2, 3.45), "ffdfdc", "Face", 14, 6, FACE)
    # The little tongue tucks under the smile and has its own flick joint.
    tongue = bone("Tongue", "Face", face((31, -102, -59)), 16)
    orb(face((30, -99, -75)), (19, 10, 22), INK, tongue, 22, 12, FACE)
    orb(face((30, -101, -74)), (16.8, 11, 20), "fc6777", tongue, 22, 12, FACE)
    strand(
        [face((24, -111, -60)), face((28, -113, -69)), face((29, -113, -76))],
        [1.8, 1.55, 0.4],
        "bc394d",
        tongue,
        n=7,
    )
    orb(face((36, -111, -81)), (4.6, 2, 2.45), "ffa89a", tongue, 10, 5, FACE)
    smile = [
        (-22, -104, -64),
        (-7, -104, -68),
        (11, -110, -67),
        (29, -114, -61),
        (42, -111, -53),
        (48, -104, -43),
    ]
    strand(list(map(face, smile)), [0.45, 2.2, 2.9, 3.0, 3.2, 2.5], INK, "Face", n=10)
    strand(
        [face((42, -104, -43)), face((49, -104, -44)), face((55, -103, -48))], [0.66, 2.9, 0.8], INK, "Face"
    )


def peppermint():
    for side in [-1, 1]:
        cane = bone("CandyCane." + str(side), "Face", face((77 * side, -44, 78)), 21)
        path = [
            (78, -42, 64),
            (87, -34, 95),
            (98, -27, 130),
            (110, -25, 145),
            (126, -27, 147),
            (138, -32, 137),
            (141, -39, 122),
            (139, -46, 109),
            (136, -50, 103),
        ]
        curve = [face((side * x, y, z)) for x, y, z in path]

        def stripes(t, a, d):
            x = sin(2 * a + 0.13)
            return tint(CANDY, "fffcf0", 0.5 + 6 * x)

        tube(curve, 10.8, stripes, cane, n=24, steps=10, twist=side * 0.094)
        band(
            curve[-1],
            curve[-1] - curve[-2],
            [(0, 10.65), (1.7, 9.7), (2.1, 8.8), (2.2, 1)],
            lambda h, r: CANDY if r > 9 else CREAM,
            cane,
            n=16,
        )


def spun_sugar():
    # Build interlocking curls instead of a single cap. The rear locks continue
    # down behind the jaw and over the nape where the card only shows a contour.
    def lock(local, radii, owner, pink="ff98b9", normal=Y, flat=0.79):
        def highlight(t, a, d):
            light = max(0, sin(3 * a + t * 4.2)) ** 5
            return tint(pink, "ffe1dc", 0.38 * light + 0.17 * t)

        strand(
            [face(p) for p in local],
            radii,
            highlight,
            owner,
            n=13,
            steps=5,
            normal=FACE @ normal,
            squash=flat,
        )

    first_face = len(F)
    fore = bone("Fringe", "Face", face((8, -58, 119)))
    orb(face((6, 4, 103)), (91, 79, 43), ROSE, "Face", 26, 14, FACE)
    orb(face((55, 53, 55)), (84, 65, 89), "f683a6", "Face", 24, 12, FACE)
    lock(
        [(23, -55, 117), (-6, -74, 119), (-29, -92, 100), (-39, -105, 79), (-54, -111, 71), (-69, -114, 81)],
        [18, 28, 24, 16, 8, 1.1],
        fore,
    )
    lock(
        [(-2, -39, 112), (-41, -44, 122), (-65, -57, 112), (-76, -68, 98), (-96, -66, 93), (-111, -61, 98)],
        [16, 23, 20, 12, 7, 0.8],
        fore,
        "ffacc0",
    )
    lock(
        [(57, -50, 105), (39, -66, 120), (20, -86, 107), (19, -103, 88), (29, -110, 78), (40, -111, 79)],
        [16, 27, 21, 16, 7, 0.7],
        fore,
        "ff88aa",
    )
    lock(
        [(36, -8, 117), (6, -22, 140), (-22, -26, 149), (-37, -32, 162), (-37, -28, 180), (-26, -25, 191)],
        [19, 25, 19, 13, 7, 0.7],
        fore,
        "ffb1c6",
    )
    lock([(71, 15, 79), (65, 4, 108), (51, -12, 137), (38, -16, 151)], [11, 26, 12, 0.8], fore, "ff9bb3")
    mane_a = bone("ManeA", "Face", face((83, 45, 64)), 38)
    mane_b = bone("ManeB", "ManeA", face((118, 61, -3)), 35)
    for k in range(4):
        z = 85 - k * 42
        x = [91, 117, 122, 112][k]
        owner = mane_a if k < 2 else mane_b
        lock(
            [
                (x - 24, 46, z - 7),
                (x, 36, z),
                (x + 27, 17, z - 16),
                (x + 33, 6, z - 45),
                (x + 54, 9, z - 51),
                (x + 71, 13, z - 37),
            ],
            [26, 35, 29, 20, 10, 1.1],
            owner,
            ["ff96b4", "fa89a8", "ffafbc", "ff86a9"][k],
        )
        lock(
            [(x - 10, 7, z - 11), (x + 14, -5, z - 10), (x + 29, -6, z - 29), (x + 38, -6, z - 31)],
            [9, 15, 8, 0.5],
            owner,
            "ffb7c6",
        )
    for k in range(4):
        z = 91 - k * 47
        owner = mane_a if k < 2 else mane_b
        lock(
            [
                (-81, 58, z - 14),
                (-74, 58, z - 30),
                (-52, 75, z - 24),
                (7, 95, z + 8),
                (69, 101, z),
                (115, 91, z - 40),
                (137, 76, z - 49),
                (158, 59, z - 34),
            ],
            [0.8, 11, 24, 39, 38, 31, 18, 0.8],
            owner,
            ["ffafc1", "ff96b7", "ffabc4", "f981a6"][k],
            Z,
            0.87,
        )
    # Project the sprinkles onto the sculpt, using the joint of the actual
    # lock underneath so the rods follow its secondary motion.
    hair = BVHTree.FromPolygons(P, F[first_face:])
    for x, y, z, a, i in [
        (-43, -106, 116, 0.64, 2),
        (-26, -103, 137, 0.41, 0),
        (7, -87, 141, -0.47, 1),
        (54, -78, 125, -0.89, 3),
        (-69, -79, 120, -0.43, 0),
        (114, -9, 79, -0.46, 0),
        (136, -16, 15, -0.84, 1),
        (153, -16, -29, 0.9, 3),
        (143, -14, -68, -0.77, 0),
        (111, 116, 33, 1.0, 3),
        (67, 137, 8, -0.7, 1),
        (14, 121, 63, -0.61, 0),
        (72, 125, 72, 0.34, 2),
        (-32, 118, 22, -0.88, 1),
        (42, 112, -44, 0.57, 3),
        (-25, 81, 93, 0.43, 0),
        (53, 113, 98, -0.83, 1),
    ]:
        p, n, idx, _ = hair.ray_cast(face((x, 250 if y > 0 else -250, z)), FACE @ (-Y if y > 0 else Y))
        if p is not None:
            direction = FACE @ V((cos(a), 0, sin(a)))
            part = WEIGHTS[F[first_face + idx][0]]
            sprinkle(p, direction - n * direction.dot(n), 16, 3.3, PALETTE[i], part)


def trotters():
    # A four-beat diagonal gait. Each wafer leg bends softly into a jelly bell.
    for i, (a, b, c, col) in enumerate(
        [
            ((-145, 54, 198), (-201, 68, 156), (-245, 70, 110), "ffcd40"),
            ((-71, -126, 204), (-107, -151, 157), (-122, -162, 102), "ff6083"),
            ((38, 122, 193), (48, 158, 95), (72, 168, 52), "87cb60"),
            ((114, -99, 206), (152, -112, 156), (190, -119, 121), "ff8c3d"),
        ]
    ):
        a, b, c = V(a), V(b), V(c)
        leg = bone("Leg." + str(i), "Biscuit", a)
        knee = bone("Knee." + str(i), leg, b)
        hoof = bone("Jelly." + str(i), knee, c, 23)
        axis = (c - b).normalized()

        def bend(pt, a=a, b=b, c=c, leg=leg, knee=knee):
            k = max(0, min(1, 0.5 + (pt - b).dot((c - a).normalized()) / 57))
            return {leg: 1 - k, knee: k}

        def stripes(t, angle, d):
            return tint("bc7340", "ffcf82", 0.5 + 4 * (cos(angle) + 0.43))

        tube([a, b, c + axis * 6], shaped([18.3, 14.2, 14.8]), stripes, bend, n=14, steps=26, twist=0.21)
        band(a + V((0, -1, 0)), b - a, [(-2, 14), (0, 20), (3, 20), (5, 17)], "b2663e", leg)

        def candy(z, r, col=col):
            return tint(col, "ffcfba", 0.09 + 0.24 * (1 - z / 36)) if z < 34 else tint(col, FUDGE, 0.18)

        band(
            c,
            axis,
            [
                (-4, 9),
                (-2, 16),
                (1, 20),
                (10, 24),
                (23, 29),
                (30, 31),
                (34, 30),
                (36, 28),
                (36, 23),
                (33, 21),
                (32, 8),
            ],
            candy,
            hoof,
            24,
        )
        u, v, _w = basis(axis)
        for j in range(24):
            d = RNG.uniform(5, 28)
            t = RNG.uniform(0, tau)
            p = c + axis * d + (u * cos(t) + v * sin(t)) * (20.2 + 0.377 * d)
            orb(p, RNG.uniform(0.52, 1.49), tint(col, MILK, 0.72), hoof, 6, 4)


def closed_smooth(points, steps=2):
    pts = list(map(V, points))
    for _ in range(steps):
        pts = [pt for a, b in zip(pts, pts[1:] + pts[:1]) for pt in (a.lerp(b, 0.25), a.lerp(b, 0.75))]
    return pts


def wafer_slab(contour, center, right, up, normal, sections, joint):
    """Hollow-free wafer slab with a bevel on both faces and a toasted seam."""
    face_rows = []
    for depth, scale, col in sections:
        face_rows.append(
            [
                vertex(center + right * p.x * scale + up * p.y * scale + normal * depth, col, joint)
                for p in contour
            ]
        )
    rings(face_rows, False)
    triangles = tessellate_polygon([[V((p.x, p.y, 0)) for p in contour]])
    for tri in triangles:
        for row in [face_rows[0], face_rows[-1]]:
            F.append(tuple(row[k] for k in tri))


def waffle_wings():
    # A curved lobe for every wafer feather. The cutouts, lips, frosting,
    # diamond lattice and sprinkles are modelled on both sides.
    outline = [
        (-65, -111),
        (-67, -11),
        (-61, 53),
        (-42, 76),
        (20, 88),
        (74, 105),
        (153, 132),
        (180, 127),
        (179, 108),
        (144, 75),
        (107, 56),
        (157, 66),
        (182, 56),
        (166, 33),
        (142, 18),
        (91, 0),
        (129, 0),
        (150, -11),
        (130, -37),
        (73, -49),
        (54, -52),
        (92, -62),
        (95, -78),
        (76, -92),
        (16, -95),
        (47, -109),
        (42, -126),
        (8, -134),
        (-38, -129),
    ]
    contour = closed_smooth(outline)
    for side in [-1, 1]:
        near = side == 1
        pivot = V((29, -62, 270)) if near else V((-6, 63, 268))
        joint = bone("Wing.Near" if near else "Wing.Far", "Biscuit", pivot, 55)
        # The second wing opens further away from the viewer.
        right = V((0.94, -0.335, -0.03)) if near else V((0.635, 0.773, 0.035))
        right.normalize()
        normal = right.cross(Z).normalized()
        up = normal.cross(right)
        pitch = radians(10 if near else 23)
        right, up = right * cos(pitch) + up * sin(pitch), up * cos(pitch) - right * sin(pitch)
        center = V((166, -92, 453)) if near else V((6, 127, 432))

        def at(p, d=0, *, center=center, right=right, up=up, normal=normal):
            return center + right * p[0] + up * p[1] + normal * d

        tube([pivot, at((-19, -75), 0)], 6.7, CREAM, joint, n=12, steps=1)
        band(pivot, at((-19, -75)) - pivot, [(0, 10), (5, 11), (9, 7)], FUDGE, joint, 14)
        wafer_slab(
            contour,
            center,
            right,
            up,
            normal,
            [
                (-10, 0.95, "ffc771"),
                (-8, 0.987, "f9be6b"),
                (-5, 1.0, "bb6835"),
                (0, 1.005, "e2984d"),
                (5, 1.0, "b6632d"),
                (8, 0.987, "f7bb63"),
                (10, 0.95, "ffc771"),
            ],
            joint,
        )
        # Clip biscuit lattice bars to the actual scallops in the outline.
        for d in [-1, 1]:
            for s in [-1, 1]:
                axis = V((1.0, s)).normalized()
                across = V((1.0, -s)).normalized()
                for line in range(-9, 11):
                    dist = line * 23.0
                    crossings = []
                    for k, a in enumerate(contour):
                        b = contour[k - 1]
                        u1, u2 = a.dot(across), b.dot(across)
                        if min(u1, u2) <= dist < max(u1, u2):
                            crossings.append(a.lerp(b, (dist - u1) / (u2 - u1)).dot(axis))
                    crossings.sort()
                    for p, q in zip(crossings[::2], crossings[1::2]):
                        if q - p < 11:
                            continue
                        ends = [at((axis * t + across * dist) * 0.95, d * 10.0) for t in (p + 1, q - 1)]
                        tube(ends, 2.71, "ffcf80", joint, n=6, steps=1, normal=normal, squash=0.93)
            tube(
                [at(p * 0.942, d * 10.0) for p in contour + [contour[0]]],
                2.6,
                "ffca71",
                joint,
                n=6,
                steps=1,
                normal=normal,
            )
        # Icing overhang and individual rounded drips, front and rear.
        icing = [
            (-68, 23),
            (-53, 67),
            (-38, 78),
            (32, 92),
            (119, 123),
            (161, 134),
            (179, 128),
            (172, 110),
            (151, 103),
            (129, 106),
            (117, 97),
            (113, 64),
            (101, 58),
            (92, 70),
            (84, 94),
            (56, 80),
            (50, 64),
            (40, 63),
            (34, 80),
            (14, 70),
            (6, 53),
            (-4, 56),
            (-16, 67),
            (-34, 58),
            (-40, 33),
            (-51, 36),
            (-59, 17),
        ]
        wafer_slab(
            closed_smooth(icing),
            center,
            right,
            up,
            normal,
            [(-15, 0.95, MILK), (-12, 1.0, CREAM), (0, 1.025, "ffedd7"), (12, 1.0, CREAM), (15, 0.95, MILK)],
            joint,
        )
        for d in [-1, 1]:
            for j, (x, z, a) in enumerate(
                [
                    (-48, 52, 1.24),
                    (-30, 66, -0.44),
                    (-9, 72, 1.3),
                    (12, 80, -0.52),
                    (32, 82, 1.0),
                    (55, 88, 0.07),
                    (74, 98, -1.02),
                    (105, 84, 1.2),
                    (122, 112, -0.59),
                    (143, 117, 0.38),
                ]
            ):
                sprinkle(
                    at((x, z), d * 16), right * cos(a) + up * sin(a), 14, 2.9, PALETTE[(j + side) % 5], joint
                )


def ribbons():
    strands = [
        [(147, 32, 254), (192, 40, 286), (234, 39, 297), (270, 38, 284), (309, 44, 259), (346, 49, 269)],
        [(150, 66, 232), (192, 61, 249), (224, 57, 228), (248, 59, 189), (274, 50, 170), (303, 53, 168)],
        [(151, 50, 249), (179, 69, 286), (211, 81, 310), (244, 88, 305), (275, 87, 279), (346, 52, 269)],
    ]
    hues = ["ff6673", "ff8054", "ffe54e", "8bddac", "50baf1", "9c78cb"]
    for k, points in enumerate(strands):
        path = list(map(V, points))
        names = []
        parent = "Biscuit"
        for i in (0, 2, 4):
            parent = bone(f"Ribbon.{k}.{i // 2}", parent, path[i], 20)
            names.append(parent)

        def ribbon_weights(p, k=k, names=names):
            # Both upper ribbons are gathered into the same candy-floss knot.
            if k == 2 and p.x > 272:
                t = ease((p.x - 272) / 62)
                return {names[2]: 1 - t, "Ribbon.0.2": t}
            x = max(0, min(2, (p.x - 160) / 76))
            i = min(1, int(x))
            return {names[i]: 1 - (x - i), names[i + 1]: x - i}

        # Six contiguous stripes share one thick, softly rolled edge.
        curve = spline(path, 5)
        sections = []
        for j, p in enumerate(curve):
            t = j / (len(curve) - 1)
            tangent = (curve[min(len(curve) - 1, j + 1)] - curve[max(j - 1, 0)]).normalized()
            across = tangent.cross(Y).normalized()
            front = tangent.cross(across)
            angle = 0.23 * sin(t * tau + 1.3 * k)
            across, front = across * cos(angle) + front * sin(angle), front * cos(angle) - across * sin(angle)
            r = (0.91 + 0.1 * cos(t * 3.0)) * (19 if k == 0 else 16.5)
            row = []
            for l in range(24):
                a = tau * l / 24
                v = cos(a)
                u = (1.0 - v) * 0.5 * len(hues)
                idx = min(len(hues) - 1, int(u))
                row.append(vertex(p + across * (v * r) + front * (sin(a) * 7.1), hues[idx], ribbon_weights))
            sections.append(row)
        rings(sections)
    joint = bone("CandyFloss", "Ribbon.0.2", strands[0][-1], 35)
    tuft = V((363, 47, 282))
    orb(tuft, (40, 29, 33), "ffb6ce", joint, 22, 12)
    for i in range(11):
        a = i * 2.4
        p = tuft + V((26 * cos(a), RNG.uniform(-15, 16), 24 * sin(a)))
        orb(p, RNG.uniform(14, 23), tint(ROSE, "ffe0d5", RNG.uniform(0.24, 0.78)), joint, 12, 8)
    strand(
        [tuft, tuft + V((24, 2, 8)), tuft + V((43, 1, 24)), tuft + V((48, 2, 44))],
        [29, 23, 13, 0.9],
        "ffacc1",
        joint,
        n=14,
    )


def bake_colors(mesh):
    rgb = np.array(COLORS, dtype=np.float32)
    try:
        from embreex.mesh_construction import TriangleMesh
        from embreex.rtcore_scene import EmbreeScene
    except ImportError:
        print("No embreex, using unoccluded candy colors")
    else:
        scene = EmbreeScene()
        pos = np.array(P, dtype=np.float32)
        mesh.calc_loop_triangles()
        triangles = np.array([tuple(t.vertices) for t in mesh.loop_triangles], dtype=np.int32)
        geometry = TriangleMesh(scene, pos, triangles)
        normals = np.array([tuple(v.normal) for v in mesh.vertices], dtype=np.float32)
        start = pos + normals * 0.32
        occlusion = np.zeros(len(pos), dtype=np.float32)
        samples = 80
        for k in range(samples):
            z = 1 - (2 * k + 1) / samples
            a = k * pi * (3 - sqrt(5))
            direction = np.array([cos(a) * sqrt(1 - z * z), sin(a) * sqrt(1 - z * z), z], dtype=np.float32)
            weight = np.maximum(0, (direction * normals).sum(axis=1))
            active = weight > 0
            dist = scene.run(start[active], np.tile(direction, (active.sum(), 1)), query="DISTANCE")
            occlusion[active] += weight[active] / (1 + dist / 22)
        # Keep the wafer planes honey colored, and avoid baking dark sockets
        # on the face which become visible during blinks.
        for i, name in enumerate(WEIGHTS):
            if name == "Face" or str(name).startswith("Wing."):
                occlusion[i] *= 0.32
        rgb *= 1.0 - np.minimum(1, occlusion[:, None] * 4 / samples) * np.array([0.28, 0.39, 0.33])
        del geometry
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())


def rig_model():
    bone("Biscuit", None, BODY, 90)
    candy_shell()
    neck()
    expression()
    peppermint()
    spun_sugar()
    trotters()
    waffle_wings()
    ribbons()
    arm = create_armature("CandyPegasus", BONES)
    mesh = bpy.data.meshes.new("Wafer and fondant")
    mesh.from_pydata([V(p) * UNIT for p in P], [], F)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.set_sharp_from_angle(angle=radians(57))
    mesh.update()
    bake_colors(mesh)
    mat = bpy.data.materials.new("Sugar glaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.37
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    paint.location = (-510, 220)
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("Thiên Mã Kẹo", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, f in ({w: 1} if isinstance(w, str) else w).items():
            if f > 0:
                obj.vertex_groups[name].add([i], f, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("Pegasus rig", "ARMATURE").object = arm
    print(len(P), "points;", len(mesh.loop_triangles), "triangles;", len(BONES), "bones")
    return arm


# Each action has its own phrasing at 30 fps. Rotations are in degrees about
# parallel rest axes, offsets in the same units as the confectionery parts.
CLIPS = {"Idle": 90, "Summon": 14, "Attack": 15, "Hit": 10, "Skill": 32, "Buff": 15, "Death": 15}


def ease(t):
    t = max(0, min(1, t))
    return t * t * (3 - 2 * t)


def beat(t, peak, span):
    return ease(1 - abs(t - peak) / span)


def choreography(clip, t):
    pose = {}

    def key(name, rot=(0, 0, 0), offset=(0, 0, 0), scale=(1, 1, 1)):
        pose[name] = (rot, offset, scale)

    phase = tau * t
    flap = sin(phase * 5)
    step = phase * 3
    bob = 23 + 13 * sin(phase * 5 - 0.5)
    bank, pitch, yaw = 1.6 * sin(2 * phase), 2 * sin(step), 2.8 * sin(phase)
    nod = 3 * sin(step - 0.45)
    blink = beat(t, 0.295, 0.035) + beat(t, 0.87, 0.035)
    tuck = kick = shock = pride = 0.0
    size = 1.0
    squash = 0.0
    drift = 0.0
    if clip != "Idle":
        phase = tau * t
        flap = sin(phase)
        step = phase
        bob = 17
        bank = pitch = yaw = nod = blink = 0.0
    if clip == "Summon":
        fall = 1 - ease(t / 0.61)
        land = beat(t, 0.6, 0.21)
        rebound = beat(t, 0.81, 0.18)
        yaw = -46 * fall
        bob += 153 * fall - 16 * land + 23 * rebound
        size = 1 - 0.61 * fall
        squash = 0.135 * land
        pitch = -10 * fall - 5 * land + 4 * rebound
        blink = land
        flap = 1.5 * fall - 1.34 * land + 0.7 * rebound
        tuck = fall + 0.48 * land
        nod = -12 * land + 6 * rebound
    elif clip == "Attack":
        wind = beat(t, 0.18, 0.18)
        kick = beat(t, 0.45, 0.27)
        brake = beat(t, 0.74, 0.24)
        pitch = -6 * wind + 8 * kick - 4 * brake
        bank = 5 * wind - 7 * kick
        yaw = 8 * wind - 7 * kick + 4 * brake
        bob += 7 * wind + 41 * kick - 4 * brake
        nod = 5 * wind - 10 * kick + 3 * brake
        flap = -wind + 1.52 * kick - 0.8 * brake
        tuck = 0.75 * wind + 0.32 * brake
        squash = 0.066 * wind - 0.044 * kick
    elif clip == "Hit":
        shock = beat(t, 0.31, 0.32)
        rebound = beat(t, 0.67, 0.32)
        bob += 27 * shock - 10 * rebound
        pitch = 12 * shock - 6 * rebound
        yaw = 11 * shock - 4 * rebound
        bank = -7 * shock
        nod = 14 * shock - 7 * rebound
        blink = beat(t, 0.34, 0.41)
        flap = -1.3 * shock + 0.69 * rebound
        tuck = shock
        squash = 0.16 * shock - 0.06 * rebound
        drift = 33 * shock
    elif clip == "Skill":
        lift = beat(t, 0.53, 0.46)
        pride = beat(t, 0.76, 0.22)
        yaw = 360 * ease((t - 0.09) / 0.8)
        bank = -18 * lift
        bob += 90 * lift
        pitch = 11 * sin(phase) * lift
        nod = 13 * pride
        flap = 1.45 * sin(phase * 2)
        tuck = lift
    elif clip == "Buff":
        pride = beat(t, 0.47, 0.47)
        bob += 36 * pride
        pitch = 7 * pride
        nod = 10 * pride
        size = 1 + 0.09 * pride
        tuck = 0.48 * pride
        flap = -1.45 * pride
    elif clip == "Death":
        shock = beat(t, 0.18, 0.19)
        drop = ease((t - 0.21) / 0.79)
        blink = ease(t / 0.2)
        pitch = 11 * shock - 32 * drop
        yaw = -69 * drop
        bank = 6 * shock + 55 * drop
        size = 1 - 0.998 * ease((t - 0.37) / 0.63)
        bob += 47 * shock - 212 * drop
        tuck = drop + shock
        nod = 11 * shock - 23 * drop
        flap = sin(phase * 2) - 1.32 * drop

    key(
        "Biscuit",
        (bank, pitch, yaw),
        (0, drift, bob),
        V((1 + squash * 0.6, 1 + squash * 0.6, 1 - squash)) * size,
    )
    key("Neck", (2 * sin(step), nod * 0.57, 3 * sin(phase)))
    key("Face", (-4 * sin(phase) + 4 * shock, nod * 0.55 + 1.5 * sin(step), -3 * sin(2 * phase)))
    for i in range(2):
        side = i * 2 - 1
        close = max(blink, beat(t, 0.55, 0.21) if i and clip == "Buff" else 0)
        key(
            "Blink." + str(i),
            offset=(0, 20 * close, 0),
            scale=(1 - 0.35 * close, 1 - 0.64 * close, 1 - 0.978 * close),
        )
        key("Lid." + str(i), offset=(0, -13 * close, 0), scale=(0.1 + 0.9 * close, 1, 1))
        key(
            "Brow." + str(i),
            (0, -side * (11 * kick - 9 * shock), 0),
            (0, 0, 1.5 * sin(step) + 5 * pride - 3 * close + 3 * shock),
        )
        key("CandyCane." + str(side), (0, side * (1.2 * sin(step) + 3 * shock), 0))
    key("Tongue", (5 * sin(2 * step), 5 * sin(step), 0), scale=(1, 1, 1 + 0.105 * sin(step) - 0.28 * kick))
    key("Fringe", (4 * flap, 3 * cos(step) + 7 * shock, 2 * flap))
    key("ManeA", (3 * flap, 3 * sin(step - 0.4) - 5 * kick, 2 * cos(phase)))
    key("ManeB", (4 * flap, 6 * sin(step - 0.9) - 7 * kick, 3 * cos(phase)))
    # Opposed strokes open the near and far wafers along the depth axis.
    key("Wing.Near", (18 * flap, 3.2 * flap + 1 * kick, -6 * flap))
    key("Wing.Far", (-18 * flap, -2.2 * flap + 3 * kick, 6 * flap))
    for i in range(4):
        stride = sin(step + i * pi / 2)
        sign = 1 if i < 2 else -1
        stretch = (51 if i < 2 else 13) * kick
        key(
            "Leg." + str(i),
            (6 * stride, sign * (11 * stride - 19 * tuck + stretch), 5 * cos(step + i * pi / 2)),
        )
        key("Knee." + str(i), (0, sign * (7 * cos(step + i * pi / 2) + 32 * tuck - 6 * kick), 0))
        key("Jelly." + str(i), (6 * stride, sign * (-9 * stride + 10 * kick), 0))
    for k in range(3):
        for i in range(3):
            wave = step - 0.83 * i + 0.95 * k
            key(
                f"Ribbon.{k}.{i}",
                (7 * cos(wave), 6 * sin(wave) - 5 * shock - 4 * kick, 5 * sin(phase - i * 0.8)),
            )
    key("CandyFloss", (10 * sin(phase), 8 * sin(step - 2.6), 7 * cos(step)))
    return pose


def actions(arm):
    data = arm.animation_data_create()
    for clip, frames in CLIPS.items():
        action = bpy.data.actions.new(clip)
        data.action = action
        for frame in range(frames + 1):
            for name, (rot, offset, scale) in choreography(clip, frame / frames).items():
                b = arm.pose.bones[name]
                b.rotation_mode = "XYZ"
                b.rotation_euler = tuple(map(radians, rot))
                b.location = V(offset) * UNIT
                b.scale = scale
                for path in ["rotation_euler", "location", "scale"]:
                    b.keyframe_insert(data_path=path, frame=frame + 1, group=name)
        data.action = None
        track = data.nla_tracks.new()
        track.name = clip
        track.mute = True
        track.strips.new(clip, 1, action)
    for tr in data.nla_tracks:
        tr.mute = False


def main():
    reset_scene()
    arm = rig_model()
    actions(arm)
    scene = bpy.context.scene
    scene.frame_end = CLIPS["Idle"] + 1
    scene.frame_set(1)
    bpy.ops.export_scene.gltf(
        filepath=str(Path(OUT_DIR) / "pegasus.glb"),
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
        export_anim_slide_to_zero=True,
        export_force_sampling=True,
        export_vertex_color="ACTIVE",
    )
    if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
        dest = Path(sys.argv[sys.argv.index("--") + 1])
        dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        scene.frame_set(1)
        scene.view_settings.view_transform = "Standard"
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active
                view.shading.color_type = "VERTEX"
                view.overlay.show_overlays = False
                view.region_3d.view_location = (0, 0, 0.94)
                view.region_3d.view_rotation = (0.7986, 0.6018, 0, 0)
                view.region_3d.view_distance = 3.7
                view.region_3d.view_perspective = "ORTHO"
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "ThienMaKeo.blend"), compress=True)


if __name__ == "__main__":
    main()
