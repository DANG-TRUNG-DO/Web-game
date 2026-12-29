"""Run with Blender -b --factory-startup -P build_goldenswablu.py [-- source_dir]."""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_swablu as bird

if __name__ == "__main__":
    # Use the same geometry, rig, weights and actions as the blue Swablu.
    bird.SKY_TOP = "fff29b"
    bird.SKY_MID = "ffdb63"
    bird.SKY_LOW = "e6a63e"
    bird.CREST_BASE = "eab043"
    bird.CREST_TIP = "ffe87e"
    bird.TAIL_COL = "fbd260"
    bird.main("goldenswablu", "GoldenSwablu")
