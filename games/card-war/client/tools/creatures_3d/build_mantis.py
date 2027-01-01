"""Bọ Ngựa Kẹo (mantis) — Showcase Static 3D Model v3 (1★ Thường, S_size).

Rebuilt to the approved CandyShowcase zero-decimation standard (raw_tris <= 18,000)
matching reference:
  assets/art/creatures/candy_creature/formatted/1star/S_size/mantis_x.png

v3 polish fixes from v2 5-view visual inspection:
1. Made the 5 three-band candy-corn flank segments (vivid orange -> golden yellow -> cream)
   bold, plump, and contiguous along both abdomen sides right beneath the wing rim, with warm
   amber shadow recesses between segments so zero green skin gaps interrupt the candy-corn row.
2. Draped the front golden diamond-waffle costal patch deeper along the upper-side of the folded
   wings and extended the elevated rear golden waffle wing-tip wedge so BOTH waffle patterns
   read crisply in 3/4, Side, and Back views (matching mantis_x.png).
3. Enriched the bulging add_goofy_eye globes to glossy apple-lime spheres with deeper emerald
   irises & crisp dark pseudopupils for charismatic tabletop readability, and tucked the head-neck
   junction smoothly with zero rear notch.
4. Raised the middle & hind hip coxae slightly so the salted pretzel femurs sweep smoothly at
   the iconic praying mantis diagonal without a low V-kink, while keeping all 4 forked mint claws
   planted solidly at Z = 0.

Blender 5.3. Millimetres, Z-up, front faces -Y (Godot +Z).
Right-hand rule around +X: rotation(x=-deg) pitches front (-Y) UP.
"""

import sys
from math import cos, pi, radians, sin, sqrt, tau
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from candy_sculpt import (
    SIDES,
    WHITE,
    V,
    X,
    Y,
    Z,
    angles,
    rotation,
    smooth,
    spline,
    tint,
)
from candy_showcase import (
    CandyShowcase,
    add_candy_corn,
    add_goofy_eye,
    basis_from_forward,
)

# ── Palette matched faithfully to mantis_x.png ───────────────────────────────
APPLE_HI = "acec5e"       # bright glossy lime-apple highlight
APPLE_MID = "74c83c"      # core vibrant apple-mint green
APPLE_DK = "468e22"       # rich leaf-green shadow & rib creases
APPLE_DEEP = "2d6416"     # deep emerald crevices / antenna base
MINT_CREAM = "e8fad2"     # pale mint-cream stripe & wing vein sheen
VEIN_LIME = "c4f478"      # bright yellow-lime wing veins

EYE_LIME = "9ee84c"       # glossy bright apple-lime compound eye globe
EYE_IRIS = "5cb824"       # deep emerald-apple glossy iris
EYE_RIM = "387a16"        # crisp forest-emerald iris rim

CARAMEL_HI = "e49f54"     # lit warm caramel mouth & joint sheen
CARAMEL_MID = "c47832"    # warm caramel shoulder/elbow/waist joints
CARAMEL_DK = "8a491a"     # shaded caramel / mandibles / tail cerci
SPECK_DK = "522810"       # tiny dark sugar/sesame dots on mouth

PRETZEL_HI = "d28234"     # lit glossy toasted pretzel thigh
PRETZEL_MID = "ae5f1e"    # core toasted pretzel stick
PRETZEL_DK = "7a3c10"     # shaded pretzel underside / segments
SALT_WHITE = "fffcf4"     # crisp coarse white pretzel salt crystals

WAFFLE_HI = "f4c478"      # lit golden waffle-cone wing patch
WAFFLE_MID = "de9c4e"     # toasted waffle diamond body
WAFFLE_DK = "a86524"      # shaded waffle rim

CORN_ORANGE = "f46c14"    # candy-corn vivid orange upper flank band
CORN_ORANGE_DK = "c84d0e" # warm amber crevice shade between candy-corn flanks
CORN_YELLOW = "ffd828"    # candy-corn bright golden-yellow middle band
CORN_WHITE = "fff7dc"     # candy-corn creamy white lower rim band
BELLY_MINT = "66be46"     # ventral abdomen mint plate
BELLY_LEMON = "dce85c"    # ventral abdomen pastel lemon-yellow plate

SPUR_GOLD = "f49b24"      # curved golden-orange terminal claw spur
SPUR_TIP = "b84e14"       # darker amber spur tip

# Isotropic 1:1 diamond waffle UV band calibration (y in [0.155, 0.485])
WAFFLE_U_HALF = 0.45
WAFFLE_V_HALF = 0.145
WAFFLE_U_FREQ = 10.0
WAFFLE_V_FREQ = WAFFLE_U_FREQ * (WAFFLE_U_HALF / WAFFLE_V_HALF)


class MantisShowcase(CandyShowcase):
    def _material(self, mesh):
        super()._material(mesh)
        nodes = mesh.materials[0].node_tree.nodes
        image = next((n.image for n in nodes if n.type == "TEX_IMAGE"), None)
        if image is not None:
            w, h = image.size
            pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
            yy, xx = np.mgrid[:h, :w]
            y_norm = yy / float(h)
            x_norm = xx / float(w)

            # 1. Crisp apple-green & pale-mint-cream candy stripes in y < 0.044 (raptorial arms)
            band_h = int(h * 0.044)
            pixels[:band_h, :, :3] = [0.91, 0.985, 0.82]
            stripe_phase = (np.arange(w) * 8.0 / w) % 1.0
            green_mask = stripe_phase < 0.50
            pixels[:band_h, green_mask, :3] = [0.43, 0.78, 0.22]
            edge_mask = (stripe_phase >= 0.45) & (stripe_phase < 0.51)
            pixels[:band_h, edge_mask, :3] = [0.31, 0.61, 0.15]

            # 2. Razor-sharp 1:1 golden waffle-cone diamond grid in y in (0.155, 0.485)
            zone = (y_norm > 0.155) & (y_norm < 0.485)
            u = (x_norm - 0.5) * WAFFLE_U_FREQ
            v = (y_norm - 0.32) * WAFFLE_V_FREQ
            d1 = np.abs(((u + v) % 1.0) - 0.5)
            d2 = np.abs(((u - v) % 1.0) - 0.5)
            edge = np.minimum(d1, d2)
            rib = np.clip((0.155 - edge) / 0.052, 0.0, 1.0)
            bevel = np.exp(-((edge - 0.155) / 0.042) ** 2)
            pocket = np.clip((edge - 0.175) / 0.145, 0.0, 1.0)
            lum = 0.74 + 0.30 * rib - 0.16 * pocket + 0.06 * bevel
            pixels[zone, 0] = np.clip(lum[zone] ** 0.54, 0.0, 1.0)
            pixels[zone, 1] = np.clip(lum[zone] ** 1.00, 0.0, 1.0)
            pixels[zone, 2] = np.clip(lum[zone] ** 1.70, 0.0, 1.0)

            # 3. Clean bright crimson-red & snow-white peppermint stripes in y > 0.82 (claws)
            pep_zone = y_norm > 0.82
            pep_phase = (x_norm * 8.0) % 1.0
            pixels[pep_zone, :3] = [1.0, 0.985, 0.965]
            red_mask = pep_zone & (pep_phase < 0.44)
            pixels[red_mask, :3] = [0.91, 0.19, 0.22]
            rim_mask = pep_zone & (pep_phase < 0.07)
            pixels[rim_mask, :3] = [0.72, 0.11, 0.15]

            image.pixels.foreach_set(pixels.ravel())
            image.pack()


# ── Shared Parametric Spine Anchors (children derive directly from parents!) ──
AB_CTRL = [
    V((0.0, -10.0, 366.0)),    # t=0.00 mesothorax / wing root
    V((0.0, 68.0, 316.0)),     # t=0.25 mid-rear thorax (hip belt)
    V((0.0, 174.0, 232.0)),    # t=0.50 plump mid-abdomen
    V((0.0, 278.0, 154.0)),    # t=0.75 tapering rear abdomen
    V((0.0, 352.0, 114.0)),    # t=1.00 rear tail tip
]
AB_RADS = [
    V((32.0, 35.0, 0.0)),
    V((48.0, 52.0, 0.0)),
    V((64.0, 65.0, 0.0)),
    V((48.0, 48.0, 0.0)),
    V((17.0, 16.0, 0.0)),
]
AB_SAMPLES = spline(AB_CTRL, 8)
AB_R_SAMPLES = spline(AB_RADS, 8)

NECK_CTRL = [
    V((0.0, -16.0, 372.0)),    # t=0.00 caramel waist joint
    V((0.0, -64.0, 446.0)),    # t=0.33 slender lower prothorax
    V((0.0, -114.0, 528.0)),   # t=0.67 swollen pronotum chest/shoulder
    V((0.0, -164.0, 610.0)),   # t=1.00 neck-head pivot (smoothly tucked!)
]
NECK_RADS = [
    V((21.0, 22.0, 0.0)),
    V((22.0, 25.0, 0.0)),
    V((33.0, 33.0, 0.0)),
    V((22.0, 22.0, 0.0)),
]
NECK_SAMPLES = spline(NECK_CTRL, 8)
NECK_R_SAMPLES = spline(NECK_RADS, 8)


def sample_curve(samples, rads, t):
    """Interpolate centerline point, unit tangent, and (rx, rz) radius at t in [0, 1]."""
    t = max(0.0, min(1.0, t))
    f = t * (len(samples) - 1)
    i0 = min(len(samples) - 2, int(f))
    frac = f - i0
    p = samples[i0].lerp(samples[i0 + 1], frac)
    r = rads[i0].lerp(rads[i0 + 1], frac)
    p_prev = samples[max(0, i0 - 1)]
    p_next = samples[min(len(samples) - 1, i0 + 2)]
    tang = (p_next - p_prev).normalized()
    return p, tang, r.x, r.y


def ab_frame(t):
    """Return (center, tangent, up_normal, rx, rz) along abdomen spine (t=0 front -> t=1 tail)."""
    p, tang, rx, rz = sample_curve(AB_SAMPLES, AB_R_SAMPLES, t)
    up = tang.cross(X).normalized()
    if up.z < 0:
        up = -up
    return p, tang, up, rx, rz


def neck_frame(t):
    """Return (center, tangent, back_up_normal, rx, rz) along neck (t=0 waist -> t=1 head)."""
    p, tang, rx, rz = sample_curve(NECK_SAMPLES, NECK_R_SAMPLES, t)
    dorsal = tang.cross(X).normalized()
    if dorsal.y < 0:
        dorsal = -dorsal
    return p, tang, dorsal, rx, rz


# ── Custom Low-Tri Helpers ───────────────────────────────────────────────────
def loft_open_uv(g, rows, cap_start=True, cap_end=True):
    """Loft grid whose rows have a duplicated UV seam column at index -1."""
    ncols = len(rows[0])
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(ncols - 1):
            g.faces.append((r0[i], r0[i + 1], r1[i + 1], r1[i]))
    if cap_start:
        g.faces.append(tuple(rows[0][:-1][::-1]))
    if cap_end:
        g.faces.append(tuple(rows[-1][:-1]))


def add_helical_striped_tube(
    g,
    path,
    radii,
    stripe_period=28.0,
    v_band=0.021,
    cycles_per_u=8.0,
    twist_turns=1.0,
    col=WHITE,
    n=10,
    steps=2,
):
    """Continuous barber-pole diagonal striped tube with zero UV seam jump."""
    pts = [V(p) for p in path]
    rads = radii if isinstance(radii, list) else [radii] * len(pts)
    rads = [V(r if isinstance(r, tuple) else (r, r)) for r in rads]
    if steps > 1:
        pts = spline(pts, steps)
        rads = spline(rads, steps)

    rows = []
    axis = None
    length = 0.0
    for i, p in enumerate(pts):
        if i:
            length += (p - pts[i - 1]).length
        prev = pts[max(0, i - 1)]
        nxt = pts[min(len(pts) - 1, i + 1)]
        tang = (nxt - prev).normalized()
        if axis is None:
            axis = (X if abs(tang.x) < 0.9 else Y).cross(tang).normalized()
        else:
            axis = (axis - tang * axis.dot(tang)).normalized()
        other = tang.cross(axis)
        w, h = rads[i]
        row = []
        for k in range(n + 1):
            frac = k / float(n)
            a = tau * frac
            pos = p + (max(0.5, w) * cos(a)) * axis + (max(0.5, h) * sin(a)) * other
            u = (length / max(1.0, stripe_period) + twist_turns * frac) / cycles_per_u
            c = col(i / max(1, len(pts) - 1), a) if callable(col) else col
            row.append(g.point(pos, c, "Root", (u, v_band)))
        rows.append(row)
    loft_open_uv(g, rows, cap_start=True, cap_end=True)


def add_curved_claw_spur(g, base, mid, tip, r_base=7.0, n=6):
    """Curved golden-amber terminal tibial spur."""
    g.tube(
        [V(base), V(mid), V(tip)],
        [r_base, r_base * 0.56, 1.4],
        lambda t, a: tint(SPUR_GOLD, SPUR_TIP, t * 0.65),
        "Root",
        n=n,
        steps=2,
    )


# ── 1. Elongated Prothorax / Neck, Pronotum Shield & Sleek Ribbed Throat ─────
def build_neck_and_thorax_collar(g):
    """Slender forward-leaning apple-mint prothorax with leaf pronotum shield & sleek diagonal ribs."""
    waist_p, _, _, _, _ = neck_frame(0.0)
    g.egg(waist_p + V((0.0, 5.0, -4.0)), (23.0, 24.0, 21.0), CARAMEL_MID, "Root", 10, 7)

    # Sculpted prothorax loft with integrated diagonal throat ribbing
    n_seg = 16
    n_ang = 14
    rows = []
    for i in range(n_seg + 1):
        t = i / float(n_seg)
        p, tang, dorsal, rx, rz = neck_frame(t)
        shield_flare = 1.0 + 0.24 * sin(max(0.0, min(1.0, (t - 0.44) / 0.52)) * pi)
        row = []
        for a in angles(n_ang):
            ca, sa = cos(a), sin(a)
            rib_phase = t * 7.0 * tau - abs(ca) * 1.15
            rib_mask = smooth((-sa - 0.12) / 0.55) * smooth(t / 0.14) * smooth((0.90 - t) / 0.15)
            rib_bump = 4.2 * (0.5 + 0.5 * sin(rib_phase)) * rib_mask

            rx_local = rx * shield_flare * (1.0 + 0.08 * max(0.0, sa))
            rz_local = rz * (1.14 if sa > 0.0 else 0.94) + rib_bump
            pos = p + X * (rx_local * ca) + dorsal * (rz_local * sa)
            if sa > 0.15:
                col = tint(APPLE_MID, APPLE_HI, smooth(sa * 0.9))
            else:
                groove_k = (0.5 - 0.5 * sin(rib_phase)) * rib_mask
                col = tint(APPLE_MID, APPLE_DK, smooth(-sa * 0.65) * 0.65 + groove_k * 0.55)
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Sleek glossy dorsal pronotum carapace ridge + oval leaf shoulder shield
    crest_pts = []
    crest_r = []
    for i in range(10):
        t = 0.06 + 0.88 * (i / 9.0)
        p, _, dorsal, rx, rz = neck_frame(t)
        crest_pts.append(p + dorsal * (rz * 0.92))
        flare = 1.0 + 0.72 * sin(max(0.0, min(1.0, (t - 0.44) / 0.48)) * pi)
        crest_r.append((12.0 * flare, 7.5 * (0.9 + 0.28 * flare)))
    g.tube(
        crest_pts,
        crest_r,
        lambda t, a: tint(APPLE_HI, MINT_CREAM, max(0.0, sin(a) * 0.48)),
        "Root",
        n=9,
        steps=1,
    )

    # 6 crisp sleek overlapping crescent throat armor ridges
    for k in range(6):
        t = 0.14 + 0.62 * (k / 5.0)
        p, tang, dorsal, rx, rz = neck_frame(t)
        ventral = -dorsal
        rib_c = p + ventral * (rz * 0.84)
        rib_w = rx * (0.96 + 0.12 * sin(t * pi))
        rib_pts = [
            rib_c + X * (-rib_w * 0.92) + dorsal * 12.0 - tang * 11.0,
            rib_c + X * (-rib_w * 0.48) + ventral * 3.5 - tang * 3.0,
            rib_c + ventral * 5.8 + tang * 4.0,
            rib_c + X * (rib_w * 0.48) + ventral * 3.5 - tang * 3.0,
            rib_c + X * (rib_w * 0.92) + dorsal * 12.0 - tang * 11.0,
        ]
        g.tube(
            rib_pts,
            [3.8, 6.8, 7.8, 6.8, 3.8],
            lambda u, a: tint(APPLE_DK, APPLE_MID, smooth(sin(a) * 0.5 + 0.5)),
            "Root",
            n=6,
            steps=1,
        )


# ── 2. Triangular Apple-Mint Head, Bulging Eyes, Caramel Mouth & Antennae ────
def build_head(g):
    """Sleek equilateral-triangle mantis head with glossy lime-emerald eyes & sweeping antennae."""
    neck_top, _, _, _, _ = neck_frame(1.0)
    head_c = neck_top + V((0.0, -12.0, 20.0))
    # Slight downward predatory tilt (+15 deg pitches front -Y gently down)
    h_rot = rotation(x=15.0)

    # Wider, sleeker equilateral inverted-triangle mantis head matching mantis_x.png
    head_slices = [
        (42.0, 38.0, 18.0, 20.0),
        (30.0, 62.0, 29.0, 31.0),
        (12.0, 56.0, 32.0, 32.0),
        (-6.0, 44.0, 31.0, 28.0),
        (-24.0, 30.0, 27.0, 22.0),
        (-40.0, 19.0, 21.0, 16.0),
        (-50.0, 10.0, 13.0, 10.0),
    ]
    rows = []
    n_ang = 18
    for idx, (lz, hw, fy, by) in enumerate(head_slices):
        t_v = idx / float(len(head_slices) - 1)
        row = []
        for a in angles(n_ang):
            ca, sa = cos(a), sin(a)
            ly = (-fy * (-sa)) if sa < 0 else (by * sa)
            lx = hw * ca * (1.0 - 0.08 * max(0.0, -sa))
            q = V((lx, ly, lz))
            p = head_c + h_rot @ q
            if sa < -0.55 and abs(lx) < 22.0 and -16.0 < lz < 32.0:
                col = tint(APPLE_HI, MINT_CREAM, 0.36 * (1.0 - t_v * 0.5))
            elif sa < -0.20:
                col = tint(APPLE_HI, APPLE_MID, t_v * 0.65)
            else:
                col = tint(APPLE_MID, APPLE_DK, 0.28 + 0.52 * t_v)
            row.append(g.point(p, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # Flush subtle beveled forehead plate (frons) & crisp emerald cheek seam grooves
    frons_c = head_c + h_rot @ V((0.0, -29.5, 11.0))
    g.egg(
        frons_c,
        (21.0, 5.2, 22.0),
        lambda q: tint(APPLE_HI, MINT_CREAM, smooth(q.z * 0.6 + 0.4) * 0.52),
        "Root",
        10,
        6,
        rot=h_rot,
        shape=0.75,
    )
    for s, _ in SIDES:
        seam_pts = [
            head_c + h_rot @ V((s * 28.0, -28.0, 24.0)),
            head_c + h_rot @ V((s * 22.0, -32.0, -6.0)),
            head_c + h_rot @ V((s * 14.0, -26.0, -34.0)),
        ]
        g.tube(seam_pts, [2.1, 2.0, 1.8], APPLE_DK, "Root", n=5)

    # Cute warm toasted-caramel rounded mouth (labrum) + sugar specks + mandibles
    mouth_c = head_c + h_rot @ V((0.0, -16.5, -49.0))
    g.egg(
        mouth_c,
        (21.5, 17.0, 14.0),
        lambda q: tint(CARAMEL_DK, CARAMEL_HI, smooth(q.z * 0.6 + 0.55)),
        "Root",
        11,
        7,
        rot=h_rot,
    )
    speck_offs = [
        (-9.5, -15.0, 3.0),
        (0.0, -16.5, 4.5),
        (9.5, -15.0, 3.0),
        (-5.5, -15.5, -4.5),
        (5.5, -15.5, -4.5),
    ]
    for sx, sy, sz in speck_offs:
        g.drop(mouth_c + h_rot @ V((sx, sy, sz)), 2.2, SPECK_DK, "Root")

    for s, _ in SIDES:
        mand = [
            mouth_c + h_rot @ V((s * 14.5, -5.5, -7.5)),
            mouth_c + h_rot @ V((s * 18.0, -9.5, -19.5)),
            mouth_c + h_rot @ V((s * 9.5, -11.5, -26.5)),
        ]
        g.tube(mand, [4.6, 3.5, 1.8], CARAMEL_DK, "Root", n=6, steps=2)

    # TWO HUGE glossy bulging lime-emerald compound eyes via add_goofy_eye!
    for s, _ in SIDES:
        eye_c = head_c + h_rot @ V((s * 54.0, -6.0, 28.0))
        g.egg(
            head_c + h_rot @ V((s * 43.0, -5.0, 24.0)),
            (28.0, 25.0, 27.0),
            APPLE_MID,
            "Root",
            10,
            7,
            rot=h_rot,
        )
        look = (h_rot @ V((s * 0.34, -0.93, 0.13))).normalized()
        add_goofy_eye(
            g,
            eye_c,
            r=36.0,
            iris_col=EYE_IRIS,
            iris_rim=EYE_RIM,
            look_dir=look,
            side_sign=s,
            iris_scale=0.46,
            dark_pupil=0.17,
            sclera_col=EYE_LIME,
            sclera_n=20,
            sclera_m=12,
        )

    # Twin slender curving emerald-to-lime antennae sprouting from top forehead sockets
    for s, _ in SIDES:
        sock = head_c + h_rot @ V((s * 14.0, -13.0, 39.0))
        g.egg(sock, (7.0, 6.5, 8.0), APPLE_DK, "Root", 7, 5)
        ant_pts = [
            sock + V((0.0, 0.0, 4.0)),
            sock + V((s * 19.0, -14.0, 54.0)),
            sock + V((s * 58.0, -24.0, 98.0)),
            sock + V((s * 102.0, -24.0, 126.0)),
        ]
        g.tube(
            ant_pts,
            [5.0, 3.8, 2.7, 1.5],
            lambda t, a: tint(APPLE_DEEP, APPLE_HI, t * 0.72),
            "Root",
            n=6,
            steps=2,
        )


# ── 3. Raptorial Forelegs (Striped Apple-Mint Arms + Peppermint Claws!) ──────
def build_raptorial_arms(g):
    """Elevated mantis praying forelegs anchored cleanly to upper prothorax shoulders."""
    sh_c, _, _, sh_rx, _ = neck_frame(0.68)

    for s, _ in SIDES:
        p_sh = sh_c + V((s * (sh_rx * 0.90), -10.0, -4.0))
        p_elb = V((s * 68.0, -154.0, 388.0))
        p_wri = V((s * 78.0, -308.0, 542.0))

        g.egg(p_sh, (17.5, 17.5, 18.0), CARAMEL_MID, "Root", 9, 6)

        coxa_mid = p_sh.lerp(p_elb, 0.50) + V((s * 4.0, -6.0, 0.0))
        add_helical_striped_tube(
            g,
            [p_sh, coxa_mid, p_elb],
            [(16.0, 17.5), (17.5, 19.0), (18.5, 19.5)],
            stripe_period=32.0,
            v_band=0.021,
            cycles_per_u=8.0,
            twist_turns=1.0,
            col=WHITE,
            n=10,
            steps=2,
        )
        for k in range(4):
            u = 0.25 + 0.54 * (k / 3.0)
            st_p = p_sh.lerp(p_elb, u) + V((0.0, -17.0, 0.0))
            g.cone(st_p, st_p + V((0.0, -7.5, -2.0)), 3.8, 1.0, CARAMEL_MID, "Root", n=5)

        g.egg(p_elb, (21.5, 22.0, 21.5), CARAMEL_MID, "Root", 10, 7)

        fem_mid = p_elb.lerp(p_wri, 0.48) + V((s * 4.0, -8.0, -6.0))
        add_helical_striped_tube(
            g,
            [p_elb, fem_mid, p_wri],
            [(19.5, 22.5), (22.0, 27.0), (15.0, 18.0)],
            stripe_period=34.0,
            v_band=0.021,
            cycles_per_u=8.0,
            twist_turns=1.0,
            col=WHITE,
            n=10,
            steps=2,
        )

        # Crisp knife-edge comb of 6 three-band candy-corn spikes along femur underside
        fem_tang = (p_wri - p_elb).normalized()
        fem_down = X.cross(fem_tang).normalized()
        if fem_down.z > 0:
            fem_down = -fem_down
        for k in range(6):
            u = 0.22 + 0.66 * (k / 5.0)
            spine_p = p_elb.lerp(p_wri, u) + V((s * 4.0 * sin(u * pi), -8.0 * sin(u * pi), -6.0 * sin(u * pi)))
            r_local = 19.5 + 6.5 * sin(u * pi) - 4.0 * u
            sp_base = spine_p + fem_down * (r_local * 0.88)
            sp_len = 19.0 + 4.5 * sin(u * pi)
            sp_tip = sp_base + (fem_down * 0.92 + fem_tang * 0.22).normalized() * sp_len
            add_candy_corn(g, sp_base, sp_tip, r_base=5.5, n=6)

        g.egg(p_wri, (16.5, 16.5, 16.5), CARAMEL_HI, "Root", 9, 6)

        # Curved red-and-white peppermint sickle claw
        claw_pts = [
            p_wri,
            p_wri + V((s * 5.0, -38.0, -48.0)),
            p_wri + V((s * 3.0, -64.0, -116.0)),
            p_wri + V((s * -4.0, -62.0, -170.0)),
            p_wri + V((s * -12.0, -46.0, -214.0)),
        ]
        claw_r = [14.5, 13.0, 10.5, 6.8, 2.2]
        add_helical_striped_tube(
            g,
            claw_pts,
            claw_r,
            stripe_period=26.0,
            v_band=0.91,
            cycles_per_u=8.0,
            twist_turns=1.0,
            col=WHITE,
            n=9,
            steps=2,
        )

        for k in range(4):
            u = 0.20 + 0.58 * (k / 3.0)
            p_in = claw_pts[0].lerp(claw_pts[2], u) + V((0.0, 9.5, -2.0))
            tip_in = p_in + V((0.0, 18.0, -9.0))
            add_candy_corn(g, p_in, tip_in, r_base=4.2, n=5)

        spur_base = claw_pts[2] + V((0.0, 7.5, -4.0))
        add_curved_claw_spur(
            g,
            spur_base,
            spur_base + V((s * -3.0, 24.0, -14.0)),
            spur_base + V((s * -7.0, 42.0, -26.0)),
            r_base=6.8,
            n=6,
        )


# ── 4. Deepened Segmented Abdomen, Contiguous Candy-Corn Flanks & Belly ──────
def build_abdomen(g):
    """Plump boat-curved abdomen with BOLD contiguous 3-band candy-corn flanks & mint/lemon belly."""
    n_seg = 14
    n_ang = 16
    rows = []
    for i in range(n_seg + 1):
        t = i / float(n_seg)
        p, tang, up, rx, rz = ab_frame(t)
        seg_rib = 1.0 + 0.042 * sin(t * pi * 12.0) * smooth((t - 0.25) / 0.35) * (1.0 - 0.5 * t)
        row = []
        for a in angles(n_ang):
            ca, sa = cos(a), sin(a)
            rz_loc = rz * (0.85 if sa > 0 else 1.14) * seg_rib
            rx_loc = rx * seg_rib
            pos = p + X * (rx_loc * ca) + up * (rz_loc * sa)
            # Warm amber shadow band along the candy-corn flank seat so crevices read rich & seamless!
            in_corn_zone = smooth((t - 0.22) / 0.08) * smooth((0.90 - t) / 0.08) * smooth((abs(ca) - 0.65) / 0.25)
            if in_corn_zone > 0.35 and -0.45 < sa < 0.30:
                col = tint(CORN_ORANGE_DK, CORN_ORANGE, smooth(sa + 0.45) * 0.55)
            elif sa > 0.15:
                col = tint(APPLE_MID, APPLE_DK, 0.35)
            else:
                belly_wave = 0.5 + 0.5 * sin(t * pi * 10.0)
                col = tint(BELLY_MINT, BELLY_LEMON, belly_wave * 0.72)
            row.append(g.point(pos, col, "Root"))
        rows.append(row)
    g.loft(rows)

    # 5 BOLD, CONTIGUOUS, PLUMP 3-BAND CANDY-CORN FLANK CUSHIONS per side!
    # Seated proudly AT the flank surface (rx * 0.96) & kissing neighbor-to-neighbor like mantis_x.png!
    flank_ts = [0.28, 0.415, 0.55, 0.685, 0.815]
    for s, _ in SIDES:
        for idx, t in enumerate(flank_ts):
            p, tang, up, rx, rz = ab_frame(t)
            # Long enough along spine that adjacent candy-corn tiles nest snugly with crisp crease seams!
            tile_l = 52.0 - idx * 3.8
            tile_h = 46.0 - idx * 4.2
            tile_d = 21.0 - idx * 1.6
            anchor = p + X * (s * rx * 0.95) - up * (rz * 0.14)
            out_v = X * s

            # Crisp 3-band stepped candy-corn colors: CREAM lower -> BRIGHT YELLOW mid -> VIVID ORANGE top!
            band_specs = [
                (-1.00, 0.45, 0.84, CORN_WHITE),
                (-0.52, 0.95, 0.98, CORN_WHITE),
                (-0.38, 1.00, 1.00, CORN_YELLOW),
                (0.20,  1.00, 1.00, CORN_YELLOW),
                (0.34,  0.98, 0.98, CORN_ORANGE),
                (0.86,  0.84, 0.90, CORN_ORANGE),
                (1.00,  0.40, 0.76, CORN_ORANGE),
            ]
            t_rows = []
            for v_f, d_s, l_s, col in band_specs:
                row = []
                for a in angles(8):
                    ca, sa = cos(a), sin(a)
                    # Plump rounded outward pillow face; inner side embeds cleanly inside abdomen!
                    d_off = tile_d * d_s * (0.95 * ca if ca > 0 else 0.70 * ca)
                    l_off = tile_l * 0.5 * l_s * sa
                    h_off = tile_h * 0.5 * v_f
                    pos = anchor + out_v * d_off + tang * l_off + up * h_off
                    row.append(g.point(pos, col, "Root"))
                t_rows.append(row)
            g.loft(t_rows)

    # 5 plump rounded alternating mint & pastel-lemon ventral belly sternites below candy-corn row!
    belly_ts = [0.32, 0.45, 0.58, 0.71, 0.84]
    for idx, t in enumerate(belly_ts):
        p, tang, up, rx, rz = ab_frame(t)
        stern_c = p - up * (rz * 0.84)
        rot_m, _, _, _ = basis_from_forward(tang)
        col_main = BELLY_LEMON if idx % 2 == 0 else BELLY_MINT
        col_dk = APPLE_MID if idx % 2 == 0 else APPLE_DK
        g.egg(
            stern_c,
            (rx * 0.88, rz * 0.50, 27.0 - idx * 2.4),
            lambda q, cm=col_main, cd=col_dk: tint(cd, cm, smooth(q.y * 0.5 + 0.55)),
            "Root",
            10,
            6,
            rot=rot_m,
        )

    # Twin pointed warm caramel tail cerci + central tip at rear of abdomen
    tail_p, tail_t, tail_u, tail_rx, _ = ab_frame(0.98)
    g.cone(tail_p, tail_p + tail_t * 30.0 - tail_u * 4.0, 11.5, 2.5, CARAMEL_DK, "Root", n=6)
    for s, _ in SIDES:
        c_base = tail_p + X * (s * tail_rx * 0.58) + tail_u * 2.0
        c_tip = c_base + tail_t * 38.0 + X * (s * 14.0) - tail_u * 6.0
        g.cone(c_base, c_tip, 7.8, 1.5, CARAMEL_MID, "Root", n=6)


# ── 5. Dual-Layer Apple-Mint & Golden Waffle-Cone Folded Wings ───────────────
def build_wings(g):
    """Peaked folded leaf wings exposing bold candy-corn flanks & showcasing BOTH golden waffle patches!"""
    nu = 12
    nv = 6

    def wing_surface(s, u, v, normal_off=0.0):
        """Sleek peaked folded tegmina covering dorsal upper 42% of abdomen so flanks shine clearly."""
        t_ab = min(1.0, u * 0.96)
        p, tang, up, rx, rz = ab_frame(t_ab)
        if u > 1.0:
            p = p + tang * ((u - 1.0) * 320.0)
        blade_env = sin(min(1.0, u) * pi) ** 0.54 * (1.0 - 0.12 * u)
        # Steep peaked rooftop canopy so upper-side golden waffle triangles face outward cleanly in Side view!
        arch_ang = v * (pi * 0.37)
        spine_lift = rz * (1.06 + 0.38 * sin(min(1.0, u) * pi))
        w_lat = (rx * 1.04 + 11.0 * blade_env) * sin(arch_ang * 1.25) * (0.35 + 0.65 * blade_env)
        # Keep lower wing rim cleanly ABOVE the candy-corn flank belt!
        w_up = spine_lift * cos(arch_ang * 0.96) + 18.0 * (1.0 - 0.85 * v) * blade_env
        nrm = (X * (s * sin(arch_ang * 1.38)) + up * cos(arch_ang * 1.38)).normalized()
        return p + X * (s * (3.5 + w_lat)) + up * w_up + nrm * normal_off

    for s, _ in SIDES:
        # --- A. Main Sculpted Apple-Mint Leaf Wing Blade ---
        rows = []
        for iu in range(nu + 1):
            u = 0.02 + 1.00 * (iu / float(nu))
            thick = 4.5 * (0.45 + 0.55 * sin(min(1.0, u) * pi))
            row = []
            for iv in range(nv):
                v = iv / float(nv - 1)
                vein_puff = 2.6 * max(0.0, 1.0 - abs(v - 0.62) * 4.0)
                pos = wing_surface(s, u, v, normal_off=thick + vein_puff)
                if v > 0.82:
                    col = tint(APPLE_HI, VEIN_LIME, 0.55)
                elif abs(v - 0.62) < 0.14:
                    col = tint(APPLE_HI, MINT_CREAM, 0.45 * (1.0 - 0.35 * u))
                else:
                    col = tint(APPLE_MID, APPLE_HI, 0.30 + 0.45 * (1.0 - v) * (1.0 - 0.3 * u))
                row.append(g.point(pos, col, "Root"))
            for iv in range(nv - 1, -1, -1):
                v = iv / float(nv - 1)
                pos = wing_surface(s, u, v, normal_off=-thick * 0.65)
                row.append(g.point(pos, APPLE_DK, "Root"))
            rows.append(row)
        g.loft(rows)

        # Crisp raised pale-lime costal vein border along lower-outer wing edge (v=1.0)
        rim_pts = [wing_surface(s, 0.04 + 0.96 * (i / 8.0), 0.98, normal_off=3.0) for i in range(9)]
        g.tube(rim_pts, [6.2, 7.0, 7.0, 6.6, 6.0, 5.2, 4.4, 3.4, 2.2], VEIN_LIME, "Root", n=6)

        # --- B. Bold Front-Upper Golden Diamond Waffle-Cone Patch (prominent in Side & 3/4!) ---
        pw_nu = 8
        pw_nv = 5
        w_rows = []
        for iu in range(pw_nu + 1):
            fu = iu / float(pw_nu)
            u = 0.04 + 0.58 * fu
            # Sweeps generously down the visible outer side face (v up to 0.82 near front), tapering smoothly!
            v_max = 0.82 * (1.0 - 0.82 * (fu ** 1.25)) * (0.52 + 0.48 * sin(min(1.0, fu * 1.5) * pi * 0.5))
            v_min = 0.02
            row = []
            for iv in range(pw_nv):
                fv = iv / float(pw_nv - 1)
                v = v_min + (v_max - v_min) * fv
                puff = 3.8 * sin(fv * pi) * sin(fu * pi) + 5.8
                pos = wing_surface(s, u, v, normal_off=puff)
                u_uv = 0.5 + WAFFLE_U_HALF * ((fu * 2.0 - 1.0) * 0.92)
                v_uv = 0.32 + WAFFLE_V_HALF * ((fv * 2.0 - 1.0) * 0.84)
                col = tint(WAFFLE_MID, WAFFLE_HI, 0.42 + 0.48 * (1.0 - fv))
                row.append(g.point(pos, col, "Root", (u_uv, v_uv)))
            for iv in range(pw_nv - 1, -1, -1):
                fv = iv / float(pw_nv - 1)
                v = v_min + (v_max - v_min) * fv
                pos = wing_surface(s, u, v, normal_off=1.5)
                row.append(g.point(pos, WAFFLE_DK, "Root"))
            w_rows.append(row)
        g.loft(w_rows)

        # --- C. Elevated Rear-Upper Golden Diamond Waffle-Cone Wing Tip (bold in Side & 3/4!) ---
        rt_nu = 7
        rt_nv = 4
        r_rows = []
        for iu in range(rt_nu + 1):
            fu = iu / float(rt_nu)
            u = 0.58 + 0.56 * fu  # sleek golden wafer tail-tip extending cleanly past blade!
            v_max = 0.68 * sin(min(1.0, (1.0 - fu * 0.80)) * pi * 0.5) * (1.0 - 0.84 * (fu ** 1.35))
            v_min = 0.01
            tip_lift = 13.0 * sin(fu * pi) + 8.0 * fu
            row = []
            for iv in range(rt_nv):
                fv = iv / float(rt_nv - 1)
                v = v_min + (v_max - v_min) * fv
                pos = wing_surface(s, u, v, normal_off=7.2 + tip_lift * (1.0 - 0.40 * fv))
                u_uv = 0.5 + WAFFLE_U_HALF * ((fu * 2.0 - 1.0) * 0.85)
                v_uv = 0.32 + WAFFLE_V_HALF * ((fv * 2.0 - 1.0) * 0.72)
                col = tint(WAFFLE_MID, WAFFLE_HI, 0.48 + 0.44 * fu)
                row.append(g.point(pos, col, "Root", (u_uv, v_uv)))
            for iv in range(rt_nv - 1, -1, -1):
                fv = iv / float(rt_nv - 1)
                v = v_min + (v_max - v_min) * fv
                pos = wing_surface(s, u, v, normal_off=2.4 + tip_lift * 0.55)
                row.append(g.point(pos, WAFFLE_DK, "Root"))
            r_rows.append(row)
        g.loft(r_rows)


# ── 6. Four Grounded Walking Legs (Graceful Splayed Stance + Salted Pretzel!) ─
def add_walking_leg(g, s, hip_p, coxa_end, knee_p, ankle_p, foot_mid, foot_end, femur_r=11.0, salt_n=6):
    """Build one complete mantis walking leg grounded cleanly at Z=0."""
    hip_p = V(hip_p)
    coxa_end = V(coxa_end)
    knee_p = V(knee_p)
    ankle_p = V(ankle_p)
    foot_mid = V(foot_mid)
    foot_end = V(foot_end)

    # 1. Plump glossy apple-mint hip coxa hanging cleanly from thorax underside
    g.egg(hip_p, (14.0, 15.0, 14.0), APPLE_DK, "Root", 8, 5)
    g.tube(
        [hip_p, hip_p.lerp(coxa_end, 0.5), coxa_end],
        [13.5, 14.5, 11.5],
        lambda t, a: tint(APPLE_MID, APPLE_HI, max(0.0, sin(a) * 0.55)),
        "Root",
        n=8,
    )
    g.egg(coxa_end, 11.5, CARAMEL_MID, "Root", 7, 5)

    # 2. Crispy toasted salted-pretzel femur (upper thigh)
    fem_mid = coxa_end.lerp(knee_p, 0.5) + V((0.0, 0.0, 5.0))
    g.tube(
        [coxa_end, fem_mid, knee_p],
        [femur_r * 1.06, femur_r, femur_r * 0.90],
        lambda t, a: tint(PRETZEL_DK, PRETZEL_HI, smooth(sin(a) * 0.5 + 0.5)),
        "Root",
        n=8,
        steps=2,
    )
    ftang = (knee_p - coxa_end).normalized()
    fup = Z - ftang * Z.dot(ftang)
    if fup.length < 0.01:
        fup = Y
    fup.normalize()
    fside = ftang.cross(fup).normalized()
    for k in range(salt_n):
        u = 0.16 + 0.68 * (k / max(1, salt_n - 1))
        ang = k * 2.0 + (0.5 if s > 0 else 2.1)
        sp = coxa_end.lerp(knee_p, u) + V((0.0, 0.0, 5.0 * sin(u * pi)))
        nrm = (fup * cos(ang) + fside * sin(ang)).normalized()
        g.egg(sp + nrm * (femur_r * 0.88), (2.7, 2.3, 2.1), SALT_WHITE, "Root", 5, 4)

    # 3. Rounded glossy caramel knee joint
    g.egg(knee_p, femur_r * 1.08, CARAMEL_MID, "Root", 8, 5)

    # 4. Slender glossy apple-mint tibia (long lower shin)
    g.tube(
        [knee_p, knee_p.lerp(ankle_p, 0.5), ankle_p],
        [femur_r * 0.86, femur_r * 0.72, femur_r * 0.58],
        lambda t, a: tint(APPLE_DK, APPLE_HI, smooth(sin(a) * 0.5 + 0.55)),
        "Root",
        n=8,
    )

    # 5. Segmented beaded toasted-pretzel tarsus (ankle -> ground)
    t_pts = [ankle_p, ankle_p.lerp(foot_mid, 0.5), foot_mid, foot_end]
    g.tube(
        t_pts,
        [femur_r * 0.58, femur_r * 0.50, femur_r * 0.44, femur_r * 0.36],
        PRETZEL_MID,
        "Root",
        n=7,
    )
    for b_p in (ankle_p.lerp(foot_mid, 0.45), foot_mid):
        g.egg(b_p, femur_r * 0.50, PRETZEL_HI, "Root", 6, 4)

    # 6. Forked cute apple-mint foot claws planted solidly at Z = 0!
    step_dir = foot_end - foot_mid
    step_dir.z = 0.0
    if step_dir.length < 0.1:
        step_dir = V((s, -1.0, 0.0))
    step_dir.normalize()
    side_v = V((-step_dir.y, step_dir.x, 0.0))
    for ts in (-1, 1):
        toe_base = V((foot_end.x, foot_end.y, max(3.5, foot_end.z)))
        toe_tip = V((
            foot_end.x + step_dir.x * 16.0 + side_v.x * (ts * 9.0),
            foot_end.y + step_dir.y * 16.0 + side_v.y * (ts * 9.0),
            1.6,
        ))
        g.cone(toe_base, toe_tip, 4.2, 1.5, APPLE_MID, "Root", n=5)


def build_walking_legs(g):
    """Build 4 gracefully splayed walking legs anchored directly to thorax & grounded at Z=0."""
    mid_p, _, mid_u, mid_rx, mid_rz = ab_frame(0.10)
    hind_p, _, hind_u, hind_rx, hind_rz = ab_frame(0.26)

    for s, _ in SIDES:
        # Middle leg: cleaner higher hip transition & natural outward-forward splay
        m_hip = mid_p + X * (s * mid_rx * 0.72) - mid_u * (mid_rz * 0.72)
        m_coxa = m_hip + V((s * 12.0, 4.0, -44.0))
        m_knee = V((s * 118.0, -68.0, 276.0))
        m_ankle = V((s * 150.0, -108.0, 74.0))
        m_fmid = V((s * 162.0, -132.0, 20.0))
        m_fend = V((s * 168.0, -150.0, 4.5))
        add_walking_leg(g, s, m_hip, m_coxa, m_knee, m_ankle, m_fmid, m_fend, femur_r=10.5, salt_n=6)

        # Hind leg: smoother high diagonal pretzel femur sweeping across candy-corn flank!
        h_hip = hind_p + X * (s * hind_rx * 0.76) - hind_u * (hind_rz * 0.64)
        h_coxa = h_hip + V((s * 14.0, 12.0, -40.0))
        h_knee = V((s * 130.0, 214.0, 308.0))
        h_ankle = V((s * 172.0, 282.0, 76.0))
        h_fmid = V((s * 184.0, 308.0, 20.0))
        h_fend = V((s * 190.0, 324.0, 4.5))
        add_walking_leg(g, s, h_hip, h_coxa, h_knee, h_ankle, h_fmid, h_fend, femur_r=11.5, salt_n=7)


def main():
    g = MantisShowcase("mantis", triangle_budget=18000)
    build_neck_and_thorax_collar(g)
    build_head(g)
    build_raptorial_arms(g)
    build_abdomen(g)
    build_wings(g)
    build_walking_legs(g)
    g.export_showcase(target_height=800, ground=True)


if __name__ == "__main__":
    main()
