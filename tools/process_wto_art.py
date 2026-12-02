#!/usr/bin/env python3
"""
Slice, flood-fill chroma-key (zero magenta fringe!), and normalize the
Wipe Them Out hand-drawn 2D isometric art pack into assets/wto/.
"""
import os
from collections import deque
from PIL import Image, ImageDraw

RUN_IS = "/home/muhammet/.cache/alt-ajan/runs/20261203-005013-neon-resim/is"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "assets", "wto")
os.makedirs(OUT, exist_ok=True)


def is_magenta(r: int, g: int, b: int) -> bool:
    # Pure #FF00FF and near-magenta JPEG/AA compression pixels
    return (r > 150 and b > 150 and g < 120 and (min(r, b) - g) > 65)


def key_and_trim(cell: Image.Image, max_h: int = 384) -> Image.Image:
    rgba = cell.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    # 1. Flood-fill from all border pixels that are magenta-ish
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

    # 2. Also remove enclosed bright magenta holes (e.g. between legs/arms/gun triggers)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and r > 185 and b > 185 and g < 95 and (min(r, b) - g) > 110:
                px[x, y] = (0, 0, 0, 0)

    # 3. Edge despill: any opaque pixel adjacent to alpha=0 that still has purple/magenta tint
    # gets softly feathered & despilled to dark ink
    to_update = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            near_trans = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                    near_trans = True
                    break
            if near_trans:
                excess = min(r, b) - g
                if excess > 35:
                    # Purple AA halo pixel: pull alpha down and clamp magenta channels
                    new_a = int(max(0, min(255, 255 - excess * 2.2)))
                    nr = min(r, g + 12)
                    nb = min(b, g + 12)
                    to_update.append((x, y, (nr, g, nb, new_a)))
    for x, y, val in to_update:
        px[x, y] = val

    # 4. Tight crop with 6px padding
    bbox = rgba.getbbox()
    if bbox is None:
        return rgba
    pad = 6
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(w, bbox[2] + pad)
    y1 = min(h, bbox[3] + pad)
    cropped = rgba.crop((x0, y0, x1, y1))

    # 5. Normalize height if larger than max_h
    cw, ch = cropped.size
    if ch > max_h:
        scale = max_h / float(ch)
        cropped = cropped.resize((max(1, int(round(cw * scale))), max_h), Image.Resampling.LANCZOS)
    return cropped


def slice_grid(src_path: str, names: list[str], max_h: int = 384) -> list[tuple[str, Image.Image]]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    cw = w // 3
    ch = h // 2
    out = []
    for idx, name in enumerate(names):
        col = idx % 3
        row = idx // 3
        box = (col * cw, row * ch, (col + 1) * cw if col < 2 else w, (row + 1) * ch if row < 1 else h)
        cell = im.crop(box)
        clean = key_and_trim(cell, max_h=max_h)
        save_path = os.path.join(OUT, f"{name}.png")
        clean.save(save_path, "PNG", optimize=True)
        print(f"  saved {name}.png ({clean.size[0]}x{clean.size[1]})")
        out.append((name, clean))
    return out


def main():
    # 1. Diorama background (1600x900 clean baseline JPEG, no ICC profile)
    diorama = Image.open(os.path.join(RUN_IS, "diorama_stage.png")).convert("RGB")
    diorama_1600 = diorama.resize((1600, 900), Image.Resampling.LANCZOS)
    diorama_out = os.path.join(OUT, "diorama_stage.jpg")
    diorama_1600.save(diorama_out, "JPEG", quality=90, progressive=False, optimize=False)
    print(f"saved diorama_stage.jpg ({os.path.getsize(diorama_out)//1024} KB)")

    all_sprites = []
    all_sprites += slice_grid(
        os.path.join(RUN_IS, "survivors_raw.png"),
        ["rex_pistol", "rex_rifle", "rex_rpg", "dax_smg", "mia_rifle", "turret"],
        max_h=340,
    )
    all_sprites += slice_grid(
        os.path.join(RUN_IS, "zombies_raw.png"),
        ["zombie_walker", "zombie_runner", "zombie_brute", "zombie_spitter", "zombie_bloater", "zombie_boss"],
        max_h=360,
    )
    all_sprites += slice_grid(
        os.path.join(RUN_IS, "ui_icons_raw.png"),
        ["portrait_rex", "portrait_dax", "portrait_mia", "icon_scrap", "icon_skull", "icon_crosshair"],
        max_h=256,
    )

    # Verification contact sheet on mid-grey background to catch any magenta fringe
    cols = 6
    rows = 3
    cell_w, cell_h = 240, 240
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (42, 46, 52))
    draw = ImageDraw.Draw(sheet)
    for i, (name, sp) in enumerate(all_sprites):
        r = i // cols
        c = i % cols
        thumb = sp.copy()
        thumb.thumbnail((cell_w - 20, cell_h - 32), Image.Resampling.LANCZOS)
        ox = c * cell_w + (cell_w - thumb.size[0]) // 2
        oy = r * cell_h + (cell_h - 20 - thumb.size[1]) // 2
        sheet.paste(thumb, (ox, oy), thumb)
        draw.text((c * cell_w + 8, (r + 1) * cell_h - 18), name, fill=(230, 225, 200))
    sheet.save("/tmp/wto_sprites_check.png")

    # Coordinate calibration overlay on 1280x720 diorama
    cal = diorama.resize((1280, 720), Image.Resampling.LANCZOS)
    cd = ImageDraw.Draw(cal)
    # Draw 100px grid + candidate barricade line + candidate kill zone polygon
    for x in range(0, 1280, 100):
        cd.line([(x, 0), (x, 720)], fill=(120, 220, 255), width=1)
        cd.text((x + 2, 4), str(x), fill=(255, 255, 100))
    for y in range(0, 720, 100):
        cd.line([(0, y), (1280, y)], fill=(120, 220, 255), width=1)
        cd.text((4, y + 2), str(y), fill=(255, 255, 100))
    # Candidate barricade line (low fence)
    cd.line([(412, 472), (855, 212)], fill=(255, 60, 60), width=4)
    # Candidate survivor positions behind fence (Rex, Dax, Mia, Turret)
    for pt, lbl in [((545, 340), "REX"), ((635, 288), "DAX"), ((465, 385), "MIA"), ((412, 428), "TURRET")]:
        cd.ellipse([pt[0]-7, pt[1]-7, pt[0]+7, pt[1]+7], fill=(80, 255, 120))
        cd.text((pt[0]+10, pt[1]-8), lbl, fill=(80, 255, 120))
    # Candidate zombie spawn edge (far bottom-right of slab)
    cd.line([(720, 650), (1160, 395)], fill=(255, 180, 40), width=4)
    cal.save("/tmp/wto_debug_coords.png")
    print("Saved /tmp/wto_sprites_check.png and /tmp/wto_debug_coords.png")


if __name__ == "__main__":
    main()
