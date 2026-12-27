"""
Blender 5.3 headless generator for Card War Candy 3D Hero Props (.glb).
Run:
  "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python games/card-war/client/tools/generate_candy_props_blender.py
"""
import math
import os
import bpy

OUT_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "arena3d", "candy", "models")
)
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, roughness=0.55):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def set_smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


def export_glb(filename):
    # Gộp tất cả các mesh con thành 1 mesh duy nhất (giữ nguyên multi-material) để giảm mạnh draw call trên WebGL2
    bpy.ops.object.select_all(action="DESELECT")
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if len(mesh_objs) > 1:
        for o in mesh_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = mesh_objs[0]
        bpy.ops.object.join()
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
    )
    size_kb = os.path.getsize(path) / 1024.0
    print(f"[BlenderGen] Exported {filename} ({size_kb:.1f} KB)")


def build_candy_castle():
    reset_scene()
    m_wall = make_mat("WaferWall", (0.97, 0.84, 0.66, 1.0), 0.7)
    m_roof_pink = make_mat("RoofPink", (0.98, 0.56, 0.72, 1.0), 0.45)
    m_roof_lav = make_mat("RoofLavender", (0.76, 0.64, 0.96, 1.0), 0.45)
    m_cream = make_mat("CreamTrim", (1.0, 0.96, 0.92, 1.0), 0.5)
    m_choco = make_mat("ChocoGate", (0.42, 0.22, 0.14, 1.0), 0.5)
    m_flag = make_mat("FlagRed", (0.96, 0.30, 0.38, 1.0), 0.4)

    # Main keep
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 1.1))
    keep = bpy.context.active_object
    keep.scale = (2.6, 1.8, 2.2)
    assign_mat(keep, m_wall)

    # Front cream battlement trim
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 2.28))
    trim = bpy.context.active_object
    trim.scale = (2.75, 1.92, 0.22)
    assign_mat(trim, m_cream)

    # Chocolate arched gate
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.48, depth=0.35, location=(0, -0.92, 0.68), rotation=(math.pi / 2, 0, 0))
    gate_top = bpy.context.active_object
    assign_mat(gate_top, m_choco)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.92, 0.35))
    gate_bot = bpy.context.active_object
    gate_bot.scale = (0.96, 0.35, 0.70)
    assign_mat(gate_bot, m_choco)

    # 5 Towers (4 corners + 1 tall center spire)
    towers = [
        (-1.35, -0.85, 2.6, 0.52, m_roof_pink),
        (1.35, -0.85, 2.6, 0.52, m_roof_pink),
        (-1.35, 0.85, 2.9, 0.50, m_roof_lav),
        (1.35, 0.85, 2.9, 0.50, m_roof_lav),
        (0.0, 0.15, 3.8, 0.65, m_roof_pink),
    ]
    for x, y, h, r, roof_m in towers:
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=r, depth=h, location=(x, y, h * 0.5))
        t = bpy.context.active_object
        set_smooth(t)
        assign_mat(t, m_wall)

        # Cream frosting ring under roof
        bpy.ops.mesh.primitive_torus_add(
            major_segments=16, minor_segments=8,
            major_radius=r * 1.05, minor_radius=0.11,
            location=(x, y, h),
        )
        ring = bpy.context.active_object
        set_smooth(ring)
        assign_mat(ring, m_cream)

        # Conical roof
        cone_h = r * 2.5
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r * 1.22, radius2=0.02, depth=cone_h, location=(x, y, h + cone_h * 0.5))
        roof = bpy.context.active_object
        set_smooth(roof)
        assign_mat(roof, roof_m)

        # Flag pole & pennant
        pole_z = h + cone_h + 0.35
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.03, depth=0.7, location=(x, y, pole_z))
        assign_mat(bpy.context.active_object, m_cream)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x + 0.22, y, pole_z + 0.22))
        fl = bpy.context.active_object
        fl.scale = (0.42, 0.04, 0.22)
        assign_mat(fl, m_flag)

    export_glb("candy_castle.glb")


def build_gummy_bear():
    reset_scene()
    m_body = make_mat("GummyBody", (0.36, 0.78, 0.98, 1.0), 0.25)
    m_snout = make_mat("GummySnout", (0.64, 0.90, 1.0, 1.0), 0.28)
    m_eye = make_mat("GummyEye", (0.14, 0.09, 0.14, 1.0), 0.2)

    parts = [
        # Torso
        ((0, 0, 0.75), (0.62, 0.52, 0.72), m_body),
        # Head
        ((0, 0.04, 1.52), (0.56, 0.50, 0.52), m_body),
        # Ears
        ((-0.40, 0.02, 1.94), (0.20, 0.15, 0.20), m_body),
        ((0.40, 0.02, 1.94), (0.20, 0.15, 0.20), m_body),
        # Snout
        ((0, -0.42, 1.44), (0.22, 0.16, 0.17), m_snout),
        # Arms
        ((-0.58, -0.10, 0.94), (0.22, 0.26, 0.30), m_body),
        ((0.58, -0.10, 0.94), (0.22, 0.26, 0.30), m_body),
        # Sitting legs
        ((-0.34, -0.44, 0.28), (0.24, 0.38, 0.24), m_body),
        ((0.34, -0.44, 0.28), (0.24, 0.38, 0.24), m_body),
        # Eyes & Nose
        ((-0.18, -0.43, 1.62), (0.06, 0.05, 0.06), m_eye),
        ((0.18, -0.43, 1.62), (0.06, 0.05, 0.06), m_eye),
        ((0.0, -0.56, 1.48), (0.07, 0.05, 0.05), m_eye),
    ]
    for loc, sc, mat in parts:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=1.0, location=loc)
        o = bpy.context.active_object
        o.scale = sc
        set_smooth(o)
        assign_mat(o, mat)

    export_glb("gummy_bear.glb")


def build_cupcake():
    reset_scene()
    m_cup = make_mat("CupWrapper", (0.58, 0.86, 0.92, 1.0), 0.65)
    m_frost = make_mat("FrostingPink", (1.0, 0.68, 0.80, 1.0), 0.42)
    m_cherry = make_mat("CherryRed", (0.94, 0.18, 0.28, 1.0), 0.2)
    m_stem = make_mat("CherryStem", (0.36, 0.22, 0.14, 1.0), 0.6)

    # Fluted paper cup
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.68, radius2=0.92, depth=0.95, location=(0, 0, 0.475))
    cup = bpy.context.active_object
    assign_mat(cup, m_cup)

    # 3-tier swirled frosting
    tiers = [(0.92, 0.30, 1.05), (0.68, 0.26, 1.38), (0.40, 0.22, 1.66)]
    for maj, minr, z in tiers:
        bpy.ops.mesh.primitive_torus_add(major_segments=18, minor_segments=10, major_radius=maj * 0.72, minor_radius=minr, location=(0, 0, z))
        t = bpy.context.active_object
        set_smooth(t)
        assign_mat(t, m_frost)

    # Top swirl peak
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.35, radius2=0.04, depth=0.45, location=(0, 0, 1.98))
    pk = bpy.context.active_object
    set_smooth(pk)
    assign_mat(pk, m_frost)

    # Cherry
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.22, location=(0.08, -0.06, 2.22))
    ch = bpy.context.active_object
    set_smooth(ch)
    assign_mat(ch, m_cherry)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.025, depth=0.32, location=(0.14, -0.06, 2.48), rotation=(0, 0.35, 0))
    assign_mat(bpy.context.active_object, m_stem)

    export_glb("cupcake.glb")


def build_icecream_cone():
    reset_scene()
    m_cone = make_mat("WaffleCone", (0.86, 0.64, 0.38, 1.0), 0.72)
    m_scoop = make_mat("VanillaScoop", (1.0, 0.94, 0.74, 1.0), 0.45)
    m_glaze = make_mat("BerryGlaze", (0.78, 0.54, 0.96, 1.0), 0.32)
    m_wafer = make_mat("WaferRoll", (0.62, 0.36, 0.22, 1.0), 0.55)

    # Cone
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.06, radius2=0.88, depth=2.1, location=(0, 0, 1.05))
    cone = bpy.context.active_object
    set_smooth(cone)
    assign_mat(cone, m_cone)

    # Scoop base
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.92, location=(0, 0, 2.45))
    sc = bpy.context.active_object
    sc.scale = (1.0, 1.0, 0.92)
    set_smooth(sc)
    assign_mat(sc, m_scoop)

    # Bottom scoop rim puffs
    for k in range(8):
        ang = k * (math.tau / 8.0)
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=10, ring_count=8, radius=0.32,
            location=(math.cos(ang) * 0.76, math.sin(ang) * 0.76, 2.08),
        )
        p = bpy.context.active_object
        set_smooth(p)
        assign_mat(p, m_scoop)

    # Glaze cap
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.86, location=(0, 0, 2.75))
    gl = bpy.context.active_object
    gl.scale = (1.02, 1.02, 0.68)
    set_smooth(gl)
    assign_mat(gl, m_glaze)

    # Wafer stick
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.10, depth=1.15, location=(-0.45, 0.0, 3.25), rotation=(0.15, -0.35, 0))
    st = bpy.context.active_object
    set_smooth(st)
    assign_mat(st, m_wafer)

    export_glb("icecream_cone.glb")


def build_waffle_mountain():
    reset_scene()
    m_waffle = make_mat("MountainWaffle", (0.86, 0.65, 0.42, 1.0), 0.78)
    m_icing = make_mat("MountainIcing", (1.0, 0.95, 0.96, 1.0), 0.5)

    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=3.2, radius2=0.35, depth=4.6, location=(0, 0, 2.3))
    mt = bpy.context.active_object
    set_smooth(mt)
    assign_mat(mt, m_waffle)

    # Snowy icing cap
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=1.45, radius2=0.30, depth=1.85, location=(0, 0, 3.72))
    cap = bpy.context.active_object
    set_smooth(cap)
    assign_mat(cap, m_icing)

    # Dripping icing blobs around cap rim
    for k in range(8):
        ang = k * (math.tau / 8.0)
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=10, ring_count=8, radius=0.45,
            location=(math.cos(ang) * 1.18, math.sin(ang) * 1.18, 2.85 + (k % 2) * 0.16),
        )
        d = bpy.context.active_object
        d.scale = (0.8, 0.8, 1.15)
        set_smooth(d)
        assign_mat(d, m_icing)

    export_glb("waffle_mountain.glb")


if __name__ == "__main__":
    build_candy_castle()
    build_gummy_bear()
    build_cupcake()
    build_icecream_cone()
    build_waffle_mountain()
    print("[BlenderGen] ALL 5 CANDY HERO PROPS GENERATED SUCCESSFULLY!")
