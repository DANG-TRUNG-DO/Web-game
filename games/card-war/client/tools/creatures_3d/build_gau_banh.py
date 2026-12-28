"""
Build rigged + animated Gấu Bánh (gau_banh.glb) faithful to gau_banh_x.png.
Features articulated arms (wafer + rainbow lollipop smash!), stepping biscuit legs,
nodding sandwich-cookie head, and bouncy waffle crown!
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import rig_utils as ru


def build_gau_banh():
    ru.reset_scene()

    m_cookie = ru.make_mat("BiscuitGold", (0.84, 0.56, 0.28, 1.0), 0.65)
    m_wafer = ru.make_mat("WaferTan", (0.90, 0.68, 0.38, 1.0), 0.68)
    m_cream = ru.make_mat("VanillaCream", (1.0, 0.95, 0.84, 1.0), 0.48)
    m_choco = ru.make_mat("ChocoDark", (0.36, 0.18, 0.10, 1.0), 0.40)
    m_pink = ru.make_mat("MacaronPink", (0.96, 0.56, 0.68, 1.0), 0.42)
    m_yellow = ru.make_mat("LolliYellow", (1.0, 0.86, 0.28, 1.0), 0.35)
    m_blush = ru.make_mat("CheekPink", (0.98, 0.58, 0.62, 1.0), 0.5)
    m_crown = ru.make_mat("CrownGold", (0.95, 0.72, 0.30, 1.0), 0.42)

    bones = [
        {"name": "Root", "head": (0, 0, 0.0), "tail": (0, 0, 0.22), "parent": None},
        {"name": "Torso", "head": (0, 0, 0.36), "tail": (0, 0, 0.86), "parent": "Root"},
        {"name": "Head", "head": (0, 0, 0.86), "tail": (0, 0, 1.32), "parent": "Torso"},
        {"name": "Crown", "head": (0, 0, 1.32), "tail": (0, 0, 1.54), "parent": "Head"},
        {"name": "ArmR", "head": (-0.34, 0, 0.78), "tail": (-0.64, -0.05, 0.52), "parent": "Torso"},
        {"name": "ArmL", "head": (0.34, 0, 0.78), "tail": (0.62, -0.06, 0.76), "parent": "Torso"},
        {"name": "Lollipop", "head": (0.62, -0.06, 0.76), "tail": (0.68, -0.08, 1.32), "parent": "ArmL"},
        {"name": "LegR", "head": (-0.17, 0, 0.36), "tail": (-0.17, 0, 0.04), "parent": "Root"},
        {"name": "LegL", "head": (0.17, 0, 0.36), "tail": (0.17, 0, 0.04), "parent": "Root"},
    ]
    arm = ru.create_armature("GauBanh_Rig", bones)
    bm = {b["name"]: [] for b in bones}

    # --- TORSO (sandwich biscuit + round waffle belly + rectangular biscuit apron) ---
    bm["Torso"].append(ru.add_box("TorsoCookieF", (0, -0.10, 0.62), (0.62, 0.14, 0.48), m_cookie))
    bm["Torso"].append(ru.add_box("TorsoCream", (0, 0.0, 0.62), (0.58, 0.09, 0.44), m_cream))
    bm["Torso"].append(ru.add_box("TorsoCookieB", (0, 0.10, 0.62), (0.62, 0.14, 0.48), m_cookie))
    bm["Torso"].append(ru.add_cylinder("BellyWaffle", (0, -0.19, 0.70), 0.18, 0.08, m_wafer, 16, rot=(math.pi / 2, 0, 0)))
    bm["Torso"].append(ru.add_box("ApronBiscuit", (0, -0.19, 0.48), (0.36, 0.07, 0.22), m_wafer))
    bm["Torso"].append(ru.add_sphere("BearTail", (0, 0.22, 0.45), (0.10, 0.10, 0.10), m_cookie, 10, 8))

    # --- HEAD (sandwich cookie bear head + ears + cute face) ---
    bm["Head"].append(ru.add_cylinder("HeadF", (0, -0.07, 1.08), 0.29, 0.14, m_cookie, 18, rot=(math.pi / 2, 0, 0)))
    bm["Head"].append(ru.add_cylinder("HeadCream", (0, 0.0, 1.08), 0.27, 0.08, m_cream, 16, rot=(math.pi / 2, 0, 0)))
    bm["Head"].append(ru.add_cylinder("HeadB", (0, 0.07, 1.08), 0.29, 0.14, m_cookie, 18, rot=(math.pi / 2, 0, 0)))
    for sx, tag in [(-1, "R"), (1, "L")]:
        bm["Head"].append(ru.add_cylinder(f"Ear_{tag}", (sx * 0.23, 0.0, 1.30), 0.095, 0.12, m_cookie, 12, rot=(math.pi / 2, 0, 0)))
        bm["Head"].append(ru.add_sphere(f"Eye_{tag}", (sx * 0.10, -0.15, 1.12), (0.036, 0.025, 0.042), m_choco, 10, 8))
        bm["Head"].append(ru.add_sphere(f"Blush_{tag}", (sx * 0.17, -0.15, 1.04), (0.045, 0.018, 0.032), m_blush, 8, 6))
    bm["Head"].append(ru.add_sphere("Snout", (0, -0.16, 1.03), (0.11, 0.06, 0.08), m_cream, 12, 8))
    bm["Head"].append(ru.add_sphere("Nose", (0, -0.22, 1.05), (0.042, 0.028, 0.030), m_choco, 10, 6))

    # --- WAFFLE CROWN ---
    bm["Crown"].append(ru.add_cylinder("CrownBase", (0, 0, 1.38), 0.10, 0.08, m_crown, 12))
    for k in range(5):
        ang = k * (math.tau / 5.0)
        bm["Crown"].append(ru.add_cone(f"CrownPt_{k}", (math.cos(ang) * 0.085, math.sin(ang) * 0.085, 1.46), 0.038, 0.008, 0.11, m_crown, 6))

    # --- RIGHT ARM (wafer bar + pink macaron fist) ---
    bm["ArmR"].append(ru.add_box("ArmR_Wafer", (-0.46, -0.03, 0.68), (0.34, 0.14, 0.16), m_wafer, rot=(0, math.radians(-32), 0)))
    bm["ArmR"].append(ru.add_cylinder("MacaronTop", (-0.64, -0.05, 0.56), 0.11, 0.05, m_pink, 14))
    bm["ArmR"].append(ru.add_cylinder("MacaronFill", (-0.64, -0.05, 0.52), 0.10, 0.04, m_cream, 14))
    bm["ArmR"].append(ru.add_cylinder("MacaronBot", (-0.64, -0.05, 0.48), 0.11, 0.05, m_pink, 14))

    # --- LEFT ARM + GIANT SWIRLING RAINBOW LOLLIPOP ---
    bm["ArmL"].append(ru.add_box("ArmL_Wafer", (0.46, -0.03, 0.77), (0.28, 0.14, 0.16), m_wafer))
    bm["ArmL"].append(ru.add_cylinder("ArmL_Cuff", (0.61, -0.05, 0.77), 0.11, 0.08, m_cream, 14, rot=(0, math.pi / 2, 0)))
    bm["Lollipop"].append(ru.add_cylinder("LolliStick", (0.66, -0.07, 0.94), 0.025, 0.38, m_cream, 8))
    bm["Lollipop"].append(ru.add_cylinder("LolliDisc", (0.68, -0.07, 1.24), 0.21, 0.08, m_pink, 18, rot=(math.pi / 2, 0, 0)))
    bm["Lollipop"].append(ru.add_torus("LolliSwirl1", (0.68, -0.07, 1.24), 0.14, 0.042, m_yellow, 16, 8, rot=(math.pi / 2, 0, 0)))
    bm["Lollipop"].append(ru.add_torus("LolliSwirl2", (0.68, -0.07, 1.24), 0.07, 0.036, m_cream, 14, 8, rot=(math.pi / 2, 0, 0)))

    # --- LEGS (biscuit boots) ---
    for sx, tag in [(-1, "R"), (1, "L")]:
        lkey = f"Leg{tag}"
        bm[lkey].append(ru.add_box(f"Leg_{tag}", (sx * 0.17, 0.0, 0.22), (0.20, 0.22, 0.28), m_cookie))
        bm[lkey].append(ru.add_box(f"Foot_{tag}", (sx * 0.17, -0.04, 0.06), (0.22, 0.28, 0.12), m_wafer))

    ru.bind_meshes_to_bones(arm, bm)

    # === 6 BESPOKE ANIMATIONS FOR GẤU BÁNH ===
    # 1. Idle (48 frames = 1.6s loop): Cheerful lollipop wave + crown nod + chubby bounce
    idle_f = {
        1:  {"Torso": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "Head": {"rot_deg": (0, 0, 3)}, "Crown": {"rot_deg": (0, 0, 4)},
             "ArmL": {"rot_deg": (0, 0, -8)}, "Lollipop": {"rot_deg": (0, 0, -6)},
             "ArmR": {"rot_deg": (0, 0, 6)}},
        13: {"Torso": {"loc": (0, 0, 0.04), "rot_deg": (2, 4, -3)},
             "Head": {"rot_deg": (3, -4, -3)}, "Crown": {"rot_deg": (0, 0, -5)},
             "ArmL": {"rot_deg": (0, 0, 16)}, "Lollipop": {"rot_deg": (0, 0, 12)},
             "ArmR": {"rot_deg": (0, 0, -8)}},
        25: {"Torso": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "Head": {"rot_deg": (-2, 0, 3)}, "Crown": {"rot_deg": (0, 0, 4)},
             "ArmL": {"rot_deg": (0, 0, -6)}, "Lollipop": {"rot_deg": (0, 0, -8)},
             "ArmR": {"rot_deg": (0, 0, 8)}},
        37: {"Torso": {"loc": (0, 0, 0.04), "rot_deg": (2, -4, 3)},
             "Head": {"rot_deg": (3, 4, 2)}, "Crown": {"rot_deg": (0, 0, 6)},
             "ArmL": {"rot_deg": (0, 0, 14)}, "Lollipop": {"rot_deg": (0, 0, 10)},
             "ArmR": {"rot_deg": (0, 0, -6)}},
        48: {"Torso": {"loc": (0, 0, 0.00), "rot_deg": (0, 0, 0)},
             "Head": {"rot_deg": (0, 0, 3)}, "Crown": {"rot_deg": (0, 0, 4)},
             "ArmL": {"rot_deg": (0, 0, -8)}, "Lollipop": {"rot_deg": (0, 0, -6)},
             "ArmR": {"rot_deg": (0, 0, 6)}},
    }
    ru.record_action(arm, "Idle", idle_f, 48)

    # 2. Attack (21 frames = 0.7s): Overhead giant lollipop smash!
    atk_f = {
        1:  {"Torso": {"rot_deg": (0, 0, 0)}, "ArmL": {"rot_deg": (0, 0, 0)}},
        7:  {"Torso": {"loc": (0, 0.14, 0.06), "rot_deg": (-16, -24, 0)},
             "ArmL": {"rot_deg": (-45, 0, 58)}, "Lollipop": {"rot_deg": (-25, 0, 20)},
             "LegL": {"rot_deg": (-22, 0, 0)}},
        13: {"Torso": {"loc": (0, -0.35, -0.04), "rot_deg": (24, 26, 0)},
             "ArmL": {"rot_deg": (72, 0, -24)}, "Lollipop": {"rot_deg": (40, 0, 0)},
             "ArmR": {"rot_deg": (-25, 0, -18)}, "LegL": {"rot_deg": (24, 0, 0)}},
        21: {"Torso": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}, "ArmL": {"rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Attack", atk_f, 21)

    # 3. Skill (26 frames): Victory lollipop raise & spin
    sk_f = {
        1:  {"Torso": {"loc": (0, 0, 0)}},
        8:  {"Torso": {"loc": (0, 0, 0.14), "rot_deg": (-8, 0, 0)},
             "ArmL": {"rot_deg": (0, 0, 68)}, "Lollipop": {"rot_deg": (0, 180, 0)},
             "ArmR": {"rot_deg": (0, 0, -45)}},
        17: {"Torso": {"loc": (0, 0, 0.18), "rot_deg": (-10, 0, 0)},
             "ArmL": {"rot_deg": (0, 0, 74)}, "Lollipop": {"rot_deg": (0, 360, 0)},
             "ArmR": {"rot_deg": (0, 0, -52)}},
        26: {"Torso": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Skill", sk_f, 26)

    # 4. Hit (14 frames)
    hit_f = {
        1:  {"Torso": {"loc": (0, 0, 0)}},
        4:  {"Torso": {"loc": (0, 0.22, -0.05), "rot_deg": (-24, 10, 0)},
             "Head": {"rot_deg": (-16, 0, 12)}, "Crown": {"rot_deg": (-20, 0, 22)},
             "ArmL": {"rot_deg": (-20, 0, 30)}, "ArmR": {"rot_deg": (-20, 0, -30)}},
        14: {"Torso": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
    }
    ru.record_action(arm, "Hit", hit_f, 14)

    # 5. Summon (20 frames): Drop & chubby biscuit squash-bounce
    sum_f = {
        1:  {"Root": {"loc": (0, 0, 1.15), "scale": (0.85, 0.85, 1.15)}},
        9:  {"Root": {"loc": (0, 0, 0.0), "scale": (1.22, 1.22, 0.74)}},
        14: {"Root": {"loc": (0, 0, 0.08), "scale": (0.94, 0.94, 1.08)}, "ArmL": {"rot_deg": (0, 0, 38)}},
        20: {"Root": {"loc": (0, 0, 0.0), "scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Summon", sum_f, 20)

    # 6. Death (22 frames): Topple backward
    dth_f = {
        1:  {"Root": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0), "scale": (1, 1, 1)}},
        12: {"Root": {"loc": (0, 0.35, 0.12), "rot_deg": (-86, 0, 12), "scale": (1, 1, 1)},
             "ArmL": {"rot_deg": (0, 0, 45)}, "ArmR": {"rot_deg": (0, 0, -45)}},
        22: {"Root": {"loc": (0, 0.42, 0.02), "rot_deg": (-92, 0, 14), "scale": (0.05, 0.05, 0.05)}},
    }
    ru.record_action(arm, "Death", dth_f, 22)

    ru.export_rigged_glb(arm, "gau_banh.glb")


if __name__ == "__main__":
    build_gau_banh()
