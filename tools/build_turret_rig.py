#!/usr/bin/env python3
"""
Slices assets/wto/turret.png into a 2-part articulated turret rig:
  - assets/wto/survivor_rig/turret/base.png  (wooden crate + 3 steel tripod legs + swivel collar)
  - assets/wto/survivor_rig/turret/head.png  (M60 heavy machine gun + ammo box + brass belt)
  - assets/wto/survivor_rig/turret/turret_meta.json (pivot, muzzle, foot_y, barrel_deg)
And paints two matching gritty Upgrade Tree icons:
  - assets/wto/tree/turret_range.png (radar dish + range arc)
  - assets/wto/tree/turret_twin.png  (dual mounted turrets)
"""

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TURRET_SRC = ROOT / "assets" / "wto" / "turret.png"
TURRET_OUT = ROOT / "assets" / "wto" / "survivor_rig" / "turret"
TREE_DIR = ROOT / "assets" / "wto" / "tree"
PREVIEW_PATH = Path("/home/muhammet/.gemini/antigravity-cli/brain/d24dce3c-9d3a-49b7-854b-85a472ad5654/scratch/turret_parts_preview.png")


def build_turret_parts():
    TURRET_OUT.mkdir(parents=True, exist_ok=True)
    im = Image.open(TURRET_SRC).convert("RGBA")
    w, h = im.size
    px = im.load()

    # The turret image is ~340x325. Let's inspect exact swivel collar & muzzle coordinates proportionally:
    # Swivel pivot sits right at the circular collar top: roughly x = 0.495 * w, y = 0.375 * h.
    pivot_x = int(round(w * 0.495))
    pivot_y = int(round(h * 0.365))

    # Split mask:
    # Everything above the swivel collar line belongs to the rotating gun head (including the ammo belt hanging on the left side up to y = 0.46*h for x < 0.43*w, and the barrel extending down-right on the right side up to y = 0.49*h for x > 0.57*w!).
    # Everything below the collar line is the fixed wooden crate + tripod legs + swivel ring!
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    head = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bpx = base.load()
    hpx = head.load()

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 10:
                continue
            nx = x / float(w)
            ny = y / float(h)
            # Sloped cut separating gun head + belt + barrel from tripod + crate:
            # Left (belt): ny < 0.445 for nx < 0.41
            # Center (swivel yoke): ny < 0.365 for 0.41 <= nx <= 0.56
            # Right (barrel angled downward): sloped line from (0.56, 0.355) -> (0.98, 0.495)
            if nx < 0.365:
                is_head = ny < 0.455
            elif nx <= 0.56:
                is_head = ny < 0.365
            else:
                slope_y = 0.355 + (nx - 0.56) * 0.36
                is_head = ny < slope_y

            if is_head:
                hpx[x, y] = (r, g, b, a)
            else:
                bpx[x, y] = (r, g, b, a)

    # Cleanly close the top of the tripod swivel cap on base.png so when head rotates, no gap appears!
    bd = ImageDraw.Draw(base)
    cap_rx = int(w * 0.068)
    cap_ry = int(h * 0.028)
    bd.ellipse(
        [pivot_x - cap_rx, pivot_y - cap_ry + 4, pivot_x + cap_rx, pivot_y + cap_ry + 4],
        fill=(72, 74, 70, 255),
        outline=(22, 18, 16, 255),
        width=3,
    )
    bd.ellipse(
        [pivot_x - cap_rx // 2, pivot_y - cap_ry // 2 + 2, pivot_x + cap_rx // 2, pivot_y + cap_ry // 2 + 2],
        fill=(102, 106, 100, 255),
        outline=(22, 18, 16, 255),
        width=2,
    )

    # Find exact rightmost opaque pixel of head.png -> exact muzzle tip!
    muzzle_x = int(w * 0.96)
    muzzle_y = int(h * 0.43)
    best_x = 0
    best_ys = []
    for y in range(h):
        for x in range(w):
            if hpx[x, y][3] > 140:
                if x > best_x:
                    best_x = x
                    best_ys = [y]
                elif x == best_x:
                    best_ys.append(y)
    if best_x > pivot_x and best_ys:
        muzzle_x = best_x
        muzzle_y = int(round(sum(best_ys) / len(best_ys)))

    # Find lowest opaque pixel of base.png -> foot_y
    foot_y = h - 4
    for y in range(h - 1, -1, -1):
        if any(bpx[x, y][3] > 120 for x in range(w)):
            foot_y = y
            break

    # Natural barrel angle from receiver pivot to muzzle
    # Note: the gun barrel sits slightly above pivot_y (~pivot_y - 0.14*h) so compute true barrel angle!
    breech_x = w * 0.36
    breech_y = h * 0.18
    barrel_deg = round(math.degrees(math.atan2(muzzle_y - breech_y, muzzle_x - breech_x)), 1)

    # Crop both parts to tight bounding boxes
    b_box = base.getbbox()
    h_box = head.getbbox()
    base_crop = base.crop(b_box)
    head_crop = head.crop(h_box)
    base_crop.save(TURRET_OUT / "base.png")
    head_crop.save(TURRET_OUT / "head.png")

    meta = {
        "w": w,
        "h": h,
        "foot_y": foot_y,
        "pivot": [pivot_x, pivot_y],
        "muzzle": [muzzle_x, muzzle_y],
        "barrel_deg": barrel_deg,
        "base": {"ox": b_box[0], "oy": b_box[1], "w": b_box[2] - b_box[0], "h": b_box[3] - b_box[1]},
        "head": {"ox": h_box[0], "oy": h_box[1], "w": h_box[2] - h_box[0], "h": h_box[3] - h_box[1]},
    }
    (TURRET_OUT / "turret_meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")

    # Visual verification preview: base | head | reassembled with pivot+muzzle markers
    prev = Image.new("RGBA", (w * 3 + 40, h + 40), (38, 34, 30, 255))
    prev.alpha_composite(base, (10, 20))
    prev.alpha_composite(head, (w + 20, 20))
    prev.alpha_composite(base, (w * 2 + 30, 20))
    prev.alpha_composite(head, (w * 2 + 30, 20))
    pd = ImageDraw.Draw(prev)
    ox3 = w * 2 + 30
    pd.ellipse([ox3 + pivot_x - 6, 20 + pivot_y - 6, ox3 + pivot_x + 6, 20 + pivot_y + 6], fill=(60, 230, 90, 255))
    pd.ellipse([ox3 + muzzle_x - 6, 20 + muzzle_y - 6, ox3 + muzzle_x + 6, 20 + muzzle_y + 6], fill=(255, 60, 40, 255))
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    prev.save(PREVIEW_PATH)
    print(f"Turret rig built: {meta}")


def build_tree_icons():
    TREE_DIR.mkdir(parents=True, exist_ok=True)
    ink = (20, 16, 15, 255)
    gold = (242, 192, 82, 255)
    steel = (118, 128, 138, 255)
    steel_dark = (58, 64, 70, 255)
    radar_green = (92, 232, 134, 255)

    # 1. turret_range.png — Tactical Radar / Optics Reticle (256x256 -> 128x128)
    S = 256
    im = Image.new("RGBA", (S, S), (28, 25, 23, 255))
    d = ImageDraw.Draw(im)
    # Dark weathered iron frame
    d.rounded_rectangle([8, 8, S - 8, S - 8], radius=18, fill=(36, 33, 30, 255), outline=(92, 84, 74, 255), width=6)
    cx, cy = S // 2, S // 2
    # Radar concentric rings
    for rad in (86, 58, 30):
        d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], outline=(62, 148, 88, 220), width=4)
    # Radar sweep wedge
    d.pieslice([cx - 86, cy - 86, cx + 86, cy + 86], start=-55, end=-5, fill=(72, 210, 114, 90))
    d.line([(cx, cy), (cx + 76, cy - 42)], fill=radar_green, width=6)
    # Crosshair lines
    d.line([(cx - 94, cy), (cx + 94, cy)], fill=(80, 164, 102, 180), width=3)
    d.line([(cx, cy - 94), (cx, cy + 94)], fill=(80, 164, 102, 180), width=3)
    # Target blips
    for bx, by in [(cx + 46, cy - 28), (cx + 62, cy - 8), (cx - 38, cy + 32)]:
        d.ellipse([bx - 8, by - 8, bx + 8, by + 8], fill=(246, 86, 62, 255), outline=ink, width=3)
    # Center turret hub
    d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=gold, outline=ink, width=4)
    im.resize((128, 128), Image.Resampling.LANCZOS).save(TREE_DIR / "turret_range.png")

    # 2. turret_twin.png — Dual Heavy Turrets Icon (256x256 -> 128x128)
    im2 = Image.new("RGBA", (S, S), (28, 25, 23, 255))
    d2 = ImageDraw.Draw(im2)
    d2.rounded_rectangle([8, 8, S - 8, S - 8], radius=18, fill=(36, 33, 30, 255), outline=(146, 98, 42, 255), width=6)

    def draw_mini_turret(ox, oy, sc=1.0):
        # Tripod legs
        d2.line([(ox, oy + int(16 * sc)), (ox - int(28 * sc), oy + int(56 * sc))], fill=ink, width=10)
        d2.line([(ox, oy + int(16 * sc)), (ox - int(28 * sc), oy + int(56 * sc))], fill=steel_dark, width=6)
        d2.line([(ox, oy + int(16 * sc)), (ox + int(24 * sc), oy + int(58 * sc))], fill=ink, width=10)
        d2.line([(ox, oy + int(16 * sc)), (ox + int(24 * sc), oy + int(58 * sc))], fill=steel_dark, width=6)
        # Gun body
        d2.rounded_rectangle([ox - int(34 * sc), oy - int(18 * sc), ox + int(22 * sc), oy + int(14 * sc)], radius=5, fill=steel, outline=ink, width=5)
        # Barrel
        d2.rounded_rectangle([ox + int(18 * sc), oy - int(10 * sc), ox + int(68 * sc), oy + int(4 * sc)], radius=3, fill=steel_dark, outline=ink, width=5)
        # Ammo box
        d2.rounded_rectangle([ox - int(10 * sc), oy - int(32 * sc), ox + int(18 * sc), oy - int(14 * sc)], radius=3, fill=(104, 118, 66, 255), outline=ink, width=4)
        # Muzzle spark
        d2.polygon([
            (ox + int(70 * sc), oy - int(3 * sc)),
            (ox + int(92 * sc), oy - int(16 * sc)),
            (ox + int(86 * sc), oy - int(3 * sc)),
            (ox + int(94 * sc), oy + int(10 * sc)),
        ], fill=gold, outline=ink)

    draw_mini_turret(96, 86, 0.85)
    draw_mini_turret(128, 166, 0.92)
    # "x2" badge in top-right
    d2.rounded_rectangle([176, 22, 234, 68], radius=8, fill=(166, 36, 28, 255), outline=gold, width=4)
    d2.line([(188, 36), (204, 54)], fill=(255, 244, 214, 255), width=5)
    d2.line([(204, 36), (188, 54)], fill=(255, 244, 214, 255), width=5)
    d2.arc([208, 32, 226, 48], start=180, end=20, fill=(255, 244, 214, 255), width=5)
    d2.line([(225, 42), (209, 56), (226, 56)], fill=(255, 244, 214, 255), width=5)
    im2.resize((128, 128), Image.Resampling.LANCZOS).save(TREE_DIR / "turret_twin.png")
    print("Built turret_range.png and turret_twin.png")


if __name__ == "__main__":
    build_turret_parts()
    build_tree_icons()
