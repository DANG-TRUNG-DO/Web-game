import os
import math
import bpy
from mathutils import Vector

CLIENT_DIR = r"c:\DangTrungDo\webgame\games\card-war\client"
NATURE_GLB = os.path.join(
    CLIENT_DIR,
    r"assets\refergraphic\low-poly-nature-pack-1000-game-assets\source\Nature_Library_1087.glb",
)
GINGERBREAD_GLB = os.path.join(
    CLIENT_DIR,
    r"assets\refergraphic\christmas_gingerbread_house.glb",
)
OUT_DIR = os.path.join(CLIENT_DIR, r"arena3d\candy\models")


def normalize_and_export(obj, out_path, target_height=None, target_width=None, recolor_pink_grass=False, pink_snow_color=None, decimate_ratio=None):
    # Duplicate object into a clean temporary scene/selection
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    # Apply transforms so dimensions are real
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Optional decimate for dense meshes
    if decimate_ratio is not None and decimate_ratio < 0.99:
        mod = obj.modifiers.new(name="Decimate", type="DECIMATE")
        mod.ratio = decimate_ratio
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Compute bounding box in world space
    bb = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    min_x = min(v.x for v in bb)
    max_x = max(v.x for v in bb)
    min_y = min(v.y for v in bb)
    max_y = max(v.y for v in bb)
    min_z = min(v.z for v in bb)
    max_z = max(v.z for v in bb)

    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    cur_h = max(max_z - min_z, 1e-5)
    cur_w = max(max(max_x - min_x, max_y - min_y), 1e-5)

    # Shift pivot to bottom center (X=0, Y=0, Z=0 in Blender -> Y=0 in glTF)
    for v in obj.data.vertices:
        v.co.x -= cx
        v.co.y -= cy
        v.co.z -= min_z

    if target_height is not None:
        sc = target_height / cur_h
    elif target_width is not None:
        sc = target_width / cur_w
    else:
        sc = 1.0

    for v in obj.data.vertices:
        v.co *= sc
    obj.data.update()

    # Recolor grass vertex colors to soft pastel light pink (blush base -> light sakura pink tip)
    if recolor_pink_grass:
        mesh = obj.data
        max_z_new = max((v.co.z for v in mesh.vertices), default=1.0)
        max_z_new = max(max_z_new, 1e-4)
        for ca in mesh.color_attributes:
            if ca.domain == "CORNER":
                for poly in mesh.polygons:
                    for loop_idx in poly.loop_indices:
                        v_idx = mesh.loops[loop_idx].vertex_index
                        t = max(0.0, min(1.0, mesh.vertices[v_idx].co.z / max_z_new))
                        # Soft light pink gradient (linear-ish sRGB friendly)
                        r = 0.86 + 0.13 * t
                        g = 0.44 + 0.34 * t
                        b = 0.62 + 0.26 * t
                        ca.data[loop_idx].color = (r, g, b, 1.0)
            elif ca.domain == "POINT":
                for i, v in enumerate(mesh.vertices):
                    t = max(0.0, min(1.0, v.co.z / max_z_new))
                    r = 0.86 + 0.13 * t
                    g = 0.44 + 0.34 * t
                    b = 0.62 + 0.26 * t
                    ca.data[i].color = (r, g, b, 1.0)
        # Ensure roughness is pleasant matte
        for mat in mesh.materials:
            if mat and mat.use_nodes:
                bsdf = mat.node_tree.nodes.get("Principled BSDF")
                if bsdf:
                    bsdf.inputs["Roughness"].default_value = 0.78

    if pink_snow_color is not None:
        # Smooth shading + clean light-pink snow PBR material
        bpy.ops.object.shade_smooth()
        mat = bpy.data.materials.new(name="LightPinkSnow")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*pink_snow_color, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.72
        bsdf.inputs["Metallic"].default_value = 0.0
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    else:
        # Ensure vertex-colored nature mats are crisp matte (no plastic glare)
        for mat in obj.data.materials:
            if mat and mat.use_nodes:
                bsdf = mat.node_tree.nodes.get("Principled BSDF")
                if bsdf:
                    bsdf.inputs["Roughness"].default_value = 0.74
                    if "Metallic" in bsdf.inputs:
                        bsdf.inputs["Metallic"].default_value = 0.0

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"EXPORTED {os.path.basename(out_path)}: {len(obj.data.polygons)} polys, {size_kb:.1f} KB")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1. Extract Sakura trees, light-pink grass clumps, and Azalea bush from Nature_Library_1087.glb
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=NATURE_GLB)

    nature_targets = [
        ("tree_sakura_01", "sakura_tree_1.glb", 4.6, None, False),
        ("tree_sakura_05", "sakura_tree_2.glb", 5.2, None, False),
        ("grass_meadow_01", "pink_grass_1.glb", 0.68, None, True),
        ("grass_meadow_04", "pink_grass_2.glb", 0.80, None, True),
        ("shrub_azalea_01", "azalea_bush_pink.glb", 1.35, None, False),
    ]
    for obj_name, filename, th, tw, recolor in nature_targets:
        obj = bpy.data.objects.get(obj_name)
        if obj is None:
            print(f"WARNING: {obj_name} not found!")
            continue
        normalize_and_export(
            obj,
            os.path.join(OUT_DIR, filename),
            target_height=th,
            target_width=tw,
            recolor_pink_grass=recolor,
        )

    # 2. Extract snow layer & snow mound from christmas_gingerbread_house.glb -> tint light pink
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GINGERBREAD_GLB)

    snow_layer = bpy.data.objects.get("polySurface3314_snow_bgr__0")
    if snow_layer is not None:
        # Flatten slightly so it hugs the ground cleanly as a snow layer
        normalize_and_export(
            snow_layer,
            os.path.join(OUT_DIR, "pink_snow_layer.glb"),
            target_width=5.6,
            pink_snow_color=(0.98, 0.80, 0.88),
            decimate_ratio=0.055,
        )

    snow_mound = bpy.data.objects.get("polySurface3431_snow_bgr__0")
    if snow_mound is not None:
        normalize_and_export(
            snow_mound,
            os.path.join(OUT_DIR, "pink_snow_mound.glb"),
            target_width=3.2,
            pink_snow_color=(0.97, 0.78, 0.87),
            decimate_ratio=0.16,
        )


if __name__ == "__main__":
    main()
