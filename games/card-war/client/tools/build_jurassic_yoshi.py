"""Export just the Yoshi model and two atlas cells for the standalone Jurassic pack.

Run blender -b --factory-startup --python-exit-code 1 --python tools/build_jurassic_yoshi.py
after changing assets/refergraphic/mario_world/yoshi.glb. Attribution and pose
details are in that folder's README and are also embedded in the output GLB.
"""

import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import build_mario_guests as guests

DEST = guests.ROOT / "arena3d/jurassic"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path = guests.INPUT / "yoshi.glb"
    bpy.ops.import_scene.gltf(filepath=str(path), import_pack_images=True)
    meshes = {int(o.name.split("_")[1]): o for o in bpy.context.selected_objects if o.type == "MESH"}
    atlas = guests.Atlas()
    yoshi = guests.build_actor("Yoshi", guests.SOURCES["yoshi"]["Yoshi"], meshes, atlas)
    yoshi["attribution"] = guests.credit(path)
    assert len(atlas.keys) <= 2
    n = guests.TILE
    image = bpy.data.images.new("Yoshi", width=n * 2, height=n, alpha=True)
    image.pixels.foreach_set(atlas.pixels[-n:, : 2 * n].ravel())
    image.filepath_raw = str(DEST / "yoshi.png")
    image.file_format = "PNG"
    image.save()
    bpy.ops.object.select_all(action="DESELECT")
    yoshi.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(DEST / "yoshi.glb"),
        export_format="GLB",
        use_selection=True,
        export_extras=True,
        export_materials="NONE",
        export_animations=False,
        export_texcoords=True,
        export_normals=True,
    )


if __name__ == "__main__":
    main()
