#!/usr/bin/env python3
"""
Build Aşama 2 Camp Hub Full-HD vista (zoomed into the camp half of our original
hand-drawn diorama_stage.png so camp & battle match 100%!) and 16 crisp
supersampled distressed-ink Upgrade Tree icons matching Wipe Them Out! (shot_4).
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
WTO = os.path.join(ROOT, "assets", "wto")
TREE_DIR = os.path.join(WTO, "tree")
os.makedirs(TREE_DIR, exist_ok=True)


def build_camp_vista():
    src = "/home/muhammet/.cache/alt-ajan/runs/20261203-005013-neon-resim/is/diorama_stage.png"
    if not os.path.exists(src):
        src = os.path.join(WTO, "diorama_stage.jpg")
    im = Image.open(src).convert("RGB")
    w, h = im.size
    # Zoom onto the rich Hideout Camp (med tent, military tent, generator, RV, fence edge)
    crop_box = (0, 0, int(w * 0.78), int(h * 0.78))
    camp = im.crop(crop_box).resize((1920, 1080), Image.Resampling.LANCZOS)
    camp = camp.filter(ImageFilter.UnsharpMask(radius=1.1, percent=75, threshold=2))

    # Subtle dark atmospheric vignette around outer border so grunge UI pops cleanly
    vig = Image.new("RGBA", (1920, 1080), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for step in range(28):
        frac = step / 27.0
        alpha = int(115 * (1.0 - frac) ** 2.2)
        inset_x = int(step * 18)
        inset_y = int(step * 11)
        vd.rectangle([inset_x, inset_y, 1920 - inset_x, 1080 - inset_y], outline=(10, 12, 14, alpha), width=18)
    camp_rgba = camp.convert("RGBA")
    camp_rgba.alpha_composite(vig)
    out = os.path.join(WTO, "diorama_camp_hd.jpg")
    camp_rgba.convert("RGB").save(out, "JPEG", quality=94, subsampling=0, progressive=False, optimize=False)
    print(f"saved diorama_camp_hd.jpg ({os.path.getsize(out)//1024} KB)")

    # Coordinate calibration overlay for Camp Hub hotspots
    cal = camp_rgba.convert("RGB")
    cd = ImageDraw.Draw(cal)
    for x in range(0, 1920, 160):
        cd.line([(x, 0), (x, 1080)], fill=(120, 220, 255), width=1)
        cd.text((x + 4, 6), str(x), fill=(255, 255, 80))
    for y in range(0, 1080, 120):
        cd.line([(0, y), (1920, y)], fill=(120, 220, 255), width=1)
        cd.text((6, y + 4), str(y), fill=(255, 255, 80))
    # 3 clickable camp structures: RV (Survivors Notebook), Military Tent (Craft Bench), Generator (Upgrades Tree)
    for rect, label, col in [
        ((830, 30, 1420, 440), "RV -> SURVIVORS", (255, 210, 80)),
        ((460, 180, 900, 510), "TENT -> CRAFT", (120, 255, 140)),
        ((600, 540, 870, 760), "GENERATOR -> UPGRADES", (255, 95, 95)),
    ]:
        cd.rectangle(rect, outline=col, width=4)
        cd.text((rect[0] + 10, rect[1] + 10), label, fill=col)
    cal.save("/tmp/wto_camp_check.png")


def make_icon(name: str, draw_fn):
    # 256x256 supersampled -> crisp 128x128 distressed grunge ink icon
    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    W = (232, 228, 218, 255)
    S = (165, 168, 174, 255)
    R = (218, 58, 46, 255)
    G = (242, 194, 68, 255)
    C = (92, 216, 255, 255)
    K = (18, 16, 16, 255)
    draw_fn(d, W, S, R, G, C, K)

    # Add subtle grunge speckles to match Wipe Them Out distressed icons
    rng = random.Random(hash(name) & 0xFFFF)
    px = im.load()
    for _ in range(180):
        x = rng.randint(16, 240)
        y = rng.randint(16, 240)
        r, g, b, a = px[x, y]
        if a > 120:
            px[x, y] = (max(0, r - 45), max(0, g - 45), max(0, b - 45), a)

    out_im = im.resize((128, 128), Image.Resampling.LANCZOS)
    out_im.save(os.path.join(TREE_DIR, f"{name}.png"), "PNG", optimize=True)
    return out_im


def build_tree_icons():
    def dmg(d, W, S, R, G, C, K):
        # Impact star + heavy bullet
        pts = []
        for i in range(16):
            ang = i * math.pi / 8.0
            rad = 98 if i % 2 == 0 else 50
            pts.append((128 + math.cos(ang) * rad, 128 + math.sin(ang) * rad))
        d.polygon(pts, fill=R, outline=K)
        d.polygon([(70, 170), (156, 84), (190, 68), (174, 102), (88, 188)], fill=W, outline=K)

    def fire_rate(d, W, S, R, G, C, K):
        for dy, dx in [(-46, -16), (0, 8), (46, -8)]:
            y = 128 + dy
            x = 128 + dx
            d.line([(x - 84, y), (x - 24, y)], fill=R, width=10)
            d.rounded_rectangle([x - 18, y - 16, x + 52, y + 16], radius=8, fill=W, outline=K, width=5)
            d.polygon([(x + 50, y - 16), (x + 82, y), (x + 50, y + 16)], fill=G, outline=K)

    def crit(d, W, S, R, G, C, K):
        d.ellipse([32, 32, 224, 224], outline=R, width=14)
        for a, b in [((128, 14), (128, 60)), ((128, 196), (128, 242)), ((14, 128), (60, 128)), ((196, 128), (242, 128))]:
            d.line([a, b], fill=R, width=12)
        d.ellipse([78, 72, 178, 168], fill=W, outline=K, width=6)
        d.rectangle([98, 148, 158, 188], fill=W, outline=K, width=5)
        d.ellipse([96, 106, 120, 130], fill=K)
        d.ellipse([136, 106, 160, 130], fill=K)
        d.polygon([(128, 134), (120, 148), (136, 148)], fill=K)

    def elec_unlock(d, W, S, R, G, C, K):
        d.polygon([(146, 24), (72, 134), (124, 134), (102, 232), (186, 114), (134, 114)], fill=C, outline=K)
        d.polygon([(140, 44), (92, 124), (130, 124), (114, 206), (168, 122), (128, 122)], fill=W)

    def elec_chance(d, W, S, R, G, C, K):
        d.polygon([(108, 34), (48, 134), (92, 134), (74, 222), (144, 116), (100, 116)], fill=C, outline=K)
        d.ellipse([150, 56, 194, 100], outline=W, width=10)
        d.ellipse([180, 152, 224, 196], outline=W, width=10)
        d.line([(216, 62), (156, 192)], fill=W, width=12)

    def elec_chain(d, W, S, R, G, C, K):
        for pts in [
            [(34, 176), (86, 106), (118, 134), (170, 58), (222, 92)],
            [(118, 134), (168, 178), (220, 162)],
        ]:
            d.line(pts, fill=C, width=18, joint="curve")
            d.line(pts, fill=W, width=7, joint="curve")
        for cx, cy in [(34, 176), (118, 134), (170, 58), (222, 92), (220, 162)]:
            d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=W, outline=K, width=4)

    def expl_unlock(d, W, S, R, G, C, K):
        for r, col in [(92, R), (64, G), (36, W)]:
            pts = []
            for i in range(18):
                ang = i * math.pi / 9.0
                rad = r if i % 2 == 0 else r * 0.62
                pts.append((128 + math.cos(ang) * rad, 136 + math.sin(ang) * rad))
            d.polygon(pts, fill=col, outline=K if r == 92 else None)

    def expl_power(d, W, S, R, G, C, K):
        d.ellipse([54, 54, 202, 202], outline=R, width=12)
        d.ellipse([82, 82, 174, 174], fill=G, outline=K, width=5)
        for ang in [0, 90, 180, 270]:
            rad = math.radians(ang)
            x1, y1 = 128 + math.cos(rad) * 86, 128 + math.sin(rad) * 86
            x2, y2 = 128 + math.cos(rad) * 116, 128 + math.sin(rad) * 116
            d.line([(x1, y1), (x2, y2)], fill=W, width=12)

    def wall_hp(d, W, S, R, G, C, K):
        for row in range(3):
            y = 58 + row * 48
            off = 22 if row % 2 else 0
            for col in range(3):
                x = 34 + col * 62 + off
                if x + 52 <= 232:
                    d.rectangle([x, y, x + 54, y + 40], fill=S, outline=K, width=5)
        d.polygon([(128, 72), (186, 94), (178, 164), (128, 210), (78, 164), (70, 94)], fill=W, outline=K)
        d.line([(128, 92), (128, 188)], fill=R, width=10)

    def wall_regen(d, W, S, R, G, C, K):
        d.rounded_rectangle([38, 118, 218, 206], radius=10, fill=S, outline=K, width=6)
        d.rectangle([108, 42, 148, 162], fill=R, outline=K, width=5)
        d.rectangle([68, 82, 188, 122], fill=R, outline=K, width=5)
        d.rectangle([116, 52, 140, 152], fill=W)
        d.rectangle([78, 90, 178, 114], fill=W)

    def wall_thorns(d, W, S, R, G, C, K):
        for y in (88, 164):
            d.line([(24, y), (232, y)], fill=S, width=10)
            for x in (60, 128, 196):
                d.line([(x - 20, y - 24), (x + 20, y + 24)], fill=W, width=8)
                d.line([(x - 20, y + 24), (x + 20, y - 24)], fill=R, width=8)

    def turret_unlock(d, W, S, R, G, C, K):
        # Tripod + gun box
        d.line([(128, 134), (66, 224)], fill=S, width=14)
        d.line([(128, 134), (190, 224)], fill=S, width=14)
        d.line([(128, 134), (128, 226)], fill=S, width=12)
        d.rounded_rectangle([58, 74, 162, 132], radius=8, fill=W, outline=K, width=6)
        d.rectangle([156, 86, 232, 108], fill=S, outline=K, width=5)
        d.rectangle([82, 52, 124, 78], fill=G, outline=K, width=5)

    def turret_fire(d, W, S, R, G, C, K):
        turret_unlock(d, W, S, R, G, C, K)
        d.polygon([(204, 60), (242, 96), (204, 132), (218, 96)], fill=R, outline=K)

    def recruit_dax(d, W, S, R, G, C, K):
        d.ellipse([76, 36, 180, 138], fill=W, outline=K, width=6)
        d.chord([78, 86, 178, 148], 0, 180, fill=K)  # thick biker beard
        d.polygon([(46, 222), (72, 146), (184, 146), (210, 222)], fill=S, outline=K)
        d.rectangle([176, 42, 228, 60], fill=G)
        d.rectangle([194, 24, 210, 78], fill=G)

    def recruit_mia(d, W, S, R, G, C, K):
        d.polygon([(128, 28), (190, 92), (176, 152), (80, 152), (66, 92)], fill=S, outline=K)  # hood
        d.ellipse([92, 62, 164, 134], fill=W, outline=K, width=5)
        d.polygon([(52, 222), (76, 150), (180, 150), (204, 222)], fill=W, outline=K)
        d.ellipse([178, 34, 224, 80], outline=R, width=8)

    def scrap_gain(d, W, S, R, G, C, K):
        pts = []
        for i in range(16):
            ang = i * math.pi / 8.0
            rad = 94 if i % 2 == 0 else 72
            pts.append((118 + math.cos(ang) * rad, 134 + math.sin(ang) * rad))
        d.polygon(pts, fill=G, outline=K)
        d.ellipse([82, 98, 154, 170], fill=(0, 0, 0, 0), outline=K, width=8)
        d.rectangle([168, 42, 228, 62], fill=W, outline=K, width=4)
        d.rectangle([188, 22, 208, 82], fill=W, outline=K, width=4)

    def reload_speed(d, W, S, R, G, C, K):
        d.polygon([(66, 62), (138, 52), (154, 198), (82, 210)], fill=S, outline=K)
        d.arc([120, 48, 226, 154], 20, 290, fill=G, width=16)
        d.polygon([(200, 42), (232, 74), (184, 84)], fill=W, outline=K)

    specs = [
        ("dmg_boost", dmg),
        ("fire_rate", fire_rate),
        ("crit_chance", crit),
        ("electric_unlock", elec_unlock),
        ("electric_chance", elec_chance),
        ("electric_chain", elec_chain),
        ("explosive_unlock", expl_unlock),
        ("explosive_power", expl_power),
        ("wall_hp", wall_hp),
        ("wall_regen", wall_regen),
        ("wall_thorns", wall_thorns),
        ("turret_unlock", turret_unlock),
        ("turret_fire", turret_fire),
        ("recruit_dax", recruit_dax),
        ("recruit_mia", recruit_mia),
        ("scrap_gain", scrap_gain),
        ("reload_speed", reload_speed),
    ]
    sheet = Image.new("RGB", (6 * 140, 3 * 150), (34, 36, 40))
    sd = ImageDraw.Draw(sheet)
    for i, (name, fn) in enumerate(specs):
        ic = make_icon(name, fn)
        r, c = i // 6, i % 6
        sheet.paste(ic, (c * 140 + 6, r * 150 + 4), ic)
        sd.text((c * 140 + 8, r * 150 + 134), name[:16], fill=(230, 225, 205))
    sheet.save("/tmp/wto_tree_icons_check.png")
    print(f"Built {len(specs)} upgrade tree icons in assets/wto/tree/")


if __name__ == "__main__":
    build_camp_vista()
    build_tree_icons()
