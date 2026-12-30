"""Retopologize and animate the supplied ComfyUI Rowlet sculpt for Card War.

Blender 5.3, from this directory:
    blender -b --factory-startup -P build_rowlet.py -- --source path/to/ComfyUI_00003.glb
Add a positional output directory after -- for an editable Rowlet.blend as well.
Only the selected retopology and rig are written to the game's GLB.

Measurements below are in millimetres on the imported sculpt. Blender -Y is the
beak direction, +Z is up. All bone rest axes are aligned to the scene axes.
"""

import argparse
import itertools
import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rig_utils import OUT_DIR, create_armature, reset_scene

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
UNIT = 1.05e-3  # preserve the previous 1.01 m in-game height
SIDES = ((-1, "R"), (1, "L"))
P, F, COLORS, WEIGHTS, AO_GROUP = [], [], [], [], []
BONES = []
CACHE = {}


class Sculpt:
    """Project clean edge loops onto the high-poly model, in floor-relative space."""

    def __init__(self, path):
        bpy.ops.import_scene.gltf(filepath=str(path))
        (source,) = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        source.name = "ComfyUI • original"
        bpy.context.view_layer.update()
        bounds = [source.matrix_world @ V(p) for p in source.bound_box]
        floor = min(p.z for p in bounds)
        # Guard the projection guides against an unrelated download of the same name.
        if (source.dimensions - V((0.873, 0.864, 0.962))).length > 0.003:
            raise ValueError("Expected the original ComfyUI_00003.glb sculpt")
        source.location.z -= floor
        source.scale *= UNIT * 1000
        source.location *= UNIT * 1000
        bpy.context.view_layer.update()
        self.transform = source.matrix_world.copy()
        self.inv = self.transform.inverted()
        self.tree = BVHTree.FromObject(source, bpy.context.evaluated_depsgraph_get())
        source.hide_render = True
        source.hide_set(True)

    def cast(self, start, direction):
        p, _, _, _ = self.tree.ray_cast(self.inv @ (V(start) * UNIT), self.inv.to_3x3() @ direction)
        return (self.transform @ p) / UNIT if p is not None else None

    def front(self, x, z, guide, tolerance=12):
        hit = self.cast((x, -550, z), Y)
        return -hit.y if hit and abs(hit.y + guide) < tolerance else guide


def mix(a, b, t):
    return a + (b - a) * max(0.0, min(1.0, t))


def blend_weights(a, b, t):
    t = ease(t)
    return {a: 1.0 - t, b: t}


def smooth_loop(points, iterations=1):
    for _ in range(iterations):
        points = [(points[i - 1] + 2 * p + points[(i + 1) % len(points)]) / 4 for i, p in enumerate(points)]
    return points


def color(val):
    if isinstance(val, str):
        if val not in CACHE:
            CACHE[val] = V([c / 255.0 for c in bytes.fromhex(val)])
        return CACHE[val]
    return V(val)


def tint(a, b, t):
    return color(a).lerp(color(b), max(0.0, min(1.0, t)))


def bone(name, parent, pivot, length=16.0):
    start = V(pivot) * UNIT
    BONES.append({"name": name, "parent": parent, "head": start, "tail": start + Y * length * UNIT})
    return name


def vertex(point, col, joint, ao_tag="body"):
    point = V(point)
    i = len(P)
    P.append((point.x, point.y, point.z))
    c = color(col)
    COLORS.append((c.x, c.y, c.z))
    WEIGHTS.append(joint(point) if callable(joint) else joint)
    AO_GROUP.append(ao_tag)
    return i


def connect(a, b):
    n = len(a)
    for i in range(n):
        F.append((a[i - 1], a[i], b[i], b[i - 1]))


def rings(rows, closed=True):
    for a, b in itertools.pairwise(rows):
        connect(a, b)
    if closed:
        F.append(tuple(rows[0][::-1]))
        F.append(tuple(rows[-1]))


def interp_curve(samples, z):
    if z <= samples[0][0]:
        return samples[0][1:]
    if z >= samples[-1][0]:
        return samples[-1][1:]
    for i in range(len(samples) - 1):
        z0, z1 = samples[i][0], samples[i + 1][0]
        if z0 <= z <= z1:
            t = (z - z0) / max(1e-6, z1 - z0)
            p_prev = samples[max(i - 1, 0)]
            p0, p1 = samples[i], samples[i + 1]
            p_next = samples[min(i + 2, len(samples) - 1)]
            out = []
            for k in range(1, len(p0)):
                a, b, c, d = p_prev[k], p0[k], p1[k], p_next[k]
                out.append(
                    b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
                )
            return tuple(out)
    return samples[-1][1:]


def orb(center, radii, col, joint, n=18, m=12, frame=None, ao_tag="body"):
    rx, ry, rz = radii if hasattr(radii, "__len__") else (radii,) * 3
    c = V(center)
    rows = []
    for j in range(1, m):
        lat = -pi / 2 + j * pi / m
        row = []
        for k in range(n):
            a = tau * k / n
            q = V((cos(a) * cos(lat), sin(a) * cos(lat), sin(lat)))
            off = V((q.x * rx, q.y * ry, q.z * rz))
            p = c + (frame @ off if frame else off)
            cv = col(q, p) if callable(col) else col
            row.append(vertex(p, cv, joint, ao_tag))
        rows.append(row)
    rings(rows, closed=False)
    for sign, row in ((-1, rows[0]), (1, rows[-1])):
        q = Z * sign
        off = V((0, 0, sign * rz))
        p = c + (frame @ off if frame else off)
        cv = col(q, p) if callable(col) else col
        pole = vertex(p, cv, joint, ao_tag)
        for i in range(n):
            F.append((pole, row[i - 1], row[i]) if sign > 0 else (pole, row[i], row[i - 1]))


# Radii of the exposed body and the reconstructed areas beneath the wings,
# bib, beak and tail. The closed body remains visible when the wings open.
PROFILE = [
    (64, 35, 25, 48),
    (69, 134, 79, 104),
    (80, 209, 113, 150),
    (100, 234, 151, 165),
    (130, 265, 209, 220),
    (160, 288, 241, 257),
    (200, 305, 279, 306),
    (240, 325, 302, 336),
    (280, 341, 317, 356),
    (330, 361, 335, 378),
    (390, 379, 352, 389),
    (460, 394, 351, 398),
    (530, 404, 341, 402),
    (600, 410, 338, 395),
    (650, 402, 331, 387),
    (700, 386, 324, 371),
    (750, 363, 313, 350),
    (800, 334, 302, 324),
    (850, 292, 285, 284),
    (900, 230, 238, 218),
    (930, 174, 173, 155),
    (950, 115, 114, 102),
    (959, 62, 61, 53),
    (962, 23, 21, 20),
]
# Height of the scalloped feather hem from front to back, measured in degrees.
HEM = [
    (0, 281),
    (13, 261),
    (23, 252),
    (36, 292),
    (41, 266),
    (46, 227),
    (51, 216),
    (56, 232),
    (64, 284),
    (88, 273),
    (111, 290),
    (120, 276),
    (126, 235),
    (132, 211),
    (138, 209),
    (144, 229),
    (151, 203),
    (157, 190),
    (163, 211),
    (172, 187),
    (180, 177),
]


def neck_weights(p):
    # Ease the twist into the back over a larger area than the face.
    start = mix(240, 305, (-p.y - 100) / 160)
    return blend_weights("Body", "Head", (p.z - start) / (422 - start))


def build_body(sculpt):
    rows = []
    n = 64
    for j in range(37):
        row = []
        for i in range(n):
            a = tau * i / n
            angle = min(i, n - i) * 360 / n
            (edge,) = interp_curve(HEM, angle)
            if j < 10:
                z = mix(64, edge - 5, (j / 9) ** 1.7)
            elif j <= 13:
                z = edge + [-2, 0, 4, 12][j - 10]
            elif j < 20:
                z = mix(edge + 12, 421, (j - 13) / 7)
            else:
                z = 420 + 542 * sin((j - 19) * pi / 34)
            rx, front, back = interp_curve(PROFILE, z)
            center = V((0, (back - front) / 2, z))
            axis = V((rx * sin(a), -(front + back) / 2 * cos(a), 0))
            ray = axis.normalized()
            hit = sculpt.cast(center + ray * 600, -ray)
            offset = 0.0
            if hit:
                # Project onto the scan except where a separate part hides the skin.
                offset = (hit - center).dot(ray) - axis.length
                wing = ease((angle - 48) / 14) * ease((132 - angle) / 15)
                visible = mix(1.0, ease((z - 425) / 155), wing)
                if angle < 54 and 205 < z < 808:
                    visible *= max(ease((angle - 39) / 15), ease((z - 756) / 52))
                if angle > 143 and z < 280:
                    visible *= ease((z - 210) / 70)
                offset = mix(0, max(-9, min(12, offset)), visible)
            bevel = {9: -4, 10: -4, 11: 3, 12: 7, 13: 6}.get(j, 0)
            row.append(center + axis + ray * (offset + bevel))
        loop = []
        for point in smooth_loop(row, 2):
            if j < 11:
                paint = tint("fcf8ef", "dad4d3", max(0, (j - 7) / 3))
            else:
                paint = tint("cd9363", "efc899", (point.z - 200) / 670)
                if j == 11:
                    paint = "a76842"
            loop.append(vertex(point, paint, neck_weights, "white" if j < 11 else "torso"))
        rows.append(loop)
    rings(rows)


def mask_depth(x, z):
    h = z - 620
    # Fit through the ivory facial disc behind the beak and pupils.
    return 362 - 0.00125 * x * x - 0.105 * h - 0.00065 * h * h


def build_facial_disc(sculpt):
    # A single continuous heart-shaped patch. Each lobe follows a measured
    # elliptical arc from the notch at the brow to the one below the beak.
    arc = []
    for s, _ in SIDES:
        for i in range(40):
            a = (-2.255 + 4.51 * i / 40) * s
            arc.append((s * (120 + 190 * cos(a)), 621 + 198 * sin(a)))
    rows = []
    for t, depth, paint in [
        (0.09, 0, "fffaf2"),
        (0.24, 0, "fffaf2"),
        (0.39, 0, "fffaf2"),
        (0.53, 0, "fffaf2"),
        (0.67, 0, "fffaf2"),
        (0.79, 0, "fffaf2"),
        (0.89, 0, "fffaf2"),
        (0.95, 0, "fffaf2"),
        (0.985, -1, "fffaf1"),
        (1, -4, "f5eee3"),
        (1.005, -10, "cead93"),
        (0.99, -55, "b78c68"),
    ]:
        row = []
        for x, z in arc:
            x, z = x * t, mix(621, z, t)
            fit = mask_depth(x, z)
            scanned = sculpt.front(x, z, fit - 8, 18) + 8
            row.append(V((x, -mix(fit, scanned, 0.62) - depth, z)))
        rows.append([vertex(p, paint, "Head", "disc") for p in smooth_loop(row)])
    rings(rows)


def build_eyes(sculpt):
    for s, side in SIDES:
        # An iris and a separately retracting catchlight stay tangent to the
        # curved disc. Their blink axes follow the slight slope of the face.
        for pupil in [True, False]:
            name = ("Eye." if pupil else "Glint.") + side
            rows = []
            n = 36 if pupil else 22
            for t, relief in [(0.12, 7), (0.65, 6.5), (0.94, 6), (1, 4.5), (0.76, -7)]:
                row = []
                for i in range(n):
                    a = tau * i / n
                    x = s * (159 + (50 if pupil else 16.5) * t * cos(a) - (0 if pupil else 3))
                    z = 620 + (81 if pupil else 28) * t * sin(a) + (0 if pupil else 6)
                    fit = mask_depth(x, z)
                    d = mix(fit, sculpt.front(x, z, fit - 8, 18) + 8, 0.50)
                    d += 2 + relief if pupil else 10 + relief * 0.60
                    paint = tint("211b22", "674232", ease((612 - z) / 76)) if pupil else "ffffff"
                    row.append(vertex((x, -d, z), paint, name, "eye"))
                rows.append(row)
            rings(rows)


def build_beak(sculpt):
    # Each row follows the source from cheek to cheek. Complete the unseen
    # rear half so that the orange mandible can hinge away during a hoot.
    upper = [
        (565, 9, 419),
        (572, 51, 425),
        (581, 72, 428),
        (594, 79, 430),
        (616, 80, 430),
        (642, 77, 428),
        (669, 72, 422),
        (694, 62, 412),
        (717, 50, 401),
        (738, 35, 386),
        (752, 21, 373),
        (757, 8, 364),
    ]
    lower = [
        (491, 11, 368),
        (496, 30, 380),
        (508, 49, 394),
        (526, 62, 405),
        (547, 71, 417),
        (563, 75, 419),
        (573, 76, 421),
        (586, 75, 413),
        (597, 67, 406),
    ]
    for top, profile in [(True, upper), (False, lower)]:
        rows = []
        for j, (z, width, extent) in enumerate(profile):
            row = []
            for i in range(28):
                a = tau * i / 28
                x = width * sin(a)
                h = z + (15 * sin(a) ** 2 * (ease((615 - z) / 36) if top else ease((z - 506) / 57)))
                d = 349 + (extent - 349) * cos(a)
                if cos(a) > 0 and (z >= 585 if top else 510 < z <= 559):
                    d = mix(d, sculpt.front(x, h, d, 13), 0.58)
                if top:
                    paint = ("926449", "e3c7a4", "fff9eb")[min(2, j)]
                else:
                    paint = tint("ffae51", "e77931", (z - 508) / 62) if j < 6 else "723b31"
                row.append(
                    vertex((x, -d, h), paint, "Head" if top else "Beak.Lower", "white" if top else "body")
                )
            rows.append(row)
        rings(rows)
    orb((0, -363, 575), (70, 35, 31), "612f30", "Head", 20, 10)


def build_bowtie(sculpt):
    # Broad, pointed leaf halves and narrow inset veins on the original bow.
    for s, side in SIDES:
        rows = []
        for x, lo, hi in [
            (0, 278, 352),
            (19, 262, 367),
            (45, 250, 385),
            (75, 244, 392),
            (104, 243, 394),
            (132, 246, 391),
            (158, 254, 384),
            (181, 267, 372),
            (201, 283, 354),
            (215, 301, 339),
            (224, 317, 323),
        ]:
            row = []
            for i in range(20):
                a = tau * i / 20
                q = sin(a)
                z = (lo + hi) / 2 + (hi - lo) / 2 * q
                mid = 331 - 0.00099 * x * x
                d = mid + (hi - lo) * 0.245 * cos(a) + 0.105 * (hi - lo) * q
                if cos(a) > 0:
                    d = mix(d, sculpt.front(s * x, z, d, 18), 0.48 * ease((200 - x) / 37))
                vein = ease((x - 3) / 32) * ease((191 - x) / 58) * max(0, cos(a)) ** 2
                d += 14 - 7 * vein * max(0, 1 - abs(q) * 4)
                green = tint("299b70", "6bd59b", 0.43 + q * 0.53)
                paint = tint(green, "177251", vein * max(0, 1 - abs(q) * 5) * 0.73)
                row.append(vertex((x * s, -d, z), paint, "Leaf." + side))
            rows.append(row)
        rings(rows)
    orb((0, -364, 317), (23, 23, 31), "39ae7b", "Bowtie", 18, 10)


# Outline in the side view (forward, height, thickness at the turn). The
# lower three lobes and the slightly swept tip are traced from the scan.
WING = [
    (-208, 391, 14),
    (-206, 350, 15),
    (-199, 309, 18),
    (-189, 273, 19),
    (-177, 240, 22),
    (-160, 208, 24),
    (-139, 183, 25),
    (-117, 164, 25),
    (-101, 159, 23),
    (-91, 181, 23),
    (-82, 153, 24),
    (-69, 136, 24),
    (-52, 126, 23),
    (-36, 126, 23),
    (-20, 133, 24),
    (-7, 154, 25),
    (7, 186, 24),
    (17, 159, 24),
    (31, 157, 24),
    (50, 166, 23),
    (72, 184, 22),
    (97, 211, 22),
    (120, 248, 22),
    (139, 292, 22),
    (156, 337, 22),
    (164, 381, 20),
    (164, 421, 17),
    (152, 460, 13),
    (134, 496, 12),
    (109, 525, 12),
    (77, 547, 12),
    (42, 560, 12),
    (3, 567, 12),
    (-38, 566, 12),
    (-76, 559, 12),
    (-115, 545, 12),
    (-147, 523, 12),
    (-173, 497, 12),
    (-192, 464, 12),
    (-203, 430, 13),
]


def build_wings(sculpt):
    for s, side in SIDES:
        outer = []
        layers = [0.12, 0.35, 0.56, 0.72, 0.84, 0.92, 0.975, 1.0]
        residual = []
        for t in layers:
            points = []
            for y0, z0, thick in WING:
                y = mix(-20, y0, t)
                z = mix(376, z0, t)
                guide = 437 - 0.00135 * (y + 20) ** 2 - 0.00106 * (z - 424) ** 2
                hit = sculpt.cast((s * 540, -y, z), -s * X)
                surface = abs(hit.x) if hit and abs(abs(hit.x) - guide) < 37 else guide
                if t > 0.92:
                    # Continue the tangent beyond the last reliable ray hit.
                    # The scan folds back under itself at the flight feathers.
                    surface = guide + residual[len(points)]
                elif t == 0.92:
                    residual.append(surface - guide)
                # A rounded leading edge and a recessed fold between the tips.
                fold = 0
                for seam in [-91, 7]:
                    fold += 10 * ease((16 - abs(y - seam + (z - 165) * 0.14)) / 16) * ease((280 - z) / 105)
                x = surface + 5 - fold - (thick + 9) * (1 - sqrt(1 - t**6))
                points.append(V((s * x, -y, z)))
            outer.append(smooth_loop(points))
        rows = []
        for back in [False, True]:
            for j in reversed(range(len(layers) - 1)) if back else range(len(layers)):
                row = []
                for i, p in enumerate(outer[j]):
                    x, y, z = p
                    if back:
                        x -= s * 2 * mix(49, WING[i][2] + 9, layers[j] ** 4) * sqrt(1 - layers[j] ** 6)
                    paint = tint("c48b60", "edc79a", (z - 155) / 405)
                    paint = tint(paint, "a56750", 0.34 if back else 0.08 * layers[j])
                    weights = blend_weights("Wing." + side, "Tip." + side, (360 - z) / 157)
                    row.append(vertex((x, y, z), paint, weights))
                rows.append(row)
        rings(rows)


def build_tail(sculpt):
    # Fan the original three tail feathers about the rump. Project their
    # upper surfaces onto the exposed green area, then close the underside.
    for s in [-1, 0, 1]:
        rows = []
        for i, r in enumerate([0.26, 0.57, 0.83, 0.97, 1.0, 0.97, 0.88, 0.75, 0.53, 0.29, 0.08]):
            t = i / 10
            x = s * (94 + 19 * t)
            back = mix(265, 431 - 37 * abs(s), t)
            z = mix(239, 77 + 12 * abs(s), t)
            row = []
            for j in range(16):
                a = tau * j / 16
                dx = (70 if s else 80) * r * cos(a)
                depth = (40 if s else 45) * r * sin(a)
                point = V((x + dx, back + 0.72 * depth, z + 0.7 * depth))
                normal = V((0, 0.72, 0.7))
                if depth > 0:
                    hit = sculpt.cast(point + normal * 75, -normal)
                    if hit and (hit - point).length < 26:
                        point = point.lerp(hit, 0.7)
                paint = tint("238766", "61cd98", 0.45 + 0.45 * sin(a) - 0.1 * abs(s))
                row.append(vertex(point, paint, "Tail"))
            rows.append(row)
        rings(rows)


def build_feet(sculpt):
    # The feet are fused into the belly in the input. Sample their toe and
    # heel profiles from above, rebuilding the occluded arch with a flat sole.
    shape = [
        (0, 94, 14, 128, 14, 16),
        (13, 94, 25, 126, 23, 26),
        (32, 99, 32, 126, 34, 32),
        (62, 106, 41, 127, 46, 36),
        (99, 112, 49, 146, 49, 38),
        (135, 111, 50, 166, 46, 39),
        (164, 112, 51, 181, 42, 39),
        (195, 115, 53, 198, 39, 38),
        (221, 119, 50, 212, 35, 36),
        (242, 122, 48, 224, 29, 34),
        (257, 123, 46, 232, 22, 32),
        (272, 126, 42, 239, 16, 30),
        (288, 131, 36, 244, 8, 28),
        (302, 135, 30, 0, 0, 25),
        (320, 139, 22, 0, 0, 20),
        (331, 141, 14, 0, 0, 16),
        (336, 142, 5, 0, 0, 11),
    ]
    for s, side in SIDES:
        name = "Foot." + side
        for toe in [0, 1]:
            rows = []
            for dist, c0, r0, c1, r1, h in shape:
                if toe and not r1:
                    break
                c, r = (c1, r1) if toe else (c0, r0)
                y = 124 - dist
                row = []
                for i in range(12):
                    a = tau * i / 12
                    x = (c + r * cos(a)) * s
                    z = (
                        h
                        * (1 + sin(a))
                        * (mix(1, 0.43, ((dist - 180) / 108) ** 2) if toe and dist > 180 else 1.0)
                    )
                    if z > 34:
                        hit = sculpt.cast((x, y, 88), -Z)
                        if hit and 27 < hit.z < 80 and abs(hit.z - z) < 16:
                            z = mix(z, hit.z, 0.38)
                    if sin(a) < -0.49:
                        z = 0
                    paint = tint("c2572c", "ff9c42", z / 69)
                    row.append(vertex((x, y, z), paint, name))
                rows.append(row)
            rings(rows)
        orb((s * 128, -4, 81), (63, 58, 46), "de752d", name, 16, 8)


def build_skeleton():
    bone("Root", None, (0, 0, 0), 85)
    bone("Body", "Root", (0, 4, 390), 105)
    bone("Head", "Body", (0, 8, 462), 130)
    bone("Beak.Lower", "Head", (0, -348, 576), 52)
    bone("Bowtie", "Body", (0, -330, 319), 45)
    bone("Tail", "Body", (0, 253, 243), 86)
    for s, side in SIDES:
        bone("Foot." + side, "Root", (s * 130, 0, 80), 68)
        bone("Wing." + side, "Body", (s * 362, 20, 493), 88)
        bone("Tip." + side, "Wing." + side, (s * 392, 20, 291), 65)
        bone("Leaf." + side, "Bowtie", (s * 12, -354, 318), 45)
        bone("Eye." + side, "Head", (s * 159, -336, 620), 38)
        bone("Glint." + side, "Eye." + side, (s * 156, -347, 626), 24)


def bake_contact_ao(mesh):
    rgb = np.array(COLORS, dtype=np.float32)
    mesh.calc_loop_triangles()
    coords = [v.co.copy() for v in mesh.vertices]
    tris = [tri.vertices[:] for tri in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(coords, tris, all_triangles=True)

    samples = 48
    dirs = []
    for k in range(samples):
        a = k * pi * (3.0 - sqrt(5.0))
        z = (2 * k + 1) / samples - 1.0
        r = sqrt(max(0.0, 1.0 - z * z))
        dirs.append(V((cos(a) * r, sin(a) * r, z)))

    max_dist = 86.0 * UNIT
    eps = 0.94 * UNIT
    for v in mesh.vertices:
        tag = AO_GROUP[v.index]
        if tag in {"eye", "disc"}:
            continue
        n = v.normal
        origin = coords[v.index] + n * eps
        occ = 0.0
        for d in dirs:
            w = d.dot(n)
            if w <= 0.0:
                continue
            hit = tree.ray_cast(origin, d, max_dist)
            if hit[3] is not None:
                occ += w * (1.0 - hit[3] / max_dist)
        amount = min(0.68, occ * 2.8 / samples)
        # Avoid baking dark silhouettes of the moving wings on the torso.
        if tag == "torso":
            amount *= 0.28
        if tag == "white":
            rgb[v.index] *= np.array(
                [1.0 - 0.15 * amount, 1.0 - 0.16 * amount, 1.0 - 0.12 * amount], dtype=np.float32
            )
        else:
            rgb[v.index] *= np.array(
                [1.0 - 0.26 * amount, 1.0 - 0.28 * amount, 1.0 - 0.22 * amount], dtype=np.float32
            )

    rgb = np.clip(rgb, 0.0, 1.0)
    linear = np.where(rgb < 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
    rgba = np.column_stack([linear, np.ones(len(rgb), dtype=np.float32)])
    attr.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = attr


def rig_model(sculpt):
    P.clear()
    F.clear()
    COLORS.clear()
    WEIGHTS.clear()
    AO_GROUP.clear()
    BONES.clear()
    build_skeleton()
    build_body(sculpt)
    build_facial_disc(sculpt)
    build_beak(sculpt)
    build_eyes(sculpt)
    build_bowtie(sculpt)
    build_wings(sculpt)
    build_tail(sculpt)
    build_feet(sculpt)

    arm = create_armature("Rowlet", BONES)
    mesh = bpy.data.meshes.new("RowletOwl")
    mesh.from_pydata([V(p) * UNIT for p in P], [], F)
    mesh.update()

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()

    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    mesh.set_sharp_from_angle(angle=radians(76))
    mesh.update()

    bake_contact_ao(mesh)

    mat = bpy.data.materials.new("RowletGlaze")
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.45
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Candy"
    mat.node_tree.links.new(paint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new("Rowlet", mesh)
    bpy.context.collection.objects.link(obj)
    for b in BONES:
        obj.vertex_groups.new(name=b["name"])
    for i, w in enumerate(WEIGHTS):
        for name, fac in ({w: 1.0} if isinstance(w, str) else w).items():
            if fac > 0.0:
                obj.vertex_groups[name].add([i], fac, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("RowletRig", "ARMATURE").object = arm
    print(f"[Rowlet] {len(P)} verts, {len(mesh.loop_triangles)} tris, {len(BONES)} bones")
    return arm, obj


# 30 fps. The host handles the world-space attack lunge and hit flash.
CLIPS = {"Idle": 144, "Summon": 21, "Attack": 16, "Skill": 32, "Buff": 20, "Hit": 12, "Death": 23}


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def beat(t, peak, span):
    return ease(1 - abs(t - peak) / span)


def choreography(clip, t):
    pose = {}

    def key(name, rot=(0.0, 0.0, 0.0), offset=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
        pose[name] = (rot, offset, scale)

    phase = t * tau
    spin = rise = shift = bob = pitch = roll = squash = 0.0
    look = tilt = nod = blink = wink = hoot = 0.0
    spread = sweep = bend = tuck = leaf = tail = 0.0
    size = 1.0
    if clip == "Idle":
        breath = 0.5 - 0.5 * cos(phase * 3)
        glance = ease((t - 0.13) / 0.09) - ease((t - 0.36) / 0.13)
        listen = ease((t - 0.57) / 0.12) - ease((t - 0.78) / 0.16)
        look = 19 * glance - 13 * listen
        tilt = -8 * beat(t, 0.29, 0.15) + 5 * listen
        nod = -3 * breath + 5 * beat(t, 0.51, 0.06)
        bob = 7 * breath
        roll = 1.8 * sin(phase)
        squash = -0.011 * breath
        spread = 3.5 * breath + 9 * beat(t, 0.72, 0.078)
        bend = 3 * sin(phase * 3)
        leaf = 3.5 * sin(phase * 3)
        tail = 5 * sin(phase * 3)
        blink = max(beat(t, 0.118, 0.025), beat(t, 0.504, 0.025), beat(t, 0.878, 0.026))
        hoot = 12 * beat(t, 0.33, 0.05)
    elif clip == "Summon":
        fall = 1 - ease(t / 0.60)
        land = beat(t, 0.63, 0.19)
        bounce = beat(t, 0.83, 0.17)
        size = 0.32 + 0.68 * ease(t / 0.45)
        rise = 347 * fall + 26 * bounce
        spin = -42 * fall
        squash = 0.13 * land - 0.034 * bounce
        spread = 88 * fall + 34 * beat(t, 0.46, 0.27) + 18 * bounce
        bend = -23 * fall + 17 * land
        tuck = fall
        nod = 13 * land - 9 * bounce
        leaf = 19 * land - 12 * bounce
        blink = land
        hoot = 17 * bounce
    elif clip == "Attack":
        wind = beat(t, 0.16, 0.16)
        strike = beat(t, 0.414, 0.26)
        recoil = beat(t, 0.77, 0.23)
        pitch = -9 * wind + 15 * strike - 5 * recoil
        nod = 9 * wind - 5 * strike
        rise = 161 * strike + 18 * recoil
        shift = 48 * wind - 69 * strike
        spread = 39 * wind + 94 * beat(t, 0.34, 0.30) + 19 * recoil
        bend = -30 * strike + 16 * recoil
        sweep = 31 * strike
        squash = 0.08 * wind - 0.044 * strike + 0.07 * recoil
        leaf = 17 * strike
        tail = 18 * strike
        tuck = strike
        hoot = 21 * beat(t, 0.35, 0.16)
        blink = recoil
    elif clip == "Skill":
        lift = beat(t, 0.50, 0.435)
        flap = sin(phase * 3)
        spin = 360 * ease((t - 0.105) / 0.73)
        rise = (235 + 16 * flap) * lift
        roll = -12 * lift
        pitch = -8 * lift
        tuck = lift
        spread = (92 + 31 * flap) * lift
        bend = -24 * cos(phase * 3) * lift
        tail = 20 * lift
        leaf = 18 * flap * lift
        hoot = 21 * lift
        squash = 0.09 * (beat(t, 0.10, 0.1) + beat(t, 0.86, 0.14))
    elif clip == "Buff":
        hop = beat(t, 0.48, 0.38)
        rise = 125 * hop
        pitch = -6 * hop
        tilt = 11 * hop
        spread = 79 * hop
        bend = 16 * hop
        tuck = 0.7 * hop
        leaf = 20 * sin(phase * 2) * hop
        hoot = 17 * hop
        wink = beat(t, 0.49, 0.24)
        squash = 0.08 * (beat(t, 0.12, 0.12) + beat(t, 0.86, 0.14))
    elif clip == "Hit":
        shock = beat(t, 0.29, 0.29)
        recoil = beat(t, 0.69, 0.31)
        pitch = -15 * shock + 6 * recoil
        roll = 11 * shock - 3 * recoil
        shift = 65 * shock
        rise = 63 * shock
        spread = 51 * shock
        bend = -18 * shock
        squash = 0.13 * shock - 0.03 * recoil
        tuck = shock
        blink = beat(t, 0.34, 0.34)
        hoot = 19 * shock
        leaf = 18 * recoil
    elif clip == "Death":
        shock = beat(t, 0.16, 0.16)
        fade = ease((t - 0.28) / 0.72)
        size = 1 - 0.998 * fade
        rise = 94 * shock + 28 * sin(pi * fade)
        spin = -35 * fade
        pitch = -11 * shock + 22 * fade
        tilt = 18 * fade
        nod = 13 * fade
        spread = 54 * shock + 18 * fade
        tuck = shock + fade
        blink = ease(t / 0.14)
        squash = 0.14 * fade
        leaf = 24 * fade

    key("Root", (0, 0, spin), (0, 0, rise), (size,) * 3)
    key(
        "Body",
        (pitch, roll, 0),
        (0, shift, bob - 225 * squash),
        (1 + 0.30 * squash, 1 + 0.30 * squash, 1 - squash),
    )
    key("Head", (nod, tilt, look))
    key("Bowtie", (leaf * 0.25, leaf * 0.32, 0))
    key("Tail", (tail, 0, -0.42 * look))
    key("Beak.Lower", (hoot, 0, 0))
    for s, side in SIDES:
        shut = ease(max(blink, wink if s == 1 else 0) / 0.66)
        key("Wing." + side, (-0.09 * spread, -s * spread, s * sweep))
        key("Tip." + side, (0, -s * bend, 0))
        key("Foot." + side, (-16 * tuck, 0, s * 8 * tuck), (0, 16 * tuck, 17 * tuck))
        key("Leaf." + side, (0, s * leaf * 0.68, 0))
        key("Eye." + side, offset=(0, -3 * shut, 0), scale=(1 - 0.04 * shut, 1, 1 - 0.92 * shut))
        key("Glint." + side, offset=(0, 18 * shut, 0), scale=(1 - 0.99 * shut,) * 3)
    return pose


def actions(arm):
    ad = arm.animation_data_create()
    for clip, frames in CLIPS.items():
        act = bpy.data.actions.new(clip)
        ad.action = act
        for f in range(frames + 1):
            for name, (rot, off, scl) in choreography(clip, f / frames).items():
                pb = arm.pose.bones[name]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = tuple(map(radians, rot))
                pb.location = V(off) * UNIT
                pb.scale = scl
                for prop in ("rotation_euler", "location", "scale"):
                    pb.keyframe_insert(data_path=prop, frame=f + 1, group=name)
        ad.action = None
        tr = ad.nla_tracks.new()
        tr.name = clip
        tr.mute = True
        tr.strips.new(clip, 1, act)
    for tr in ad.nla_tracks:
        tr.mute = False


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("dest", type=Path, nargs="?")
    parser.add_argument("--source", type=Path, default=Path.home() / "Downloads" / "ComfyUI_00003.glb")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else [])
    if not args.source.is_file():
        parser.error(f"Pass the source Rowlet GLB with --source (missing {args.source})")
    reset_scene()
    arm, obj = rig_model(Sculpt(args.source.resolve()))
    actions(arm)
    sc = bpy.context.scene
    sc.frame_end = CLIPS["Idle"] + 1
    sc.frame_set(1)

    glb_path = Path(OUT_DIR) / "rowlet.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
        export_anim_slide_to_zero=True,
        export_force_sampling=True,
        export_texcoords=False,
        export_vertex_color="ACTIVE",
    )
    print(f"[Rowlet] Exported {glb_path} ({glb_path.stat().st_size / 1024.0:.1f} KB)")
    if args.dest:
        args.dest.mkdir(parents=True, exist_ok=True)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = tr.name != "Idle"
        sc.frame_set(1)
        # Open the editable file facing the character, with its colours visible.
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                v = area.spaces.active
                v.shading.color_type = "VERTEX"
                v.overlay.show_overlays = False
                v.region_3d.view_distance = 1.9
                v.region_3d.view_location = V((0, 0, 0.50))
                v.region_3d.view_rotation = V((0.32, 1, -0.11)).to_track_quat("-Z", "Y")
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(args.dest / "Rowlet.blend"), compress=True)


if __name__ == "__main__":
    main()
