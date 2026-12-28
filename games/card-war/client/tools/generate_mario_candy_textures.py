"""
Generate tactile Super Mario 3D World–style PBR Albedo + Normal Map textures (512x512)
for the Card War Candy 3D Circular Diorama Arena & Rectangular Card Wars Land Tiles.
Uses pure Python + Pillow (PIL) with deterministic procedural noise & bevels.
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "arena3d", "candy", "textures")
)
os.makedirs(OUT_DIR, exist_ok=True)


def height_to_normal(height_img, strength=2.2):
    w, h = height_img.size
    px = height_img.load()
    norm = Image.new("RGB", (w, h))
    npx = norm.load()
    for y in range(h):
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (px[xp, y] - px[xm, y]) / 255.0 * strength
            dy = (px[x, yp] - px[x, ym]) / 255.0 * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                int((nx * inv * 0.5 + 0.5) * 255),
                int((ny * inv * 0.5 + 0.5) * 255),
                int((nz * inv * 0.5 + 0.5) * 255),
            )
    return norm


def gen_felt_noise(size, seed, scale_blur=1.4, contrast=26):
    rng = random.Random(seed)
    img = Image.new("L", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = 128 + rng.randint(-contrast, contrast)
    if scale_blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(radius=scale_blur))
    return img


def make_candy_turf():
    """Velvety Nintendo felt-like pastel strawberry-cream arena floor with subtle micro-grain."""
    sz = 512
    rng = random.Random(101)
    albedo = Image.new("RGB", (sz, sz))
    height = Image.new("L", (sz, sz), 128)
    apx = albedo.load()
    hpx = height.load()

    # Soft mottled pastel strawberry-peach turf (Mario 3D World felt texture feel)
    n_coarse = gen_felt_noise(sz, 102, scale_blur=14.0, contrast=45).load()
    n_fine = gen_felt_noise(sz, 103, scale_blur=0.9, contrast=34).load()

    for y in range(sz):
        for x in range(sz):
            c = (n_coarse[x, y] - 128) / 128.0
            f = (n_fine[x, y] - 128) / 128.0
            r = int(max(0, min(255, 244 + c * 18 + f * 12)))
            g = int(max(0, min(255, 198 + c * 22 + f * 12)))
            b = int(max(0, min(255, 210 + c * 18 + f * 12)))
            apx[x, y] = (r, g, b)
            hpx[x, y] = int(max(0, min(255, 128 + f * 70 + c * 30)))

    # Scatter subtle pastel sugar flecks
    draw = ImageDraw.Draw(albedo)
    colors = [(255, 240, 170), (175, 238, 220), (255, 175, 200), (255, 252, 245)]
    for _ in range(180):
        x, y = rng.randint(4, sz - 5), rng.randint(4, sz - 5)
        rr = rng.randint(1, 3)
        draw.ellipse((x - rr, y - rr, x + rr, y + rr), fill=rng.choice(colors))

    albedo.save(os.path.join(OUT_DIR, "tex_candy_turf_albedo.png"))
    height_to_normal(height, strength=2.0).save(os.path.join(OUT_DIR, "tex_candy_turf_normal.png"))


def make_rectangular_land_tile(filename_prefix, top_rgb, border_rgb, accent_rgb, seed):
    """
    Card Wars Adventure Time style chunky rectangular 3D land tile texture!
    Beveled biscuit/wafer frame + lush velvety Mario 3D World candy turf interior + subtle emblem.
    """
    w, h = 512, 640
    albedo = Image.new("RGB", (w, h), border_rgb)
    height = Image.new("L", (w, h), 140)
    draw_a = ImageDraw.Draw(albedo)
    draw_h = ImageDraw.Draw(height)

    # Outer dark biscuit bevel
    dark_b = tuple(max(0, int(c * 0.72)) for c in border_rgb)
    light_b = tuple(min(255, int(c * 1.14)) for c in border_rgb)
    draw_a.rounded_rectangle((6, 6, w - 7, h - 7), radius=34, fill=border_rgb, outline=dark_b, width=8)
    draw_h.rounded_rectangle((6, 6, w - 7, h - 7), radius=34, fill=190, outline=70, width=10)

    # Cream frosting inner border
    draw_a.rounded_rectangle((28, 28, w - 29, h - 29), radius=26, fill=light_b, outline=dark_b, width=4)
    draw_h.rounded_rectangle((28, 28, w - 29, h - 29), radius=26, fill=215, outline=120, width=6)

    # Lush plush velvety turf interior
    draw_a.rounded_rectangle((46, 46, w - 47, h - 47), radius=20, fill=top_rgb)
    draw_h.rounded_rectangle((46, 46, w - 47, h - 47), radius=20, fill=165)

    # Subtle Mario 3D World felt grass/frosting micro-texture inside the tile
    rng = random.Random(seed)
    apx = albedo.load()
    hpx = height.load()
    n_c = gen_felt_noise(512, seed + 1, scale_blur=12.0, contrast=38).load()
    n_f = gen_felt_noise(512, seed + 2, scale_blur=0.9, contrast=28).load()
    for y in range(48, h - 48):
        ny = int(y * 511 / (h - 1))
        for x in range(48, w - 48):
            c = (n_c[x, ny] - 128) / 128.0
            f = (n_f[x, ny] - 128) / 128.0
            r0, g0, b0 = apx[x, y]
            # Soft radial center highlight (like Mario 3D World circular turf patches)
            dx = (x - w * 0.5) / (w * 0.42)
            dy = (y - h * 0.5) / (h * 0.42)
            rad = max(0.0, 1.0 - (dx * dx + dy * dy))
            apx[x, y] = (
                int(max(0, min(255, r0 + c * 18 + f * 12 + rad * 18))),
                int(max(0, min(255, g0 + c * 18 + f * 12 + rad * 18))),
                int(max(0, min(255, b0 + c * 14 + f * 10 + rad * 14))),
            )
            hpx[x, y] = int(max(0, min(255, hpx[x, y] + f * 50 + c * 18)))

    # Corner candy studs & delicate diamond center frame
    for cx, cy in [(74, 74), (w - 74, 74), (74, h - 74), (w - 74, h - 74)]:
        draw_a.ellipse((cx - 12, cy - 12, cx + 12, cy + 12), fill=accent_rgb, outline=dark_b, width=2)
        draw_h.ellipse((cx - 12, cy - 12, cx + 12, cy + 12), fill=245)

    # Subtle center ring where creature stands
    draw_a.ellipse((w * 0.24, h * 0.28, w * 0.76, h * 0.72), outline=accent_rgb, width=5)

    height = height.filter(ImageFilter.GaussianBlur(radius=1.2))
    albedo.save(os.path.join(OUT_DIR, f"{filename_prefix}_albedo.png"))
    height_to_normal(height, strength=2.6).save(os.path.join(OUT_DIR, f"{filename_prefix}_normal.png"))


def make_waffle_grid():
    """Crisp deep-recessed waffle cone / biscuit grid Albedo + Normal Map."""
    sz = 512
    albedo = Image.new("RGB", (sz, sz), (222, 166, 98))
    height = Image.new("L", (sz, sz), 210)
    draw_a = ImageDraw.Draw(albedo)
    draw_h = ImageDraw.Draw(height)

    step = 64
    for y in range(0, sz, step):
        for x in range(0, sz, step):
            # Recessed square pocket
            draw_a.rounded_rectangle((x + 8, y + 8, x + step - 8, y + step - 8), radius=10, fill=(184, 126, 62))
            draw_h.rounded_rectangle((x + 8, y + 8, x + step - 8, y + step - 8), radius=10, fill=65)
            # Warm highlight ridge
            draw_a.rounded_rectangle((x + 2, y + 2, x + step - 2, y + step - 2), radius=8, outline=(242, 194, 128), width=3)

    height = height.filter(ImageFilter.GaussianBlur(radius=2.2))
    albedo.save(os.path.join(OUT_DIR, "tex_waffle_albedo.png"))
    height_to_normal(height, strength=3.4).save(os.path.join(OUT_DIR, "tex_waffle_normal.png"))


def make_mario_wood_planks():
    """Super Mario 3D World warm stylized cream-wood planks for balcony railings & terrace."""
    sz = 512
    albedo = Image.new("RGB", (sz, sz), (235, 222, 200))
    height = Image.new("L", (sz, sz), 175)
    draw_a = ImageDraw.Draw(albedo)
    draw_h = ImageDraw.Draw(height)

    plank_h = 64
    rng = random.Random(303)
    for row in range(sz // plank_h):
        y0 = row * plank_h
        tint = rng.randint(-10, 10)
        col = (232 + tint, 218 + tint, 198 + tint)
        draw_a.rectangle((0, y0 + 2, sz, y0 + plank_h - 2), fill=col)
        draw_a.line((0, y0, sz, y0), fill=(172, 152, 130), width=4)
        draw_h.line((0, y0, sz, y0), fill=55, width=5)
        # Subtle wood grain streaks
        for _ in range(14):
            gy = rng.randint(y0 + 6, y0 + plank_h - 6)
            gx0 = rng.randint(0, sz - 80)
            gx1 = gx0 + rng.randint(40, 140)
            draw_a.line((gx0, gy, min(sz, gx1), gy), fill=(214 + tint, 198 + tint, 176 + tint), width=2)

    height = height.filter(ImageFilter.GaussianBlur(radius=1.2))
    albedo.save(os.path.join(OUT_DIR, "tex_wood_cream_albedo.png"))
    height_to_normal(height, strength=2.4).save(os.path.join(OUT_DIR, "tex_wood_cream_normal.png"))


def make_mario_tree_felt():
    """Iconic Super Mario 3D World fuzzy felt canopy texture (normal map + subtle grain)."""
    sz = 256
    h_img = gen_felt_noise(sz, 404, scale_blur=1.1, contrast=52)
    height_to_normal(h_img, strength=3.0).save(os.path.join(OUT_DIR, "tex_felt_normal.png"))


def make_candy_stripes():
    """Crisp red-white diagonal candy stripes & lollipop swirl textures."""
    sz = 512
    stripe = Image.new("RGB", (sz, sz), (255, 250, 248))
    draw = ImageDraw.Draw(stripe)
    for i in range(-sz, sz * 2, 64):
        draw.polygon([(i, 0), (i + 30, 0), (i + 30 + sz, sz), (i + sz, sz)], fill=(238, 52, 72))
    stripe.save(os.path.join(OUT_DIR, "tex_candy_stripe.png"))


if __name__ == "__main__":
    make_candy_turf()
    # Player rectangular land tile: Lush Super Mario 3D World Mint-Emerald Candy Turf + Warm Biscuit Frame
    make_rectangular_land_tile(
        "tex_tile_player",
        top_rgb=(98, 210, 138),
        border_rgb=(228, 178, 114),
        accent_rgb=(255, 245, 200),
        seed=201,
    )
    # Enemy rectangular land tile: Vibrant Strawberry-Coral Candy Turf + Warm Wafer Frame
    make_rectangular_land_tile(
        "tex_tile_enemy",
        top_rgb=(238, 120, 152),
        border_rgb=(224, 168, 112),
        accent_rgb=(255, 236, 224),
        seed=202,
    )
    make_waffle_grid()
    make_mario_wood_planks()
    make_mario_tree_felt()
    make_candy_stripes()
    print("[MarioCandyTex] ALL PBR ALBEDO + NORMAL TEXTURES GENERATED!")
