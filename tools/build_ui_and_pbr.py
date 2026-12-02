import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.dirname(os.path.dirname(__file__)))
FLAGS_OUT = os.path.join(ROOT, "assets", "ui", "flags")
TEX_OUT = os.path.join(ROOT, "assets", "textures")
WEAPONS_DIR = os.path.join(ROOT, "assets", "ui", "weapons")
ATTACH_DIR = os.path.join(ROOT, "assets", "ui", "attachments")


def ensure_dirs():
    os.makedirs(FLAGS_OUT, exist_ok=True)
    os.makedirs(TEX_OUT, exist_ok=True)


def star_points(cx, cy, r_outer, r_inner=None, points=5, start_angle=-math.pi / 2):
    if r_inner is None:
        # Regular 5-pointed star inner radius ratio: sin(18 deg) / sin(54 deg)
        r_inner = r_outer * math.sin(math.radians(18)) / math.sin(math.radians(54))
    coords = []
    for i in range(points * 2):
        r = r_outer if i % 2 == 0 else r_inner
        ang = start_angle + i * (math.pi / points)
        coords.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return coords


def build_tr_flag(out_path, width=128, height=84):
    ss = 4
    w, h = width * ss, height * ss
    # Official Turkish flag crimson #E30A17
    img = Image.new("RGBA", (w, h), (0xE3, 0x0A, 0x17, 255))
    draw = ImageDraw.Draw(img)

    G = float(h)
    cy = h * 0.5
    # Outer crescent circle
    cx1 = 0.50 * G
    r1 = 0.25 * G
    draw.ellipse((cx1 - r1, cy - r1, cx1 + r1, cy + r1), fill=(255, 255, 255, 255))

    # Inner crescent cutout
    cx2 = cx1 + 0.0625 * G
    r2 = 0.20 * G
    draw.ellipse((cx2 - r2, cy - r2, cx2 + r2, cy + r2), fill=(0xE3, 0x0A, 0x17, 255))

    # 5-point star facing the crescent opening (one point pointing left = pi)
    # Distance from inner circle's chord to star's left tangent is G/3
    d = 0.0625 * G
    x_chord = (r1 * r1 - r2 * r2 + d * d) / (2.0 * d)
    r_star = 0.125 * G
    cx_star = cx1 + x_chord + (G / 3.0) + r_star * 0.45
    pts = star_points(cx_star, cy, r_star, points=5, start_angle=math.pi)
    draw.polygon(pts, fill=(255, 255, 255, 255))

    final = img.resize((width, height), Image.Resampling.LANCZOS)
    final.save(out_path, "PNG")


def build_us_flag(out_path, width=128, height=84):
    ss = 4
    w, h = width * ss, height * ss
    img = Image.new("RGBA", (w, h), (255, 255, 255, 255))
    draw = ImageDraw.Draw(img)

    red = (0xB2, 0x22, 0x34, 255)
    white = (255, 255, 255, 255)
    navy = (0x0A, 0x31, 0x61, 255)

    # 13 alternating stripes
    stripe_h = h / 13.0
    for i in range(13):
        y0 = round(i * stripe_h)
        y1 = round((i + 1) * stripe_h)
        draw.rectangle((0, y0, w, y1), fill=red if i % 2 == 0 else white)

    # Navy canton (7 stripes tall, ~42% width)
    canton_w = round(w * 0.42)
    canton_h = round(7 * stripe_h)
    draw.rectangle((0, 0, canton_w, canton_h), fill=navy)

    # 50 stars in 9 staggered rows (6, 5, 6, 5, 6, 5, 6, 5, 6)
    pad_x = canton_w * 0.085
    pad_y = canton_h * 0.10
    step_x = (canton_w - 2 * pad_x) / 10.0
    step_y = (canton_h - 2 * pad_y) / 8.0
    star_r = min(step_x, step_y) * 0.46

    for row in range(9):
        cols = 6 if row % 2 == 0 else 5
        offset = 0 if row % 2 == 0 else 1
        cy = pad_y + row * step_y
        for c in range(cols):
            cx = pad_x + (c * 2 + offset) * step_x
            pts = star_points(cx, cy, star_r, points=5, start_angle=-math.pi / 2)
            draw.polygon(pts, fill=white)

    final = img.resize((width, height), Image.Resampling.LANCZOS)
    # Thin dark border on final 128x84 image
    border_draw = ImageDraw.Draw(final)
    border_draw.rectangle((0, 0, width - 1, height - 1), outline=(22, 28, 38, 255), width=1)
    final.save(out_path, "PNG")


def sobel_wrap(arr):
    # Seamless wrap-around Sobel derivatives
    xm1 = np.roll(arr, 1, axis=1)
    xp1 = np.roll(arr, -1, axis=1)
    ym1 = np.roll(arr, 1, axis=0)
    yp1 = np.roll(arr, -1, axis=0)

    dx = (
        (np.roll(xp1, 1, axis=0) + 2.0 * xp1 + np.roll(xp1, -1, axis=0))
        - (np.roll(xm1, 1, axis=0) + 2.0 * xm1 + np.roll(xm1, -1, axis=0))
    ) * 0.25
    dy = (
        (np.roll(yp1, 1, axis=1) + 2.0 * yp1 + np.roll(yp1, -1, axis=1))
        - (np.roll(ym1, 1, axis=1) + 2.0 * ym1 + np.roll(ym1, -1, axis=1))
    ) * 0.25
    return dx, dy


def box_blur_wrap(arr, passes=2):
    out = arr.copy()
    for _ in range(passes):
        out = (
            out
            + np.roll(out, 1, axis=0)
            + np.roll(out, -1, axis=0)
            + np.roll(out, 1, axis=1)
            + np.roll(out, -1, axis=1)
        ) / 5.0
    return out


def generate_pbr_maps(src_name, base_name, normal_strength=2.8, rough_min=0.45, rough_max=0.95, invert_rough=True):
    src_path = os.path.join(ROOT, src_name)
    img = Image.open(src_path).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    rgb = np.asarray(img, dtype=np.float32) / 255.0

    # Perceived luminance as base height
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    # Multi-scale height blend for crisp micro-detail + broader surface relief
    smooth = box_blur_wrap(lum, passes=4)
    detail = lum - smooth
    height = smooth * 0.65 + detail * 1.45

    dx, dy = sobel_wrap(height)
    # OpenGL tangent-space normal map (Y-up):
    # Rightward height increase -> normal tilts left (-dx)
    # Downward height increase -> normal tilts up (+dy)
    nx = -dx * normal_strength
    ny = dy * normal_strength
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    normal_rgb = np.stack(
        [
            np.clip((nx / norm * 0.5 + 0.5) * 255.0, 0, 255),
            np.clip((ny / norm * 0.5 + 0.5) * 255.0, 0, 255),
            np.clip((nz / norm * 0.5 + 0.5) * 255.0, 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)
    Image.fromarray(normal_rgb, mode="RGB").save(os.path.join(TEX_OUT, f"{base_name}_normal.png"), "PNG")

    # High-contrast roughness map (L)
    p5, p95 = np.percentile(lum, [5, 95])
    stretched = np.clip((lum - p5) / max(p95 - p5, 1e-4), 0.0, 1.0)
    if invert_rough:
        # Darker crevices/pitted areas are rougher, raised worn highlights are slightly smoother
        rough_norm = 1.0 - stretched
    else:
        rough_norm = stretched
    # S-curve contrast boost
    rough_norm = rough_norm * rough_norm * (3.0 - 2.0 * rough_norm)
    rough = rough_min + rough_norm * (rough_max - rough_min)
    rough_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(rough_u8, mode="L").save(os.path.join(TEX_OUT, f"{base_name}_roughness.png"), "PNG")


def load_font(size):
    candidates = [
        "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/noto/NotoSans-Bold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def build_preview_sheet(out_path):
    bg = (0x0B, 0x10, 0x18, 255)
    card_bg = (0x13, 0x1B, 0x28, 255)
    card_border = (0x2A, 0x39, 0x52, 255)
    text_col = (226, 234, 246, 255)
    accent_col = (120, 195, 255, 255)

    W, H = 1140, 820
    canvas = Image.new("RGBA", (W, H), bg)
    draw = ImageDraw.Draw(canvas)
    title_font = load_font(22)
    label_font = load_font(15)

    draw.text((28, 20), "ARMORY STUDIO ICONS, ATTACHMENTS & FLAGS PREVIEW", fill=accent_col, font=title_font)

    # Row 1 & 2: 6 Weapons (3 columns x 2 rows)
    weapons = ["pistol", "shotgun", "smg", "rifle", "assault_rifle", "rpg"]
    card_w, card_h = 340, 220
    start_x, start_y = 28, 66
    gap_x, gap_y = 30, 20

    for idx, name in enumerate(weapons):
        r, c = divmod(idx, 3)
        x = start_x + c * (card_w + gap_x)
        y = start_y + r * (card_h + gap_y)
        draw.rounded_rectangle((x, y, x + card_w, y + card_h), radius=10, fill=card_bg, outline=card_border, width=2)
        icon = Image.open(os.path.join(WEAPONS_DIR, f"{name}.png")).convert("RGBA")
        ix = x + (card_w - icon.width) // 2
        iy = y + 10
        canvas.alpha_composite(icon, (ix, iy))
        draw.text((x + 14, y + card_h - 28), f"weapon: {name}", fill=text_col, font=label_font)

    # Row 3: 5 Attachments + 2 Flags
    attachments = ["laser", "red_dot", "flash_hider", "extended_mag", "heavy_barrel"]
    y_att = start_y + 2 * (card_h + gap_y) + 12
    att_w, att_h = 152, 210
    for idx, name in enumerate(attachments):
        x = 28 + idx * (att_w + 14)
        draw.rounded_rectangle((x, y_att, x + att_w, y_att + att_h), radius=10, fill=card_bg, outline=card_border, width=2)
        icon = Image.open(os.path.join(ATTACH_DIR, f"{name}.png")).convert("RGBA")
        ix = x + (att_w - icon.width) // 2
        iy = y_att + 10
        canvas.alpha_composite(icon, (ix, iy))
        draw.text((x + 10, y_att + att_h - 28), name, fill=text_col, font=label_font)

    # Flags stacked cleanly in the remaining right column
    flags = [("tr", "TR Flag (128x84)"), ("us", "US Flag (128x84)")]
    fx = 28 + 5 * (att_w + 14) + 12
    fw, fh = 240, 100
    for idx, (fname, flabel) in enumerate(flags):
        fy = y_att + idx * (fh + 10)
        draw.rounded_rectangle((fx, fy, fx + fw, fy + fh), radius=10, fill=card_bg, outline=card_border, width=2)
        flag_img = Image.open(os.path.join(FLAGS_OUT, f"{fname}.png")).convert("RGBA")
        canvas.alpha_composite(flag_img, (fx + 14, fy + (fh - flag_img.height) // 2))
        draw.text((fx + 152, fy + 40), fname.upper(), fill=text_col, font=label_font)

    canvas.convert("RGB").save(out_path, "PNG")


def main():
    ensure_dirs()
    build_tr_flag(os.path.join(FLAGS_OUT, "tr.png"), 128, 84)
    build_us_flag(os.path.join(FLAGS_OUT, "us.png"), 128, 84)

    generate_pbr_maps("tex_asphalt.jpg", "tex_asphalt", normal_strength=3.2, rough_min=0.42, rough_max=0.96, invert_rough=True)
    generate_pbr_maps("tex_wood_steel.jpg", "tex_wood_steel", normal_strength=2.9, rough_min=0.28, rough_max=0.92, invert_rough=True)
    generate_pbr_maps("tex_bunker_wall.jpg", "tex_bunker_wall", normal_strength=3.4, rough_min=0.48, rough_max=0.97, invert_rough=True)

    build_preview_sheet(os.path.join(ROOT, "preview_armory_icons.png"))
    print("Flags, PBR maps, and preview sheet generated successfully.")


if __name__ == "__main__":
    main()
