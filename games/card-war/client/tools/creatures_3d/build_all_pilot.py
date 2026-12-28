"""Run all 5 Candy Pilot rigged 3D creature builders in a single Blender 5.3 session."""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import build_phuong_hoang
import build_gau_banh
import build_rua_kem
import build_cuu
import build_wall

if __name__ == "__main__":
    build_phuong_hoang.build_phoenix()
    build_gau_banh.build_gau_banh()
    build_rua_kem.build_rua_kem()
    build_cuu.build_cuu()
    build_wall.build_wall()
    print("[Pilot3D] ALL 5 RIGGED + ANIMATED CANDY CREATURES EXPORTED!")
