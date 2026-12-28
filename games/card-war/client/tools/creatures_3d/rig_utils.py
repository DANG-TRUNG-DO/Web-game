"""
Shared Blender 5.3 Rigging, Material, and NLA Animation utilities for Card War 3D Creatures.
Produces clean, articulated, low-poly rigged .glb models with 6 named AnimationPlayer clips:
  Idle (loop), Attack, Skill, Hit, Summon, Death.
"""
import math
import os
import bpy
from mathutils import Euler, Vector

OUT_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "arena3d", "creatures", "candy")
)
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30


def make_mat(name, rgba, roughness=0.55, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = emission_strength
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


def add_sphere(name, loc, scale, mat, segs=14, rings=10, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    set_smooth(o)
    assign_mat(o, mat)
    return o


def add_cylinder(name, loc, radius, depth, mat, verts=14, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    set_smooth(o)
    assign_mat(o, mat)
    return o


def add_cone(name, loc, r1, r2, depth, mat, verts=14, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    set_smooth(o)
    assign_mat(o, mat)
    return o


def add_box(name, loc, size, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_mat(o, mat)
    return o


def add_torus(name, loc, major_r, minor_r, mat, maj_s=18, min_s=10, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=maj_s, minor_segments=min_s,
        major_radius=major_r, minor_radius=minor_r,
        location=loc, rotation=rot,
    )
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    set_smooth(o)
    assign_mat(o, mat)
    return o


def create_armature(name, bone_specs):
    """
    bone_specs: list of dicts: {"name": str, "head": (x,y,z), "tail": (x,y,z), "parent": str|None}
    Returns the Armature object in OBJECT mode.
    """
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    created = {}
    for spec in bone_specs:
        b = arm_data.edit_bones.new(spec["name"])
        b.head = Vector(spec["head"])
        b.tail = Vector(spec["tail"])
        created[spec["name"]] = b

    for spec in bone_specs:
        p_name = spec.get("parent")
        if p_name and p_name in created:
            created[spec["name"]].parent = created[p_name]

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def bind_meshes_to_bones(arm_obj, bone_mesh_map):
    """
    Joins all mesh parts into a single clean multi-material mesh with exact vertex groups
    corresponding to each bone (100% rigid/clean deformation, zero tearing, 1 draw call!).
    bone_mesh_map: dict[bone_name -> list[mesh_obj]]
    """
    all_meshes = []
    for bone_name, objs in bone_mesh_map.items():
        for o in objs:
            if o is None or o.type != "MESH":
                continue
            vg = o.vertex_groups.new(name=bone_name)
            vg.add([v.index for v in o.data.vertices], 1.0, "REPLACE")
            all_meshes.append(o)

    if not all_meshes:
        return None

    bpy.ops.object.select_all(action="DESELECT")
    for o in all_meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = all_meshes[0]
    if len(all_meshes) > 1:
        bpy.ops.object.join()
    combined = bpy.context.active_object
    combined.name = arm_obj.name.replace("_Rig", "_Mesh")

    # Parent mesh to Armature with Armature modifier
    combined.parent = arm_obj
    mod = combined.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    return combined


def record_action(arm_obj, action_name, frames_dict, frame_end):
    """
    Records a clean keyframed Action on arm_obj and pushes it to an NLA track so glTF exports it as a named clip!
    frames_dict: dict[frame_int -> dict[bone_name -> {"loc": (x,y,z), "rot_deg": (rx,ry,rz), "scale": (sx,sy,sz)}]]
    """
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    # Reset all pose bones to rest first
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

    act = bpy.data.actions.new(name=action_name)
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    for frame in sorted(frames_dict.keys()):
        bpy.context.scene.frame_set(frame)
        # Reset pose before applying frame overrides
        for pb in arm_obj.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)
        bone_poses = frames_dict[frame]
        for bname, vals in bone_poses.items():
            pb = arm_obj.pose.bones.get(bname)
            if not pb:
                continue
            if "loc" in vals:
                pb.location = Vector(vals["loc"])
                pb.keyframe_insert(data_path="location", frame=frame)
            if "rot_deg" in vals:
                rx, ry, rz = vals["rot_deg"]
                pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")
                pb.keyframe_insert(data_path="rotation_euler", frame=frame)
            if "scale" in vals:
                pb.scale = Vector(vals["scale"])
                pb.keyframe_insert(data_path="scale", frame=frame)

    # Push to NLA track so glTF exporter writes every named animation cleanly
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(action_name, 1, act)
    strip.action_frame_start = 1
    strip.action_frame_end = frame_end
    arm_obj.animation_data.action = None
    bpy.ops.object.mode_set(mode="OBJECT")


def export_rigged_glb(arm_obj, filename):
    """
    Rotates the rig so front (-Y in Blender) faces +Z in Godot, then exports rigged + animated .glb.
    Note: Blender glTF export_yup=True maps Blender +Y -> Godot -Z, so Blender -Y (front) -> Godot +Z automatically!
    """
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_animation_mode="NLA_TRACKS",
        export_skins=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
    )
    size_kb = os.path.getsize(path) / 1024.0
    print(f"[RiggedGLB] Exported {filename} ({size_kb:.1f} KB)")
