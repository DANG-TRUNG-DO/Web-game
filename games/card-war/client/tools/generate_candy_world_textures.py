"""
Color-grade the crisp AAA hand-painted terrain textures (from stylized-nature-diorama)
and generate sharp Candy World palette textures for KayKit trees & HQ Candy props.
Preserves 100% of hand-painted brush sharpness while restoring calm, rich Candy World pink/pastel tones.
"""
import colorsys
import math
import os
from PIL import Image, ImageDraw

CLIENT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TEX_DIR = os.path.join(CLIENT_DIR, "arena3d", "candy", "textures")
os.makedirs(TEX_DIR, exist_ok=True)


def color_grade_to_candy(src_path, dst_path, target_rgb, blend_lum=0.85, contrast=1.08):
    img = Image.open(src_path).convert("RGB")
    w, h = img.size
    px = img.load()
    out = Image.new("RGB", (w, h))
    opx = out.load()
    tr, tg, tb = target_rgb[0] / 255.0, target_rgb[1] / 255.0, target_rgb[2] / 255.0

    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            # Extract crisp hand-painted luminance detail
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            # Center contrast around 0.52 so darks stay grounded and highs never blow out
            lum_c = max(0.22, min(1.05, 0.52 + (lum - 0.52) * contrast))
            factor = (1.0 - blend_lum) + blend_lum * (lum_c / 0.58)
            nr = int(max(0, min(255, tr * factor * 255.0)))
            ng = int(max(0, min(255, tg * factor * 255.0)))
            nb = int(max(0, min(255, tb * factor * 255.0)))
            opx[x, y] = (nr, ng, nb)
    out.save(dst_path, quality=90)
    print(f"[CandyTex] Saved {os.path.basename(dst_path)}")


def recolor_kaykit_forest_texture(src_path, dst_path, leaf_hue_deg, leaf_sat_scale, leaf_val_scale, trunk_rgb):
    """Recolor KayKit's crisp forest_texture.jpg: turn green foliage into crisp Candy pastel, keep wood warm cocoa."""
    img = Image.open(src_path).convert("RGB")
    w, h = img.size
    px = img.load()
    out = Image.new("RGB", (w, h))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            hv, sv, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            h_deg = hv * 360.0
            if 55.0 <= h_deg <= 170.0 and sv > 0.18:
                # Foliage pixels -> shift cleanly to Candy hue (strawberry pink, mint, or lavender)
                nh = (leaf_hue_deg / 360.0) % 1.0
                ns = min(0.72, sv * leaf_sat_scale)
                nv = min(0.96, vv * leaf_val_scale)
                nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                opx[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255))
            elif 12.0 <= h_deg <= 50.0 and sv > 0.15:
                # Trunk/wood -> warm wafer/chocolate tone
                lum = vv
                opx[x, y] = (
                    int(min(255, trunk_rgb[0] * lum * 1.15)),
                    int(min(255, trunk_rgb[1] * lum * 1.15)),
                    int(min(255, trunk_rgb[2] * lum * 1.15)),
                )
            else:
                opx[x, y] = (r, g, b)
    out.save(dst_path, quality=92)
    print(f"[CandyTex] Saved {os.path.basename(dst_path)}")


def make_crisp_lollipop_swirl(dst_path, c1, c2):
    sz = 512
    img = Image.new("RGB", (sz, sz))
    px = img.load()
    cx, cy = sz * 0.5, sz * 0.5
    for y in range(sz):
        for x in range(sz):
            dx = (x - cx) / (sz * 0.5)
            dy = (y - cy) / (sz * 0.5)
            r = math.sqrt(dx * dx + dy * dy)
            ang = math.atan2(dy, dx)
            s = math.sin(ang * 2.0 + r * 14.0)
            t = max(0.0, min(1.0, (s + 0.14) / 0.28))
            px[x, y] = (
                int(c1[0] * (1 - t) + c2[0] * t),
                int(c1[1] * (1 - t) + c2[1] * t),
                int(c1[2] * (1 - t) + c2[2] * t),
            )
    img.save(dst_path)
    print(f"[CandyTex] Saved {os.path.basename(dst_path)}")


if __name__ == "__main__":
    grass_src = os.path.join(TEX_DIR, "tex_grass_crisp.jpg")
    dirt_src = os.path.join(TEX_DIR, "tex_dirt_crisp.jpg")

    # 1. Soft pastel #F2C6D2 hand-painted Candy Meadow (pale sakura blush, crisp detail, zero muddy darks!)
    color_grade_to_candy(grass_src, os.path.join(TEX_DIR, "tex_candy_meadow_pink.jpg"), (242, 198, 210), blend_lum=0.40, contrast=1.06)
    # 2. Soft creamy-blush #F7DAE2 Battle Court (slightly lighter than outer #F2C6D2 meadow, clean pastel pink!)
    color_grade_to_candy(dirt_src, os.path.join(TEX_DIR, "tex_candy_court_cream.jpg"), (247, 218, 226), blend_lum=0.35, contrast=1.05)
    # 3. Warm Gingerbread-Wafer Cliff
    color_grade_to_candy(dirt_src, os.path.join(TEX_DIR, "tex_candy_cliff_wafer.jpg"), (198, 136, 92), blend_lum=0.85, contrast=1.15)

    # 4. Recolor KayKit crisp tree palette into soft pastel #F2C6D2 Pink, Mint, and Lavender-Peach!
    kk_tex = os.path.join(CLIENT_DIR, "arena3d", "candy", "models", "kaykit_tree_1_forest_texture.jpg")
    if os.path.exists(kk_tex):
        recolor_kaykit_forest_texture(kk_tex, os.path.join(TEX_DIR, "tex_kaykit_candy_pink.jpg"), 344.0, 0.34, 1.18, (142, 86, 56))
        recolor_kaykit_forest_texture(kk_tex, os.path.join(TEX_DIR, "tex_kaykit_candy_mint.jpg"), 158.0, 0.72, 1.02, (152, 98, 64))
        recolor_kaykit_forest_texture(kk_tex, os.path.join(TEX_DIR, "tex_kaykit_candy_peach.jpg"), 26.0, 0.80, 1.04, (140, 82, 54))

    # 5. Crisp 512px Lollipop Swirl textures
    make_crisp_lollipop_swirl(os.path.join(TEX_DIR, "tex_lolli_strawberry.png"), (224, 58, 92), (252, 242, 238))
    make_crisp_lollipop_swirl(os.path.join(TEX_DIR, "tex_lolli_mint.png"), (52, 178, 198), (252, 246, 240))
    make_crisp_lollipop_swirl(os.path.join(TEX_DIR, "tex_lolli_lemon.png"), (236, 176, 48), (254, 248, 236))
    print("[CandyTex] ALL CRISP CANDY WORLD TEXTURES READY!")
