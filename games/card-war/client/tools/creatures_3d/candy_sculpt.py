"""Mesh, pastry patterns and animation tools for the five Candy creatures.

Blender 5.3. Use millimetres in a Z-up space, with -Y facing the viewer.
Run build_all_pilot.py or one builder, optionally passing -- <blend-directory>.
The game gets one skinned surface and one embedded pattern atlas per creature.
"""

import itertools
import sys
from functools import lru_cache
from math import copysign, cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from rig_utils import OUT_DIR, create_armature, reset_scene

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
FRONT = -Y
SIDES = ((-1, "R"), (1, "L"))
WHITE = "fffaf0"
COCOA = "592a27"
SPRINKLES = ["ef536a", "63ccad", "62c6f0", "ffc542", "ef87c1", "a586e7"]
CLIPS = {"Idle": 120, "Summon": 21, "Attack": 17, "Skill": 32, "Buff": 20, "Hit": 13, "Death": 24}


def angles(n):
    return [tau * i / n for i in range(n)]


def rotation(x=0, y=0, z=0):
    return Euler(tuple(map(radians, (x, y, z)))).to_matrix()


def clamp(x):
    return max(0.0, min(1.0, x))


def smooth(x):
    x = clamp(x)
    return x * x * (3 - 2 * x)


def pulse(t, center, width):
    return smooth(1 - abs(t - center) / width)


@lru_cache(None)
def rgb(c):
    return V([v / 255 for v in bytes.fromhex(c)])


def color(c):
    return rgb(c) if isinstance(c, str) else V(c)


def tint(a, b, t):
    return color(a).lerp(color(b), clamp(t))


def weights(a, b, t):
    t = smooth(t)
    return {a: 1 - t, b: t}


def spline(values, subdivisions):
    """Cardinal spline through the authored centerline and section radii."""
    result = []
    for i in range(len(values) - 1):
        a, b, c, d = values[max(0, i - 1)], values[i], values[i + 1], values[min(len(values) - 1, i + 2)]
        for k in range(subdivisions):
            t = k / subdivisions
            result.append(
                b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
            )
    return result + [values[-1]]


def pattern():
    # Repeating U, padded V bands. The plain band also colours tiny accents.
    y, x = np.mgrid[:512, :512] / 512.0
    img = np.ones((512, 512, 4), np.float32)
    u = x * 16
    v = (y - 0.32) * 16
    edge = np.minimum(abs((u + v) % 1 - 0.5), abs((u - v) % 1 - 0.5))
    wafer = 1 - 0.27 * (1 - np.exp(-((edge / 0.102) ** 4))) - 0.19 * np.exp(-(((edge - 0.13) / 0.047) ** 2))
    zone = (y > 0.15) & (y < 0.49)
    img[zone, :3] = wafer[zone, None] ** [0.61, 1.1, 1.46]
    # Recessed pinholes and the raised lower lip on digestive biscuits.
    v = (y - 0.65) * 16
    dot = (u % 1 - 0.50) ** 2 + (v % 1 - 0.5) ** 2
    cookie = 0.92 - 0.52 * np.exp(-dot / 0.010) + 0.08 * np.exp(-(((np.sqrt(dot) - 0.145) / 0.044) ** 2))
    zone = (y > 0.50) & (y < 0.80)
    img[zone, :3] = cookie[zone, None] ** [0.8, 1.25, 1.62]
    img[(y > 0.82) & (x * 8 % 1 < 0.48), :3] = [1.0, 0.25, 0.34]
    img[(y > 0.82) & (x * 8 % 1 < 0.07), :3] = [0.86, 0.19, 0.30]
    rainbow = np.array(
        [
            [1.0, 0.43, 0.55],
            [1.0, 0.95, 0.76],
            [0.31, 0.83, 0.88],
            [1.0, 0.49, 0.64],
            [1.0, 0.80, 0.29],
            [1.0, 0.98, 0.83],
        ]
    )
    strip = (y > 0.093) & (y < 0.154)
    img[strip, :3] = rainbow[(x[strip] * 12).astype(int) % 6]
    tex = bpy.data.images.new("Confection", 512, 512, alpha=False)
    tex.pixels.foreach_set(img.ravel())
    tex.pack()
    return tex


def pastry(x, y, step, holes=False):
    return (0.5 + x / (16 * step), (0.65 if holes else 0.32) + max(-0.128, min(0.128, y / (16 * step))))


class Candy:
    def __init__(self, slug, unit=0.001, triangle_budget=14500):
        reset_scene()
        self.name = slug
        self.triangle_budget = triangle_budget
        self.unit = unit
        self.bones = []
        self.pts = []
        self.paint = []
        self.joints = []
        self.faces = []
        self.uv = []
        self.bone("Root", None, (0, 0, 0))

    def bone(self, name, parent, p, length=65):
        start = V(p) * self.unit
        self.bones.append(
            {"name": name, "parent": parent, "head": start, "tail": start + Y * length * self.unit}
        )
        return name

    def point(self, p, c, bone, uv=(0.5, 0.07)):
        p = V(p)
        self.pts.append(p * self.unit)
        self.paint.append(color(c))
        self.joints.append(bone(p) if callable(bone) else bone)
        self.uv.append(uv)
        return len(self.pts) - 1

    def loft(self, rows, loop=False):
        for a, b in zip(rows, rows[1:] + ([rows[0]] if loop else [])):
            assert len(a) == len(b)
            for i in range(len(a)):
                self.faces.append((a[i - 1], a[i], b[i], b[i - 1]))
        if not loop:
            self.faces.extend((tuple(rows[0][::-1]), tuple(rows[-1])))

    def egg(self, center, r, c, bone, n=14, m=9, rot=None, uv=None, shape=1):
        """Rounded ellipsoid or superellipsoid with optional local paint and UV."""
        center = V(center)
        r = V(r if isinstance(r, (tuple, list)) else (r,) * 3)

        def add(q):
            if shape != 1:
                q = V([copysign(abs(t) ** shape, t) for t in q])
            off = q * r
            p = center + (rot @ off if rot else off)
            col = c(q) if callable(c) else c
            return self.point(p, col, bone, uv(off) if uv else (0.5, 0.07))

        rows = []
        for j in range(1, m):
            lat = pi * j / m - pi / 2
            rows.append([add(V((cos(a) * cos(lat), sin(a) * cos(lat), sin(lat)))) for a in angles(n)])
        for a, b in itertools.pairwise(rows):
            self.faces.extend((a[i - 1], a[i], b[i], b[i - 1]) for i in range(n))
        for pole, row in [(add(-Z), rows[0][::-1]), (add(Z), rows[-1])]:
            self.faces.extend((pole, row[i - 1], row[i]) for i in range(n))

    def tube(self, path, r, c, bone, n=8, steps=1, normal=None, stripe=0, loop=False):
        """Sweep a tapered oval. The broad axis is perpendicular to normal."""
        pts = list(map(V, path))
        radii = r if isinstance(r, list) else [r] * len(path)
        assert len(radii) == len(path)
        radii = [V(a if isinstance(a, tuple) else (a, a)) for a in radii]
        if steps > 1:
            pts = spline(pts, steps)
            radii = spline(radii, steps)
        rows = []
        length = 0
        axis = None
        for i, p in enumerate(pts):
            if i:
                length += (p - pts[i - 1]).length
            prev = pts[i - 1] if i or loop else pts[0]
            after = pts[(i + 1) % len(pts)] if loop else pts[min(i + 1, len(pts) - 1)]
            tangent = (after - prev).normalized()
            if normal is not None:
                axis = V(normal).cross(tangent)
            elif axis is None:
                axis = (X if abs(tangent.x) < 0.9 else Y).cross(tangent)
            else:
                axis = axis - tangent * axis.dot(tangent)
            if axis.length < 0.0001:
                raise ValueError("Invalid section at " + str(p))
            axis.normalize()
            other = tangent.cross(axis)
            w, h = radii[i]
            row = []
            for a in angles(n):
                u, v = cos(a), sin(a)
                col = c(i / (len(pts) - 1), a) if callable(c) else c
                uv = (
                    (length / abs(stripe) / 8 + 0.027 * u, 0.91 if stripe > 0 else 0.121)
                    if stripe
                    else (0.5, 0.07)
                )
                row.append(
                    self.point(p + max(0.35, w) * u * axis + max(0.35, h) * v * other, col, bone, uv)
                )
            rows.append(row)
        self.loft(rows, loop)

    def box(self, center, size, bevel, c, bone, rot=None, uv=None):
        """Rounded wafer block, with independent bevelled top and bottom."""
        center = V(center)
        x, y, z = V(size) * 0.5
        b = min(bevel, x * 0.98, y * 0.98, z * 0.98)
        rows = []
        for s in [-1, 1]:
            for angle in [88, 47, 0] if s < 0 else [0, 47, 88]:
                r = b * cos(radians(angle))
                h = s * (z - b + b * sin(radians(angle)))
                row = []
                for k, (i, j) in enumerate([(1, 1), (-1, 1), (-1, -1), (1, -1)]):
                    for a in [0, pi / 4, pi / 2]:
                        q = V(
                            (
                                i * (x - b) + r * cos(k * pi / 2 + a),
                                j * (y - b) + r * sin(k * pi / 2 + a),
                                h,
                            )
                        )
                        p = center + (rot @ q if rot else q)
                        row.append(self.point(p, c, bone, uv(q) if uv else (0.5, 0.07)))
                rows.append(row)
        self.loft(rows)

    def drop(self, p, r, c, bone):
        self.egg(p, r, c, bone, 8, 5)

    def sprinkle(self, p, d, c, bone, r=5):
        p = V(p)
        d = V(d) * 0.5
        self.tube([p - d, p - d * 0.7, p + d * 0.7, p + d], [0.45 * r, r, r, 0.45 * r], c, bone, 5)

    def star(self, p, r, c, bone, rot=None):
        rows = []
        for t, y in [(0.73, 5), (1, 1), (0.91, -5), (0.28, -9)]:
            row = []
            for i, a in enumerate(angles(10)):
                size = r * t * (1 if i % 2 == 0 else 0.56)
                q = V((sin(a) * size, y, cos(a) * size))
                row.append(self.point(V(p) + (rot @ q if rot else q), c, bone))
            rows.append(row)
        self.loft(rows)

    def eye(self, p, rx, rz, side, yaw=0, lashes=False, parent="Head"):
        """A sloped sclera, chocolate iris, twin highlights and a separate blink."""
        s, suffix = side
        bone = self.bone("Eye." + suffix, parent, p, 22)
        rot = rotation(z=s * yaw)

        def place(x, d, h):
            return V(p) + rot @ V((rx * x, -d * rx, h * rz))

        self.egg(p, (rx * 1.13, rx * 0.45, rz * 1.13), COCOA, bone, 18, 10, rot)
        self.egg(place(0, 0.19, -0.055), (rx, 0.43 * rx, rz), WHITE, bone, 18, 10, rot)
        self.egg(
            place(-0.055 * s, 0.39, -0.11),
            (0.72 * rx, 0.38 * rx, 0.80 * rz),
            lambda q: tint("aa5244", "331b2b", q.z + 0.72),
            bone,
            18,
            10,
            rot,
        )
        self.egg(
            place(-s * 0.075, 0.66, 0.01), (0.49 * rx, 0.16 * rx, 0.55 * rz), "351827", bone, 12, 8, rot
        )
        self.egg(place(-0.30, 0.793, 0.35), (0.225 * rx, 0.09 * rx, 0.20 * rz), "ffffff", bone, 10, 6, rot)
        self.drop(place(0.32, 0.72, -0.45), rx * 0.114, "fff2ce", bone)
        if lashes:
            for h in [0.42, 0.68]:
                self.tube(
                    [
                        place(0.74 * s, 0, h - 0.23),
                        place(1.13 * s, 0.12, h - 0.14),
                        place(1.42 * s, 0.08, h),
                    ],
                    [0.12 * rx, 0.10 * rx, 1],
                    COCOA,
                    bone,
                    6,
                    2,
                )
        return bone

    def ring(self, center, major_r, minor_r, c, bone="Root", rot=None, n=20, m=10, uv=None):
        """Smooth torus ring in local XY plane (can be rotated with rot)."""
        center = V(center)
        rows = []
        for a in angles(n):
            ca, sa = cos(a), sin(a)
            row = []
            for b in angles(m):
                cb, sb = cos(b), sin(b)
                r = major_r + minor_r * cb
                q = V((r * ca, r * sa, minor_r * sb))
                p = center + (rot @ q if rot else q)
                col = c(V((ca, sa, sb))) if callable(c) else c
                row.append(self.point(p, col, bone, uv(q) if uv else (0.5, 0.07)))
            rows.append(row)
        self.loft(rows, loop=True)

    def cone(self, base, tip, r_base, r_tip, c, bone="Root", n=14, steps=1):
        """Tapered cone / horn / spike from base to tip."""
        base, tip = V(base), V(tip)
        pts = [base.lerp(tip, i / max(1, steps)) for i in range(steps + 1)]
        radii = [r_base + (r_tip - r_base) * (i / max(1, steps)) for i in range(steps + 1)]
        self.tube(pts, radii, c, bone, n=n)

    def disc(self, center, rx, ry, thickness, c, bone="Root", rot=None, n=18, uv=None):
        """Bevelled flat wafer/lollipop/coin disc."""
        center = V(center)
        h = thickness * 0.5
        rows = []
        for s_r, z in [(0.82, -h), (1.0, -h * 0.55), (1.0, h * 0.55), (0.82, h)]:
            row = []
            for a in angles(n):
                q = V((rx * s_r * cos(a), ry * s_r * sin(a), z))
                p = center + (rot @ q if rot else q)
                col = c(q) if callable(c) else c
                row.append(self.point(p, col, bone, uv(q) if uv else (0.5, 0.07)))
            rows.append(row)
        self.loft(rows)

    def finish_static(self, ground=True, target_height=None):
        """Export a clean static vertex-coloured GLB (no animation clips)."""
        if self.pts:
            zs = [p.z for p in self.pts]
            min_z, max_z = min(zs), max(zs)
            if ground and abs(min_z) > 1e-5:
                shift = V((0, 0, -min_z))
                self.pts = [p + shift for p in self.pts]
                max_z -= min_z
            if target_height is not None and max_z > 1e-5:
                scale = (target_height * self.unit) / max_z
                self.pts = [p * scale for p in self.pts]

        mesh = bpy.data.meshes.new(self.name + "Skin")
        mesh.from_pydata(self.pts, [], self.faces)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(mesh)
        bm.free()
        mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
        mesh.set_sharp_from_angle(angle=radians(68))
        mesh.update()
        mesh.calc_loop_triangles()
        self._material(mesh)
        obj = bpy.data.objects.new(self.name + "Mesh", mesh)
        bpy.context.collection.objects.link(obj)
        if len(mesh.loop_triangles) > self.triangle_budget:
            reduce = obj.modifiers.new("Arena mesh", "DECIMATE")
            reduce.ratio = min(1.0, self.triangle_budget / len(mesh.loop_triangles))
            reduce.use_collapse_triangulate = True
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=reduce.name)
        triangles = len(obj.data.loop_triangles)
        path = Path(OUT_DIR) / (self.name + ".glb")
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(path),
            use_selection=True,
            export_apply=True,
            export_format="GLB",
            export_animations=False,
            export_vertex_color="ACTIVE",
            export_yup=True,
        )
        print(f"{self.name} (static): {triangles} triangles, {path.stat().st_size} bytes")

    def finish(self, pose):
        arm = create_armature(self.name, self.bones)
        mesh = bpy.data.meshes.new(self.name + "Skin")
        mesh.from_pydata(self.pts, [], self.faces)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(mesh)
        bm.free()
        mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
        mesh.set_sharp_from_angle(angle=radians(68))
        mesh.update()
        mesh.calc_loop_triangles()
        self._material(mesh)
        obj = bpy.data.objects.new(self.name + "Mesh", mesh)
        bpy.context.collection.objects.link(obj)
        for spec in self.bones:
            obj.vertex_groups.new(name=spec["name"])
        for i, j in enumerate(self.joints):
            for name, w in (j if isinstance(j, dict) else {j: 1.0}).items():
                if w > 0:
                    obj.vertex_groups[name].add([i], w, "REPLACE")
        # Keep the sculpt editable, thin out the in-game surface on export only.
        reduce = obj.modifiers.new("Arena mesh", "DECIMATE")
        reduce.ratio = min(1, self.triangle_budget / len(mesh.loop_triangles))
        reduce.use_collapse_triangulate = True
        # Apply once before animation sampling instead of re-evaluating the
        # modifier on every exported pose. The source cage stays in the blend.
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        high = mesh.copy()
        bpy.ops.object.modifier_apply(modifier=reduce.name)
        triangles = len(obj.data.loop_triangles)
        obj.parent = arm
        obj.modifiers.new("CandyRig", "ARMATURE").object = arm
        self._animate(arm, pose)
        scene = bpy.context.scene
        scene.frame_end = CLIPS["Idle"] + 1
        scene.frame_set(1)
        path = Path(OUT_DIR) / (self.name + ".glb")
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        arm.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(path),
            use_selection=True,
            export_apply=True,
            export_format="GLB",
            export_animation_mode="NLA_TRACKS",
            export_vertex_color="ACTIVE",
            export_anim_slide_to_zero=True,
            export_yup=True,
            export_force_sampling=True,
            export_optimize_animation_size=True,
        )
        print(f"{self.name}: {triangles} triangles, {len(self.bones)} joints, {path.stat().st_size} bytes")
        obj.data = high
        bpy.data.meshes.remove(mesh)
        if "--" in sys.argv and sys.argv.index("--") + 1 < len(sys.argv):
            folder = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
            folder.mkdir(parents=True, exist_ok=True)
            for tr in arm.animation_data.nla_tracks:
                tr.mute = tr.name != "Idle"
            scene.frame_set(1)
            for area in bpy.context.screen.areas:
                if area.type == "VIEW_3D":
                    space = area.spaces.active
                    space.shading.type = "MATERIAL"
                    space.overlay.show_overlays = False
                    space.region_3d.view_rotation = V((0.37, 1, -0.24)).to_track_quat("-Z", "Y")
                    space.region_3d.view_location = V((0, 0, 0.51))
                    space.region_3d.view_distance = 2.5
            bpy.context.preferences.filepaths.save_version = 0
            bpy.ops.wm.save_as_mainfile(filepath=str(folder / (self.name + ".blend")), compress=True)

    def _material(self, mesh):
        mat = bpy.data.materials.new("Candy")
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        vertex = nodes.new("ShaderNodeVertexColor")
        vertex.layer_name = "Candy"
        base = nodes["Principled BSDF"].inputs["Base Color"]
        if any(uv != (0.5, 0.07) for uv in self.uv):
            uv = mesh.uv_layers.new()
            uv.data.foreach_set(
                "uv", np.array([self.uv[l.vertex_index] for l in mesh.loops], dtype=np.float32).ravel()
            )
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = pattern()
            mul = nodes.new("ShaderNodeMixRGB")
            mul.blend_type = "MULTIPLY"
            mul.inputs[0].default_value = 1.0
            links.new(vertex.outputs[0], mul.inputs[1])
            links.new(tex.outputs[0], mul.inputs[2])
            links.new(mul.outputs[0], base)
        else:
            links.new(vertex.outputs[0], base)
        mesh.materials.append(mat)
        attr = mesh.color_attributes.new(name="Candy", type="FLOAT_COLOR", domain="POINT")
        # Short ambient-occlusion rays around the joins of cream, biscuit and fur.
        tree = BVHTree.FromPolygons(
            self.pts, [tuple(t.vertices) for t in mesh.loop_triangles], all_triangles=True
        )
        rays = []
        for i in range(32):
            z = (i + 0.5) / 16 - 1
            r = sqrt(1 - z * z)
            rays.append(V((r * cos(i * 2.4), r * sin(i * 2.4), z)))
        pigments = np.array(self.paint, dtype=np.float32)
        for i, v in enumerate(mesh.vertices):
            if str(self.joints[i]).startswith("Eye"):
                continue
            n = v.normal
            start = v.co + n * 0.00065
            ao = 0
            for d in rays:
                w = n.dot(d)
                if w > 0:
                    depth = tree.ray_cast(start, d, 0.058)[3]
                    if depth is not None:
                        ao += w * (1 - depth / 0.058)
            pigments[i] *= max(0.78, 1 - ao * 0.031)
        linear = np.where(pigments < 0.04045, pigments / 12.92, ((pigments + 0.055) / 1.055) ** 2.4)
        attr.data.foreach_set(
            "color", np.column_stack([linear, np.ones(len(linear), dtype=np.float32)]).ravel()
        )
        mesh.color_attributes.active_color = attr

    def _animate(self, arm, pose):
        ad = arm.animation_data_create()
        for clip, duration in CLIPS.items():
            action = bpy.data.actions.new(clip)
            ad.action = action
            for f in range(duration + 1):
                timing = Timing(clip, f / duration)
                pose(timing)
                for joint in arm.pose.bones:
                    rot, off, scale = timing.channels.get(joint.name, ((0, 0, 0), (0, 0, 0), (1, 1, 1)))
                    joint.rotation_mode = "XYZ"
                    joint.rotation_euler = tuple(map(radians, rot))
                    joint.location = V(off) * self.unit
                    joint.scale = scale
                    for prop in ("rotation_euler", "location", "scale"):
                        joint.keyframe_insert(data_path=prop, frame=f + 1, group=joint.name)
            ad.action = None
            tr = ad.nla_tracks.new()
            tr.name = clip
            tr.mute = True
            tr.strips.new(clip, 1, action)
        for tr in ad.nla_tracks:
            tr.mute = False


class Timing:
    """Shared cues at 30 fps, synchronized with the host's 220 ms lunge."""

    def __init__(self, clip, t):
        self.channels = {}
        self.t = t
        self.wave = sin(t * tau * 2) if clip == "Idle" else 0
        self.sway = sin(t * tau) if clip == "Idle" else 0
        self.breath = (0.5 - 0.5 * cos(t * tau * 2)) if clip == "Idle" else 0
        self.wind = pulse(t, 0.16, 0.16) if clip == "Attack" else 0
        self.strike = pulse(t, 0.405, 0.24) if clip == "Attack" else 0
        self.hit = pulse(t, 0.31, 0.31) if clip == "Hit" else 0
        self.buff = pulse(t, 0.47, 0.43) if clip == "Buff" else 0
        self.skill = pulse(t, 0.49, 0.46) if clip == "Skill" else 0
        self.fall = 1 - smooth(t / 0.58) if clip == "Summon" else 0
        self.land = (
            pulse(t, 0.6, 0.18) if clip == "Summon" else (pulse(t, 0.76, 0.23) if clip == "Attack" else 0)
        )
        self.fade = smooth((t - 0.13) / 0.87) if clip == "Death" else 0
        self.blink = (
            max(pulse(t, 0.26, 0.029), pulse(t, 0.79, 0.027))
            if clip == "Idle"
            else max(self.hit, self.land, self.fade)
        )
        self.blink = smooth(self.blink / 0.66)
        self.lift = self.strike + self.skill + self.buff + self.hit + self.fall
        self.squash = (
            0.09 * self.wind
            + 0.105 * self.land
            + 0.095 * self.hit
            - 0.017 * self.breath
            - 0.041 * self.buff
        )
        self.key(
            "Root",
            (0, 0, -19 * self.fall - 14 * self.fade),
            (0, 0, 308 * self.fall + 52 * self.hit + 32 * self.buff),
            1 - 0.5 * self.fall - 0.998 * smooth((self.fade - 0.17) / 0.83),
        )
        for sign, side in SIDES:
            self.key("Eye." + side, scale=(1, 1, 1 - 0.87 * self.blink))

    def key(self, name, rot=(0, 0, 0), off=(0, 0, 0), scale=1.0):
        self.channels[name] = (rot, off, scale if isinstance(scale, tuple) else (scale,) * 3)

    def body(self, height, rot=(0, 0, 0), off=(0, 0, 0)):
        q = self.squash
        self.key("Body", rot, V(off) - Z * height * q, (1 + 0.42 * q, 1 + 0.42 * q, 1 - q))
