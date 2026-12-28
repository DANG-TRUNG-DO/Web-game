"""
Build rigged + animated Cừu Kẹo Bông (cuu.glb) faithful to cuu_x.png.
Features fluffy pink-and-blue cotton candy wool body with sprinkles, curled rainbow horns,
flappy pink ears, wagging wool tail, and 4 trotting chocolate-stick legs!
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import rig_utils as ru


def build_cuu():
    ru.reset_scene()

    m_wool_p = ru.make_mat("WoolPink", (0.98, 0.72, 0.84, 1.0), 0.72)
    m_wool_b = ru.make_mat("WoolBlue", (0.68, 0.88, 0.98, 1.0), 0.72)
    m_face = ru.make_mat("SheepFace", (1.0, 0.90, 0.84, 1.0), 0.55)
    m_ear = ru.make_mat("EarPink", (0.98, 0.74, 0.78, 1.0), 0.55)
    m_choco = ru.make_mat("ChocoLeg", (0.46, 0.24, 0.14, 1.0), 0.48)
    m_hoof_m = ru.make_mat("HoofMint", (0.52, 0.92, 0.82, 1.0), 0.35)
    m_hoof_p = ru.make_mat("HoofPink", (0.98, 0.54, 0.66, 1.0), 0.35)
    m_horn_y = ru.make_mat("HornYellow", (1.0, 0.86, 0.36, 1.0), 0.32)
    m_horn_p = ru.make_mat("HornPink", (0.96, 0.48, 0.70, 1.0), 0.32)
    m_eye = ru.make_mat("DarkEye", (0.14, 0.08, 0.12, 1.0), 0.15)
    m_shine = ru.make_mat("EyeShine", (1, 1, 1, 1), 0.1, emission=(1, 1, 1, 1), emission_strength=0.6)

    bones = [
        {"name": "Root", "head": (0, 0, 0.0), "tail": (0, 0, 0.2), "parent": None},
        {"name": "WoolBody", "head": (0, 0.05, 0.58), "tail": (0, 0.05, 0.98), "parent": "Root"},
        {"name": "Head", "head": (0, -0.34, 0.72), "tail": (0, -0.60, 0.82), "parent": "WoolBody"},
        {"name": "EarL", "head": (0.22, -0.36, 0.86), "tail": (0.42, -0.36, 0.82), "parent": "Head"},
        {"name": "EarR", "head": (-0.22, -0.36, 0.86), "tail": (-0.42, -0.36, 0.82), "parent": "Head"},
        {"name": "Tail", "head": (0, 0.50, 0.72), "tail": (0, 0.68, 0.82), "parent": "WoolBody"},
        {"name": "LegFL", "head": (0.20, -0.22, 0.42), "tail": (0.22, -0.24, 0.02), "parent": "Root"},
        {"name": "LegFR", "head": (-0.20, -0.22, 0.42), "tail": (-0.22, -0.24, 0.02), "parent": "Root"},
        {"name": "LegBL", "head": (0.22, 0.28, 0.42), "tail": (0.24, 0.30, 0.02), "parent": "Root"},
        {"name": "LegBR", "head": (-0.22, 0.28, 0.42), "tail": (-0.24, 0.30, 0.02), "parent": "Root"},
    ]
    arm = ru.create_armature("Cuu_Rig", bones)
    bm = {b["name"]: [] for b in bones}

    # --- FLUFFY COTTON CANDY WOOL BODY (multi-puff pastel pink & blue) ---
    puffs = [
        ((0, 0.06, 0.66), (0.44, 0.48, 0.38), m_wool_p),
        ((-0.26, -0.05, 0.72), (0.28, 0.28, 0.26), m_wool_p),
        ((0.28, 0.02, 0.72), (0.30, 0.30, 0.28), m_wool_b),
        ((0.02, 0.28, 0.74), (0.34, 0.30, 0.28), m_wool_b),
        ((0.0, -0.14, 0.56), (0.32, 0.26, 0.22), m_wool_p),
        ((-0.22, 0.22, 0.60), (0.26, 0.26, 0.24), m_wool_p),
        ((0.24, 0.24, 0.60), (0.26, 0.26, 0.24), m_wool_b),
        ((0.0, 0.06, 0.94), (0.30, 0.32, 0.22), m_wool_p),
    ]
    for i, (loc, sc, mat) in enumerate(puffs):
        bm["WoolBody"].append(ru.add_sphere(f"WoolPuff_{i}", loc, sc, mat, 12, 8))

    # --- CUTE SHEEP HEAD, CURLY WOOL FOREHEAD, RAINBOW HORNS ---
    bm["Head"].append(ru.add_sphere("FaceBall", (0, -0.42, 0.76), (0.22, 0.20, 0.20), m_face, 14, 10))
    bm["Head"].append(ru.add_sphere("HeadFluff1", (-0.08, -0.36, 0.96), (0.18, 0.16, 0.14), m_wool_p, 10, 8))
    bm["Head"].append(ru.add_sphere("HeadFluff2", (0.10, -0.36, 0.96), (0.17, 0.15, 0.13), m_wool_b, 10, 8))
    for sx, tag in [(1, "L"), (-1, "R")]:
        bm["Head"].append(ru.add_sphere(f"Eye_{tag}", (sx * 0.095, -0.59, 0.80), (0.046, 0.032, 0.052), m_eye, 10, 8))
        bm["Head"].append(ru.add_sphere(f"Shine_{tag}", (sx * 0.105, -0.618, 0.82), (0.015, 0.012, 0.017), m_shine, 8, 6))
        bm["Head"].append(ru.add_sphere(f"Blush_{tag}", (sx * 0.14, -0.56, 0.72), (0.04, 0.02, 0.028), m_ear, 8, 6))
        # Curled rainbow candy horn
        bm["Head"].append(ru.add_torus(
            f"Horn_{tag}", (sx * 0.22, -0.34, 1.00), 0.10, 0.042,
            m_horn_y if sx > 0 else m_horn_p, 14, 8, rot=(math.radians(15), math.radians(sx * 35), 0)
        ))
    # Floppy ears
    bm["EarL"].append(ru.add_sphere("EarL_Mesh", (0.31, -0.36, 0.84), (0.12, 0.06, 0.06), m_ear, 10, 6, rot=(0, math.radians(-16), 0)))
    bm["EarR"].append(ru.add_sphere("EarR_Mesh", (-0.31, -0.36, 0.84), (0.12, 0.06, 0.06), m_ear, 10, 6, rot=(0, math.radians(16), 0)))

    # --- FLUFFY COTTON TAIL ---
    bm["Tail"].append(ru.add_sphere("TailPuff", (0, 0.56, 0.78), (0.13, 0.14, 0.13), m_wool_b, 10, 8))

    # --- 4 CHOCOLATE STICK LEGS + PASTEL CANDY HOOVES ---
    for idx, (lname, (lx, ly)) in enumerate([("LegFL", (0.20, -0.22)), ("LegFR", (-0.20, -0.22)), ("LegBL", (0.22, 0.28)), ("LegBR", (-0.22, 0.28))]):
        bm[lname].append(ru.add_cylinder(f"{lname}_Stick", (lx, ly, 0.24), 0.055, 0.36, m_choco, 10))
        bm[lname].append(ru.add_sphere(f"{lname}_Hoof", (lx, ly - 0.01, 0.06), (0.068, 0.075, 0.062), m_hoof_m if idx % 2 == 0 else m_hoof_p, 10, 8))

    ru.bind_meshes_to_bones(arm, bm)

    # === 6 BESPOKE ANIMATIONS FOR CỪU KẸO BÔNG ===
    # 1. Idle (42 frames = 1.4s loop): Playful prancing trot + marshmallow wool bounce + flapping ears + wagging tail!
    idle_f = {
        1:  {"WoolBody": {"loc": (0, 0, 0.00), "scale": (1.03, 1.03, 0.96)},
             "EarL": {"rot_deg": (0, 0, -10)}, "EarR": {"rot_deg": (0, 0, 10)}, "Tail": {"rot_deg": (0, 18, 0)},
             "LegFL": {"rot_deg": (16, 0, 0)}, "LegBR": {"rot_deg": (16, 0, 0)},
             "LegFR": {"rot_deg": (-14, 0, 0)}, "LegBL": {"rot_deg": (-14, 0, 0)}},
        11: {"WoolBody": {"loc": (0, 0, 0.10), "scale": (0.96, 0.96, 1.06)},
             "EarL": {"rot_deg": (0, 0, 18)}, "EarR": {"rot_deg": (0, 0, -18)}, "Tail": {"rot_deg": (0, -20, 0)},
             "LegFL": {"rot_deg": (-16, 0, 0)}, "LegBR": {"rot_deg": (-16, 0, 0)},
             "LegFR": {"rot_deg": (16, 0, 0)}, "LegBL": {"rot_deg": (16, 0, 0)}},
        22: {"WoolBody": {"loc": (0, 0, 0.00), "scale": (1.03, 1.03, 0.96)},
             "EarL": {"rot_deg": (0, 0, -10)}, "EarR": {"rot_deg": (0, 0, 10)}, "Tail": {"rot_deg": (0, 18, 0)},
             "LegFL": {"rot_deg": (14, 0, 0)}, "LegBR": {"rot_deg": (14, 0, 0)},
             "LegFR": {"rot_deg": (-16, 0, 0)}, "LegBL": {"rot_deg": (-16, 0, 0)}},
        33: {"WoolBody": {"loc": (0, 0, 0.10), "scale": (0.96, 0.96, 1.06)},
             "EarL": {"rot_deg": (0, 0, 18)}, "EarR": {"rot_deg": (0, 0, -18)}, "Tail": {"rot_deg": (0, -20, 0)},
             "LegFL": {"rot_deg": (-14, 0, 0)}, "LegBR": {"rot_deg": (-14, 0, 0)},
             "LegFR": {"rot_deg": (14, 0, 0)}, "LegBL": {"rot_deg": (14, 0, 0)}},
        42: {"WoolBody": {"loc": (0, 0, 0.00), "scale": (1.03, 1.03, 0.96)},
             "EarL": {"rot_deg": (0, 0, -10)}, "EarR": {"rot_deg": (0, 0, 10)}, "Tail": {"rot_deg": (0, 18, 0)},
             "LegFL": {"rot_deg": (16, 0, 0)}, "LegBR": {"rot_deg": (16, 0, 0)},
             "LegFR": {"rot_deg": (-14, 0, 0)}, "LegBL": {"rot_deg": (-14, 0, 0)}},
    }
    ru.record_action(arm, "Idle", idle_f, 42)

    # 2. Attack (21 frames): Lower rainbow horns -> joyful leaping headbutt!
    atk_f = {
        1:  {"WoolBody": {"loc": (0, 0, 0)}},
        6:  {"WoolBody": {"loc": (0, 0.24, -0.08), "rot_deg": (-12, 0, 0), "scale": (1.08, 1.08, 0.88)},
             "Head": {"rot_deg": (24, 0, 0)}},
        12: {"WoolBody": {"loc": (0, -0.62, 0.22), "rot_deg": (18, 0, 0), "scale": (0.92, 1.14, 0.96)},
             "Head": {"rot_deg": (32, 0, 0)}, "LegFL": {"rot_deg": (36, 0, 0)}, "LegFR": {"rot_deg": (36, 0, 0)}},
        21: {"WoolBody": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0), "scale": (1, 1, 1)}, "Head": {"rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Attack", atk_f, 21)

    # 3. Skill (26 frames): Joyful cotton-candy puff-up jump spin
    sk_f = {
        1:  {"Root": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
        10: {"Root": {"loc": (0, 0, 0.45), "rot_deg": (0, 0, 180)}, "WoolBody": {"scale": (1.18, 1.18, 1.18)}},
        19: {"Root": {"loc": (0, 0, 0.35), "rot_deg": (0, 0, 360)}, "WoolBody": {"scale": (1.12, 1.12, 1.12)}},
        26: {"Root": {"loc": (0, 0, 0.0), "rot_deg": (0, 0, 360)}, "WoolBody": {"scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Skill", sk_f, 26)

    # 4. Hit (14 frames): Marshmallow squish recoil
    hit_f = {
        1:  {"WoolBody": {"scale": (1, 1, 1)}},
        4:  {"WoolBody": {"loc": (0, 0.22, -0.08), "scale": (1.22, 0.78, 0.84)},
             "EarL": {"rot_deg": (0, 0, -35)}, "EarR": {"rot_deg": (0, 0, 35)}},
        14: {"WoolBody": {"loc": (0, 0, 0), "scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Hit", hit_f, 14)

    # 5. Summon (20 frames): Two bouncy sheep hops!
    sum_f = {
        1:  {"Root": {"loc": (0, 0.3, 0.9), "scale": (0.8, 0.8, 1.15)}},
        8:  {"Root": {"loc": (0, 0.0, 0.0), "scale": (1.18, 1.18, 0.80)}},
        14: {"Root": {"loc": (0, 0.0, 0.28), "scale": (0.94, 0.94, 1.08)}},
        20: {"Root": {"loc": (0, 0.0, 0.0), "scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Summon", sum_f, 20)

    # 6. Death (22 frames): Soft cotton-candy deflate
    dth_f = {
        1:  {"Root": {"scale": (1, 1, 1)}},
        12: {"Root": {"loc": (0, 0, -0.10), "scale": (1.25, 1.25, 0.32)}},
        22: {"Root": {"loc": (0, 0, -0.20), "scale": (0.05, 0.05, 0.05)}},
    }
    ru.record_action(arm, "Death", dth_f, 22)

    ru.export_rigged_glb(arm, "cuu.glb")


if __name__ == "__main__":
    build_cuu()
