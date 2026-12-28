"""
Build rigged + animated Rùa Kem (rua_kem.glb) faithful to rua_kem_x.png.
Features 4 walking waffle legs, happy bobbing turtle head (tucks into shell on Hit!),
giant fluted cupcake shell with jiggling pink-cream frosting + cherry on top, and wagging cream tail!
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import rig_utils as ru


def build_rua_kem():
    ru.reset_scene()

    m_waffle = ru.make_mat("TurtleWaffle", (0.92, 0.68, 0.36, 1.0), 0.62)
    m_belly = ru.make_mat("TurtleBelly", (0.98, 0.88, 0.66, 1.0), 0.60)
    m_cup = ru.make_mat("CupcakePaper", (0.86, 0.66, 0.44, 1.0), 0.72)
    m_frost_p = ru.make_mat("FrostPink", (0.98, 0.64, 0.78, 1.0), 0.38)
    m_frost_w = ru.make_mat("FrostCream", (1.0, 0.96, 0.90, 1.0), 0.40)
    m_cherry = ru.make_mat("CherryRed", (0.92, 0.14, 0.24, 1.0), 0.18)
    m_choco = ru.make_mat("ChocoClaw", (0.34, 0.16, 0.08, 1.0), 0.35)
    m_candy_r = ru.make_mat("RimRed", (0.95, 0.32, 0.40, 1.0), 0.38)
    m_eye = ru.make_mat("DarkEye", (0.14, 0.08, 0.10, 1.0), 0.15)
    m_shine = ru.make_mat("EyeShine", (1, 1, 1, 1), 0.1, emission=(1, 1, 1, 1), emission_strength=0.6)
    m_sprinkle = ru.make_mat("SprinkleMint", (0.36, 0.86, 0.72, 1.0), 0.30)

    bones = [
        {"name": "Root", "head": (0, 0, 0.0), "tail": (0, 0, 0.2), "parent": None},
        {"name": "Shell", "head": (0, 0.05, 0.30), "tail": (0, 0.05, 0.80), "parent": "Root"},
        {"name": "FrostingTop", "head": (0, 0.05, 0.80), "tail": (0, 0.05, 1.24), "parent": "Shell"},
        {"name": "Cherry", "head": (0, 0.05, 1.24), "tail": (0.04, 0.05, 1.56), "parent": "FrostingTop"},
        {"name": "Head", "head": (0, -0.34, 0.34), "tail": (0, -0.68, 0.44), "parent": "Shell"},
        {"name": "Tail", "head": (0, 0.44, 0.28), "tail": (0, 0.68, 0.38), "parent": "Shell"},
        {"name": "LegFL", "head": (0.28, -0.24, 0.26), "tail": (0.32, -0.28, 0.02), "parent": "Root"},
        {"name": "LegFR", "head": (-0.28, -0.24, 0.26), "tail": (-0.32, -0.28, 0.02), "parent": "Root"},
        {"name": "LegBL", "head": (0.28, 0.28, 0.26), "tail": (0.32, 0.30, 0.02), "parent": "Root"},
        {"name": "LegBR", "head": (-0.28, 0.28, 0.26), "tail": (-0.32, 0.30, 0.02), "parent": "Root"},
    ]
    arm = ru.create_armature("RuaKem_Rig", bones)
    bm = {b["name"]: [] for b in bones}

    # --- SHELL (turtle underbelly + candy-cane collar + fluted cupcake wrapper) ---
    bm["Shell"].append(ru.add_sphere("UnderBelly", (0, 0.02, 0.26), (0.38, 0.42, 0.16), m_belly, 14, 8))
    bm["Shell"].append(ru.add_torus("CandyRim", (0, 0.04, 0.34), 0.39, 0.065, m_candy_r, 18, 8))
    bm["Shell"].append(ru.add_cone("CupWrapper", (0, 0.05, 0.60), 0.38, 0.50, 0.50, m_cup, 18))

    # --- JIGGLING SWIRLED CUPCAKE FROSTING + SPRINKLES ---
    bm["FrostingTop"].append(ru.add_torus("Frost1", (0, 0.05, 0.88), 0.34, 0.15, m_frost_p, 18, 10))
    bm["FrostingTop"].append(ru.add_torus("Frost2", (0, 0.05, 1.04), 0.24, 0.13, m_frost_w, 16, 10))
    bm["FrostingTop"].append(ru.add_cone("FrostPeak", (0, 0.05, 1.20), 0.22, 0.04, 0.22, m_frost_p, 14))
    for k in range(8):
        ang = k * (math.tau / 8.0)
        bm["FrostingTop"].append(ru.add_cylinder(
            f"Spr_{k}",
            (math.cos(ang) * 0.36, 0.05 + math.sin(ang) * 0.36, 0.96 + (k % 2) * 0.12),
            0.020, 0.08, m_sprinkle if k % 2 == 0 else m_candy_r, 6, rot=(0.6, ang, 0.4)
        ))

    # --- GLOSSY RED CHERRY + CURVED STEM ---
    bm["Cherry"].append(ru.add_sphere("CherryBall", (0, 0.05, 1.34), (0.12, 0.12, 0.115), m_cherry, 12, 10))
    bm["Cherry"].append(ru.add_cylinder("CherryStem", (0.04, 0.05, 1.50), 0.015, 0.22, m_choco, 6, rot=(0, math.radians(24), 0)))

    # --- HAPPY TURTLE HEAD ---
    bm["Head"].append(ru.add_cylinder("Neck", (0, -0.38, 0.34), 0.12, 0.22, m_waffle, 10, rot=(math.radians(78), 0, 0)))
    bm["Head"].append(ru.add_sphere("HeadBall", (0, -0.58, 0.42), (0.20, 0.22, 0.18), m_waffle, 14, 10))
    for sx, tag in [(1, "L"), (-1, "R")]:
        bm["Head"].append(ru.add_sphere(f"Eye_{tag}", (sx * 0.10, -0.75, 0.46), (0.048, 0.035, 0.055), m_eye, 10, 8))
        bm["Head"].append(ru.add_sphere(f"Shine_{tag}", (sx * 0.11, -0.78, 0.48), (0.016, 0.012, 0.018), m_shine, 8, 6))
        bm["Head"].append(ru.add_sphere(f"Blush_{tag}", (sx * 0.14, -0.71, 0.38), (0.04, 0.02, 0.03), m_frost_p, 8, 6))

    # --- CREAM TUFT TAIL ---
    bm["Tail"].append(ru.add_cone("TailBase", (0, 0.54, 0.30), 0.08, 0.02, 0.22, m_waffle, 10, rot=(math.radians(65), 0, 0)))
    bm["Tail"].append(ru.add_sphere("TailCream", (0, 0.66, 0.36), (0.065, 0.065, 0.07), m_frost_w, 10, 8))

    # --- 4 WAFFLE LEGS WITH CHOCO CLAWS ---
    for lname, (lx, ly) in [("LegFL", (0.28, -0.24)), ("LegFR", (-0.28, -0.24)), ("LegBL", (0.28, 0.28)), ("LegBR", (-0.28, 0.28))]:
        bm[lname].append(ru.add_cylinder(f"{lname}_Cyl", (lx, ly, 0.15), 0.10, 0.24, m_waffle, 10))
        bm[lname].append(ru.add_sphere(f"{lname}_Foot", (lx, ly - 0.03, 0.06), (0.11, 0.12, 0.07), m_waffle, 10, 8))
        for cx in [-0.045, 0.0, 0.045]:
            bm[lname].append(ru.add_cone(f"{lname}_Claw_{cx}", (lx + cx, ly - 0.14, 0.04), 0.022, 0.005, 0.06, m_choco, 6, rot=(math.radians(-85), 0, 0)))

    ru.bind_meshes_to_bones(arm, bm)

    # === 6 BESPOKE ANIMATIONS FOR RÙA KEM ===
    # 1. Idle (54 frames = 1.8s loop): 4-leg gentle shuffle + happy head look + jiggling cupcake frosting & cherry!
    idle_f = {
        1:  {"Shell": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "FrostingTop": {"rot_deg": (2, 0, -2)}, "Cherry": {"rot_deg": (4, 0, -5)},
             "Head": {"rot_deg": (0, 6, 0)}, "Tail": {"rot_deg": (0, 12, 0)},
             "LegFL": {"rot_deg": (8, 0, 0)}, "LegBR": {"rot_deg": (8, 0, 0)},
             "LegFR": {"rot_deg": (-6, 0, 0)}, "LegBL": {"rot_deg": (-6, 0, 0)}},
        15: {"Shell": {"loc": (0, 0, 0.03), "rot_deg": (2, 0, 2)},
             "FrostingTop": {"rot_deg": (-3, 0, 4)}, "Cherry": {"rot_deg": (-6, 0, 9)},
             "Head": {"rot_deg": (-6, 0, 0)}, "Tail": {"rot_deg": (0, -14, 0)},
             "LegFL": {"rot_deg": (-8, 0, 0)}, "LegBR": {"rot_deg": (-8, 0, 0)},
             "LegFR": {"rot_deg": (8, 0, 0)}, "LegBL": {"rot_deg": (8, 0, 0)}},
        28: {"Shell": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "FrostingTop": {"rot_deg": (2, 0, 2)}, "Cherry": {"rot_deg": (5, 0, 5)},
             "Head": {"rot_deg": (0, -8, 0)}, "Tail": {"rot_deg": (0, 14, 0)},
             "LegFL": {"rot_deg": (8, 0, 0)}, "LegBR": {"rot_deg": (8, 0, 0)},
             "LegFR": {"rot_deg": (-6, 0, 0)}, "LegBL": {"rot_deg": (-6, 0, 0)}},
        42: {"Shell": {"loc": (0, 0, 0.03), "rot_deg": (-2, 0, -2)},
             "FrostingTop": {"rot_deg": (3, 0, -4)}, "Cherry": {"rot_deg": (6, 0, -9)},
             "Head": {"rot_deg": (4, 0, 0)}, "Tail": {"rot_deg": (0, -12, 0)},
             "LegFL": {"rot_deg": (-8, 0, 0)}, "LegBR": {"rot_deg": (-8, 0, 0)},
             "LegFR": {"rot_deg": (8, 0, 0)}, "LegBL": {"rot_deg": (8, 0, 0)}},
        54: {"Shell": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "FrostingTop": {"rot_deg": (2, 0, -2)}, "Cherry": {"rot_deg": (4, 0, -5)},
             "Head": {"rot_deg": (0, 6, 0)}, "Tail": {"rot_deg": (0, 12, 0)},
             "LegFL": {"rot_deg": (8, 0, 0)}, "LegBR": {"rot_deg": (8, 0, 0)},
             "LegFR": {"rot_deg": (-6, 0, 0)}, "LegBL": {"rot_deg": (-6, 0, 0)}},
    }
    ru.record_action(arm, "Idle", idle_f, 54)

    # 2. Attack (21 frames): Pull head back -> cupcake shell battering-ram charge -> cherry whips forward!
    atk_f = {
        1:  {"Shell": {"loc": (0, 0, 0)}},
        6:  {"Shell": {"loc": (0, 0.22, 0.06), "rot_deg": (-14, 0, 0)},
             "Head": {"loc": (0, 0.14, 0)}, "Cherry": {"rot_deg": (-22, 0, 0)}},
        13: {"Shell": {"loc": (0, -0.58, 0.04), "rot_deg": (20, 0, 0)},
             "Head": {"loc": (0, -0.06, 0)}, "FrostingTop": {"rot_deg": (14, 0, 0)},
             "Cherry": {"rot_deg": (30, 0, 0)}},
        21: {"Shell": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}, "Head": {"loc": (0, 0, 0)}},
    }
    ru.record_action(arm, "Attack", atk_f, 21)

    # 3. Skill (26 frames): Stomp & joyful cupcake jiggle spin
    sk_f = {
        1:  {"Shell": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
        8:  {"Shell": {"loc": (0, 0, 0.16), "rot_deg": (-12, 0, 0)},
             "Head": {"rot_deg": (-20, 0, 0)}, "FrostingTop": {"scale": (1.12, 1.12, 0.90)}},
        16: {"Shell": {"loc": (0, 0, 0.02), "rot_deg": (6, 0, 0)},
             "FrostingTop": {"scale": (0.92, 0.92, 1.15)}, "Cherry": {"rot_deg": (0, 0, 24)}},
        26: {"Shell": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}, "FrostingTop": {"scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Skill", sk_f, 26)

    # 4. Hit (14 frames): Tuck head into cupcake shell + cherry wobble!
    hit_f = {
        1:  {"Head": {"loc": (0, 0, 0)}},
        4:  {"Shell": {"loc": (0, 0.18, -0.04), "rot_deg": (-16, 0, 0)},
             "Head": {"loc": (0, 0.22, -0.04)}, "Cherry": {"rot_deg": (-28, 0, 18)}},
        10: {"Shell": {"loc": (0, 0.05, 0), "rot_deg": (5, 0, 0)}, "Cherry": {"rot_deg": (14, 0, -12)}},
        14: {"Shell": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}, "Head": {"loc": (0, 0, 0)}},
    }
    ru.record_action(arm, "Hit", hit_f, 14)

    # 5. Summon (20 frames): Plop down with heavy frosting wobble
    sum_f = {
        1:  {"Root": {"loc": (0, 0, 1.0), "scale": (0.9, 0.9, 1.1)}},
        9:  {"Root": {"loc": (0, 0, 0.0), "scale": (1.20, 1.20, 0.76)}, "FrostingTop": {"scale": (1.18, 1.18, 0.78)}},
        15: {"Root": {"loc": (0, 0, 0.04), "scale": (0.96, 0.96, 1.06)}, "FrostingTop": {"scale": (0.94, 0.94, 1.10)}},
        20: {"Root": {"loc": (0, 0, 0.0), "scale": (1, 1, 1)}, "FrostingTop": {"scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Summon", sum_f, 20)

    # 6. Death (22 frames): Roll onto side
    dth_f = {
        1:  {"Root": {"rot_deg": (0, 0, 0), "scale": (1, 1, 1)}},
        12: {"Root": {"loc": (0, 0.15, 0.22), "rot_deg": (0, 0, 105), "scale": (1, 1, 1)}},
        22: {"Root": {"loc": (0, 0.20, 0.04), "rot_deg": (0, 0, 115), "scale": (0.05, 0.05, 0.05)}},
    }
    ru.record_action(arm, "Death", dth_f, 22)

    ru.export_rigged_glb(arm, "rua_kem.glb")


if __name__ == "__main__":
    build_rua_kem()
