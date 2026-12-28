"""
Build rigged + animated Phượng Hoàng Kẹo (phuong_hoang.glb) faithful to phuong_hoang_x.png.
Features articulated 2-segment wings that flap continuously in Idle, swoop in Attack,
soar in Skill, flinch in Hit, descend in Summon, and spiral-droop in Death!
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import rig_utils as ru


def build_phoenix():
    ru.reset_scene()

    # Palette faithful to phuong_hoang_x.png
    m_pink = ru.make_mat("PhoenixPink", (0.94, 0.34, 0.44, 1.0), 0.48)
    m_red = ru.make_mat("CandyRed", (0.92, 0.18, 0.28, 1.0), 0.38)
    m_white = ru.make_mat("CandyWhite", (0.99, 0.96, 0.94, 1.0), 0.45)
    m_cream = ru.make_mat("ChestCream", (1.0, 0.90, 0.72, 1.0), 0.52)
    m_flame = ru.make_mat("FlameGold", (1.0, 0.78, 0.30, 1.0), 0.35, emission=(1.0, 0.68, 0.20, 1.0), emission_strength=0.25)
    m_beak = ru.make_mat("GoldBeak", (0.96, 0.68, 0.22, 1.0), 0.35)
    m_eye = ru.make_mat("DarkEye", (0.14, 0.08, 0.12, 1.0), 0.15)
    m_shine = ru.make_mat("EyeShine", (1.0, 1.0, 1.0, 1.0), 0.1, emission=(1, 1, 1, 1), emission_strength=0.6)

    # Skeleton (front faces -Y in Blender -> +Z in Godot)
    bones = [
        {"name": "Root", "head": (0, 0, 0.0), "tail": (0, 0, 0.3), "parent": None},
        {"name": "Body", "head": (0, 0, 0.55), "tail": (0, -0.05, 0.95), "parent": "Root"},
        {"name": "Head", "head": (0, -0.06, 0.95), "tail": (0, -0.10, 1.28), "parent": "Body"},
        {"name": "Crest", "head": (0, -0.06, 1.26), "tail": (0, 0.02, 1.62), "parent": "Head"},
        {"name": "WingL_Upper", "head": (0.20, 0.0, 0.85), "tail": (0.68, 0.04, 1.05), "parent": "Body"},
        {"name": "WingL_Outer", "head": (0.68, 0.04, 1.05), "tail": (1.18, 0.08, 1.28), "parent": "WingL_Upper"},
        {"name": "WingR_Upper", "head": (-0.20, 0.0, 0.85), "tail": (-0.68, 0.04, 1.05), "parent": "Body"},
        {"name": "WingR_Outer", "head": (-0.68, 0.04, 1.05), "tail": (-1.18, 0.08, 1.28), "parent": "WingR_Upper"},
        {"name": "Tail_Base", "head": (0, 0.22, 0.58), "tail": (0.18, 0.52, 0.35), "parent": "Body"},
        {"name": "Tail_Tip", "head": (0.18, 0.52, 0.35), "tail": (0.55, 0.72, 0.22), "parent": "Tail_Base"},
        {"name": "LegL", "head": (0.11, 0.0, 0.42), "tail": (0.13, -0.04, 0.08), "parent": "Body"},
        {"name": "LegR", "head": (-0.11, 0.0, 0.42), "tail": (-0.13, -0.04, 0.08), "parent": "Body"},
    ]
    arm = ru.create_armature("Phoenix_Rig", bones)

    bone_meshes = {b["name"]: [] for b in bones}

    # --- BODY & CHEST PLUMAGE ---
    bone_meshes["Body"].append(ru.add_sphere("Torso", (0, 0.02, 0.72), (0.24, 0.28, 0.30), m_pink, 14, 10))
    bone_meshes["Body"].append(ru.add_sphere("Chest", (0, -0.15, 0.76), (0.19, 0.16, 0.23), m_cream, 12, 8))
    bone_meshes["Body"].append(ru.add_cone("ChestTuft", (0, -0.22, 0.62), 0.12, 0.02, 0.18, m_flame, 10, rot=(math.radians(160), 0, 0)))

    # --- HEAD, EYES, BEAK ---
    bone_meshes["Head"].append(ru.add_sphere("HeadSphere", (0, -0.08, 1.08), (0.21, 0.21, 0.20), m_pink, 14, 10))
    bone_meshes["Head"].append(ru.add_sphere("FaceCream", (0, -0.20, 1.05), (0.16, 0.11, 0.14), m_white, 12, 8))
    # Eyes + glossy highlights
    for sx, tag in [(1, "L"), (-1, "R")]:
        bone_meshes["Head"].append(ru.add_sphere(f"Eye_{tag}", (sx * 0.095, -0.26, 1.09), (0.048, 0.032, 0.054), m_eye, 10, 8))
        bone_meshes["Head"].append(ru.add_sphere(f"Shine_{tag}", (sx * 0.105, -0.285, 1.11), (0.016, 0.012, 0.018), m_shine, 8, 6))
    # Cute curved golden beak
    bone_meshes["Head"].append(ru.add_cone("Beak", (0, -0.33, 1.02), 0.055, 0.01, 0.13, m_beak, 10, rot=(math.radians(-105), 0, 0)))

    # --- CANDY CANE HEAD CREST (3 curled plumes) ---
    for i, (ox, ang_y, h_sc) in enumerate([(-0.07, -18, 0.85), (0.0, 0, 1.05), (0.08, 22, 0.90)]):
        mat_c = m_red if i % 2 == 0 else m_white
        bone_meshes["Crest"].append(ru.add_cylinder(f"CrestStem_{i}", (ox, -0.05, 1.32 + 0.05 * h_sc), 0.028, 0.24 * h_sc, mat_c, 8, rot=(math.radians(15), math.radians(ang_y), 0)))
        bone_meshes["Crest"].append(ru.add_torus(f"CrestCurl_{i}", (ox + 0.02, -0.02, 1.44 + 0.06 * h_sc), 0.065 * h_sc, 0.024, m_red if i != 1 else m_white, 12, 6, rot=(0, math.radians(90), 0)))

    # --- ARTICULATED WINGS (LEFT & RIGHT, 2 SEGMENTS EACH!) ---
    for sx, side in [(1, "L"), (-1, "R")]:
        u_key = f"Wing{side}_Upper"
        o_key = f"Wing{side}_Outer"
        # Upper wing shoulder & primary candy-striped feathers
        bone_meshes[u_key].append(ru.add_sphere(f"WingShoulder_{side}", (sx * 0.36, 0.02, 0.90), (0.24, 0.09, 0.14), m_pink, 12, 8, rot=(0, 0, sx * math.radians(18))))
        for k in range(5):
            fx = sx * (0.28 + k * 0.10)
            fz = 0.82 + k * 0.05 - 0.12
            f_mat = m_red if k % 2 == 0 else m_white
            bone_meshes[u_key].append(ru.add_sphere(f"UpperFeather_{side}_{k}", (fx, 0.04, fz), (0.065, 0.032, 0.19), f_mat, 10, 6, rot=(0, 0, sx * math.radians(-22 + k * 5))))
        # Outer wingtip with long splayed striped feathers + flame tips!
        bone_meshes[o_key].append(ru.add_sphere(f"WingMid_{side}", (sx * 0.78, 0.06, 1.08), (0.22, 0.065, 0.11), m_red, 10, 8, rot=(0, 0, sx * math.radians(28))))
        for k in range(5):
            ang = math.radians(15 + k * 15)
            fx = sx * (0.78 + math.cos(ang) * 0.34)
            fz = 1.04 + math.sin(ang) * 0.34 - k * 0.07
            f_mat = m_white if k % 2 == 0 else m_red
            bone_meshes[o_key].append(ru.add_sphere(f"OuterFeather_{side}_{k}", (fx, 0.08, fz), (0.24, 0.028, 0.062), f_mat, 10, 6, rot=(0, 0, sx * (ang - 0.1))))
            if k in (1, 2, 3):
                bone_meshes[o_key].append(ru.add_cone(f"FlameTip_{side}_{k}", (fx + sx * 0.14, 0.07, fz + 0.04), 0.042, 0.005, 0.16, m_flame, 8, rot=(0, 0, sx * math.radians(-68 + k * 14))))

    # --- TAIL FEATHERS & CURLED CANDY CANE TAIL ---
    for k in range(3):
        bone_meshes["Tail_Base"].append(ru.add_sphere(f"TailFeather_{k}", (0.06 + k * 0.08, 0.34 + k * 0.06, 0.48 - k * 0.06), (0.06, 0.22, 0.035), m_pink if k % 2 == 0 else m_flame, 10, 6, rot=(math.radians(-30), 0, math.radians(-18 - k * 8))))
    bone_meshes["Tail_Tip"].append(ru.add_cylinder("TailCaneShaft", (0.36, 0.60, 0.28), 0.032, 0.44, m_red, 10, rot=(math.radians(65), 0, math.radians(-38))))
    bone_meshes["Tail_Tip"].append(ru.add_torus("TailCaneHook", (0.56, 0.72, 0.24), 0.095, 0.030, m_white, 14, 6, rot=(math.radians(80), 0, math.radians(-20))))

    # --- GOLDEN TALONS ---
    for sx, side in [(1, "L"), (-1, "R")]:
        lkey = f"Leg{side}"
        bone_meshes[lkey].append(ru.add_cylinder(f"Shin_{side}", (sx * 0.11, -0.01, 0.26), 0.026, 0.26, m_beak, 8))
        for toe_ang in [-28, 0, 28]:
            bone_meshes[lkey].append(ru.add_cone(f"Toe_{side}_{toe_ang}", (sx * 0.11 + math.sin(math.radians(toe_ang)) * 0.05, -0.08, 0.12), 0.020, 0.005, 0.11, m_beak, 6, rot=(math.radians(-85), 0, math.radians(toe_ang))))

    ru.bind_meshes_to_bones(arm, bone_meshes)

    # === 6 BESPOKE ANIMATIONS FOR PHƯỢNG HOÀNG KẸO ===
    # 1. Idle (36 frames @ 30fps = 1.2s loop): Continuous graceful wing-flapping + hover bob!
    idle_frames = {
        1:  {"Body": {"loc": (0, 0, 0.00), "rot_deg": (4, 0, 0)},
             "Head": {"rot_deg": (-3, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 26)}, "WingL_Outer": {"rot_deg": (0, 0, 14)},
             "WingR_Upper": {"rot_deg": (0, 0, -26)}, "WingR_Outer": {"rot_deg": (0, 0, -14)},
             "Tail_Base": {"rot_deg": (8, 0, 0)}, "Tail_Tip": {"rot_deg": (10, 0, 0)}},
        10: {"Body": {"loc": (0, 0, 0.08), "rot_deg": (-2, 0, 0)},
             "Head": {"rot_deg": (2, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, -24)}, "WingL_Outer": {"rot_deg": (0, 0, 18)},
             "WingR_Upper": {"rot_deg": (0, 0, 24)}, "WingR_Outer": {"rot_deg": (0, 0, -18)},
             "Tail_Base": {"rot_deg": (-8, 0, 0)}, "Tail_Tip": {"rot_deg": (-12, 0, 0)}},
        19: {"Body": {"loc": (0, 0, 0.12), "rot_deg": (-4, 0, 0)},
             "Head": {"rot_deg": (4, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, -32)}, "WingL_Outer": {"rot_deg": (0, 0, -22)},
             "WingR_Upper": {"rot_deg": (0, 0, 32)}, "WingR_Outer": {"rot_deg": (0, 0, 22)},
             "Tail_Base": {"rot_deg": (-12, 0, 0)}, "Tail_Tip": {"rot_deg": (-16, 0, 0)}},
        28: {"Body": {"loc": (0, 0, 0.04), "rot_deg": (2, 0, 0)},
             "Head": {"rot_deg": (-1, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 18)}, "WingL_Outer": {"rot_deg": (0, 0, -14)},
             "WingR_Upper": {"rot_deg": (0, 0, -18)}, "WingR_Outer": {"rot_deg": (0, 0, 14)},
             "Tail_Base": {"rot_deg": (4, 0, 0)}, "Tail_Tip": {"rot_deg": (8, 0, 0)}},
        36: {"Body": {"loc": (0, 0, 0.00), "rot_deg": (4, 0, 0)},
             "Head": {"rot_deg": (-3, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 26)}, "WingL_Outer": {"rot_deg": (0, 0, 14)},
             "WingR_Upper": {"rot_deg": (0, 0, -26)}, "WingR_Outer": {"rot_deg": (0, 0, -14)},
             "Tail_Base": {"rot_deg": (8, 0, 0)}, "Tail_Tip": {"rot_deg": (10, 0, 0)}},
    }
    ru.record_action(arm, "Idle", idle_frames, 36)

    # 2. Attack (21 frames = 0.7s): Spread wide -> fierce swoop strike -> return
    attack_frames = {
        1:  {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 20)}, "WingR_Upper": {"rot_deg": (0, 0, -20)}},
        6:  {"Body": {"loc": (0, 0.25, 0.28), "rot_deg": (-18, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 48)}, "WingL_Outer": {"rot_deg": (0, 0, 20)},
             "WingR_Upper": {"rot_deg": (0, 0, -48)}, "WingR_Outer": {"rot_deg": (0, 0, -20)}},
        12: {"Body": {"loc": (0, -0.75, 0.06), "rot_deg": (32, 0, 0)},
             "Head": {"rot_deg": (-15, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, -25, -40)}, "WingL_Outer": {"rot_deg": (0, 0, -24)},
             "WingR_Upper": {"rot_deg": (0, 25, 40)}, "WingR_Outer": {"rot_deg": (0, 0, 24)}},
        21: {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 20)}, "WingR_Upper": {"rot_deg": (0, 0, -20)}},
    }
    ru.record_action(arm, "Attack", attack_frames, 21)

    # 3. Skill (26 frames = 0.87s): Soar up + rapid triumphant wing beats
    skill_frames = {
        1:  {"Body": {"loc": (0, 0, 0)}},
        7:  {"Body": {"loc": (0, 0, 0.42), "rot_deg": (-18, 0, 0)},
             "Head": {"rot_deg": (-22, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 46)}, "WingR_Upper": {"rot_deg": (0, 0, -46)}},
        13: {"Body": {"loc": (0, 0, 0.52), "rot_deg": (-22, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, -34)}, "WingR_Upper": {"rot_deg": (0, 0, 34)}},
        19: {"Body": {"loc": (0, 0, 0.45), "rot_deg": (-16, 0, 0)},
             "WingL_Upper": {"rot_deg": (0, 0, 44)}, "WingR_Upper": {"rot_deg": (0, 0, -44)}},
        26: {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Skill", skill_frames, 26)

    # 4. Hit (14 frames = 0.47s): Recoil + asymmetric wing flinch
    hit_frames = {
        1:  {"Body": {"loc": (0, 0, 0)}},
        4:  {"Body": {"loc": (0, 0.28, -0.06), "rot_deg": (-24, 14, -12)},
             "WingL_Upper": {"rot_deg": (18, 0, 38)}, "WingR_Upper": {"rot_deg": (-14, 0, 18)}},
        9:  {"Body": {"loc": (0, 0.12, 0.04), "rot_deg": (8, -8, 6)}},
        14: {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Hit", hit_frames, 14)

    # 5. Summon (20 frames = 0.67s): Swoop down from sky with braking flaps
    summon_frames = {
        1:  {"Body": {"loc": (0, 0.2, 1.35), "rot_deg": (18, 0, 0), "scale": (0.7, 0.7, 0.7)},
             "WingL_Upper": {"rot_deg": (0, 0, 45)}, "WingR_Upper": {"rot_deg": (0, 0, -45)}},
        10: {"Body": {"loc": (0, 0, 0.22), "rot_deg": (-10, 0, 0), "scale": (1.05, 1.05, 0.95)},
             "WingL_Upper": {"rot_deg": (0, 0, -35)}, "WingR_Upper": {"rot_deg": (0, 0, 35)}},
        15: {"Body": {"loc": (0, 0, 0.14), "rot_deg": (4, 0, 0), "scale": (1, 1, 1)},
             "WingL_Upper": {"rot_deg": (0, 0, 26)}, "WingR_Upper": {"rot_deg": (0, 0, -26)}},
        20: {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0), "scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Summon", summon_frames, 20)

    # 6. Death (22 frames = 0.73s): Spiral fall & limp wings
    death_frames = {
        1:  {"Body": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0), "scale": (1, 1, 1)}},
        11: {"Body": {"loc": (0, 0.15, -0.18), "rot_deg": (35, 140, 25), "scale": (0.85, 0.85, 0.85)},
             "WingL_Upper": {"rot_deg": (0, 0, -52)}, "WingR_Upper": {"rot_deg": (0, 0, 52)}},
        22: {"Body": {"loc": (0, 0.25, -0.50), "rot_deg": (82, 260, 45), "scale": (0.05, 0.05, 0.05)}},
    }
    ru.record_action(arm, "Death", death_frames, 22)

    ru.export_rigged_glb(arm, "phuong_hoang.glb")


if __name__ == "__main__":
    build_phoenix()
