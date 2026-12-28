"""
Build rigged + animated Tường Bánh (wall.glb) faithful to wall_x.png.
Features waffle & pastel brick wall, glossy melting pink icing puddle,
2 independently rolling goofy bulging eyes, wagging pink tongue, rattling candy cane & rainbow ball!
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import rig_utils as ru


def build_wall():
    ru.reset_scene()

    m_waffle = ru.make_mat("WallWaffle", (0.88, 0.64, 0.36, 1.0), 0.68)
    m_pink_br = ru.make_mat("BrickPink", (0.98, 0.62, 0.74, 1.0), 0.55)
    m_yel_br = ru.make_mat("BrickYellow", (1.0, 0.90, 0.54, 1.0), 0.55)
    m_blu_br = ru.make_mat("BrickBlue", (0.64, 0.88, 0.96, 1.0), 0.55)
    m_crm_br = ru.make_mat("BrickCream", (1.0, 0.95, 0.86, 1.0), 0.55)
    m_icing = ru.make_mat("MeltingIcing", (0.98, 0.58, 0.72, 1.0), 0.22)
    m_choco = ru.make_mat("ChocoBar", (0.42, 0.22, 0.12, 1.0), 0.42)
    m_white = ru.make_mat("EyeWhite", (1.0, 0.98, 0.96, 1.0), 0.25)
    m_pupil = ru.make_mat("EyePupil", (0.18, 0.09, 0.08, 1.0), 0.15)
    m_mouth = ru.make_mat("MouthDark", (0.34, 0.12, 0.18, 1.0), 0.45)
    m_tongue = ru.make_mat("TonguePink", (0.96, 0.44, 0.54, 1.0), 0.30)
    m_cane_r = ru.make_mat("CaneRed", (0.94, 0.20, 0.28, 1.0), 0.32)
    m_ball = ru.make_mat("RainbowBall", (0.62, 0.90, 0.84, 1.0), 0.25)

    bones = [
        {"name": "Root", "head": (0, 0, 0.0), "tail": (0, 0, 0.2), "parent": None},
        {"name": "WallBody", "head": (0, 0, 0.05), "tail": (0, 0, 0.95), "parent": "Root"},
        {"name": "EyeL", "head": (-0.28, -0.26, 0.36), "tail": (-0.28, -0.44, 0.36), "parent": "WallBody"},
        {"name": "EyeR", "head": (0.42, -0.26, 0.72), "tail": (0.42, -0.44, 0.72), "parent": "WallBody"},
        {"name": "Tongue", "head": (0.10, -0.26, 0.44), "tail": (0.12, -0.50, 0.34), "parent": "WallBody"},
        {"name": "CandyCane", "head": (-0.64, -0.05, 0.62), "tail": (-0.84, -0.10, 0.82), "parent": "WallBody"},
        {"name": "TopBall", "head": (0.42, 0.02, 0.98), "tail": (0.42, 0.02, 1.26), "parent": "WallBody"},
    ]
    arm = ru.create_armature("Wall_Rig", bones)
    bm = {b["name"]: [] for b in bones}

    # --- MELTING PINK ICING PUDDLE BASE ---
    bm["WallBody"].append(ru.add_cylinder("IcingPuddle", (0, 0, 0.03), 0.95, 0.06, m_icing, 20, scale=(1.05, 0.62, 1.0)))

    # --- 3-ROW WAFFLE & PASTEL BRICK WALL ---
    bm["WallBody"].append(ru.add_box("WallCore", (0, 0, 0.50), (1.28, 0.46, 0.88), m_waffle))
    brick_patches = [
        ((-0.34, -0.24, 0.64), (0.36, 0.04, 0.20), m_yel_br),
        ((0.06, -0.24, 0.64), (0.34, 0.04, 0.20), m_pink_br),
        ((0.42, -0.24, 0.64), (0.32, 0.04, 0.20), m_yel_br),
        ((-0.44, -0.24, 0.42), (0.32, 0.04, 0.20), m_crm_br),
        ((0.46, -0.24, 0.42), (0.28, 0.04, 0.20), m_blu_br),
        ((0.12, -0.24, 0.20), (0.40, 0.04, 0.20), m_blu_br),
    ]
    for i, (loc, sz, mat) in enumerate(brick_patches):
        bm["WallBody"].append(ru.add_box(f"Brick_{i}", loc, sz, mat))

    # --- THICK TOP MELTING ICING + DRIPS ---
    bm["WallBody"].append(ru.add_box("TopIcing", (0, 0, 0.96), (1.36, 0.54, 0.14), m_icing))
    for i, dx in enumerate([-0.55, -0.22, 0.12, 0.48]):
        bm["WallBody"].append(ru.add_cylinder(f"Drip_{i}", (dx, -0.27, 0.82 - (i % 2) * 0.08), 0.055, 0.22 + (i % 2) * 0.12, m_icing, 8))

    # --- CHOCOLATE BAR ON LEFT FRONT ---
    bm["WallBody"].append(ru.add_box("ChocoBar", (-0.54, -0.27, 0.64), (0.16, 0.06, 0.30), m_choco, rot=(0, math.radians(-18), 0)))

    # --- OPEN CHEEKY MOUTH ---
    bm["WallBody"].append(ru.add_sphere("MouthCav", (0.10, -0.24, 0.48), (0.22, 0.06, 0.12), m_mouth, 12, 8))
    bm["Tongue"].append(ru.add_sphere("TongueMesh", (0.12, -0.34, 0.40), (0.095, 0.13, 0.06), m_tongue, 10, 8, rot=(math.radians(28), 0, 0)))

    # --- 2 INDEPENDENTLY ROLLING GOOFY BULGING EYES ---
    for ename, (ex, ez) in [("EyeL", (-0.28, 0.36)), ("EyeR", (0.42, 0.72))]:
        bm[ename].append(ru.add_sphere(f"{ename}_White", (ex, -0.28, ez), (0.135, 0.11, 0.135), m_white, 12, 10))
        bm[ename].append(ru.add_sphere(f"{ename}_Pupil", (ex, -0.38, ez), (0.055, 0.04, 0.055), m_pupil, 10, 8))

    # --- CANDY CANE STUCK IN LEFT SIDE ---
    bm["CandyCane"].append(ru.add_cylinder("CaneShaft", (-0.72, -0.05, 0.68), 0.045, 0.30, m_cane_r, 8, rot=(0, math.radians(-42), 0)))
    bm["CandyCane"].append(ru.add_torus("CaneHook", (-0.82, -0.05, 0.78), 0.09, 0.042, m_white, 12, 6, rot=(math.pi / 2, 0, 0)))

    # --- RAINBOW CANDY BALL ON TOP-RIGHT ---
    bm["TopBall"].append(ru.add_sphere("TopCandyBall", (0.42, 0.02, 1.12), (0.14, 0.14, 0.14), m_ball, 12, 10))
    bm["TopBall"].append(ru.add_torus("TopBallStripe", (0.42, 0.02, 1.12), 0.135, 0.028, m_pink_br, 14, 6, rot=(0.6, 0.5, 0)))

    ru.bind_meshes_to_bones(arm, bm)

    # === 6 BESPOKE ANIMATIONS FOR TƯỜNG BÁNH ===
    # 1. Idle (48 frames = 1.6s loop): Squishy cake wobble + goofy independent eye-rolling + wagging tongue!
    idle_f = {
        1:  {"WallBody": {"scale": (1.02, 1.02, 0.97)},
             "EyeL": {"rot_deg": (0, 0, -14)}, "EyeR": {"rot_deg": (10, 0, 14)},
             "Tongue": {"rot_deg": (0, 0, -18)}, "CandyCane": {"rot_deg": (0, -6, 0)}, "TopBall": {"rot_deg": (0, 0, 0)}},
        13: {"WallBody": {"scale": (0.97, 0.97, 1.04)},
             "EyeL": {"rot_deg": (12, 0, 16)}, "EyeR": {"rot_deg": (-12, 0, -10)},
             "Tongue": {"rot_deg": (10, 0, 20)}, "CandyCane": {"rot_deg": (0, 10, 0)}, "TopBall": {"rot_deg": (0, 0, 90)}},
        25: {"WallBody": {"scale": (1.03, 1.03, 0.96)},
             "EyeL": {"rot_deg": (-10, 0, 12)}, "EyeR": {"rot_deg": (14, 0, -16)},
             "Tongue": {"rot_deg": (-4, 0, -20)}, "CandyCane": {"rot_deg": (0, -8, 0)}, "TopBall": {"rot_deg": (0, 0, 180)}},
        37: {"WallBody": {"scale": (0.98, 0.98, 1.03)},
             "EyeL": {"rot_deg": (8, 0, -16)}, "EyeR": {"rot_deg": (-8, 0, 12)},
             "Tongue": {"rot_deg": (12, 0, 18)}, "CandyCane": {"rot_deg": (0, 8, 0)}, "TopBall": {"rot_deg": (0, 0, 270)}},
        48: {"WallBody": {"scale": (1.02, 1.02, 0.97)},
             "EyeL": {"rot_deg": (0, 0, -14)}, "EyeR": {"rot_deg": (10, 0, 14)},
             "Tongue": {"rot_deg": (0, 0, -18)}, "CandyCane": {"rot_deg": (0, -6, 0)}, "TopBall": {"rot_deg": (0, 0, 360)}},
    }
    ru.record_action(arm, "Idle", idle_f, 48)

    # 2. Attack (21 frames): Heavy lean back -> massive belly-flop body slam forward!
    atk_f = {
        1:  {"WallBody": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0)}},
        7:  {"WallBody": {"loc": (0, 0.20, 0.06), "rot_deg": (-18, 0, 0), "scale": (0.94, 0.94, 1.12)}},
        13: {"WallBody": {"loc": (0, -0.52, -0.02), "rot_deg": (28, 0, 0), "scale": (1.18, 1.18, 0.80)},
             "Tongue": {"scale": (1.2, 1.5, 1.2)}, "EyeL": {"scale": (1.25, 1.25, 1.25)}, "EyeR": {"scale": (1.25, 1.25, 1.25)}},
        21: {"WallBody": {"loc": (0, 0, 0), "rot_deg": (0, 0, 0), "scale": (1, 1, 1)}, "Tongue": {"scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Attack", atk_f, 21)

    # 3. Skill (26 frames): Fortress puff-up!
    sk_f = {
        1:  {"WallBody": {"scale": (1, 1, 1)}},
        10: {"WallBody": {"scale": (1.24, 1.24, 1.18)}, "EyeL": {"scale": (1.3, 1.3, 1.3)}, "EyeR": {"scale": (1.3, 1.3, 1.3)}},
        19: {"WallBody": {"scale": (1.16, 1.16, 1.12)}},
        26: {"WallBody": {"scale": (1, 1, 1)}, "EyeL": {"scale": (1, 1, 1)}, "EyeR": {"scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Skill", sk_f, 26)

    # 4. Hit (14 frames): Jelly cake compression + eyes pop + candy cane rattle!
    hit_f = {
        1:  {"WallBody": {"scale": (1, 1, 1)}},
        4:  {"WallBody": {"loc": (0, 0.16, 0), "scale": (1.26, 0.72, 0.78)},
             "EyeL": {"loc": (0, -0.10, 0)}, "EyeR": {"loc": (0, -0.10, 0)}, "CandyCane": {"rot_deg": (0, 28, 0)}},
        9:  {"WallBody": {"loc": (0, -0.04, 0), "scale": (0.90, 1.12, 1.12)}, "CandyCane": {"rot_deg": (0, -20, 0)}},
        14: {"WallBody": {"loc": (0, 0, 0), "scale": (1, 1, 1)}, "EyeL": {"loc": (0, 0, 0)}, "EyeR": {"loc": (0, 0, 0)}},
    }
    ru.record_action(arm, "Hit", hit_f, 14)

    # 5. Summon (20 frames): Heavy sky drop + huge jelly wobble!
    sum_f = {
        1:  {"Root": {"loc": (0, 0, 1.35), "scale": (0.85, 0.85, 1.20)}},
        9:  {"Root": {"loc": (0, 0, 0.0), "scale": (1.30, 1.30, 0.65)}},
        15: {"Root": {"loc": (0, 0, 0.0), "scale": (0.92, 0.92, 1.10)}},
        20: {"Root": {"loc": (0, 0, 0.0), "scale": (1, 1, 1)}},
    }
    ru.record_action(arm, "Summon", sum_f, 20)

    # 6. Death (22 frames): Melt flat into icing puddle
    dth_f = {
        1:  {"WallBody": {"scale": (1, 1, 1)}},
        12: {"WallBody": {"scale": (1.35, 1.35, 0.25)}},
        22: {"WallBody": {"scale": (0.05, 0.05, 0.05)}},
    }
    ru.record_action(arm, "Death", dth_f, 22)

    ru.export_rigged_glb(arm, "wall.glb")


if __name__ == "__main__":
    build_wall()
