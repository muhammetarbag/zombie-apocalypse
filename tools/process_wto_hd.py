#!/usr/bin/env python3
"""
Process the Full-HD 1920x1080 Wipe Them Out! big battlefield diorama and
multi-frame animation sprite sheets into assets/wto/ and assets/wto/anim/.
"""
import os
from collections import deque
from PIL import Image, ImageDraw, ImageFilter

RUN_IS = "/home/muhammet/.cache/alt-ajan/runs/20261203-013550-neon-resim/is"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "assets", "wto")
ANIM_OUT = os.path.join(OUT, "anim")
os.makedirs(ANIM_OUT, exist_ok=True)


def is_magenta(r: int, g: int, b: int) -> bool:
    return (r > 145 and b > 145 and g < 125 and (min(r, b) - g) > 60)


def key_trim_flip(cell: Image.Image, flip_h: bool = False, max_h: int = 380) -> Image.Image:
    rgba = cell.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, a = px[x, y]
            if is_magenta(r, g, b):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x]:
                r, g, b, a = px[x, y]
                if is_magenta(r, g, b):
                    visited[y][x] = True
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, a = px[nx, ny]
                if is_magenta(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Clear enclosed magenta pockets (between legs, arms, gun loops)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and r > 180 and b > 180 and g < 100 and (min(r, b) - g) > 105:
                px[x, y] = (0, 0, 0, 0)

    # Edge feather + global magenta despill
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            excess = min(r, b) - g
            if excess > 22:
                near_trans = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                        near_trans = True
                        break
                if near_trans and excess > 40:
                    new_a = int(max(0, min(255, 255 - excess * 2.3)))
                    px[x, y] = (min(r, g + 10), g, min(b, g + 10), new_a)
                else:
                    px[x, y] = (min(r, g + 10), g, min(b, g + 10), a)

    if flip_h:
        rgba = rgba.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    bbox = rgba.getbbox()
    if bbox is None:
        return rgba
    pad = 6
    cropped = rgba.crop((
        max(0, bbox[0] - pad),
        max(0, bbox[1] - pad),
        min(w, bbox[2] + pad),
        min(h, bbox[3] + pad),
    ))
    cw, ch = cropped.size
    if ch > max_h:
        s = max_h / float(ch)
        cropped = cropped.resize((max(1, int(round(cw * s))), max_h), Image.Resampling.LANCZOS)
    return cropped


def slice_4x2(src_file: str, specs: list[tuple[str, bool]], max_h: int = 380) -> list[tuple[str, Image.Image]]:
    im = Image.open(os.path.join(RUN_IS, src_file)).convert("RGBA")
    w, h = im.size
    cw = w // 4
    ch = h // 2
    out = []
    for idx, (name, flip_h) in enumerate(specs):
        col = idx % 4
        row = idx // 4
        box = (
            col * cw,
            row * ch,
            (col + 1) * cw if col < 3 else w,
            (row + 1) * ch if row < 1 else h,
        )
        sp = key_trim_flip(im.crop(box), flip_h=flip_h, max_h=max_h)
        sp.save(os.path.join(ANIM_OUT, f"{name}.png"), "PNG", optimize=True)
        print(f"  saved anim/{name}.png ({sp.size[0]}x{sp.size[1]}, flip={flip_h})")
        out.append((name, sp))
    return out


def main():
    # 1. Crisp 1920x1080 Full-HD Big Battlefield Diorama (4:4:4 q=95 JPEG + gentle ink sharpening)
    bg = Image.open(os.path.join(RUN_IS, "diorama_battle_hd.png")).convert("RGB")
    bg_hd = bg.resize((1920, 1080), Image.Resampling.LANCZOS)
    bg_hd = bg_hd.filter(ImageFilter.UnsharpMask(radius=1.0, percent=75, threshold=2))
    bg_out = os.path.join(OUT, "diorama_battle_hd.jpg")
    bg_hd.save(bg_out, "JPEG", quality=95, subsampling=0, progressive=False, optimize=False)
    print(f"saved diorama_battle_hd.jpg ({os.path.getsize(bg_out)//1024} KB)")

    all_frames = []
    all_frames += slice_4x2("anim_walkers_runners_raw.png", [
        ("walker_0", False), ("walker_1", False), ("walker_2", False), ("walker_3", False),
        ("runner_0", False), ("runner_1", False), ("runner_2", False), ("runner_3", False),
    ], max_h=340)
    all_frames += slice_4x2("anim_heavies_raw.png", [
        ("brute_0", True), ("brute_1", True), ("brute_2", True), ("brute_3", True),
        ("spitter_0", True), ("spitter_1", True), ("bloater_0", True), ("bloater_1", True),
    ], max_h=360)
    all_frames += slice_4x2("anim_survivors_boss_raw.png", [
        ("rex_rifle_0", False), ("rex_rifle_1", False), ("rex_rifle_2", False), ("rex_rifle_3", False),
        ("boss_0", False), ("boss_1", False), ("boss_2", False), ("boss_3", True),
    ], max_h=400)

    # Contact sheet on dark grey to verify every frame & orientation
    cols, rows = 8, 3
    cw, ch = 200, 210
    sheet = Image.new("RGB", (cols * cw, rows * ch), (40, 44, 50))
    dr = ImageDraw.Draw(sheet)
    for i, (name, sp) in enumerate(all_frames):
        r, c = i // cols, i % cols
        th = sp.copy()
        th.thumbnail((cw - 14, ch - 28), Image.Resampling.LANCZOS)
        ox = c * cw + (cw - th.size[0]) // 2
        oy = r * ch + (ch - 22 - th.size[1])
        sheet.paste(th, (ox, oy), th)
        dr.text((c * cw + 6, (r + 1) * ch - 18), name, fill=(235, 230, 200))
    sheet.save("/tmp/wto_hd_anim_check.png")

    # 1920x1080 coordinate calibration overlay
    cal = bg_hd.copy()
    cd = ImageDraw.Draw(cal)
    for x in range(0, 1920, 120):
        cd.line([(x, 0), (x, 1080)], fill=(120, 220, 255), width=1)
        cd.text((x + 4, 6), str(x), fill=(255, 255, 80))
    for y in range(0, 1080, 120):
        cd.line([(0, y), (1920, y)], fill=(120, 220, 255), width=1)
        cd.text((6, y + 4), str(y), fill=(255, 255, 80))

    # Candidate 1920x1080 barricade line (front/SE of fence & sandbags)
    cd.line([(260, 680), (1120, 185)], fill=(255, 60, 60), width=5)
    # Candidate survivor line (open brown dirt behind fence)
    cd.line([(240, 565), (960, 155)], fill=(80, 255, 120), width=4)
    # Candidate zombie spawn edge (far bottom-right cliff & asphalt slab)
    cd.line([(830, 1020), (1790, 455)], fill=(255, 185, 40), width=5)
    # Turret spot
    cd.ellipse([320, 495, 344, 519], fill=(255, 255, 80))
    cal.save("/tmp/wto_hd_coords.png")
    print("Saved /tmp/wto_hd_anim_check.png and /tmp/wto_hd_coords.png")


if __name__ == "__main__":
    main()
