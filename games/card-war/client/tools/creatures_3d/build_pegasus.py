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
# One modelling unit is one pixel on the front elevation of the supplied turntable.
# Only the wafer shins lose height. The hooves and everything above them keep scale.
UNIT = 0.00545
SHIN_TRIM = 9.0
BELLY = 83.0 - SHIN_TRIM
SOLE = 0.0
RNG = random.Random(521)
MILK, CREAM = "fffbf3", "ffefce"
ROSE, STRAWBERRY, CANDY = "ff91ae", "ef486a", "db3545"
MINT, BLUE, LEMON = "6fc578", "46aee2", "ffd13c"
FUDGE, INK = "703223", "51252a"
PALETTE = [STRAWBERRY, LEMON, MINT, BLUE, "ff78ae"]
P, F, COLORS, WEIGHTS = [], [], [], []
BONES = []
BODY = V((0, 0, BELLY + 32))
HEAD = BODY + V((0, -78, 137))
FACE = Matrix.Rotation(-0.095, 3, "X")
CACHE = {}


def bone(name, parent, pivot, length=11):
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
    # Round ice-cream sandwich, with a fluted chocolate glaze and a slightly
    # uneven ribbon of vanilla. The side profile is also the front profile.
    def biscuit(profile, base, layer):
        rows = []
        for h, r in profile:
            row = []
            for i in range(120):
                a = tau * i / 120
                drip = (0.5 + 0.5 * cos(11 * a + 0.42 * sin(4 * a))) ** 1.4 * (5.2 + 3.2 * sin(4 * a + 0.26))
                edge = r * (1 + 0.006 * sin(7 * a) + 0.005 * sin(13 * a + 0.42))
                if layer == "ganache":
                    dz = -drip * max(0, min(1, (26 - h) / 13))
                else:
                    dz = sin(6 * a + layer) * 0.8 + 0.66 * sin(11 * a + 0.3)
                p = BODY + V((edge * cos(a), edge * sin(a), h + dz))
                col = tint(base, "fff2cd", 0.052 * sin(8 * a + h * 0.14) ** 2)
                row.append(vertex(p, col, "Biscuit"))
            rows.append(row)
        rings(rows)

    biscuit(
        [
            (-32, 2),
            (-32, 32),
            (-31, 54),
            (-29, 64),
            (-26, 68),
            (-22, 70),
            (-16, 70),
            (-12, 68),
            (-10, 64),
            (-10, 54),
        ],
        "82432c",
        1,
    )
    biscuit(
        [(-14, 57), (-13, 65), (-10, 68), (-5, 69.3), (3, 69.6), (11, 69.3), (15, 68), (19, 64), (21, 54)],
        "fff0cf",
        2,
    )
    biscuit(
        [
            (10, 65),
            (9, 68.8),
            (9.6, 71),
            (12, 72.5),
            (16, 72.7),
            (21, 71),
            (26, 66),
            (29, 57),
            (31, 44),
            (32, 29),
            (33, 13),
            (33, 1),
        ],
        "8d4934",
        "ganache",
    )
    # The colored drops follow the arrangement on the overhead view.
    for x, y, r, hue in [
        (-30, -42, 7, BLUE),
        (32, -42, 6.8, "f16ea8"),
        (-10, -12, 6.8, LEMON),
        (12, -17, 6.5, "79cd4e"),
        (16, 14, 7, "f45037"),
        (-10, 28, 7, BLUE),
        (32, 32, 6.5, "57b7ea"),
        (-32, 39, 6.4, "f876b7"),
        (6, 51, 6.6, "ffc337"),
        (-48, -26, 6.5, "86ce55"),
        (47, -29, 6.4, "f75d28"),
    ]:
        h = 33.6 - 0.00145 * (x * x + y * y)
        c = BODY + V((x, y, h))
        orb(c, (r, r, 5.2), hue, "Biscuit", 16, 9)
        orb(c + V((-1.55, -1.46, 4.8)), (1.62, 1.1, 0.52), MILK, "Biscuit", 8, 4)
    for x, y in [(-31, 8), (-17, 12), (3, 30), (18, 42), (37, 1), (-35, 22), (53, 10), (-4, -29), (-7, 56)]:
        orb(BODY + V((x, y, 33.6 - 0.0015 * (x * x + y * y))), (1.32, 1.45, 1.24), "ffdeab", "Biscuit", 7, 4)
    # Little drag marks pressed into the cream between the biscuits.
    for k in range(22):
        a = (k + RNG.uniform(-0.33, 0.33)) * tau / 22
        z = RNG.uniform(-7, 7)
        line = [
            BODY + V((69.35 * cos(a + t * 0.049), 69.35 * sin(a + t * 0.049), z + sin(k + t * 1.75)))
            for t in [-1, 0, 1]
        ]
        strand(line, [0.08, 0.53, 0.08], "e0b98b", "Biscuit", steps=2, n=6)


def neck():
    # A continuous plait with one broad ivory strand, two pink strands and
    # a sliver of blue at the back, following the centre line of the horse.
    start = BODY + V((0, -39, 25))
    end = HEAD + V((0, 15, -12))
    bone("Neck", "Biscuit", start, 23)
    bone("Face", "Neck", HEAD, 28)

    def skin(p):
        w = ease((p.z - start.z) / 32)
        return {"Biscuit": 1 - w, "Neck": w}

    for i, hue in enumerate(["ff9ab5", "fff4d6", "f895ad", "c6e3f2"]):
        path = []
        for k in range(19):
            t = k / 18
            a = tau * i / 4 + 6.32 * t + 0.16
            c = start.lerp(end, t) + V((0, 2.3 * sin(t * pi), 0))
            path.append(c + V((cos(a), sin(a), 0.23 * sin(a))) * 10.35)
        tube(path, lambda t: 11.0 - 3.2 * ease((t - 0.76) / 0.24), hue, skin, n=14, steps=2)


def face(p):
    return HEAD + FACE @ V(p)


def muzzle(z):
    return 14.7 * math.exp(-(((z + 21) / 23) ** 2))


def cheek_width(z):
    return 47.6 * (1.0 - 0.06 * z / 52 + 0.048 * math.exp(-(((z + 19) / 17) ** 2)))


def surface(x, z):
    # Front depth of the pear-shaped face, so smile and brows follow the same
    # volume when seen in profile.
    return -45.5 * sqrt(max(0.0, 1 - (x / cheek_width(z)) ** 2 - (z / 52) ** 2)) - muzzle(z)


def expression():
    def blush(q):
        heat = math.exp(-((abs(q.x) - 0.676) ** 2 / 0.022 + (q.z + 0.23) ** 2 / 0.014)) if q.y < 0 else 0.0
        return tint("fff6e3", "ff8589", heat * 0.8)

    def cheeks(off, q):
        return V((q.x * cheek_width(off.z), off.y - muzzle(off.z), off.z))

    orb(HEAD, (47.6, 45.5, 52), blush, "Face", 68, 42, FACE, cheeks)
    for i, (x, dx, dz, iris, edge) in enumerate(
        [(-30.8, -3.4, 3.4, "429fd6", "244b6b"), (30.8, 3.5, 0.2, "ffbf20", "98511b")]
    ):
        s = i * 2 - 1
        c = V((x, -31.6, 13.9))
        eye = bone(f"Blink.{i}", "Face", face(c), 7)

        def sclera(q, c=c):
            p = c + q * 14.65
            edge = surface(p.x, p.z) - p.y
            ivory = tint("c6e2eb", "fffefa", q.z + 0.84)
            return tint(ivory, "773e30", 0.88 * ease((2.0 - edge) / 2.85))

        orb(face(c), 14.65, sclera, eye, 38, 22, FACE)
        gaze = bone(f"Gaze.{i}", eye, face(c), 6)

        # Small curved caps, tangent to the white, keep the blue and
        # honey-colored pupils visible when the head turns to profile.
        def iris_cap(center, radius, color0, eye=gaze, c=c):
            outward = V(center).normalized()
            right, up, w = basis(outward, Z)
            sections = []
            for ratio, depth, tone in [
                (1.0, 0.02, "72342b"),
                (0.98, 0.32, color0[0]),
                (0.85, 0.49, color0[0]),
                (0.80, 0.59, color0[1]),
                (0.45, 0.8, color0[1]),
                (0.06, 0.92, color0[1]),
            ]:
                row = []
                for j in range(24):
                    angle = tau * j / 24
                    r = ratio * radius
                    ray = w * sqrt(14.65**2 - r * r) + (right * cos(angle) + up * sin(angle)) * r
                    point = ray + w * depth
                    row.append(vertex(face(c + point), tone, eye))
                sections.append(row)
            rings(sections, False)
            cap(sections[-1])
            for xx, zz, rad in [(-1.5, 1.6, 1.48), (1.7, -1.7, 0.61)]:
                p = w * 15.07 + right * xx + up * zz
                orb(face(c + p), rad, MILK, eye, 10, 6)

        iris_cap((dx * 1.51, -12.5, dz), 5.05, [edge, iris])
        lid = bone(f"Lid.{i}", "Face", face(c), 6)
        arc = []
        for k in range(-12, 13, 3):
            z = 15.8 - k * k * 0.019
            xx = x + k
            arc.append(face((xx, surface(xx, z) + 2.2, z)))
        strand(arc, [0.18, 0.9, 1.13, 1.25, 1.31, 1.25, 1.13, 0.9, 0.18], INK, lid, n=8, steps=2)
        brow = bone(f"Brow.{i}", "Face", face((s * 30, -22, 33)), 6)
        eyebrow = [(23, 33), (28, 33.4), (32, 32.1), (35, 30)]
        strand(
            [face((s * xx, surface(xx, zz) - 1.3, zz)) for xx, zz in eyebrow],
            [0.65, 2.55, 2.14, 0.46],
            "87442e",
            brow,
            n=10,
            steps=4,
        )
        for k in (0, 1):
            xx = s * (33 + k * 3.2)
            zz = -11 + k
            orb(
                face((xx, surface(xx, zz) - 0.13, zz)),
                (1.2 - k * 0.38, 0.6, 0.85 - k * 0.27),
                MILK,
                "Face",
                7,
                4,
                FACE,
            )
    nose = surface(0, -6.3) - 0.7
    nose_frame = FACE @ Matrix.Rotation(-0.3, 3, "X")
    orb(face((0, nose, -6.9)), (11.86, 6.75, 7.15), "b54d5c", "Face", 26, 14, nose_frame)
    orb(face((0, nose - 1.5, -6.33)), (11.06, 6.48, 6.1), "ff798e", "Face", 26, 14, nose_frame)
    orb(face((-3, nose - 7.33, -4.1)), (3.42, 1.05, 1.23), "ffddd9", "Face", 14, 6, FACE)
    smile = [(-4, -24.5), (3, -26.4), (12, -25.3), (20, -21.8), (26, -17.1), (29, -12.7)]

    def smile_line(pts, r):
        strand([face((x, surface(x, z) - 0.74, z)) for x, z in pts], r, INK, "Face", n=9, steps=4)

    smile_line(smile, [0.21, 0.93, 1.03, 1.18, 1.16, 0.97])
    smile_line([(26, -11.8), (29, -12.5), (31.8, -14.5)], [0.37, 1.26, 0.25])
    tongue = bone("Tongue", "Face", face((15, -53, -24)), 7)
    # Lower half of a pink oval rotated toward the muzzle. The top tucks
    # behind the smile and the bottom follows the receding chin.
    tilt = (
        FACE @ Matrix.Rotation(0.5, 3, "Z") @ Matrix.Rotation(0.42, 3, "X") @ Matrix.Rotation(-0.34, 3, "Y")
    )
    center = face((16.8, -48.86, -29.5))
    orb(center, (8.16, 4.2, 10.95), lambda q: tint("7a3033", "e06370", max(0, q.y)), tongue, 22, 14, tilt)
    orb(center - tilt @ Y * 1.05, (7.32, 4.12, 10.1), "f56879", tongue, 22, 14, tilt)
    strand(
        [center + tilt @ V(p) for p in [(-0.5, -4.95, 6), (-0.2, -5.21, 2), (0.15, -5.27, -2)]],
        [0.57, 0.52, 0.08],
        "b84656",
        tongue,
        n=7,
    )
    orb(center + tilt @ V((3, -4.92, -2.71)), (1.4, 0.6, 0.91), "ffa6a9", tongue, 8, 5, tilt)


def peppermint():
    for side in (-1, 1):
        cane = bone(f"CandyCane.{side}", "Face", face((29 * side, -7, 41)), 9)
        path = [
            (27, -8, 36),
            (31, -8, 46),
            (37, -9, 63),
            (44, -8, 77),
            (50, -8, 81),
            (56, -9, 80),
            (60, -10, 74),
            (60, -12, 67),
            (58.5, -14, 60),
        ]
        curve = [face((side * x, y, z)) for x, y, z in path]

        def stripes(t, a, d):
            return tint("d22b39", "fffbf2", 0.5 + 6 * sin(2 * a + 0.08))

        tube(curve, 5.55, stripes, cane, n=24, steps=9, twist=side * 0.173)
        band(
            curve[-1],
            curve[-1] - curve[-2],
            [(0, 5.53), (0.7, 5.22), (1.0, 4.45), (1.06, 1.35)],
            lambda h, r: CANDY if r > 4.5 else CREAM,
            cane,
            n=16,
        )
        # Leaf-shaped ears have a raised cream rim and a pink inner bowl.
        owner = bone(f"Ear.{side}", "Face", face((35 * side, 4, 26)), 8)
        right = V((side * 0.76, 0.64, 0))
        front = V((side * 0.64, -0.76, 0))
        origin = V((36 * side, 3, 33))
        rim = [(-8, -4), (-7, 5), (-3, 12), (4, 18), (8, 19), (9, 14), (9, 4), (6, -6), (1, -11), (-5, -10)]
        rows = []
        for depth, r, col in [
            (-4, 0.16, "ffd6ad"),
            (-2.45, 0.8, CREAM),
            (0, 1, "ffe8c4"),
            (2, 0.992, MILK),
            (3.1, 0.8, CREAM),
            (2.95, 0.71, "da8883"),
            (2.25, 0.63, "ffa6ac"),
            (1.5, 0.36, "ffbec3"),
            (1.52, 0.1, "f799a0"),
        ]:
            row = []
            for q in closed_smooth(rim):
                t = (q.y - 3) * r + 3
                pos = origin + right * (q.x * r + 0.21 * t) + Z * t + front * depth
                row.append(vertex(face(pos), col, owner))
            rows.append(row)
        rings(rows)


def spun_sugar():
    # One continuous pink crest from the forelock over the crown down to
    # the withers. The centre curls have a wavy outline in the back view.
    first_face = len(F)
    fringe = bone("Fringe", "Face", face((0, -19, 48)))
    mane_a = bone("ManeA", "Face", face((0, 24, 44)))
    mane_b = bone("ManeB", mane_a, face((0, 50, 0)))

    def lock(local, radii, owner, pink="ff98b5", normal=Y, flat=0.78):
        def highlight(t, a, d):
            light = max(0, sin(3 * a + t * 4.2)) ** 6
            return tint(pink, "ffe4df", 0.24 * light + 0.11 * t)

        strand(
            [face(p) for p in local],
            radii,
            highlight,
            owner,
            n=16,
            steps=4,
            normal=FACE @ normal,
            squash=flat,
        )

    orb(face((0, -3, 46)), (28, 32, 18), "fa8fac", "Face", 24, 13, FACE)
    lock(
        [
            (11, -16, 53),
            (5, -28, 55),
            (-3, -36, 48),
            (-5, -43, 40),
            (-10, -44, 35),
            (-16, -40, 35),
            (-19, -38, 37),
        ],
        [8, 15, 14, 11, 6, 2.2, 0.18],
        fringe,
        "ff96ae",
    )
    lock(
        [(4, -18, 51), (-12, -20, 52), (-19, -26, 50), (-25, -31, 45), (-31, -29, 46)],
        [10, 13, 10, 5, 0.22],
        fringe,
        "ff9dbb",
    )
    lock(
        [(1, -7, 52), (13, -21, 51), (20, -28, 50), (22, -33, 46), (27, -34, 43)],
        [11, 14, 9, 5, 0.14],
        fringe,
        "ff8fae",
    )
    lock(
        [(17, -7, 45), (6, -10, 59), (-3, -9, 63), (-9, -6, 69), (-10, -4, 78), (-4, -2, 85)],
        [10, 13.6, 10, 6.8, 3, 0.21],
        fringe,
        "ffadc3",
    )
    # A central braid and two rows of small outward flips.
    lock(
        [(0, 2, 43), (0, 21, 49), (-2, 38, 39), (1, 47, 18), (0, 50, -7), (0, 50, -35), (0, 54, -46)],
        [17, 23, 26, 26, 22, 12, 3],
        mane_a,
        "ff92b1",
        X,
        0.97,
    )
    lock(
        [(-2, 30, 40), (2, 48, 32), (-2, 60, 19), (-6, 69, 2), (-6, 69, -8), (-4, 66, -17)],
        [11, 22, 24, 16, 7, 0.6],
        mane_a,
        "ffa6bd",
    )
    lock(
        [(5, 41, 8), (6, 54, -5), (-3, 63, -22), (-4, 62, -35), (4, 61, -49), (6, 56, -57), (0, 52, -68)],
        [10, 24, 23, 19, 15, 8, 0.17],
        mane_b,
        "ff90ae",
    )
    for s in [-1, 1]:
        for i, (x, y, z) in enumerate([(14, 31, 39), (18, 46, 17), (15, 51, -9), (10, 48, -35)]):
            owner = mane_a if i < 2 else mane_b
            lip = 11 if i % 2 else 8
            z += s * (5 if i % 2 else -3)
            lock(
                [
                    (s * (x - 9), y - 14, z + 6),
                    (s * (x - 2), y, z),
                    (s * (x + 3), y + 5, z - 11),
                    (s * (x + 3), y + 13, z - 19),
                    (s * (x + lip - 2), y + 22, z - 18),
                    (s * (x + lip + 1), y + 29, z - 10),
                ],
                [8, 14, 12, 8, 3.8, 0.22],
                owner,
                ["ff9bb8", "ff90ac", "ff9dbd", "fd82a8"][i],
                X,
                0.84,
            )
    # Attach every sprinkle to the exact lock hit by the projection. Small
    # rods stay seated as the forelock and the trailing curls move.
    hair = BVHTree.FromPolygons(P, F[first_face:])

    def stick(p, ray, direction, hue):
        hit, n, idx, _ = hair.ray_cast(face(p), FACE @ V(ray))
        if hit is not None:
            along = FACE @ V(direction)
            part = WEIGHTS[F[first_face + idx][0]]
            sprinkle(hit + 0.31 * n, along - n * along.dot(n), 7.2, 1.44, hue, part)

    for x, z, a, hue in [
        (-12, 53, 0.58, STRAWBERRY),
        (7, 56, -0.48, LEMON),
        (2, 45, 0.97, MINT),
        (19, 48, -0.83, BLUE),
    ]:
        stick((x, -120, z), Y, (cos(a), 0, sin(a)), hue)
    for x, z, a, hue in [
        (-10, 37, 0.7, LEMON),
        (15, 38, -0.8, STRAWBERRY),
        (8, 18, 0.85, BLUE),
        (-12, 4, -0.85, LEMON),
        (10, -6, 1.2, LEMON),
        (-11, -22, 0.9, MINT),
        (1, -37, -1.21, STRAWBERRY),
        (3, -15, 0.94, "a081ed"),
    ]:
        stick((x, 134, z), -Y, (cos(a), 0, sin(a)), hue)
    for s in (-1, 1):
        for y, z, a, hue in [
            (22, 56, -0.76, LEMON),
            (43, 33, 0.7, STRAWBERRY),
            (52, 14, -1, LEMON),
            (58, -2, 0.85, STRAWBERRY),
            (54, -16, -1.1, BLUE),
            (50, -38, 0.7, MINT),
        ]:
            stick((s * 90, y, z), -s * X, (0, cos(a), sin(a)), hue)
    for x, y, a, hue in [(-7, 18, 0.7, STRAWBERRY), (6, 8, -1, MINT), (9, 35, 0.6, LEMON)]:
        stick((x, y, 140), -Z, (cos(a), sin(a), 0), hue)


def trotters():
    # Front left/right are lemon and strawberry. Back left/right are orange
    # and lime, so that from the rear the lime hoof appears on the left.
    for i, (s, f, hue) in enumerate(
        [(-1, -1, "ffd032"), (1, -1, "ff6084"), (-1, 1, "ff8831"), (1, 1, "82ce4f")]
    ):
        a = V((30 * s, 37 * f, BELLY + 5))
        b = V((34 * s, 43 * f, (BELLY + 24) * 0.5))
        c = V(((38 if f < 0 else 33) * s, 48 * f, 23))
        leg = bone(f"Leg.{i}", "Biscuit", a, 14)
        knee = bone(f"Knee.{i}", leg, b)
        hoof = bone(f"Jelly.{i}", knee, c, 9)

        def bend(pt, b=b, leg=leg, knee=knee):
            u = ease(0.5 + (b.z - pt.z) / 26)
            return {leg: 1 - u, knee: u}

        def stripes(t, angle, d):
            return tint("b47042", "ffcd89", 0.5 + 5.8 * (cos(2 * angle) + 0.53))

        tube([a, b, c - Z * 3], shaped([11.1, 10.05, 10.7]), stripes, bend, n=24, steps=26, twist=0.19)

        # A flat jelly sole with a rolled rim. The wafer enters the top collar.
        def jelly(z, r, hue=hue):
            return tint(hue, "ffedd8", 0.055 + 0.26 * z / 25) if z > 1.3 else tint(hue, FUDGE, 0.12)

        profile = [
            (SOLE, 2),
            (SOLE, 12.9),
            (0.3, 14.6),
            (1.2, 15.7),
            (2.6, 16.1),
            (4, 16.1),
            (11, 14.9),
            (19, 13.3),
            (22.7, 12.25),
            (24, 11.2),
            (24.1, 9.4),
            (22.6, 7),
        ]
        band(c - Z * c.z, Z, profile, jelly, hoof, n=24)
        for _ in range(18):
            h = RNG.uniform(3, 20)
            angle = RNG.uniform(0, tau)
            p = V((c.x, c.y, h)) + V((cos(angle), sin(angle), 0)) * (16.75 - 0.18 * h)
            orb(p, RNG.uniform(0.38, 0.77), tint(hue, MILK, 0.77), hoof, 6, 3)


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
    # Mirrored fan-shaped wafers swept back from the shoulders. Local u
    # follows the span, v follows height. Five distinct scallops per wing.
    outline = [
        (-47, -47),
        (-45, -4),
        (-41, 12),
        (-30, 20),
        (-8, 27),
        (21, 41),
        (54, 54),
        (63, 54),
        (63, 45),
        (55, 32),
        (42, 24),
        (60, 26),
        (63, 22),
        (58, 12),
        (48, 5),
        (30, -1),
        (48, 0),
        (51, -6),
        (45, -14),
        (30, -20),
        (12, -23),
        (32, -24),
        (34, -30),
        (26, -37),
        (10, -41),
        (-7, -41),
        (9, -45),
        (10, -50),
        (1, -54),
        (-23, -55),
    ]
    contour = closed_smooth(outline)
    icing = [
        (-48, -3),
        (-43, 10),
        (-35, 19),
        (-7, 29),
        (26, 44),
        (53, 56),
        (61, 56),
        (63, 52),
        (59, 47),
        (49, 45),
        (43, 38),
        (38, 37),
        (32, 41),
        (26, 37),
        (22, 29),
        (18, 31),
        (13, 33),
        (8, 27),
        (3, 13),
        (-3, 15),
        (-5, 25),
        (-14, 22),
        (-18, 15),
        (-21, 15),
        (-28, 20),
        (-32, 15),
        (-35, 6),
        (-42, -3),
    ]
    for s in (-1, 1):
        pivot = BODY + V((s * 38, -7, 30))
        joint = bone("Wing.Near" if s == 1 else "Wing.Far", "Biscuit", pivot, 22)
        right = V((s * 0.645, 0.764, 0)).normalized()
        outward = V((s * right.y, -abs(right.x), 0))
        tilt = radians(-26)
        normal = outward * cos(tilt) + Z * sin(tilt)
        up = Z * cos(tilt) - outward * sin(tilt)
        center = BODY + V((s * 70, 41, 105))

        def at(p, d=0, *, center=center, right=right, normal=normal, up=up):
            return center + right * p[0] + up * p[1] + normal * d

        # The lollipop stick is set into a chocolate socket under the wafer.
        tip = at((-14, -27), 6)
        tube([pivot, tip], 2.9, "fff1da", joint, n=12, steps=1)
        band(pivot, tip - pivot, [(-1, 4), (0, 5), (2, 5), (4, 3.2)], FUDGE, joint, 14)
        wafer_slab(
            contour,
            center,
            right,
            up,
            normal,
            [
                (-5.7, 0.947, "edac5e"),
                (-4.5, 0.982, "ffba66"),
                (-3, 1.0, "c17a3e"),
                (0, 1.005, "e29c58"),
                (3, 1.0, "bd7236"),
                (4.5, 0.982, "ffc477"),
                (5.7, 0.947, "edac5e"),
            ],
            joint,
        )
        for d in (-1, 1):
            # Clip the little embossed grid against every feather edge.
            for theta in (0.33, 0.33 + pi / 2):
                axis = V((cos(theta), sin(theta)))
                across = V((-sin(theta), cos(theta)))
                for line in range(-11, 12):
                    dist = line * 8.9
                    crossings = []
                    for k, a in enumerate(contour):
                        b = contour[k - 1]
                        u1, u2 = a.dot(across), b.dot(across)
                        if min(u1, u2) <= dist < max(u1, u2):
                            crossings.append(a.lerp(b, (dist - u1) / (u2 - u1)).dot(axis))
                    crossings.sort()
                    for p, q in zip(crossings[::2], crossings[1::2]):
                        if q - p < 4:
                            continue
                        pair = [at((axis * t + across * dist) * 0.95, d * 5.65) for t in (p + 0.36, q - 0.36)]
                        tube(pair, 1.13, "ffcf84", joint, n=6, steps=1, normal=normal, squash=0.87)
            tube(
                [at(p * 0.945, d * 5.7) for p in contour + [contour[0]]],
                1.24,
                "ffcd7c",
                joint,
                n=6,
                steps=1,
                normal=normal,
            )
        wafer_slab(
            closed_smooth(icing),
            center,
            right,
            up,
            normal,
            [
                (-8, 0.945, MILK),
                (-6.8, 0.995, CREAM),
                (0, 1.023, "ffefd9"),
                (6.8, 0.995, CREAM),
                (8, 0.945, MILK),
            ],
            joint,
        )
        for d in (-1, 1):
            for j, (x, z, a) in enumerate(
                [
                    (-40, 8, 1.29),
                    (-33, 16, -0.54),
                    (-21, 21, 1.2),
                    (-9, 26, -0.2),
                    (1, 22, 1.01),
                    (10, 32, -1.23),
                    (20, 37, 0.71),
                    (32, 42, -0.47),
                    (44, 44, 1.27),
                    (54, 51, 0.14),
                ]
            ):
                sprinkle(
                    at((x, z), d * 8.57),
                    right * cos(a) + up * sin(a),
                    6.52,
                    1.39,
                    PALETTE[(j + 2) % 5],
                    joint,
                )


def ribbons():
    # Two wavy rainbow lengths leave one socket on the centre of the rump.
    # Both have a real cross-section so the same stripes read from above.
    strands = [
        [(0, 58, 120), (0, 77, 135), (0, 94, 138), (0, 110, 129), (0, 126, 119), (0, 144, 124)],
        [(0, 57, 118), (0, 78, 122), (0, 94, 117), (0, 108, 93), (0, 122, 80), (0, 137, 81)],
    ]
    hues = ["ff6e87", "ff9969", "ffdb58", "8adb9d", "52bcee", "9983ce"]
    for k, points in enumerate(strands):
        path = list(map(V, points))
        names = []
        parent = "Biscuit"
        for i in (0, 2, 4):
            parent = bone(f"Ribbon.{k}.{i // 2}", parent, path[i], 11)
            names.append(parent)
        curve = spline(path, 5)
        rows = []
        for j, p in enumerate(curve):
            t = j / (len(curve) - 1)
            u = min(t * 2.5, 2)
            joint = min(int(u), 1)
            weights = {names[joint]: 1 - (u - joint), names[joint + 1]: u - joint}
            tangent = (curve[min(j + 1, len(curve) - 1)] - curve[max(j - 1, 0)]).normalized()
            across = X.cross(tangent).normalized()
            # Repeat all six bands on each half of the rounded ribbon.
            row = []
            for l in range(48):
                a = tau * l / 48
                section = ((l + 0.5) % 24) / 24
                hue = hues[min(5, int(section * 6))]
                radius = (11.0 if k == 0 else 10.7) * (1 + 0.06 * sin(t * 9))
                row.append(vertex(p + radius * (across * cos(a) + X * sin(a)), hue, weights))
            rows.append(row)
        rings(rows)
    tuft = V((0, 147, 127))
    joint = bone("CandyFloss", "Ribbon.0.2", strands[0][-1], 12)
    orb(tuft, (17.9, 15.4, 17.6), "ffb8cb", joint, 20, 12)
    for j in range(9):
        a = j * tau / 9
        p = tuft + V((11.7 * cos(a), RNG.uniform(-4, 6), 11.9 * sin(a)))
        orb(p, RNG.uniform(7.8, 10.3), tint(ROSE, "ffe4de", RNG.uniform(0.32, 0.68)), joint, 12, 8)
    strand(
        [
            tuft + V((0, 6, 1)),
            tuft + V((0, 12, 6)),
            tuft + V((1, 16, 12)),
            tuft + V((2, 17, 23)),
            tuft + V((1, 14, 27)),
        ],
        [15, 12, 9, 4, 0.28],
        "ffb3c7",
        joint,
        n=14,
        normal=X,
    )
    strand(
        [tuft + V((0, 7, -4)), tuft + V((-6, 12, -11)), tuft + V((-8, 13, -17)), tuft + V((-5, 12, -21))],
        [10, 9, 4, 0.19],
        "ff9cb9",
        joint,
        n=12,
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
        start = pos + normals * 0.13
        occlusion = np.zeros(len(pos), dtype=np.float32)
        samples = 80
        for k in range(samples):
            z = 1 - (2 * k + 1) / samples
            a = k * pi * (3 - sqrt(5))
            direction = np.array([cos(a) * sqrt(1 - z * z), sin(a) * sqrt(1 - z * z), z], dtype=np.float32)
            weight = np.maximum(0, (direction * normals).sum(axis=1))
            active = weight > 0
            dist = scene.run(start[active], np.tile(direction, (active.sum(), 1)), query="DISTANCE")
            occlusion[active] += weight[active] / (1 + dist / 10)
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
    bone("Biscuit", None, BODY, 35)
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
    """Plant the four hooves in Idle, then separate push-off, flight and landing."""
    pose = {}

    def key(name, rot=(0, 0, 0), offset=(0, 0, 0), scale=(1, 1, 1)):
        pose[name] = (rot, offset, scale)

    phase = tau * t
    idle = clip == "Idle"
    wave = phase * (2 if idle else 1)
    flap = sin(phase * (3 if idle else 1))
    breathe = (1 - cos(wave)) * 0.5 if idle else 0.0
    nod = 2.8 * sin(wave)
    look = 12 * sin(phase) if idle else 0.0
    glance = 20 * beat(t, 0.155, 0.133) + 18 * beat(t, 0.49, 0.1) - 9 * beat(t, 0.68, 0.135) if idle else 0.0
    blink = beat(t, 0.295, 0.038) + beat(t, 0.874, 0.032) if idle else 0.0
    pitch = roll = yaw = kick = tuck = shock = pride = drift = bob = 0.0
    squash = -0.021 * breathe
    size = 1.0
    if clip == "Summon":
        fall = 1 - ease(t / 0.62)
        land = beat(t, 0.63, 0.22)
        rebound = beat(t, 0.83, 0.17)
        yaw = -42 * fall
        bob = 86 * fall + 6 * rebound
        size = 1 - 0.62 * fall
        squash = 0.115 * land
        pitch = -9 * fall + 3 * rebound
        blink = land
        flap = 1.45 * fall + 1.23 * land - 0.45 * rebound
        tuck = fall
        nod = 10 * land - 5 * rebound
    elif clip == "Attack":
        wind = beat(t, 0.18, 0.18)
        kick = beat(t, 0.45, 0.27)
        brake = beat(t, 0.74, 0.24)
        pitch = -6 * wind - 18 * kick + 2 * brake
        yaw = 6 * wind - 6 * kick + 3 * brake
        bob = 6.5 * wind + 31 * kick + 4.7 * brake
        nod = -7 * wind + 12 * kick - 5 * brake
        flap = -wind + 1.45 * kick - 0.65 * brake
        tuck = 0.75 * wind + 0.32 * brake
        squash = 0.055 * wind - 0.038 * kick
        drift = -21 * kick
    elif clip == "Hit":
        shock = beat(t, 0.31, 0.32)
        rebound = beat(t, 0.67, 0.32)
        bob = 19 * shock + 4.5 * rebound
        pitch = -9 * shock + 4 * rebound
        yaw = 9 * shock - 4 * rebound
        roll = 6 * shock
        nod = -12 * shock + 6 * rebound
        blink = beat(t, 0.34, 0.41)
        flap = -1.3 * shock + 0.68 * rebound
        tuck = shock
        squash = 0.128 * shock - 0.05 * rebound
        drift = 19 * shock
    elif clip == "Skill":
        lift = beat(t, 0.53, 0.46)
        pride = beat(t, 0.76, 0.22)
        yaw = 360 * ease((t - 0.09) / 0.8)
        pitch = -13 * lift
        bob = 46 * lift
        roll = 12 * sin(phase) * lift
        nod = -11 * pride
        flap = 1.34 * sin(phase * 2)
        tuck = lift
    elif clip == "Buff":
        pride = beat(t, 0.47, 0.47)
        bob = 28 * pride
        pitch = -6 * pride
        nod = -10 * pride
        size = 1 + 0.08 * pride
        tuck = 0.48 * pride
        flap = 1.36 * pride
    elif clip == "Death":
        shock = beat(t, 0.18, 0.19)
        drop = ease((t - 0.21) / 0.79)
        blink = ease(t / 0.2)
        pitch = -8 * shock + 13 * drop
        yaw = -52 * drop
        roll = 8 * shock + 34 * drop
        size = 1 - 0.998 * ease((t - 0.37) / 0.63)
        bob = 33 * shock + 18 * sin(pi * drop) - (BODY.z - 0.2) * (1 - size)
        tuck = drop + shock
        nod = -11 * shock + 21 * drop
        flap = sin(phase * 2) - 1.2 * drop

    # Scale about ground height when squashing the torso on impact.
    key(
        "Biscuit",
        (pitch, roll, yaw),
        (0, drift, bob - BODY.z * squash * size),
        V((1 + squash * 0.36, 1 + squash * 0.36, 1 - squash)) * size,
    )
    key("Neck", (nod * 0.5, 1.6 * sin(wave), look * 0.24))
    key("Face", (nod * 0.54, 3.6 * sin(phase) + 3 * shock, look * 0.96))
    for i in range(2):
        side = i * 2 - 1
        close = max(blink, beat(t, 0.55, 0.21) if i and clip == "Buff" else 0)
        key(
            f"Blink.{i}",
            offset=(-4 * side * close, 13 * close, 0),
            scale=(1 - 0.4 * close, 1 - 0.68 * close, 1 - 0.98 * close),
        )
        key(f"Gaze.{i}", (-2 * nod * 0.4, 0, glance + 3 * pride))
        # Bring the curved lid onto the face before the sclera retracts.
        key(f"Lid.{i}", offset=FACE @ V((0, -3.05 * ease(close / 0.52), 0)))
        key(
            f"Brow.{i}",
            (0, -side * (11 * kick - 9 * shock), 0),
            (0, 0, 0.63 * sin(wave) + 2.1 * pride - 1.2 * close + 1.2 * shock),
        )
        key(f"CandyCane.{side}", (0, side * (0.8 * sin(wave) + 2 * shock), 0))
        key(f"Ear.{side}", (5 * sin(wave) + 14 * shock, side * (6 * pride + 5 * flap), 0))
    key("Tongue", (4 * sin(wave), 6 * sin(wave), 0), scale=(1, 1, 1 + 0.08 * sin(wave) - 0.23 * kick))
    key("Fringe", (2 * flap, 3 * sin(wave) + 6 * shock, 1.8 * flap))
    key("ManeA", (2 * sin(wave) - 3 * kick, 2 * flap, 2 * sin(phase)))
    key("ManeB", (3 * sin(wave) - 4 * kick, 4 * flap, 3 * sin(phase)))
    for s in (-1, 1):
        key("Wing.Near" if s == 1 else "Wing.Far", (-6 * flap, s * (9 * flap + 5 * kick), s * 4 * flap))
    for i in range(4):
        front = i < 2
        s = i % 2 * 2 - 1
        stride = (1 if front else -1) * s * sin(wave) * tuck
        reach = (-49 if front else 26) * kick
        bend = (20 if front else -18) * tuck
        key(f"Leg.{i}", (reach + bend + 8 * stride, s * (6 * tuck + 5 * kick), 0))
        key(f"Knee.{i}", (-1.96 * bend - 10 * stride, 0, 0))
        key(f"Jelly.{i}", (0.63 * bend + 6 * stride + 8 * kick, 0, 0))
    for k in range(2):
        for i in range(3):
            delay = 0.65 * i + 0.78 * k
            vertical = sin(wave) * cos(delay) + 0.58 * sin(2 * wave) * sin(delay)
            lateral = sin(phase) * cos(delay) - 0.62 * sin(wave) * sin(delay)
            key(f"Ribbon.{k}.{i}", (5.4 * vertical - 6 * shock + 5 * kick, 3.4 * vertical, 4.65 * lateral))
    key("CandyFloss", (8 * sin(wave), 7 * sin(phase), 6 * sin(wave)))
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
                view.region_3d.view_distance = 3.25
                view.region_3d.view_perspective = "ORTHO"
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(dest / "ThienMaKeo.blend"), compress=True)


if __name__ == "__main__":
    main()
