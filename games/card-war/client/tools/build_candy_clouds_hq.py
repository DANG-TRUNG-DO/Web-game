import os
import bpy
from mathutils import Vector

CLIENT_DIR = r"c:\DangTrungDo\webgame\games\card-war\client"
OUT_DIR = os.path.join(CLIENT_DIR, r"arena3d\candy\models")


def build_cumulus_cloud(name, lobes, out_path, target_width=16.0, decimate_target_tris=320):
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Create smooth organic cumulus volume via Metaball
    mball = bpy.data.metaballs.new(name + "_MB")
    mball.resolution = 0.24
    mball.render_resolution = 0.24
    mball.threshold = 0.60
    mb_obj = bpy.data.objects.new(name, mball)
    bpy.context.collection.objects.link(mb_obj)

    for lx, ly, lz, rad in lobes:
        el = mball.elements.new(type="BALL")
        el.co = (lx, ly, lz)
        el.radius = rad

    # Convert metaball to clean mesh
    bpy.ops.object.select_all(action="DESELECT")
    mb_obj.select_set(True)
    bpy.context.view_layer.objects.active = mb_obj
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object

    # Flatten bottom slightly for iconic Super Mario 3D World cumulus silhouette
    mesh = obj.data
    min_z = min(v.co.z for v in mesh.vertices)
    max_z = max(v.co.z for v in mesh.vertices)
    height = max(max_z - min_z, 1e-4)
    flat_cut = min_z + height * 0.22
    for v in mesh.vertices:
        if v.co.z < flat_cut:
            v.co.z = flat_cut - (flat_cut - v.co.z) * 0.22

    # Smooth & decimate cleanly to ~320 triangles (super crisp silhouette, tiny budget)
    sm = obj.modifiers.new(name="Smooth", type="SMOOTH")
    sm.factor = 0.55
    sm.iterations = 3
    bpy.ops.object.modifier_apply(modifier=sm.name)

    cur_polys = max(len(mesh.polygons), 1)
    ratio = min(0.95, max(0.04, (decimate_target_tris * 0.55) / float(cur_polys)))
    dec = obj.modifiers.new(name="Decimate", type="DECIMATE")
    dec.ratio = ratio
    bpy.ops.object.modifier_apply(modifier=dec.name)

    # Normalize center & scale to target_width
    bb = [Vector(c) for c in obj.bound_box]
    min_x = min(v.x for v in bb)
    max_x = max(v.x for v in bb)
    min_y = min(v.y for v in bb)
    max_y = max(v.y for v in bb)
    min_z = min(v.z for v in bb)
    max_z = max(v.z for v in bb)

    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    cz = min_z
    cur_w = max(max_x - min_x, 1e-4)
    sc = target_width / cur_w

    for v in mesh.vertices:
        v.co.x = (v.co.x - cx) * sc
        v.co.y = (v.co.y - cy) * sc
        v.co.z = (v.co.z - cz) * sc
    mesh.update()

    # Add crisp vertical vertex-color gradient: pure sunlit warm-white top -> soft pastel sky-lavender belly
    min_z_n = min(v.co.z for v in mesh.vertices)
    max_z_n = max(v.co.z for v in mesh.vertices)
    h_n = max(max_z_n - min_z_n, 1e-4)

    ca = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v_idx = mesh.loops[loop_idx].vertex_index
            t = max(0.0, min(1.0, (mesh.vertices[v_idx].co.z - min_z_n) / h_n))
            t_s = t * t * (3.0 - 2.0 * t)
            # Crisp white-cream top, gentle cool sky-blue-lavender underside so lobes pop cleanly!
            r = 0.80 + 0.20 * t_s
            g = 0.86 + 0.13 * t_s
            b = 0.96 + 0.04 * t_s
            ca.data[loop_idx].color = (r, g, b, 1.0)

    bpy.ops.object.shade_smooth()

    # Clean PBR material reading vertex color (matte, zero plastic glare)
    mat = bpy.data.materials.new(name="MarioCloudMat")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    vcol = nt.nodes.new(type="ShaderNodeVertexColor")
    vcol.layer_name = "Color"
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    mesh.materials.clear()
    mesh.materials.append(mat)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"EXPORTED {os.path.basename(out_path)}: {tris} tris, {size_kb:.1f} KB")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)

    # Cloud 1: Classic 7-lobe tall billowy Super Mario cumulus cloud
    lobes_1 = [
        (0.0, 0.0, 1.15, 1.75),
        (-1.45, 0.15, 0.72, 1.38),
        (1.50, -0.10, 0.82, 1.42),
        (-2.65, -0.05, 0.35, 1.05),
        (2.70, 0.12, 0.40, 1.08),
        (-0.55, 0.65, 0.65, 1.15),
        (0.65, -0.60, 0.58, 1.12),
    ]
    build_cumulus_cloud(
        "CandyCloudGiant1",
        lobes_1,
        os.path.join(OUT_DIR, "candy_cloud_giant_1.glb"),
        target_width=16.0,
        decimate_target_tris=320,
    )

    # Cloud 2: Wide majestic twin-peak cumulus cloud bank
    lobes_2 = [
        (-1.10, 0.0, 1.25, 1.72),
        (1.25, 0.10, 1.05, 1.60),
        (-2.70, -0.10, 0.62, 1.28),
        (2.85, -0.05, 0.58, 1.25),
        (-3.80, 0.05, 0.30, 0.92),
        (3.90, 0.08, 0.28, 0.90),
        (0.05, 0.55, 0.72, 1.30),
        (-0.15, -0.55, 0.65, 1.22),
    ]
    build_cumulus_cloud(
        "CandyCloudGiant2",
        lobes_2,
        os.path.join(OUT_DIR, "candy_cloud_giant_2.glb"),
        target_width=20.0,
        decimate_target_tris=360,
    )


if __name__ == "__main__":
    main()
