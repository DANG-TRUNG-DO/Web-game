"""
Extract, normalize, decimate, and optimize crisp AAA 3D assets from assets/refergraphic/
into games/card-war/client/arena3d/candy/models/ and textures/ using Blender 5.3 headless.
"""
import glob
import os
import bpy
from mathutils import Vector

CLIENT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
REF_DIR = os.path.join(CLIENT_DIR, "assets", "refergraphic")
OUT_MODELS = os.path.join(CLIENT_DIR, "arena3d", "candy", "models")
OUT_TEX = os.path.join(CLIENT_DIR, "arena3d", "candy", "textures")
os.makedirs(OUT_MODELS, exist_ok=True)
os.makedirs(OUT_TEX, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def normalize_and_export(filename, target_height=4.0, decimate_target_polys=14000, max_tex_dim=512):
    # Remove non-mesh clutter (cameras, lights, empties)
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        print(f"[Extract] WARNING: No meshes for {filename}")
        return

    # Make single user & apply transforms
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Decimate heavy meshes proportionally to stay fast & sharp for WebGL2
    total_polys = sum(len(o.data.polygons) for o in meshes)
    if decimate_target_polys > 0 and total_polys > decimate_target_polys:
        ratio = max(0.08, min(1.0, float(decimate_target_polys) / float(total_polys)))
        for o in meshes:
            if len(o.data.polygons) > 400:
                mod = o.modifiers.new(name="Decimate", type="DECIMATE")
                mod.ratio = ratio
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier=mod.name)

    # Compute world bounding box across all meshes
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    size = max_v - min_v
    cur_h = max(0.0001, size.z)
    sc = target_height / cur_h
    center_xy = Vector(((min_v.x + max_v.x) * 0.5, (min_v.y + max_v.y) * 0.5, min_v.z))

    # Shift to bottom-center origin & scale uniformly
    for o in meshes:
        o.location -= center_xy
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    for o in meshes:
        o.scale = (sc, sc, sc)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    # Resize huge embedded textures cleanly
    if max_tex_dim > 0:
        for img in bpy.data.images:
            if img.size[0] > max_tex_dim or img.size[1] > max_tex_dim:
                w, h = img.size[0], img.size[1]
                s_ratio = float(max_tex_dim) / float(max(w, h))
                img.scale(max(64, int(w * s_ratio)), max(64, int(h * s_ratio)))

    # Delete non-mesh objects
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    # Export clean GLB with JPEG textures for tiny WebGL size
    out_path = os.path.join(OUT_MODELS, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_image_format="JPEG",
        export_image_quality=82,
    )
    final_polys = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[Extract] Exported {filename} | polys={final_polys} | {size_kb:.1f} KB")


def extract_gingerbread_house():
    src = os.path.join(REF_DIR, "christmas_gingerbread_house.glb")
    if not os.path.exists(src):
        return
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=src)
    # Remove floating text mesh if present
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and "text" in o.name.lower():
            bpy.data.objects.remove(o, do_unlink=True)
    normalize_and_export("gingerbread_house.glb", target_height=6.2, decimate_target_polys=18000, max_tex_dim=512)


def extract_cake():
    src = os.path.join(REF_DIR, "3december-day-12-cake", "source", "12-Cake.blend")
    if not os.path.exists(src):
        return
    bpy.ops.wm.open_mainfile(filepath=src)
    normalize_and_export("hero_cake.glb", target_height=3.4, decimate_target_polys=8000, max_tex_dim=512)


def extract_kaykit():
    kk_root = os.path.join(REF_DIR, "KayKit_Forest_Nature_Pack_1.0_FREE")
    patterns = [
        ("Tree_1_A_Color1.gltf", "kaykit_tree_1.glb", 4.6),
        ("Tree_2_A_Color1.gltf", "kaykit_tree_2.glb", 4.2),
        ("Tree_3_A_Color1.gltf", "kaykit_tree_3.glb", 4.4),
        ("Bush_1_A_Color1.gltf", "kaykit_bush_1.glb", 1.3),
        ("Bush_2_A_Color1.gltf", "kaykit_bush_2.glb", 1.2),
        ("Rock_1_A_Color1.gltf", "kaykit_rock_1.glb", 1.4),
    ]
    for pat, out_name, h in patterns:
        matches = glob.glob(os.path.join(kk_root, "**", pat), recursive=True)
        if not matches:
            print(f"[Extract] KayKit not found: {pat}")
            continue
        reset_scene()
        bpy.ops.import_scene.gltf(filepath=matches[0])
        normalize_and_export(out_name, target_height=h, decimate_target_polys=0, max_tex_dim=512)


if __name__ == "__main__":
    extract_gingerbread_house()
    extract_cake()
    extract_kaykit()
    print("[Extract] DONE!")
