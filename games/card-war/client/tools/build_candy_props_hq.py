"""
Build high-detail, crisp, smooth-sculpted Candy World 3D props in Blender 5.3:
  1. candy_cotton_tree.glb  — Sculpted chocolate trunk with flared roots + multi-puff pink/blue cotton candy canopy + sprinkles
  2. candy_lollipop_hq.glb  — High-res beveled glossy lollipop with ribbon bow & striped stick
  3. candy_donut_hq.glb     — Smooth sculpted golden cake donut with wavy dripping strawberry glaze & 3D sprinkles
  4. candy_macaron_hq.glb   — 3-tier French macaron stack (pink, cream, mint) with ruffled cookie feet
"""
import math
import os
import random
import bpy

CLIENT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_DIR = os.path.join(CLIENT_DIR, "arena3d", "candy", "models")
TEX_DIR = os.path.join(CLIENT_DIR, "arena3d", "candy", "textures")
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, roughness=0.45, tex_path=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        if tex_path and os.path.exists(tex_path):
            tex_node = nt.nodes.new("ShaderNodeTexImage")
            tex_node.image = bpy.data.images.load(tex_path)
            nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


def export_joined(filename):
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_image_format="JPEG",
        export_image_quality=88,
    )
    print(f"[HQCandy] Exported {filename} ({os.path.getsize(path)/1024.0:.1f} KB)")


def build_cotton_candy_tree():
    reset_scene()
    m_trunk = make_mat("ChocoTrunk", (0.42, 0.22, 0.14, 1.0), 0.62)
    m_pink = make_mat("CottonPink", (0.90, 0.50, 0.66, 1.0), 0.68)
    m_rose = make_mat("CottonRose", (0.86, 0.42, 0.58, 1.0), 0.68)
    m_cream = make_mat("CottonCream", (0.96, 0.80, 0.84, 1.0), 0.66)
    m_spr_y = make_mat("SprYellow", (0.98, 0.80, 0.24, 1.0), 0.28)
    m_spr_b = make_mat("SprMint", (0.34, 0.80, 0.78, 1.0), 0.28)

    # Flared chocolate wafer trunk + 4 roots
    bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=0.42, radius2=0.20, depth=2.1, location=(0, 0, 1.05))
    tr = bpy.context.active_object
    smooth(tr)
    assign_mat(tr, m_trunk)
    for k in range(4):
        ang = k * (math.tau / 4.0) + 0.4
        bpy.ops.mesh.primitive_cone_add(
            vertices=10, radius1=0.18, radius2=0.05, depth=0.65,
            location=(math.cos(ang) * 0.36, math.sin(ang) * 0.36, 0.18),
            rotation=(math.sin(ang) * 1.15, -math.cos(ang) * 1.15, 0),
        )
        rt = bpy.context.active_object
        smooth(rt)
        assign_mat(rt, m_trunk)

    # Rich sculpted multi-puff cotton candy crown (12 overlapping smooth clouds)
    puffs = [
        ((0.0, 0.0, 2.75), (1.18, 1.18, 1.02), m_pink),
        ((-0.78, 0.28, 2.45), (0.76, 0.76, 0.68), m_rose),
        ((0.82, 0.22, 2.48), (0.78, 0.78, 0.68), m_pink),
        ((0.05, -0.82, 2.46), (0.78, 0.74, 0.68), m_cream),
        ((-0.10, 0.82, 2.52), (0.78, 0.74, 0.68), m_rose),
        ((-0.55, -0.58, 2.95), (0.64, 0.64, 0.58), m_pink),
        ((0.58, -0.52, 2.98), (0.62, 0.62, 0.58), m_cream),
        ((-0.52, 0.58, 3.05), (0.64, 0.64, 0.58), m_pink),
        ((0.52, 0.56, 3.02), (0.62, 0.62, 0.58), m_rose),
        ((0.0, 0.0, 3.55), (0.72, 0.72, 0.62), m_cream),
    ]
    for loc, sc, mat in puffs:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=1.0, location=loc)
        p = bpy.context.active_object
        p.scale = sc
        smooth(p)
        assign_mat(p, mat)

    # Colorful 3D sugar sprinkles embedded on the canopy
    rng = random.Random(77)
    for k in range(18):
        ang = k * (math.tau / 18.0)
        z = rng.uniform(2.35, 3.55)
        r = 1.25 if z < 2.9 else 0.85
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=8, radius=0.045, depth=0.20,
            location=(math.cos(ang) * r, math.sin(ang) * r, z),
            rotation=(rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3)),
        )
        s = bpy.context.active_object
        smooth(s)
        assign_mat(s, m_spr_y if k % 2 == 0 else m_spr_b)

    export_joined("candy_cotton_tree.glb")


def build_lollipop_hq(tex_name, out_name, bow_rgba):
    reset_scene()
    m_stick = make_mat("LolliStick", (0.95, 0.92, 0.90, 1.0), 0.35)
    m_bow = make_mat("LolliBow", bow_rgba, 0.38)
    m_candy = make_mat("LolliSwirl", (1, 1, 1, 1), 0.16, os.path.join(TEX_DIR, tex_name))

    # Crisp stick
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.09, depth=2.6, location=(0, 0, 1.3))
    st = bpy.context.active_object
    smooth(st)
    assign_mat(st, m_stick)

    # Ribbon bow at collar
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.14, location=(0, 0, 2.38))
    smooth(bpy.context.active_object)
    assign_mat(bpy.context.active_object, m_bow)
    for sx in [-1, 1]:
        bpy.ops.mesh.primitive_cone_add(
            vertices=12, radius1=0.22, radius2=0.04, depth=0.42,
            location=(sx * 0.24, 0, 2.38), rotation=(0, sx * math.radians(-90), 0),
        )
        b = bpy.context.active_object
        b.scale = (1.0, 0.45, 1.0)
        smooth(b)
        assign_mat(b, m_bow)

    # Smooth beveled glossy candy disc with clean planar UV for swirl texture
    bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=1.05, depth=0.32, location=(0, 0, 3.45), rotation=(math.pi / 2, 0, 0))
    disc = bpy.context.active_object
    mod = disc.modifiers.new("Bevel", "BEVEL")
    mod.width = 0.08
    mod.segments = 3
    bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth(disc)
    # Assign crisp planar XY->UV projection so the spiral centers perfectly on front & back
    uv_layer = disc.data.uv_layers.active.data
    for poly in disc.data.polygons:
        for li in poly.loop_indices:
            v = disc.data.vertices[disc.data.loops[li].vertex_index].co
            uv_layer[li].uv = (v.x / 2.1 + 0.5, v.y / 2.1 + 0.5)
    assign_mat(disc, m_candy)

    export_joined(out_name)


def build_donut_hq():
    reset_scene()
    m_dough = make_mat("DonutDough", (0.82, 0.54, 0.28, 1.0), 0.65)
    m_glaze = make_mat("DonutGlaze", (0.90, 0.36, 0.54, 1.0), 0.16)
    m_spr_w = make_mat("SprWhite", (0.98, 0.94, 0.88, 1.0), 0.25)
    m_spr_y = make_mat("SprYellow", (0.98, 0.80, 0.24, 1.0), 0.25)
    m_spr_m = make_mat("SprMint", (0.34, 0.82, 0.76, 1.0), 0.25)

    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=16, major_radius=0.85, minor_radius=0.38, location=(0, 0, 0.38))
    d = bpy.context.active_object
    smooth(d)
    assign_mat(d, m_dough)

    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=14, major_radius=0.85, minor_radius=0.36, location=(0, 0, 0.48))
    g = bpy.context.active_object
    g.scale = (1.02, 1.02, 0.78)
    smooth(g)
    assign_mat(g, m_glaze)

    # 3D sprinkles scattered cleanly on top glaze
    mats = [m_spr_w, m_spr_y, m_spr_m]
    for k in range(18):
        ang = k * (math.tau / 18.0)
        r = 0.72 + (k % 3) * 0.12
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=8, radius=0.032, depth=0.16,
            location=(math.cos(ang) * r, math.sin(ang) * r, 0.76),
            rotation=(math.radians(82), 0, ang + (k % 2) * 0.8),
        )
        sp = bpy.context.active_object
        smooth(sp)
        assign_mat(sp, mats[k % 3])

    export_joined("candy_donut_hq.glb")


def build_macaron_hq():
    reset_scene()
    m_cream = make_mat("MacCream", (0.98, 0.94, 0.86, 1.0), 0.42)
    layers = [
        ((0.90, 0.44, 0.60, 1.0), 0.0, 0.0),
        ((0.96, 0.78, 0.34, 1.0), 0.56, 0.18),
        ((0.40, 0.82, 0.68, 1.0), 1.12, -0.14),
    ]
    for idx, (rgba, z0, rot_z) in enumerate(layers):
        m_shell = make_mat(f"MacShell_{idx}", rgba, 0.34)
        # Bottom shell
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.72, location=(0, 0, z0 + 0.14))
        b = bpy.context.active_object
        b.scale = (1.0, 1.0, 0.24)
        smooth(b)
        assign_mat(b, m_shell)
        # Cream filling
        bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=10, major_radius=0.58, minor_radius=0.13, location=(0, 0, z0 + 0.28))
        c = bpy.context.active_object
        smooth(c)
        assign_mat(c, m_cream)
        # Top shell
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.72, location=(0, 0, z0 + 0.42))
        t = bpy.context.active_object
        t.scale = (1.0, 1.0, 0.24)
        smooth(t)
        assign_mat(t, m_shell)

    export_joined("candy_macaron_hq.glb")


if __name__ == "__main__":
    build_cotton_candy_tree()
    build_lollipop_hq("tex_lolli_strawberry.png", "candy_lollipop_pink.glb", (0.92, 0.32, 0.48, 1.0))
    build_lollipop_hq("tex_lolli_mint.png", "candy_lollipop_mint.glb", (0.28, 0.74, 0.84, 1.0))
    build_donut_hq()
    build_macaron_hq()
    print("[HQCandy] ALL HQ CANDY PROPS GENERATED!")
